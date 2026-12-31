extends Node
# Menu de clima e horario. Tecla T abre e fecha.
# Coloque este script em um no do tipo Node dentro de mundo.tscn.

const TECLA := KEY_T
const SALVO := "user://clima.cfg"
const NOMES := ["Por do sol", "Dia", "Noite", "Chuva", "Tempestade", "Neblina", "Nevasca"]
# ceu, horizonte, luz do sol, forca do sol, luz ambiente, montanhas
const CORES := {
	"Dia":        [Color("3d7fd6"), Color("bcd9f2"), Color("fff4e0"), 1.2, 0.7, Color("3f6674")],
	"Noite":      [Color("03050f"), Color("101a33"), Color("8fa6ff"), 0.12, 0.25, Color("04060d")],
	"Chuva":      [Color("4a535e"), Color("8b949c"), Color("c3ccd6"), 0.45, 0.6, Color("38424c")],
	"Tempestade": [Color("15181f"), Color("3b424d"), Color("9aa8bd"), 0.2, 0.4, Color("10141b")],
	"Neblina":    [Color("aab1b6"), Color("c4c9cc"), Color("e8e8e8"), 0.4, 0.7, Color("7f888e")],
	"Nevasca":    [Color("93a0b0"), Color("cfd8e2"), Color("eef4ff"), 0.5, 0.7, Color("74859b")],
}
# onde a neblina comeca e onde fecha, em metros
const VISAO := {"Neblina": Vector2(10, 110), "Nevasca": Vector2(15, 140), "Tempestade": Vector2(30, 350)}

var montanhas: Array[Dictionary] = []
var ambiente: WorldEnvironment
var ambiente_original: Environment
var sol: DirectionalLight3D
var sol_original := {}
var por_do_sol: Node
var particulas: CPUParticles3D
var farois: Array[SpotLight3D] = []
var tela: CanvasLayer
var mouse_antes := Input.MOUSE_MODE_VISIBLE
var atual := "Por do sol"
var config := ConfigFile.new()
var tempo_raio := 5.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# espera o por_do_sol.gd montar o ceu
	await get_tree().process_frame
	await get_tree().process_frame
	var cena := get_tree().current_scene
	por_do_sol = cena.find_child("PorDoSol", true, false)
	var achados := cena.find_children("*", "WorldEnvironment", true, false)
	if achados.is_empty():
		ambiente = WorldEnvironment.new()
		add_child(ambiente)
	else:
		ambiente = achados[0]
	ambiente_original = ambiente.environment
	var luzes := cena.find_children("*", "DirectionalLight3D", true, false)
	if not luzes.is_empty():
		sol = luzes[0]
	_criar_particulas()
	_criar_farois()
	_criar_tela()
	var no_montanhas := cena.find_child("Montanhas", true, false)
	if no_montanhas == null:
		push_warning("Clima: nao achei o no Montanhas.")
	else:
		for m: GeometryInstance3D in no_montanhas.find_children("*", "GeometryInstance3D", true, false):
			montanhas.append({"no": m, "original": m.material_override})
	print("Partes das montanhas: ", montanhas.size())
	config.load(SALVO)
	aplicar(config.get_value("clima", "atual", "Por do sol"))


func _unhandled_key_input(event: InputEvent) -> void:
	if tela == null or not event.pressed or event.echo:
		return
	if tela.visible and (event.keycode == TECLA or event.keycode == KEY_ESCAPE):
		_fechar()
		get_viewport().set_input_as_handled()
	elif event.keycode == TECLA and not get_tree().paused:
		mouse_antes = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = true
		tela.visible = true
		get_viewport().set_input_as_handled()


func aplicar(nome: String) -> void:
	if nome not in NOMES:
		nome = "Por do sol"
	_restaurar()
	atual = nome
	config.set_value("clima", "atual", nome)
	config.save(SALVO)
	var carro := get_tree().get_first_node_in_group("carro")
	if carro != null:
		carro.set("aderencia", {"Chuva": 0.7, "Tempestade": 0.6, "Nevasca": 0.45}.get(nome, 1.0))
	# Asfalto molhado: so muda o brilho do material, custo quase zero.
	for no: Node in get_parent().get_children():
		var asfalto := no.get("_material_asfalto") as StandardMaterial3D
		if asfalto != null:
			var molhado: bool = nome == "Chuva" or nome == "Tempestade"
			asfalto.roughness = 0.18 if molhado else 0.9
			asfalto.metallic_specular = 0.8 if molhado else 0.2
	if nome == "Por do sol":
		return

	var c: Array = CORES[nome]
	if por_do_sol != null:
		por_do_sol.process_mode = Node.PROCESS_MODE_DISABLED
		for disco in por_do_sol.find_children("*", "MeshInstance3D", true, false):
			disco.visible = false

	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = c[0]
	material.sky_horizon_color = c[1]
	material.ground_horizon_color = c[1]
	material.ground_bottom_color = c[0]
	var ceu := Sky.new()
	ceu.sky_material = material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = ceu
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = c[1].lerp(Color.WHITE, 0.3)
	env.ambient_light_energy = c[4]
	env.fog_enabled = true
	env.fog_light_color = c[1]
	if nome in VISAO:
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = VISAO[nome].x
		env.fog_depth_end = VISAO[nome].y
		env.fog_density = 0.92
		env.fog_sky_affect = 0.6
	else:
		env.fog_density = 0.006 if nome == "Chuva" else 0.0012
		env.fog_sky_affect = 0.2
	_pintar_montanhas(c[5], c[1])
	ambiente.environment = env

	if sol != null:
		sol.light_color = c[2]
		sol.light_energy = c[3]
		sol.rotation_degrees = Vector3(-55, -30, 0)

	var chove := nome == "Chuva" or nome == "Tempestade"
	if chove or nome == "Nevasca":
		_configurar_particulas(chove, nome == "Tempestade")
	for farol in farois:
		farol.visible = nome != "Dia"


