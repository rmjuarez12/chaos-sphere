class_name FloorSurface
extends Resource
## How a floor feels to the ball, like slick ice. Goes on a StagePiece or a
## SurfacePatch; without one a floor is plain stone, where nothing below changes.

## Look of the floors made of it. Empty = the stage's usual floor.
@export var material: Material
## Speeding up by tilting.
@export_range(0.0, 3.0, 0.01) var push: float = 1.0
## Turning: tilting to the side of the way the ball rolls.
@export_range(0.0, 3.0, 0.01) var steering: float = 1.0
## Tilting against the way the ball rolls.
@export_range(0.0, 3.0, 0.01) var braking: float = 1.0
## How much of the uphill push of the tilt gets through on a slope. Low = the
## ball needs a run-up, and slides back down once that's used up.
@export_range(0.0, 1.0, 0.01) var climb: float = 1.0
## Slowing down by itself while the stage is level.
@export_range(0.0, 10.0, 0.01) var drag: float = 1.0
## Holds the ball back all the time, the more the faster it rolls: about this
## much speed lost per metre. Plain stone has none.
@export_range(0.0, 10.0, 0.01, "suffix:m/s per m") var resistance: float = 0.0
