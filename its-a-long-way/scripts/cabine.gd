extends Node
## Primeira pessoa no carro (V) e pet no banco do passageiro (H).
## Ajustes na 1a pessoa: setas = lado/altura, PageUp/PageDown = frente/tras,
## Z/X = campo de visao, G = inverte a frente.

const ARQUIVO: String = "user://cabine_v2.cfg"
const PETS: Array[String] = ["nenhum", "caramelo", "urubu", "gato", "capivara", "galinha"]

var ajuste: Dictionary = {"lado": 0.38, "altura": 1.2, "frente": 0.0, "fov": 75.0, "sentido": -1.0, "pet": 1,
	"v_lado": 0.0, "v_altura": 0.0, "v_frente": 0.0}  # v_ = carros com volante proprio
var _camera := Camera3D.new()
var _anterior: Camera3D
var _pet: Node3D
var _ativa: bool = false
var _olhar := Vector2.ZERO
const Volante = preload("res://scripts/volante.gd")
const Maos = preload("res://scripts/maos.gd")
## Carro sem volante separado (HB20, Fusca...) usa o volante deste modelo.
const CENA_VOLANTE := "res://carros/ac_-_bmw_1m_free.glb"
const RAIO_VOLANTE: float = 0.19
var _emprestado := Node3D.new()
var _dados_emprestado: Dictionary = {}
var _maos: Node3D
var _giro: float = 0.0
var _mostrador := Label3D.new()


func _ready() -> void:
	process_priority = 100  # roda depois do carro
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) == OK:
		for chave: String in ajuste:
			ajuste[chave] = cfg.get_value("cabine", chave, ajuste[chave])
	_camera.near = 0.05
	add_child(_camera)
	_criar_pet()
	_criar_volante.call_deferred()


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
		KEY_LEFT: _mover_banco("lado", 0.05)
		KEY_RIGHT: _mover_banco("lado", -0.05)
		KEY_UP: _mover_banco("altura", 0.05)
		KEY_DOWN: _mover_banco("altura", -0.05)
		KEY_PAGEUP: _mover_banco("frente", 0.05)
		KEY_PAGEDOWN: _mover_banco("frente", -0.05)
		KEY_Z: ajuste.fov = maxf(ajuste.fov - 2.0, 50.0)
		KEY_X: ajuste.fov = minf(ajuste.fov + 2.0, 100.0)
		KEY_G: ajuste.sentido = -ajuste.sentido
		_: return
	_salvar()


func _mover_banco(chave: String, passo: float) -> void:
	var carro := get_tree().get_first_node_in_group("carro")
	var nome: String = "v_" + chave if carro != null and carro.has_meta("volante") else chave
	ajuste[nome] = float(ajuste[nome]) + passo


func _desligar() -> void:
	_ativa = false
	# Se outra camera ja assumiu (saiu do carro com E), nao devolve a do carro.
	if _camera.current and is_instance_valid(_anterior):
		_anterior.make_current()


