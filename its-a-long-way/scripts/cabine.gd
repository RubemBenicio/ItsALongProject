extends Node
## Primeira pessoa no carro (V) e pet no banco do passageiro (H).
## Ajustes na 1a pessoa: setas = lado/altura, PageUp/PageDown = frente/tras,
## Z/X = campo de visao, G = inverte a frente.

const ARQUIVO: String = "user://cabine_v2.cfg"
const PETS: Array[String] = ["nenhum", "caramelo", "urubu", "gato", "capivara", "galinha"]

var ajuste: Dictionary = {"lado": 0.38, "altura": 1.2, "frente": 0.0, "fov": 75.0, "sentido": -1.0, "pet": 1}
var _camera := Camera3D.new()
var _anterior: Camera3D
var _pet: Node3D
var _ativa: bool = false
var _olhar := Vector2.ZERO
# Volante e bracos da primeira pessoa (formas simples, funciona em qualquer carro).
const PELE := Color(0.62, 0.40, 0.28)
const RAIO_VOLANTE: float = 0.17
var _volante := Node3D.new()   # coluna de direcao (parada)
var _aro := Node3D.new()       # parte que gira
var _maos: Array[Node3D] = []
var _bracos: Array[MeshInstance3D] = []
var _giro: float = 0.0


func _ready() -> void:
	process_priority = 100  # roda depois do carro
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) == OK:
		for chave: String in ajuste:
			ajuste[chave] = cfg.get_value("cabine", chave, ajuste[chave])
	_camera.near = 0.05
	add_child(_camera)
	_criar_pet()
	_criar_volante()


func _salvar() -> void:
	var cfg := ConfigFile.new()
	for chave: String in ajuste:
		cfg.set_value("cabine", chave, ajuste[chave])
	cfg.save(ARQUIVO)


func _no_carro() -> bool:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	return jogador == null or not jogador.is_visible_in_tree()


func _input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and _ativa:
		_olhar.x = clampf(_olhar.x - evento.relative.x * 0.003, -2.6, 2.6)
		_olhar.y = clampf(_olhar.y - evento.relative.y * 0.003, -1.0, 1.0)
	if not (evento is InputEventKey and evento.pressed):
		return
	match evento.physical_keycode:
		KEY_V:
			if _ativa:
				_desligar()
			elif _no_carro():
				_anterior = get_viewport().get_camera_3d()
				_ativa = true
				_olhar = Vector2.ZERO
				_camera.make_current()
		KEY_H:
			ajuste.pet = (int(ajuste.pet) + 1) % PETS.size()
			_criar_pet()
		KEY_LEFT: ajuste.lado += 0.05
		KEY_RIGHT: ajuste.lado -= 0.05
		KEY_UP: ajuste.altura += 0.05
		KEY_DOWN: ajuste.altura -= 0.05
		KEY_PAGEUP: ajuste.frente += 0.05
		KEY_PAGEDOWN: ajuste.frente -= 0.05
		KEY_Z: ajuste.fov = maxf(ajuste.fov - 2.0, 50.0)
		KEY_X: ajuste.fov = minf(ajuste.fov + 2.0, 100.0)
		KEY_G: ajuste.sentido = -ajuste.sentido
		_: return
	_salvar()


func _desligar() -> void:
	_ativa = false
	if is_instance_valid(_anterior):
		_anterior.make_current()


func _process(delta: float) -> void:
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if _ativa and (carro == null or not _no_carro()):
		_desligar()
	_volante.visible = _ativa and carro != null
	if _pet != null:
		_pet.visible = carro != null and _no_carro()
	if carro == null:
		return
	var base: Basis = carro.global_basis.orthonormalized()
	var frente: Vector3 = base.z * float(ajuste.sentido)
	var direita: Vector3 = frente.cross(base.y).normalized()
	var olhos: Vector3 = carro.global_position + base.y * float(ajuste.altura) + frente * float(ajuste.frente)
	var olhando := Basis.looking_at(frente, base.y)
	if _ativa:
		_camera.fov = ajuste.fov
		_camera.global_transform = Transform3D(
			olhando * Basis.from_euler(Vector3(_olhar.y, _olhar.x, 0.0)),
			olhos - direita * float(ajuste.lado))
		_volante.global_transform = Transform3D(olhando, olhos - direita * float(ajuste.lado)) \
			* Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, -0.265, -0.50))
		_mexer_volante(carro, delta)
	if _pet != null:
		_pet.global_transform = Transform3D(olhando, olhos + direita * float(ajuste.lado) - base.y * 0.45 + frente * 0.25)


