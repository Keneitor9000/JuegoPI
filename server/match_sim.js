// Simulacio autoritativa (port de scripts/match_sim.gd)

const SPEED = 320.0;
const TURN = 6.0;
const HIT_RADIUS = 6.0;

const BOT_LOOKAHEAD = 320.0;
const BOT_SAMPLE_DISTANCE = 20.0;
const BOT_RAY_DISTANCE = 140.0;
const BOT_RAY_STEP = 28.0;
const BOT_ATTACK_WEIGHT = 85.0;
const BOT_OPEN_WEIGHT = 0.16;
const BOT_DIRECTION_WEIGHT = 25.0;
const BOT_TURN_PENALTY = 3.0;
const BOT_PLAYER_DANGER_RADIUS = 100.0;
const BOT_INTERCEPT_DISTANCE = 260.0;
const BOT_TARGET_MAX_DISTANCE = 900.0;

const MAPS = {
  classic: {
    bounds: { left: 48, top: 48, width: 1184, height: 624, right: 1232, bottom: 672 },
    obstacles: [
      { x: 292, y: 188, w: 56, h: 56 },
      { x: 932, y: 188, w: 56, h: 56 },
      { x: 292, y: 476, w: 56, h: 56 },
      { x: 932, y: 476, w: 56, h: 56 },
    ],
  },
  open: {
    bounds: { left: 28, top: 28, width: 1224, height: 664, right: 1252, bottom: 692 },
    obstacles: [],
  },
  pillars: {
    bounds: { left: 48, top: 48, width: 1184, height: 624, right: 1232, bottom: 672 },
    obstacles: [
      { x: 320, y: 170, w: 48, h: 48 },
      { x: 612, y: 170, w: 56, h: 56 },
      { x: 912, y: 170, w: 48, h: 48 },
      { x: 320, y: 502, w: 48, h: 48 },
      { x: 612, y: 494, w: 56, h: 56 },
      { x: 912, y: 502, w: 48, h: 48 },
      { x: 612, y: 332, w: 56, h: 56 },
    ],
  },
  corridor: {
    bounds: { left: 48, top: 48, width: 1184, height: 624, right: 1232, bottom: 672 },
    obstacles: [
      { x: 260, y: 120, w: 60, h: 180 },
      { x: 260, y: 420, w: 60, h: 180 },
      { x: 960, y: 120, w: 60, h: 180 },
      { x: 960, y: 420, w: 60, h: 180 },
      { x: 560, y: 300, w: 160, h: 48 },
    ],
  },
};

function getMap(id) {
  return MAPS[id] || MAPS.classic;
}

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
function len(x, y) { return Math.hypot(x, y); }
function norm(x, y) { const l = len(x, y) || 1; return { x: x / l, y: y / l }; }
function angToVec(a) { return { x: Math.cos(a), y: Math.sin(a) }; }
function vecAng(x, y) { return Math.atan2(y, x); }
function rotate(x, y, a) { const c = Math.cos(a), s = Math.sin(a); return { x: x * c - y * s, y: x * s + y * c }; }
function dot(ax, ay, bx, by) { return ax * bx + ay * by; }

class MatchSim {
  constructor() {
    this.players = [];
    this.eliminationOrder = [];
    this.pendingPoints = {}; // id -> [{x,y}]
    this.pendingDeaths = [];
    this.mapId = 'classic';
    this.bounds = MAPS.classic.bounds;
    this.obstacles = MAPS.classic.obstacles;
  }