# Silhuetas: quanto mais longe, mais perto da cor do horizonte.
func _pintar_montanhas(cor: Color, horizonte: Color) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or montanhas.is_empty():
		return
	var distancias: Array[float] = []
	for m in montanhas:
		var no: GeometryInstance3D = m.no
		var caixa := no.global_transform * no.get_aabb()
		var d := caixa.get_center() - camera.global_position
		distancias.append(Vector2(d.x, d.z).length())
	var perto: float = distancias.min()
	var longe: float = distancias.max()
	for i in montanhas.size():
		var t := inverse_lerp(perto, longe, distancias[i]) if longe - perto > 1.0 else 0.5
		var tinta := StandardMaterial3D.new()
		tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tinta.cull_mode = BaseMaterial3D.CULL_DISABLED
		tinta.disable_fog = true
		tinta.albedo_color = cor.lerp(horizonte, 0.1 + 0.6 * t)
		montanhas[i].no.material_override = tinta


func _restaurar() -> void:
	for m in montanhas:
		m.no.material_override = m.original
	particulas.emitting = false
	particulas.visible = false
	for farol in farois:
		farol.visible = false
	if atual == "Por do sol":
		if sol != null:
			sol_original = {"cor": sol.light_color, "forca": sol.light_energy, "giro": sol.rotation}
		ambiente_original = ambiente.environment
		return
	ambiente.environment = ambiente_original
	if sol != null and not sol_original.is_empty():
		sol.light_color = sol_original.cor
		sol.light_energy = sol_original.forca
		sol.rotation = sol_original.giro
	if por_do_sol != null:
		por_do_sol.process_mode = Node.PROCESS_MODE_INHERIT
		for disco in por_do_sol.find_children("*", "MeshInstance3D", true, false):
			disco.visible = true


func _criar_particulas() -> void:
	particulas = CPUParticles3D.new()
	particulas.process_mode = Node.PROCESS_MODE_PAUSABLE
	particulas.emitting = false
	particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particulas.emission_box_extents = Vector3(25, 1, 25)
	particulas.direction = Vector3.DOWN
	particulas.local_coords = true   # continua em volta mesmo em alta velocidade
	add_child(particulas)


func _configurar_particulas(chuva: bool, forte: bool) -> void:
	var gota := BoxMesh.new()
	gota.size = Vector3(0.015, 0.5, 0.015) if chuva else Vector3(0.06, 0.06, 0.06)
	var tinta := StandardMaterial3D.new()
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tinta.albedo_color = Color(0.7, 0.8, 0.95, 0.45) if chuva else Color(1, 1, 1, 0.9)
	gota.material = tinta
	particulas.mesh = gota
	particulas.amount = 2500 if forte else 1200
	particulas.lifetime = 0.8 if chuva else 3.0
	particulas.preprocess = particulas.lifetime
	particulas.spread = 3.0 if chuva else 40.0
	particulas.gravity = Vector3(0, -9.8, 0) if chuva else Vector3(0.6, -0.5, 0)
	particulas.initial_velocity_min = 14.0 if chuva else 2.0
	particulas.initial_velocity_max = 20.0 if chuva else 3.5
	particulas.visible = true
	particulas.restart()


func _criar_farois() -> void:
	var carro := get_tree().get_first_node_in_group("carro")
	if carro == null:
		return
	for lado in [-0.6, 0.6]:
		var farol := SpotLight3D.new()
		farol.position = Vector3(lado, 0.8, -2.1)
		farol.rotation_degrees.x = -5
		farol.spot_range = 40.0
		farol.spot_angle = 30.0
		farol.light_energy = 4.0
		farol.light_color = Color("fff1d0")
		farol.visible = false
		carro.add_child(farol)
		farois.append(farol)


func _process(delta: float) -> void:
	if particulas == null or get_tree().paused:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		particulas.global_position = camera.global_position + Vector3(0, 8, 0)
	var carro := get_tree().get_first_node_in_group("carro") as CharacterBody3D
	if atual == "Nevasca" and carro != null:
		# a neve vem contra o carro quando ele anda
		particulas.gravity = Vector3(0.6, -0.5, 0) - carro.velocity * 0.25
	if atual == "Tempestade" and sol != null:
		tempo_raio -= delta
		if tempo_raio < 0.0:
			sol.light_energy = 3.0
			if tempo_raio < -0.12:
				sol.light_energy = CORES["Tempestade"][3]
				tempo_raio = randf_range(4.0, 12.0)


func _criar_tela() -> void:
	tela = CanvasLayer.new()
	tela.layer = 101
	tela.visible = false
	add_child(tela)
	var painel := PanelContainer.new()
	painel.position = Vector2(30, 30)
	tela.add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.custom_minimum_size = Vector2(280, 0)
	painel.add_child(coluna)
	var titulo := Label.new()
	titulo.text = "CLIMA E HORARIO"
	coluna.add_child(titulo)
	for nome in NOMES:
		var b := Button.new()
		b.text = nome
		b.pressed.connect(aplicar.bind(nome))
		coluna.add_child(b)
	var fechar := Button.new()
	fechar.text = "Fechar (T)"
	fechar.pressed.connect(_fechar)
	coluna.add_child(fechar)


func _fechar() -> void:
	tela.visible = false
	get_tree().paused = false
	Input.mouse_mode = mouse_antes
