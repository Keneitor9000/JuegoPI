# Neon Riders — Joc base + multijugador

Joc de motos de llum inspirat en Tron, fet amb **Godot 4.7** (2D, renderer
*GL Compatibility*). Aquesta versió inclou menú, sala d'espera i partides
multijugador de 2 a 6 jugadors en xarxa local (ENet).

**Repositori:** https://github.com/Keneitor9000/JuegoPI

## Com executar-ho

Obre `project.godot` amb Godot 4.7 i prem **F5**. L'escena arrencadora és
`scenes/MainMenu.tscn`.

### Crear una sala

1. Escriu el nom del jugador.
2. Pulsa **CREAR SALA** (port per defecte: `7777`).
3. A la sala d'espera es mostra la IP local i el port. Comparteix-los amb els
   altres jugadors. Calen almenys 2 jugadors per iniciar.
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

## Com funciona la xarxa

- **Amfitrió autoritatiu** (`Net` + `MatchSim`): simula totes les motos, resol
  les col·lisions i envia instantànies a 15 Hz.
- **Clients**: envien el seu input a 20 Hz i prediuen la seva moto localment;
  la resta s'interpola a partir de les instantànies.
- **Eliminacions i resultats**: els decideix el servidor i es difonen a tots
  amb RPC fiables, de manera que la classificació és igual a tots els clients.
- RPC amb `@rpc`, ENet via `ENetMultiplayerPeer`. `Net` és un autoload, així
  que sobreviu als canvis d'escena (Menú → Sala → Partida → Resultats).

## Estructura

```
scenes/
  MainMenu.tscn   Menú: crear / unir-se
  Lobby.tscn      Sala d'espera amb llista de jugadors
  Game.tscn       Partida multijugador
  Results.tscn    Guanyador i ordre d'eliminació
  Main.tscn       Demo original d'un sol jugador (base del projecte)
scripts/
  net.gd          Autoload: ENet, sala, RPC globals
  match_sim.gd    Simulació autoritativa i col·lisions
  game.gd         Client/amfitrió de la partida, HUD i interpolació
  main_menu.gd / lobby.gd / results.gd
  ui_kit.gd       Estil neon compartit
  arena.gd        Fons, reixeta, obstacles i marc
  bike.gd         Moto (dibuix i mode xarxa)
  trail.gd        Estela amb capes de glow
  explosion.gd    Partícules de destrucció
  scanlines.gd    Overlay CRT
assets/fonts/     Orbitron i Rajdhani (Google Fonts, llicència OFL)
```

## Notes tècniques

- El *glow* es fa amb línies semitransparent superposades perquè funcioni
  també amb el renderer de compatibilitat (sense postprocessos).
- Els punts de l'estela s'emmagatzemen cada 5 px i es redibuixen només quan
  se n'afegeix un de nou.
- La col·lisió amb esteles usa segment a segment amb pre-comprovació per caixa.
- Si un jugador es desconnecta, el servidor l'elimina i continua la partida.