func _peca(pos: Vector3, tam: Vector3, cor: Color) -> void:
	var malha := MeshInstance3D.new()
	var forma := SphereMesh.new()
	forma.radius = 0.5
	forma.height = 1.0
	forma.radial_segments = 10
	forma.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	malha.mesh = forma
	malha.material_override = mat
	malha.transform = Transform3D(Basis.from_scale(tam), pos)
	_pet.add_child(malha)


## Pets feitos de formas simples. A frente do pet e o eixo -Z.
func _criar_pet() -> void:
	if _pet != null:
		_pet.queue_free()
		_pet = null
	var nome: String = PETS[int(ajuste.pet)]
	if nome == "nenhum":
		return
	_pet = Node3D.new()
	add_child(_pet)
	var cor: Color = {"caramelo": Color(0.80, 0.50, 0.20), "urubu": Color(0.06, 0.06, 0.07),
		"gato": Color(0.45, 0.45, 0.48), "capivara": Color(0.45, 0.30, 0.18),
		"galinha": Color(0.95, 0.93, 0.88)}[nome]
	var preto := Color(0.02, 0.02, 0.02)
	_peca(Vector3(0, 0.22, 0.04), Vector3(0.30, 0.42, 0.32), cor)  # corpo
	var cabeca := Vector3(0, 0.52, -0.06)
	var cor_cabeca: Color = Color(0.35, 0.25, 0.25) if nome == "urubu" else cor
	_peca(cabeca, Vector3(0.24, 0.23, 0.24), cor_cabeca)
	for x: float in [-1.0, 1.0]:
		_peca(cabeca + Vector3(0.06 * x, 0.03, -0.11), Vector3.ONE * 0.035, preto)
		_peca(Vector3(0.08 * x, 0.06, -0.12), Vector3(0.08, 0.10, 0.14), cor)  # patas
		match nome:
			"caramelo": _peca(cabeca + Vector3(0.12 * x, 0.04, 0.0), Vector3(0.07, 0.17, 0.09), cor.darkened(0.3))
			"gato": _peca(cabeca + Vector3(0.08 * x, 0.14, 0.0), Vector3(0.07, 0.12, 0.05), cor)
			"capivara": _peca(cabeca + Vector3(0.09 * x, 0.11, 0.03), Vector3.ONE * 0.06, cor.darkened(0.3))
			"urubu": _peca(Vector3(0.17 * x, 0.23, 0.07), Vector3(0.08, 0.36, 0.30), cor)
	if nome == "urubu" or nome == "galinha":
		var bico: Color = Color(0.9, 0.85, 0.7) if nome == "urubu" else Color(0.95, 0.6, 0.1)
		_peca(cabeca + Vector3(0, -0.03, -0.14), Vector3(0.06, 0.05, 0.12), bico)
		if nome == "galinha":
			_peca(cabeca + Vector3(0, 0.13, 0), Vector3(0.04, 0.09, 0.12), Color(0.85, 0.1, 0.1))
	else:
		_peca(cabeca + Vector3(0, -0.04, -0.13), Vector3(0.13, 0.10, 0.12), cor.lightened(0.15))
		_peca(cabeca + Vector3(0, -0.02, -0.19), Vector3.ONE * 0.045, preto)


