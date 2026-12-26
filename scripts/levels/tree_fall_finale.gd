class_name TreeFallFinale
extends ChaseFinale
## The look back once the ball has escaped a TreeCollapse: the whole tree topples
## over toward the ball and crashes into the depths. Seen from nearer to it, as the ball
## has come a long way.

## Share of the shot at which it begins to fall, and at which it's down.
@export_range(0.0, 1.0, 0.01) var falls_from: float = 0.12
@export_range(0.0, 1.0, 0.01) var falls_until: float = 0.8

## Where the camera stands, seen from the tree toward the ball: to the right, up from the
## floor in the tree, and away from it.
@export var tree_camera_offset := Vector3(34.0, 14.0, 62.0)

var _has_crashed: bool = false
## Where it stood.
var _tree: Vector3

@onready var _crash_player: AudioStreamPlayer = $Crash


func _show(progress: float) -> void:
	var collapse := chase as TreeCollapse
	var share: float = clampf(inverse_lerp(falls_from, falls_until, progress), 0.0, 1.0)
	var tree: Vector3 = collapse.tree_parts[0].global_position if progress < falls_from else _tree
	_tree = tree
	var toward_ball: Vector3 = ((ball.global_position - tree) * Vector3(1.0, 0.0, 1.0)).normalized()
	if progress < falls_from:
		collapse.shake_tree(0.25)
	else:
		collapse.topple(pow(share, 2.4), toward_ball)
	if share > 0.9 and not _has_crashed:
		_has_crashed = true
		_crash_player.play()
	var from: Vector3 = tree + toward_ball.cross(Vector3.UP) * tree_camera_offset.x + Vector3.UP * tree_camera_offset.y \
		+ toward_ball * (tree_camera_offset.z - approach * smoothstep(0.0, 1.0, progress))
	# Down with it, but not all the way.
	var at: Vector3 = collapse.get_tree_middle()
	at.y = maxf(at.y, tree.y - 20.0)
	var strength: float = shake * (0.35 + 2.0 * smoothstep(0.85, 0.95, share) * (1.0 - smoothstep(falls_until, 1.0, progress)))
	var offset := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * strength
	camera_rig.show_scripted_transform(Transform3D(Basis.IDENTITY, from).looking_at(at).translated_local(offset))
