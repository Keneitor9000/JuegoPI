const http = require('http');
const fs = require('fs');
const path = require('path');
const { WebSocketServer } = require('ws');
const { MatchSim } = require('./match_sim');

const PORT = process.env.PORT || 9080;
const TICK_HZ = 30;
const SNAPSHOT_HZ = 15;

const COLORS = [
  { r: 0.18, g: 0.94, b: 1.00, a: 1 },
  { r: 1.00, g: 0.22, b: 0.70, a: 1 },
  { r: 0.40, g: 1.00, b: 0.48, a: 1 },
  { r: 1.00, g: 0.78, b: 0.20, a: 1 },
  { r: 0.66, g: 0.48, b: 1.00, a: 1 },
  { r: 1.00, g: 0.42, b: 0.22, a: 1 },
];

const rooms = new Map(); // code -> room
const clients = new Map(); // ws -> {id, name, roomCode}
let nextId = 1;

function cleanName(name) {
  let s = String(name || '').trim().toUpperCase();
  if (!s) s = 'PLAYER';
  return s.slice(0, 16);
}

function makeCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  for (let attempt = 0; attempt < 30; attempt++) {
    let s = '';
    for (let i = 0; i < 6; i++) s += chars[Math.floor(Math.random() * chars.length)];
    if (!rooms.has(s)) return s;
  }
  return String(Math.floor(Math.random() * 1000000));
}

function send(ws, obj) {
  if (ws.readyState === ws.OPEN) ws.send(JSON.stringify(obj));
}

function roomStatePayload(room, youId) {
  const players = {};
  for (const [pid, p] of room.players.entries()) {
    players[String(pid)] = { name: p.name, color: p.color };
  }
  const payload = { type: 'room_state', code: room.code, room_name: room.name, leader: room.leader, players };
  if (youId != null) payload.you = youId;
  return payload;
}

function broadcastRoom(room, obj) {
  for (const [pid] of room.players.entries()) {
    const c = findClientById(pid);
    if (c) send(c.ws, obj);
  }
}

function broadcastRoomState(room) {
  for (const [pid] of room.players.entries()) {
    const c = findClientById(pid);
    if (c) send(c.ws, roomStatePayload(room, pid));
  }
}

function findClientById(id) {
  for (const [ws, c] of clients.entries()) {
    if (c.id === id) return { ws, c };
  }
  return null;
}

function leaveRoom(client) {
  const code = client.roomCode;
  if (!code) return;
  const room = rooms.get(code);
  client.roomCode = '';
  if (!room) return;
  room.players.delete(client.id);
  if (room.leader === client.id) {
    const ids = Array.from(room.players.keys()).sort((a, b) => a - b);
    room.leader = ids[0] || 0;
  }
  if (room.players.size === 0) {
    rooms.delete(code);
    console.log('Sala eliminada:', code);
    return;
  }
  if (room.match) {
    room.match.sim.killDisconnected(client.id);
  }
  broadcastRoomState(room);
}

function startMatch(room) {
  if (room.match) return;
  if (room.players.size < 2) return;
  room.started = true;
  const players = {};
  for (const [pid, p] of room.players.entries()) {
    players[String(pid)] = { name: p.name, color: p.color, bot: false };
  }
  const matchData = { players, host_id: 1 };
  const sim = new MatchSim();
  sim.setup(matchData);
  room.match = { sim, inputs: {}, tickAcc: 0, snapAcc: 0, ended: false, endTimer: 0, resultsSent: false };
  broadcastRoom(room, { type: 'match_start', match: matchData });
  const snap = sim.getSnapshot();
  broadcastRoom(room, { type: 'snapshot', snap });
}

function handleMessage(ws, msg) {
  const client = clients.get(ws);
  if (!client) return;
  const type = msg.type;

  if (type === 'hello') {
    client.name = cleanName(msg.name);
    send(ws, { type: 'hello_ack', id: client.id });
    return;
  }

  if (type === 'create_room') {
    client.name = cleanName(msg.name || client.name);
    leaveRoom(client);
    const code = makeCode();
    const room = {
      code,
      name: cleanName(msg.room_name || 'SALA'),
      players: new Map(),
      started: false,
      leader: client.id,
      match: null,
    };
    room.players.set(client.id, { name: client.name, color: COLORS[0] });
    rooms.set(code, room);
    client.roomCode = code;
    console.log('Sala creada', code, 'per', client.name);
    broadcastRoomState(room);
    return;
  }

  if (type === 'join_room') {
    client.name = cleanName(msg.name || client.name);
    const code = String(msg.code || '').trim().toUpperCase();
    const room = rooms.get(code);
    if (!room) { send(ws, { type: 'room_error', message: 'Sala no trobada' }); return; }
    if (room.started) { send(ws, { type: 'room_error', message: 'La partida ja ha comen?at' }); return; }
    if (room.players.has(client.id)) { broadcastRoomState(room); return; }
    if (room.players.size >= 4) { send(ws, { type: 'room_error', message: 'La sala esta plena (max 4)' }); return; }
    leaveRoom(client);
    const index = room.players.size % COLORS.length;
    room.players.set(client.id, { name: client.name, color: COLORS[index] });
    client.roomCode = code;
    console.log(client.name, "s'uneix a", code, '(' + room.players.size + ' jugadors)');
    broadcastRoomState(room);
    return;
  }

  if (type === 'leave_room') {
    leaveRoom(client);
    return;
  }

  if (type === 'kick') {
    const room = rooms.get(client.roomCode);
    if (!room) return;
    if (room.leader !== client.id) { send(ws, { type: 'room_error', message: 'Nom?s el l?der pot expulsar' }); return; }
    if (room.started) { send(ws, { type: 'room_error', message: 'No es pot expulsar durant la partida' }); return; }
    const targetId = parseInt(msg.id, 10);
    if (!Number.isFinite(targetId) || targetId === client.id) return;
    if (!room.players.has(targetId)) return;
    const target = findClientById(targetId);
    room.players.delete(targetId);
    if (target && target.c) {
      target.c.roomCode = '';
      send(target.ws, { type: 'kicked', message: "T'han expulsat de la sala" });
    }
    if (room.leader === targetId) {
      const ids = Array.from(room.players.keys()).sort((a, b) => a - b);
      room.leader = ids[0] || 0;
    }
    broadcastRoomState(room);
    return;
  }

  if (type === 'start_match') {
    const room = rooms.get(client.roomCode);
    if (!room) return;
    if (room.leader !== client.id) { send(ws, { type: 'room_error', message: 'NomÃ©s el lÃ­der pot iniciar' }); return; }
    if (room.players.size < 2) { send(ws, { type: 'room_error', message: 'Calen almenys 2 jugadors' }); return; }
    startMatch(room);
    return;
  }

  if (type === 'list_rooms') {
    const list = [];
    for (const room of rooms.values()) {
      if (room.started) continue;
      list.push({ code: room.code, name: room.name, players: room.players.size });
    }
    send(ws, { type: 'rooms_list', rooms: list });
    return;
  }

  if (type === 'input') {
    const room = rooms.get(client.roomCode);
    if (!room || !room.match || room.match.ended) return;
    room.match.inputs[client.id] = clamp(Number(msg.steer || 0), -1, 1);
    return;
  }
}

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }

