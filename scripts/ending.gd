extends Control
## Game Ending screen after defeating The Architect in Area 3: The Core Spire.

@onready var _body: Label = $Center/VBox/Body
@onready var _menu_btn: Button = $Center/VBox/MenuBtn


func _ready() -> void:
	GameState.tracking_time = false
	AudioManager.play_music("ending")
	var frags := GameState.collected_fragments.size()
	var total := GameState.FRAGMENT_LORE.size()
	var pt := GameState.format_time(GameState.play_time)
	_body.text = "UNIT-07 HAS REACHED THE SOVEREIGN CORE AND SEVERED THE ARCHITECT'S PROTOCOL.\nECHO'S FINAL TRANSMISSION FADES INTO DAWN OVER THE DEAD CITY.\n\nMEMORY FRAGMENTS RECOVERED: %d / %d    |    TOTAL PLAY TIME: %s" % [frags, total, pt]
	_menu_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click")
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
	)
	_menu_btn.grab_focus()
