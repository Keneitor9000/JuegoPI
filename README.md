# Neon Riders — Joc base

**Repositori:** https://github.com/Keneitor9000/JuegoPI

Primera fase del joc: arena, moto, moviment i estela lluminosa amb estètica cyberpunk.
Fet amb **Godot 4.7** (2D, renderer *GL Compatibility*).

## Com executar-ho

Obre `project.godot` amb Godot 4.7 i prem **F5**, o bé obre `scenes/Main.tscn` i prem **F6**.

## Controls

| Tecla | Acció |
| --- | --- |
| `A` / `←` | Girar a l'esquerra |
| `D` / `→` | Girar a la dreta |
| `Espai` | Saltar l'espera inicial / reiniciar |

També funciona amb l'eix esquerre del gamepad (si n'hi ha connectat un).

La moto es mou contínuament cap endavant i només pot girar. Xocar contra la
vora de l'arena, un obstacle o qualsevol estela (la pròpia inclosa) provoca
una explosió i un reinici automàtic després d'uns segons.

## Estructura

```
scenes/
  Main.tscn          Escena principal (un sol node amb l'script controlador)
scripts/
  main.gd            Orquestra arena, moto, estela, HUD i fases de la ronda
  arena.gd           Fons, reixeta, marca del centre, obstacles i marc neon
  bike.gd            Moviment, gir, dibuix de la moto i detecció de col·lisions
  trail.gd           Estela amb diverses capes per simular el glow
  explosion.gd       Partícules i anells de la destrucció
  scanlines.gd       Overlay CRT
assets/fonts/        Orbitron i Rajdhani (Google Fonts, llicència OFL)
```

## Notes tècniques

- El *glow* es fa amb diverses línies semitransparent superposades en lloc de
  postprocessos, perquè funcioni també amb el renderer de compatibilitat.
- Els punts de l'estela s'emmagatzemen cada 5 px i es redibuixen només quan
  se n'afegeix un de nou.
- La col·lisió amb esteles es comproba segment a segment, amb una
  pre-comprovació per caixa per evitar càlculs innecessaris.

## Properes fases

1. Sala d'espera i connexió de 2–6 jugadors amb el sistema de xarxa de Godot.
2. Sincronització de moviment, esteles i eliminacions entre clients.
3. Classificació per ordre d'eliminació, guanyador i partides ràpides.