// --- static file server (serve web export) ---
const WEB_ROOT = path.resolve(__dirname, '..', 'web');
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.zip': 'application/zip',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.ico': 'image/x-icon',
  '.map': 'application/json; charset=utf-8',
  '.mp3': 'audio/mpeg',
  '.ogg': 'audio/ogg',
};

function serveStatic(req, res) {
  // health
  if (req.url === '/health') {
    res.writeHead(200, { 'content-type': 'text/plain' });
    res.end('ok');
    return;
  }

  let urlPath = decodeURIComponent((req.url || '/').split('?')[0]);
  if (urlPath === '/') urlPath = '/index.html';
  const safe = path.normalize(urlPath).replace(/^([/\\])+/, '');
  let filePath = path.join(WEB_ROOT, safe);
  if (!filePath.startsWith(WEB_ROOT)) {
    res.writeHead(403); res.end('Forbidden'); return;
  }
  fs.stat(filePath, (err, st) => {
    if (err || !st.isFile()) {
      // SPA-ish fallback to index.html
      filePath = path.join(WEB_ROOT, 'index.html');
    }
    fs.readFile(filePath, (err2, data) => {
      if (err2) {
        res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' });
        res.end('No s\'ha trobat el fitxer. Puja el build web a /web.');
        return;
      }
      const ext = path.extname(filePath).toLowerCase();
      const headers = { 'content-type': MIME[ext] || 'application/octet-stream' };
      // Needed for Godot 4 web (SharedArrayBuffer / threads) when available
      headers['Cross-Origin-Opener-Policy'] = 'same-origin';
      headers['Cross-Origin-Embedder-Policy'] = 'require-corp';
      headers['Cross-Origin-Resource-Policy'] = 'cross-origin';
      res.writeHead(200, headers);
      res.end(data);
    });
  });
}

const server = http.createServer(serveStatic);
const wss = new WebSocketServer({ server, path: '/ws' });

wss.on('connection', (ws) => {
  const client = { id: nextId++, name: 'PLAYER', roomCode: '' };
  clients.set(ws, client);
  console.log('ConnexiÃ³', client.id);
  ws.on('message', (data) => {
    try {
      const msg = JSON.parse(String(data));
      handleMessage(ws, msg);
    } catch (e) {
      // ignore
    }
  });
  ws.on('close', () => {
    console.log('DesconnexiÃ³', client.id);
    leaveRoom(client);
    clients.delete(ws);
  });
});

// game loop
let last = Date.now();
setInterval(() => {
  const now = Date.now();
  const dt = Math.min((now - last) / 1000, 0.1);
  last = now;
  for (const room of rooms.values()) {
    const m = room.match;
    if (!m) continue;
    if (m.ended) {
      m.endTimer -= dt;
      if (m.endTimer <= 0 && !m.resultsSent) {
        m.resultsSent = true;
        const results = m.sim.getResults();
        broadcastRoom(room, { type: 'results', results });
        room.match = null;
        room.started = false;
      } else {
        // Enviar snapshots finals perquÃ¨ els clients es congelin a la posiciÃ³ correcta.
        m.snapAcc += dt;
        if (m.snapAcc >= 1 / SNAPSHOT_HZ) {
          m.snapAcc = 0;
          const snap = m.sim.getSnapshot();
          broadcastRoom(room, { type: 'snapshot', snap });
        }
      }
      continue;
    }
    m.tickAcc += dt;
    const step = 1 / TICK_HZ;
    while (m.tickAcc >= step) {
      m.sim.tick(step, m.inputs);
      m.tickAcc -= step;
    }
    if (m.sim.aliveCount() <= 1) {
      m.ended = true;
      m.endTimer = 2.0;
    }
    m.snapAcc += dt;
    if (m.snapAcc >= 1 / SNAPSHOT_HZ) {
      m.snapAcc = 0;
      const snap = m.sim.getSnapshot();
      broadcastRoom(room, { type: 'snapshot', snap });
    }
  }
}, 1000 / TICK_HZ);

server.listen(PORT, () => {
  console.log(`Neon Riders server escoltant a http://0.0.0.0:${PORT}`);
  console.log(`WebSocket a ws://0.0.0.0:${PORT}/ws`);
});


