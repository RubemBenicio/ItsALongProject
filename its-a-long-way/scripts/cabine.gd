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


func _ready() -> void:
	process_priority = 100  # roda depois do carro
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) == OK:
		for chave: String in ajuste:
			ajuste[chave] = cfg.get_value("cabine", chave, ajuste[chave])
	_camera.near = 0.05
	add_child(_camera)
	_criar_pet()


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


func _process(_delta: float) -> void:
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if _ativa and (carro == null or not _no_carro()):
		_desligar()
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
