extends "res://scenes/ui/PaperMap.gd"

## Draw-only child for PaperMap. The drawing helpers must execute on the
## CanvasItem receiving NOTIFICATION_DRAW, not on its parent Control.

const TERRAIN_LAYER := 0
const OVERLAY_LAYER := 1

var draw_layer: int = TERRAIN_LAYER

func _ready() -> void:
	# PaperMap's _ready creates its own two layers; this child must not recurse.
	pass

func _process(_delta: float) -> void:
	# PaperMap owns the update timer and propagates pulse to the overlay child.
	pass

func _draw() -> void:
	if draw_layer == TERRAIN_LAYER:
		_draw_terrain()
	else:
		_draw_overlay()
