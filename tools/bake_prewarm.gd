extends SceneTree
# Maakt data/prewarm.json: alle shadersoorten die de races voorbereiden (alle levels, met
# kerstversiering), voor ShaderWarm in het menu. Draaien vóór het publiceren:
#   $G --headless --path . -s tools/bake_prewarm.gd   (met PARKSTAD_SAVE naar een kladbestand)
func _initialize():
	OS.set_environment("PARKSTAD_HOLIDAY", "kerst")
	OS.set_environment("PARKSTAD_NOWARM", "1")
	ShaderWarm.logging = true
	var g = root.get_node("Game")
	g.go_menu()
	await create_timer(0.5).timeout
	for i in range(g.LEVELS.size()):
		g.start_level(i)
		await create_timer(0.3).timeout
		while current_scene == null or current_scene.get("loading") != false:
			await process_frame
		g.go_menu()
		await create_timer(0.3).timeout
	# bandenrook (CPUParticles: getekend als veelvoud)
	for multi in [false, true]:
		var e := {"m": {"shader": "res://scripts/tyre_smoke.gdshader"}, "multi": multi}
		if not ShaderWarm.logged.has(e):
			ShaderWarm.logged.append(e)
	# naambordje van spookauto's (tijdrit) en andere spelers (samen racen)
	ShaderWarm.record_label(_ghost_label())
	var ft := FileAccess.open("res://data/prewarm_text.json", FileAccess.WRITE)
	var tl: Dictionary = ShaderWarm.text_list()
	ft.store_string(JSON.stringify(tl, "\t"))
	ft.close()
	print("PREWARM tekst ", tl["labels"].size(), " soorten 3D-tekst, ", tl["sizes"].size(), " groottes")
	var f := FileAccess.open("res://data/prewarm.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(ShaderWarm.logged, "\t"))
	f.close()
	print("PREWARM ", ShaderWarm.logged.size(), " soorten")
	quit()

# zelfde instellingen als het naambordje in ghost.gd en net_ghosts.gd
func _ghost_label() -> Label3D:
	var lab := Label3D.new()
	lab.font_size = 56
	lab.outline_size = 12
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.text = "Speler"
	return lab
