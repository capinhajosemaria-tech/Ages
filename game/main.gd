extends Node3D
## Placeholder entry scene for M0: ground, light, camera and the loaded game data.
## M1 replaces this with the battle prototype.

var data: GameData


func _ready() -> void:
	data = GameData.load_all()
	var label := get_node_or_null("UI/Info") as Label
	if label != null:
		label.text = "Ages %s — %d ages, %d units loaded" % [
			ProjectSettings.get_setting("application/config/version"),
			data.eras.size(),
			data.units.size(),
		]
