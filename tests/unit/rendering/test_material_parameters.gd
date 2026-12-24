extends SceneTree

const Assert = preload("res://tests/test_assert.gd")


func _initialize() -> void:
	var a := Assert.new("test_material_parameters")

	var shader_paths: Array[String] = [
		"res://shaders/cascade_terrain.gdshader",
		"res://shaders/cascade_sky.gdshader",
		"res://shaders/cascade_water.gdshader",
		"res://shaders/blight_tendril.gdshader",
		"res://shaders/forest_terrain.gdshader",
	]

	for path in shader_paths:
		var sh: Shader = ResourceLoader.load(path) as Shader
		a.is_true(sh != null, "shader loads: %s" % path)
		if sh == null:
			continue
		var code: String = sh.code
		a.is_true(code.length() > 100, "shader code non-empty: %s" % path)
		a.is_false("smoothstep(0.48, 0.12" in code, "no reversed smoothstep regression in %s" % path)

		var mat := ShaderMaterial.new()
		mat.shader = sh
		var uniforms: Array = sh.get_shader_uniform_list()
		a.is_true(uniforms.size() >= 2, "shader declares uniforms: %s" % path)

		# Verify every declared uniform name appears in shader body beyond its declaration
		for u in uniforms:
			var uname: String = String(u["name"])
			var count: int = code.count(uname)
			a.is_true(count >= 2, "uniform '%s' used in %s" % [uname, path])

	# Verify terrain shader accepts extreme parameter clamps without nulling material
	var tsh: Shader = ResourceLoader.load("res://shaders/cascade_terrain.gdshader") as Shader
	if tsh != null:
		var tmat := ShaderMaterial.new()
		tmat.shader = tsh
		tmat.set_shader_parameter("snow_cover", 1.0)
		tmat.set_shader_parameter("rain_wetness", 1.0)
		tmat.set_shader_parameter("rain_ripple_strength", 0.0)
		a.near(float(tmat.get_shader_parameter("snow_cover")), 1.0, 0.001, "snow_cover parameter accepted")
		a.near(float(tmat.get_shader_parameter("rain_ripple_strength")), 0.0, 0.001, "rain_ripple_strength=0 accepted")

	a.finish(self)
