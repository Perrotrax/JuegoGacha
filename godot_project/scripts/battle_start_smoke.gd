extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene = load("res://scenes/main_menu.tscn")
	var menu = scene.instantiate()
	root.add_child(menu)
	for _frame in 3:
		await process_frame
	menu.get_node("MainContainer/TabContainer").current_tab = menu.get_node("MainContainer/TabContainer/Mapa").get_index()
	var panel = menu.get_node("MainContainer/TabContainer/Mapa/BattlePanel")
	panel._on_start()
	for _frame in 20:
		await process_frame
	var game_manager = root.get_node("GameManager")
	if game_manager.active_sim == null:
		push_error("La operación no se pudo iniciar durante la prueba.")
	var screenshot_path = ProjectSettings.globalize_path("user://battle_start_smoke.png")
	print("Captura temporal: ", screenshot_path)
	print("Resultado de captura: ", root.get_viewport().get_texture().get_image().save_png(screenshot_path))
	quit()
