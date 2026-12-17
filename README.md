# Neon Riders — Joc base + multijugador

Joc de motos de llum inspirat en Tron, fet amb **Godot 4.7** (2D, renderer
*GL Compatibility*). Aquesta versió inclou menú, sala d'espera i partides
multijugador de 2 a 6 jugadors en xarxa local (ENet), així com un mode
**1 jugador amb bots**.

**Repositori:** https://github.com/Keneitor9000/JuegoPI

## Com executar-ho

Obre `project.godot` amb Godot 4.7 i prem **F5**. L'escena arrencadora és
`scenes/MainMenu.tscn`.

### Mode 1 jugador (bots)

1. A l'escena inicial, introdueix el teu nom.
2. Pulsa **PARTIDA 1 JUGADOR (BOTS)**.
3. Al menú de bots (1 a 4) tria la quantitat i pulsa **INICIAR PARTIDA**.
4. La partida comença immediatament: el teu personatge (HOST) contra N bots
   amb IA (eviten parets, obstacles i esteles). Pots tornar a jugar amb
   **JUGAR DE NOU** des de les Resultats.

### Crear una sala

1. Escriu el nom del jugador.
2. Pulsa **CREAR SALA** (port per defecte: `7777`).
3. A la sala d'espera es mostra la IP local i el port, i el codi de la sala
   (es pot copiar). Comparteix-los amb els altres jugadors. Calen almenys
   2 jugadors per iniciar.
4. Pulsa **INICIAR PARTIDA**.

### Unir-s'hi

1. Escriu el nom del jugador.
2. Posa la IP i el port de l'amfitrió (`127.0.0.1` si és el mateix ordinador).
3. Pulsa **UNIR-SE A LA SALA** i espera que l'amfitrió iniciï la partida.

Per provar-ho en un sol ordinador, obre dues instàncies del joc: una crea la
sala i l'altra s'hi uneix amb `127.0.0.1`.

## Controls

| Tecla | Acció |
| --- | --- |
| `A` / `←` | Girar a l'esquerra |
| `D` / `→` | Girar a la dreta |
| Eix X del gamepad | Girar |

La moto es mou contínuament i només pot girar. Xocar contra la vora, un
obstacle o qualsevol estela (la pròpia inclosa) elimina el jugador. Guanya
l'últim jugador viu; les esteles romanen letals després de l'eliminació.

## Com funciona la xarxa (online web)

- **Servidor autoritatiu** (`server/index.js` + `server/match_sim.js`): gestiona sales per codi, simula la partida, resol col·lisions i envia instantànies.
- **Clients (web/desktop)**: es connecten per WebSocket (`/ws`), envien input i reben instantànies.
- **Mode 1 jugador (bots)**: funciona en local (sense servidor).

## Desplegament a Render (online)

El repo inclou `Dockerfile` i `render.yaml`.

- Servei web Docker (1 sol servei): serveix el client web (`/web`) i el WebSocket (`/ws`) al mateix port.
- A Render: crea un **Web Service** des d'aquest repo (Docker). La URL quedarà tipus `https://game.onrender.com` i el joc connectarà automàticament a `wss://.../ws`.
- Build web (Godot 4.7, export preset `Web`): `web/index.html` (ja inclòs al repo).

## Estructura

```
scenes/
  MainMenu.tscn   Menú: crear / unir-se
  BotMatch.tscn   Menú de bots (quantitat de bots)
  Lobby.tscn      Sala d'espera amb llista de jugadors
  Game.tscn       Partida multijugador
  Results.tscn    Guanyador i ordre d'eliminació
  Main.tscn       Demo original d'un sol jugador (base del projecte)
scripts/
  net.gd          Autoload: ENet, sala, RPC globals
  match_sim.gd    Simulació autoritativa i col·lisions
  game.gd         Client/amfitrió de la partida, HUD i interpolació
  main_menu.gd / bot_match.gd / lobby.gd / results.gd
  ui_kit.gd       Estil neon compartit
  arena.gd        Fons, reixeta, obstacles i marc
  bike.gd         Moto (dibuix i mode xarxa)
  trail.gd        Estela amb capes de glow
  explosion.gd    Partícules de destrucció
  scanlines.gd    Overlay CRT
assets/fonts/     Orbitron i Rajdhani (Google Fonts, llicència OFL)
```

## Servidor de sales (matchmaking)

Per jugar entre xarxes diferents sense servidor de joc dedicat, hi ha un petit
servidor de trobada UDP (`lobby_server.gd`):

```
Godot --headless --path <projecte> res://scenes/LobbyServer.tscn -- --port=7778
```

- L'amfitrió registra la seva sala al servidor; el servidor detecta la seva IP
  pública i la comparteix amb els clients.
- Els clients veuen la llista de sales i s'uneixen amb un clic, sense escriure
  la IP del host.
- El servidor **no** simula la partida ni fa de relay: el joc segueix sent P2P
  entre l'amfitrió i els clients. Cal que l'amfitrió tingui el port de joc
  (7777 UDP) obert, o usar una VPN (Tailscale/ZeroTier) si el NAT és simètric.
- El servidor de sales mateix només necessita un port UDP (7778) obert.

## Compartir el joc amb companys

- **Codi font**: comprimeix la carpeta del projecte; el company l'obre amb Godot 4.7.
- **Executable**: exporta un build (Windows/Linux/macOS) des de l'editor
  (*Project → Export*). El company només executa el `.exe`.
- Per provar online: algú ha d'executar el servidor de sales en una IP pública
  (o tots s'uneixen a la mateixa VPN) i compartir aquesta IP una sola vegada.
- Per provar en local: dues instàncies al mateix PC amb `127.0.0.1`, o diversos
  PCs a la mateixa LAN amb la IP local que mostra la sala.

## Notes tècniques

- El *glow* es fa amb línies semitransparent superposades perquè funcioni
  també amb el renderer de compatibilitat (sense postprocessos).
- Els punts de l'estela s'emmagatzemen cada 5 px i es redibuixen només quan
  se n'afegeix un de nou.
- La col·lisió amb esteles usa segment a segment amb pre-comprovació per caixa.
- Si un jugador es desconnecta, el servidor l'elimina i continua la partida.