func _process(delta: float) -> void:
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if _ativa and (carro == null or not _no_carro()):
		_desligar()
	var proprio: Dictionary = {}
	if carro != null and carro.has_meta("volante"):
		var dados: Dictionary = carro.get_meta("volante")
		if is_instance_valid(dados.ref):
			proprio = dados
	_emprestado.visible = _ativa and proprio.is_empty()
	_mostrador.visible = _ativa
	if _maos != null:
		_maos.visible = _ativa
	if _pet != null:
		_pet.visible = carro != null and _no_carro()
	if carro == null:
		return
	var base: Basis = carro.global_basis.orthonormalized()
	var frente: Vector3 = base.z * float(ajuste.sentido)
	if not proprio.is_empty():
		frente = -base.z  # nesses carros a frente e conhecida
	var direita: Vector3 = frente.cross(base.y).normalized()
	var olhando := Basis.looking_at(frente, base.y)

	# volante gira junto com a direcao do carro
	var direcao: float = float(carro.get("_direcao_atual"))
	_giro = lerpf(_giro, deg_to_rad(direcao * 3.5), minf(12.0 * delta, 1.0))
	if not proprio.is_empty():
		Volante.girar(proprio, _giro)

	var olhos: Vector3
	var centro: Vector3
	var eixo: Vector3
	var raio: float = RAIO_VOLANTE
	var grossura: float = 0.018
	var aro_meio: float = RAIO_VOLANTE - grossura
	var aro_fundo: float = 0.0
	if not proprio.is_empty():
		# a camera senta atras do volante do proprio modelo
		var ref: Node3D = proprio.ref
		centro = ref.global_transform * (proprio.centro as Vector3)
		eixo = (ref.global_basis * (proprio.eixo as Vector3)).normalized()
		raio = float(proprio.raio)
		grossura = float(proprio.grossura)
		aro_meio = float(proprio.meio_aro)
		aro_fundo = float(proprio.fundo)
		olhos = centro - frente * 0.46 + base.y * 0.26 \
			+ base.y * float(ajuste.v_altura) + frente * float(ajuste.v_frente) \
			- direita * float(ajuste.v_lado)
	else:
		olhos = carro.global_position + base.y * float(ajuste.altura) * _fator_altura(carro) + frente * float(ajuste.frente) \
			- direita * float(ajuste.lado)
		centro = olhos + frente * 0.48 - base.y * 0.28
		eixo = (-frente + base.y * 0.38).normalized()

	if _pet != null:
		var fora: float = (olhos - carro.global_position).dot(direita)
		_pet.global_transform = Transform3D(olhando, olhos - direita * fora * 2.0 - base.y * 0.45 + frente * 0.25)
	if not _ativa:
		return

	_camera.fov = ajuste.fov
	_camera.global_transform = Transform3D(
		olhando * Basis.from_euler(Vector3(_olhar.y - 0.12, _olhar.x, 0.0)), olhos)
	if proprio.is_empty() and not _dados_emprestado.is_empty():
		var y: Vector3 = (base.y - eixo * base.y.dot(eixo)).normalized()
		var alvo := Basis(y.cross(eixo), y, eixo)
		var escala: float = RAIO_VOLANTE / float(_dados_emprestado.raio)
		var origem: Basis = _dados_emprestado.quadro
		var b_final: Basis = alvo * origem.transposed() * Basis.from_scale(Vector3.ONE * escala)
		_emprestado.global_transform = Transform3D(b_final, centro - b_final * (_dados_emprestado.meio as Vector3))
		Volante.girar(_dados_emprestado, _giro)
		grossura = float(_dados_emprestado.grossura) * escala
		aro_meio = float(_dados_emprestado.meio_aro) * escala
		aro_fundo = float(_dados_emprestado.fundo) * escala
	if _maos != null:
		_maos.segurar(Transform3D(olhando, olhos), centro + eixo * aro_fundo, eixo, aro_meio, _giro, grossura)
	var v: float = float(carro.get("_velocidade_atual"))
	_mostrador.text = "%d km/h" % roundi(absf(v) * 3.6)
	var lado_v: Vector3 = base.y.cross(eixo).normalized()
	var cima_v: Vector3 = eixo.cross(lado_v).normalized()
	_mostrador.global_transform = Transform3D(olhando, centro + cima_v * (raio + 0.02) - eixo * 0.09)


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


func _criar_volante() -> void:
	_maos = Maos.new()
	add_child(_maos)
	_mostrador.font_size = 48
	_mostrador.pixel_size = 0.0006
	_mostrador.modulate = Color(1.0, 0.7, 0.25)
	add_child(_mostrador)
	add_child(_emprestado)
	_emprestado.visible = false
	var cena := load(CENA_VOLANTE) as PackedScene
	if cena == null:
		return
	var modelo := cena.instantiate() as Node3D
	var pecas: Array[Node3D] = []
	Volante.achar(modelo, pecas)
	if pecas.is_empty():
		modelo.free()
		return
	# copia so o volante, mantendo a orientacao (o modelo olha para +Z: gira 180)
	var copias: Array[Node3D] = []
	for peca: Node3D in pecas:
		var t: Transform3D = peca.transform
		var pai: Node = peca.get_parent()
		while pai != null and pai is Node3D:
			t = (pai as Node3D).transform * t
			pai = pai.get_parent()
		var copia := peca.duplicate() as Node3D
		_emprestado.add_child(copia)
		copia.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * t
		copias.append(copia)
	modelo.free()
	_emprestado.transform = Transform3D.IDENTITY
	_dados_emprestado = Volante.capturar(copias, Basis.IDENTITY)
	if _dados_emprestado.is_empty():
		return
	var n: Vector3 = _dados_emprestado.eixo
	var cima: Vector3 = (Vector3.UP - n * Vector3.UP.dot(n)).normalized()
	_dados_emprestado.quadro = Basis(cima.cross(n), cima, n)
	_dados_emprestado.meio = _dados_emprestado.centro


## Carro baixo (como o R34) pede o banco mais baixo, senao a camera fica no teto.
func _fator_altura(carro: Node3D) -> float:
	var seletor: Node = get_parent().get_node_or_null("carros")
	if seletor == null or not is_instance_valid(seletor.get("atual")):
		return 1.0
	var modelo := seletor.get("atual") as Node3D
	if not modelo.has_meta("fator_altura"):
		var caixa: AABB = seletor.call("_caixa", modelo, modelo.global_transform)
		var teto: float = caixa.end.y - carro.global_position.y
		# 1,61 m = altura do HB20, para quem o banco foi ajustado
		modelo.set_meta("fator_altura", clampf(teto / 1.61 + 0.04, 0.65, 1.0))
	return float(modelo.get_meta("fator_altura"))