func _material(cor: Color, rugoso: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = rugoso
	return m


func _solido(pai: Node3D, malha: Mesh, material: Material, onde: Transform3D) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = material
	no.transform = onde
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(no)
	return no


func _capsula(raio: float, altura: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = raio
	c.height = altura
	c.radial_segments = 10
	c.rings = 4
	return c


func _criar_volante() -> void:
	add_child(_volante)
	_volante.add_child(_aro)
	_volante.visible = false
	var couro := _material(Color(0.035, 0.035, 0.04), 0.55)
	var metal := _material(Color(0.35, 0.36, 0.38), 0.3)
	var aro := TorusMesh.new()
	aro.inner_radius = RAIO_VOLANTE - 0.018
	aro.outer_radius = RAIO_VOLANTE + 0.018
	aro.rings = 32
	aro.ring_segments = 10
	_solido(_aro, aro, couro, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	var miolo := CylinderMesh.new()
	miolo.top_radius = 0.05
	miolo.bottom_radius = 0.06
	miolo.height = 0.035
	_solido(_aro, miolo, couro, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	# tres raios: esquerda, direita e baixo
	for angulo: float in [0.0, PI, -PI * 0.5]:
		var raio := BoxMesh.new()
		raio.size = Vector3(RAIO_VOLANTE, 0.028, 0.014)
		var base := Basis(Vector3.BACK, angulo)
		_solido(_aro, raio, metal, Transform3D(base, base * Vector3(RAIO_VOLANTE * 0.5, 0.0, 0.0)))
	var pele := _material(PELE)
	var manga := _material(Color(0.12, 0.16, 0.3), 0.9)
	for lado: float in [-1.0, 1.0]:
		var mao := Node3D.new()
		_volante.add_child(mao)
		_maos.append(mao)
		# Na mao, X aponta para fora do aro e Y acompanha o aro.
		_solido(mao, _capsula(0.028, 0.085), pele, Transform3D(Basis.IDENTITY, Vector3(0.022, 0.0, 0.02)))
		for i: int in range(4):
			var y: float = -0.03 + 0.02 * i
			_solido(mao, _capsula(0.0095, 0.055), pele, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, y, 0.035)))
			_solido(mao, _capsula(0.0095, 0.04), pele, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.026, y, 0.018)))
		_solido(mao, _capsula(0.012, 0.06), pele, Transform3D(Basis(Vector3.BACK, 0.9 * lado), Vector3(-0.012, 0.042, 0.028)))
		_bracos.append(_solido(_volante, _capsula(0.032, 1.0), manga, Transform3D.IDENTITY))


## Gira o volante junto com a direcao do carro e leva as maos e os bracos.
func _mexer_volante(carro: Node3D, delta: float) -> void:
	var direcao: Variant = carro.get("_direcao_atual")
	var maximo: Variant = carro.get("ANGULO_MAXIMO_GRAUS")
	var fator: float = 0.0
	if direcao != null:
		fator = clampf(float(direcao) / (float(maximo) if maximo != null else 30.0), -1.0, 1.0)
	_giro = lerpf(_giro, fator * deg_to_rad(110.0), minf(12.0 * delta, 1.0))
	_aro.rotation.z = _giro
	for i: int in range(2):
		var lado: float = -1.0 if i == 0 else 1.0
		# as maos acompanham o aro ate um limite; depois ele desliza por elas
		var a: float = (PI if i == 0 else 0.0) + clampf(_giro, -1.25, 1.25)
		var ponto := Vector3(cos(a), sin(a), 0.0) * RAIO_VOLANTE
		# a mao direita e a esquerda sao espelhadas em relacao ao aro
		_maos[i].transform = Transform3D(Basis(Vector3.BACK, a), ponto)
		var cotovelo := Vector3(0.30 * lado, -0.24, 0.25)
		var pulso: Vector3 = ponto * 1.14 + Vector3(0.0, -0.015, 0.035)
		var eixo: Vector3 = pulso - cotovelo
		var comprimento: float = eixo.length()
		var gira := Quaternion(Vector3.UP, eixo / comprimento)
		_bracos[i].transform = Transform3D(Basis(gira) * Basis.from_scale(Vector3(1.0, comprimento, 1.0)), (pulso + cotovelo) * 0.5)