  setup(matchData) {
    this.players = [];
    this.eliminationOrder = [];
    this.pendingPoints = {};
    this.pendingDeaths = [];
    this.mapId = String((matchData && matchData.map_id) || 'classic').toLowerCase();
    const map = getMap(this.mapId);
    this.bounds = map.bounds;
    this.obstacles = map.obstacles;
    const pdata = matchData.players || {};
    const ids = Object.keys(pdata).map((k) => parseInt(k, 10)).sort((a, b) => a - b);
    const n = ids.length;
    const center = { x: this.bounds.left + this.bounds.width / 2, y: this.bounds.top + this.bounds.height / 2 };
    const radius = n < 5 ? 170 : 205;
    for (let i = 0; i < n; i++) {
      const id = ids[i];
      const info = pdata[String(id)] || pdata[id] || {};
      const a = (Math.PI * 2 * i) / Math.max(n, 1) - Math.PI * 0.5;
      const pos = { x: center.x + Math.cos(a) * radius, y: center.y + Math.sin(a) * radius };
      const dir = angToVec(a + Math.PI * 0.5);
      this.players.push({
        id,
        name: info.name || 'PLAYER',
        color: info.color || { r: 0.18, g: 0.94, b: 1.0 },
        pos: { x: pos.x, y: pos.y },
        dir: { x: dir.x, y: dir.y },
        alive: true,
        reason: '',
        bot: !!info.bot,
        trail: [{ x: pos.x, y: pos.y }],
        since: 0,
      });

      // Punt inicial perquè els clients puguin començar l'estela.
      this.pendingPoints[id] = [{ x: pos.x, y: pos.y }];
    }
  }

  tick(delta, inputs) {
    for (const p of this.players) {
      if (!p.alive) continue;
      let steer = 0;
      if (p.bot) steer = this.botSteer(p);
      else steer = clamp(Number(inputs[p.id] || 0), -1, 1);
      if (steer !== 0) {
        const nd = rotate(p.dir.x, p.dir.y, steer * TURN * delta);
        const nn = norm(nd.x, nd.y);
        p.dir.x = nn.x; p.dir.y = nn.y;
      }
      p.pos.x += p.dir.x * SPEED * delta;
      p.pos.y += p.dir.y * SPEED * delta;
      p.since += SPEED * delta;
      if (p.since >= 8.0) {
        p.since = 0;
        if (!this.pendingPoints[p.id]) this.pendingPoints[p.id] = [];
        this.pendingPoints[p.id].push({ x: p.pos.x, y: p.pos.y });
        p.trail.push({ x: p.pos.x, y: p.pos.y });
      }
    }
    for (const p of this.players) {
      if (!p.alive) continue;
      if (this._check(p)) this._kill(p, 'XOC');
    }
  }

  _check(p) { return this._safeFor(p.pos, p.id, p.trail); }

  _safeFor(pos, selfId, myTrail) {
    const r = HIT_RADIUS;
    const b = this.bounds;
    if (pos.x < b.left + r) return true;
    if (pos.x > b.right - r) return true;
    if (pos.y < b.top + r) return true;
    if (pos.y > b.bottom - r) return true;
    for (const o of this.obstacles) {
      if (pos.x >= o.x - r && pos.x <= o.x + o.w + r && pos.y >= o.y - r && pos.y <= o.y + o.h + r) return true;
    }
    for (const other of this.players) {
      if (this._hitsTrail(pos, other.trail, other.id === selfId)) return true;
    }
    return false;
  }

