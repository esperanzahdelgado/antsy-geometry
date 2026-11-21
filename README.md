# antsy-geometry

Prototipo jugable en primera persona desarrollado en **Godot 4.x (GDScript)** inspirado en *Cinta de Möbius II* de M.C. Escher.

## Estructura del Proyecto

```text
antsy-geometry/
├── project.godot
├── icon.svg
├── README.md
├── scenes/
│   ├── ant_player.tscn
│   ├── level_sphere.tscn
│   ├── level_mobius.tscn
│   └── collectible_crumb.tscn
└── scripts/
	├── ant_controller.gd
	├── manifold_generator.gd
	├── game_manager.gd
	└── collectible.gd
```

## Controles

- **W / A / S / D** o **Flechas**: Desplazamiento en el plano tangente local.
- **Ratón**: Rotación de cámara (guiñada local + cabeceo limitado a ±85°).
- **Espacio**: Salto normal a la superficie.
- **Esc**: Liberar / capturar cursor.
