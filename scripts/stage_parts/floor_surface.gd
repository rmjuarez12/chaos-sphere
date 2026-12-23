class_name FloorSurface
extends Resource
## How a floor feels to the ball, like slick ice. Goes on a piece's `floor_surface`;
## without one a floor is plain stone, where everything below is 1.

## Look of the floors made of it. Empty = the stage's usual floor.
@export var material: Material
## Speeding up by tilting.
@export_range(0.0, 3.0, 0.01) var push: float = 1.0
## Turning: tilting to the side of the way the ball rolls.
@export_range(0.0, 3.0, 0.01) var steering: float = 1.0
## Tilting against the way the ball rolls.
@export_range(0.0, 3.0, 0.01) var braking: float = 1.0
## Slowing down by itself while the stage is level.
@export_range(0.0, 10.0, 0.01) var drag: float = 1.0