  botSteer(p) {
    const pos = p.pos;
    const base = p.dir;
    const pid = p.id;
    const myTrail = p.trail;
    let bestSteer = 0;
    let bestScore = -Infinity;
    const candidates = [-1.0, -0.66, -0.33, 0.0, 0.33, 0.66, 1.0];
    const target = this._botFindTarget(p);
    const hasTarget = !!target;
    const opponents = Math.max(this.aliveCount() - 1, 1);
    const aggression = clamp(1.0 - (opponents - 1) * 0.13, 0.45, 1.0);
    for (const steer of candidates) {
      let direction = { x: base.x, y: base.y };
      let currentPos = { x: pos.x, y: pos.y };
      let distance = 0;
      let collision = false;
      let attackScore = 0;
      let playerDanger = 0;
      const maxSteps = Math.floor(BOT_LOOKAHEAD / BOT_SAMPLE_DISTANCE);
      for (let i = 0; i < maxSteps; i++) {
        const stepTime = BOT_SAMPLE_DISTANCE / SPEED;
        const turnAmount = steer * TURN * stepTime;
        direction = norm(...Object.values(rotate(direction.x, direction.y, turnAmount)));
        const rd = direction;
        currentPos = { x: currentPos.x + rd.x * BOT_SAMPLE_DISTANCE, y: currentPos.y + rd.y * BOT_SAMPLE_DISTANCE };
        distance += BOT_SAMPLE_DISTANCE;
        const elapsed = distance / SPEED;
        if (this._safeFor(currentPos, pid, myTrail)) { collision = true; break; }
        if (i % 2 === 0) playerDanger += this._botPlayerDanger(currentPos, pid, elapsed);
        if (hasTarget && i % 4 === 0) {
          const predictedTarget = { x: target.pos.x + target.dir.x * SPEED * elapsed, y: target.pos.y + target.dir.y * SPEED * elapsed };
          const td = len(currentPos.x - predictedTarget.x, currentPos.y - predictedTarget.y);
          if (td < BOT_INTERCEPT_DISTANCE) {
            const proximity = 1.0 - clamp(td / BOT_INTERCEPT_DISTANCE, 0.0, 1.0);
            attackScore = Math.max(attackScore, proximity);
          }
        }
      }
      let score = distance;
      if (collision) score -= 10000.0;
      if (hasTarget && !collision) {
        score += attackScore * BOT_ATTACK_WEIGHT * aggression;
        const tdv = norm(target.pos.x - currentPos.x, target.pos.y - currentPos.y);
        const alignment = Math.max(dot(direction.x, direction.y, tdv.x, tdv.y), 0.0);
        score += alignment * BOT_DIRECTION_WEIGHT * aggression;
      }
      score -= playerDanger * 0.12;
      if (!collision) score += this._botSpaceScore(currentPos, direction, pid, myTrail) * BOT_OPEN_WEIGHT;
      score -= Math.abs(steer) * BOT_TURN_PENALTY;
      if (Math.abs(steer) < 0.01) score += 2.0;
      if (score > bestScore) { bestScore = score; bestSteer = steer; }
    }
    return bestSteer;
  }

  _botFindTarget(p) {
    const myPos = p.pos;
    const myDir = p.dir;
    let bestScore = -Infinity;
    let best = null;
    for (const other of this.players) {
      if (!other.alive || other.id === p.id) continue;
      const distance = len(myPos.x - other.pos.x, myPos.y - other.pos.y);
      if (distance > BOT_TARGET_MAX_DISTANCE) continue;
      const toTarget = norm(other.pos.x - myPos.x, other.pos.y - myPos.y);
      const alignment = dot(myDir.x, myDir.y, toTarget.x, toTarget.y);
      const score = 900.0 / (distance + 100.0) + alignment * 0.25;
      if (score > bestScore) {
        bestScore = score;
        const predictionTime = clamp((distance / SPEED) * 0.45, 0.0, 0.8);
        best = {
          id: other.id,
          pos: { x: other.pos.x + other.dir.x * SPEED * predictionTime, y: other.pos.y + other.dir.y * SPEED * predictionTime },
          dir: { x: other.dir.x, y: other.dir.y },
          distance,
        };
      }
    }
    return best;
  }

  _botPlayerDanger(pos, selfId, elapsed) {
    let danger = 0;
    for (const other of this.players) {
      if (!other.alive || other.id === selfId) continue;
      const predicted = { x: other.pos.x + other.dir.x * SPEED * elapsed, y: other.pos.y + other.dir.y * SPEED * elapsed };
      const distance = len(pos.x - predicted.x, pos.y - predicted.y);
      if (distance < BOT_PLAYER_DANGER_RADIUS) {
        danger += 1.0 - clamp(distance / BOT_PLAYER_DANGER_RADIUS, 0.0, 1.0);
      }
    }
    return danger;
  }

