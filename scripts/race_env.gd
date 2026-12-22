extends RefCounted
class_name RaceEnv
# Lucht, mist en zon van een race (los van race.gd, zodat ShaderWarm in het menu precies
# dezelfde verlichting kan nabootsen: dan passen de voorbereide shaders op de race).
# Geeft [WorldEnvironment, DirectionalLight3D]. low = Game.low_graphics(), no_shadow = Batterij
# sparen of beeld op Snel (Game.weak_device).
static func nodes(twist: String, low: bool, no_shadow: bool) -> Array:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	# blauwe lucht met zon en wolkjes (sky.gdshader); de lucht zelf geeft geen licht of
	# reflecties, dat scheelt op telefoons een hoop rekenwerk
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://scripts/sky.gdshader")
	var sun_rot := Vector3(-48, -35, 0)
	# de zon aan de hemel staat in dezelfde richting als het zonlicht, maar wat lager, zodat
	# je hem ook echt ziet als je die kant op rijdt
	var to_sun: Vector3 = Basis.from_euler(sun_rot * PI / 180.0).z
	to_sun = Vector3(to_sun.x, 0.0, to_sun.z).normalized() * cos(deg_to_rad(14.0)) + Vector3(0, sin(deg_to_rad(14.0)), 0)
	sky_mat.set_shader_parameter("sun_dir", to_sun)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_color = Color("cfdaea")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.55
	env.fog_enabled = true
	# verre dingen vervagen naar het lichtblauw van de horizon; de lucht zelf niet
	env.fog_light_color = Color("b4c9de")
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	var sun_color := Color("fff4e2")
	var sun_energy := 0.8
	# daguitdaging: ander weer of avond
	match twist:
		"regen":
			sky_mat.set_shader_parameter("zenith", Color(0.36, 0.40, 0.46))
			sky_mat.set_shader_parameter("horizon", Color(0.60, 0.63, 0.67))
			sky_mat.set_shader_parameter("cloud_cover", 0.25)
			sky_mat.set_shader_parameter("brightness", 0.8)
			env.fog_light_color = Color("8e959d")
			env.fog_density = 0.006
			env.ambient_light_color = Color("aeb6c0")
			env.ambient_light_energy = 0.7
			sun_energy = 0.3
		"sneeuw":
			sky_mat.set_shader_parameter("zenith", Color(0.70, 0.73, 0.78))
			sky_mat.set_shader_parameter("horizon", Color(0.88, 0.90, 0.93))
			sky_mat.set_shader_parameter("cloud_cover", 0.2)
			env.fog_light_color = Color("dfe4ea")
			env.fog_density = 0.008
			env.ambient_light_color = Color("e4eaf2")
			env.ambient_light_energy = 0.75
			sun_energy = 0.35
		"avond":
			sun_rot = Vector3(-9, -35, 0)
			to_sun = Basis.from_euler(sun_rot * PI / 180.0).z
			to_sun = Vector3(to_sun.x, 0.0, to_sun.z).normalized() * cos(deg_to_rad(5.0)) + Vector3(0, sin(deg_to_rad(5.0)), 0)
			sky_mat.set_shader_parameter("sun_dir", to_sun)
			sky_mat.set_shader_parameter("zenith", Color(0.10, 0.14, 0.34))
			sky_mat.set_shader_parameter("horizon", Color(0.98, 0.58, 0.36))
			sky_mat.set_shader_parameter("cloud_cover", 0.7)
			env.fog_light_color = Color("c98a6a")
			env.fog_density = 0.0024
			env.ambient_light_color = Color("7f88b0")
			env.ambient_light_energy = 0.45
			sun_color = Color("ffa45c")
			sun_energy = 1.0
		"nacht":
			# maanlicht: zwak en blauwig; het echte licht komt van de lantaarnpalen en je koplampen
			sky_mat.set_shader_parameter("zenith", Color(0.01, 0.015, 0.05))
			sky_mat.set_shader_parameter("horizon", Color(0.06, 0.08, 0.16))
			sky_mat.set_shader_parameter("cloud_cover", 0.75)
			sky_mat.set_shader_parameter("brightness", 0.35)
			env.fog_light_color = Color("0b0f1c")
			env.fog_density = 0.005
			env.ambient_light_color = Color("5a6890")
			env.ambient_light_energy = 0.32
			sun_color = Color("9fb4ff")
			sun_energy = 0.12
	we.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = sun_rot
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	if low:
		sun.directional_shadow_max_distance = 90.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if no_shadow or twist == "nacht":
		# Batterij sparen: geen zonschaduwen (scheelt een hele extra tekenronde per beeldje).
		# 's Nachts zie je ze toch niet. Op Android ook niet: daar kost elke tekenopdracht
		# extra (de browser vertaalt alles via ANGLE), en schaduwen tekenen de stad twee keer.
		sun.shadow_enabled = false
	return [we, sun]

# 3D-resolutie van de race (telefoon: lager, knoppen en tekst blijven scherp). Ook voor het
# voorbereiden in het menu: met een andere schaal maakt de browser een andere shadervariant
# (de kleuren worden dan pas na het tekenen bijgewerkt), en dan helpt voorbereiden niet.
static func scale_3d(low: bool, weak: bool) -> float:
	if not low:
		return 1.0
	var w: float = float(DisplayServer.window_get_size().x)
	# Android: nog een stap lager (zie Game.weak_device)
	var px: float = 1000.0 if weak else 1300.0
	return clampf(px / maxf(w, 1.0), 0.42 if weak else 0.5, 1.0)