  _botRayClearance(pos, direction, pid, myTrail) {
    let distance = 0;
    while (distance < BOT_RAY_DISTANCE) {
      distance += BOT_RAY_STEP;
      const testPos = { x: pos.x + direction.x * distance, y: pos.y + direction.y * distance };
      if (this._safeFor(testPos, pid, myTrail)) return distance;
    }
    return BOT_RAY_DISTANCE;
  }

  _botSpaceScore(pos, direction, pid, myTrail) {
    let total = 0;
    let minimum = Infinity;
    for (let i = 0; i < 4; i++) {
      const angle = (Math.PI * 2 * i) / 4.0;
      const rayDir = rotate(direction.x, direction.y, angle);
      const rd = norm(rayDir.x, rayDir.y);
      const clearance = this._botRayClearance(pos, rd, pid, myTrail);
      total += clearance;
      minimum = Math.min(minimum, clearance);
    }
    return (total / 4.0) + minimum * 0.8;
  }

  _hitsTrail(pos, pts, isOwn) {
    const n = pts.length;
    if (n < 2) return false;
    const limit = isOwn ? n - 1 : n;
    for (let i = 0; i < limit - 1; i++) {
      const a = pts[i];
      const b = pts[i + 1];
      const r = HIT_RADIUS;
      if (pos.x < Math.min(a.x, b.x) - r || pos.x > Math.max(a.x, b.x) + r || pos.y < Math.min(a.y, b.y) - r || pos.y > Math.max(a.y, b.y) + r) continue;
      const abx = b.x - a.x, aby = b.y - a.y;
      const len2 = abx * abx + aby * aby;
      let d = 999;
      if (len2 < 0.0001) d = len(pos.x - a.x, pos.y - a.y);
      else {
        const k = clamp(((pos.x - a.x) * abx + (pos.y - a.y) * aby) / len2, 0, 1);
        d = len(pos.x - (a.x + abx * k), pos.y - (a.y + aby * k));
      }
      if (d < r) return true;
    }
    return false;
  }

  _kill(p, reason) {
    if (!p.alive) return;
    p.alive = false;
    p.reason = reason;
    this.eliminationOrder.push(p.id);
    this.pendingDeaths.push({ id: p.id, pos: { x: p.pos.x, y: p.pos.y }, color: p.color, name: p.name, reason });
  }

  killDisconnected(id) {
    for (const p of this.players) if (p.id === id) this._kill(p, 'DESCONNEXIO');
  }

  aliveCount() { return this.players.filter((p) => p.alive).length; }

  getSnapshot(clearPending = true) {
    const states = this.players.map((p) => ({ id: p.id, x: p.pos.x, y: p.pos.y, a: vecAng(p.dir.x, p.dir.y), alive: p.alive }));
    const snap = { states, points: this.pendingPoints, deaths: this.pendingDeaths };
    if (clearPending) {
      this.pendingPoints = {};
      this.pendingDeaths = [];
    }
    return snap;
  }

  getResults() {
    let winnerId = -1;
    for (const p of this.players) if (p.alive) winnerId = p.id;
    const order = this.eliminationOrder.slice();
    if (winnerId === -1 && order.length > 0) {
      winnerId = order[order.length - 1];
      order.pop();
    }
    const results = [];
    results.push(this._makeEntry(winnerId, 1));
    let place = 2;
    for (let i = order.length - 1; i >= 0; i--) {
      results.push(this._makeEntry(order[i], place++));
    }
    return results;
  }

  _makeEntry(id, place) {
    for (const p of this.players) {
      if (p.id === id) return { id, name: p.name, color: p.color, place, reason: p.reason };
    }
    return { id, name: '???', color: { r: 1, g: 1, b: 1 }, place, reason: '' };
  }
}

module.exports = { MatchSim, SPEED, TURN };
