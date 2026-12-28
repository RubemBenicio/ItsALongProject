extends Node
## Missoes em duplas (tecla J). Quem confere tudo e o host.
## Duplas pela ordem das vagas: 1+2 e 3+4.

const Tema = preload("res://scripts/tema_painel.gd")

const TIPOS: Array[String] = ["Comboio", "Corrida de duplas", "Bastão"]
const RAIO: float = 12.0
const DISTANCIA_COMBOIO: float = 35.0
const TEMPO_LIMITE: float = 360.0

var rede: Node

var _painel: PanelContainer
var _texto: Label
var _marca: MeshInstance3D
var _missao: Dictionary = {}   # so no host
var _relogio: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var camada := CanvasLayer.new()
	camada.layer = 18
	add_child(camada)
	_texto = Label.new()
	_texto.add_theme_font_size_override("font_size", 20)
	_texto.add_theme_color_override("font_color", Tema.CREME)
	_texto.add_theme_color_override("font_outline_color", Tema.ROXO)
	_texto.add_theme_constant_override("outline_size", 6)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texto.offset_top = 90.0
	_painel = Tema.painel(camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("MISSÕES EM DUPLA", 22, Tema.LARANJA))
	for i: int in range(TIPOS.size()):
		Tema.botao(coluna, "%d)  %s" % [i + 1, TIPOS[i]]).pressed.connect(_escolher.bind(i))
	Tema.botao(coluna, "Cancelar missão").pressed.connect(_escolher.bind(-1))
	Tema.botao(coluna, "Fechar  (J)").pressed.connect(_abrir.bind(false))
	_painel.visible = false
	_marca = MeshInstance3D.new()
	var facho := CylinderMesh.new()
	facho.top_radius = 1.2
	facho.bottom_radius = 1.2
	facho.height = 30.0
	facho.cap_top = false
	facho.cap_bottom = false
	_marca.mesh = facho
	var luz := StandardMaterial3D.new()
	luz.albedo_color = Color(1.0, 0.55, 0.15, 0.35)
	luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.cull_mode = BaseMaterial3D.CULL_DISABLED
	luz.disable_fog = true
	_marca.material_override = luz
	_marca.visible = false
	add_child(_marca)


func _abrir(sim: bool) -> void:
	_painel.visible = sim
	rede.travar(sim)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if sim else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var tecla := event as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo or not rede.ativo or rede.menu._estado != "jogo":
		return
	if tecla.keycode == KEY_J:
		_abrir(not _painel.visible)
		get_viewport().set_input_as_handled()
	elif _painel.visible and tecla.keycode >= KEY_1 and tecla.keycode <= KEY_3:
		_escolher(tecla.keycode - KEY_1)
		get_viewport().set_input_as_handled()


func _escolher(tipo: int) -> void:
	_abrir(false)
	_pedir.rpc_id(1, tipo)


@rpc("any_peer", "call_local", "reliable")
func _pedir(tipo: int) -> void:
	if not multiplayer.is_server() or tipo >= TIPOS.size():
		return
	if tipo < 0:
		_missao = {}
		_mostrar.rpc("", Vector3.ZERO, false, 0)
		return
	if not _missao.is_empty():
		return
	var ids: Array = rede.jogadores.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return rede.jogadores[a].vaga < rede.jogadores[b].vaga)
	var z: float = -INF
	for id: int in ids:
		var p: Vector3 = rede.posicao(id)
		if p.is_finite():
			z = maxf(z, p.z)
	var duplas: Array = []
	for i: int in range(0, ids.size(), 2):
		duplas.append({"ids": ids.slice(i, i + 2), "fase": 0, "longe": 0.0, "chegou": {}, "fim": false})
	_missao = {"tipo": tipo, "z": z, "duplas": duplas, "tempo": 0.0}


func _ponto(z: float) -> Vector3:
	return Vector3(rede.gerador._x_estrada(z), 0.0, z)


## Chegou dirigindo perto do ponto.
func _no_ponto(id: int, p: Vector3) -> bool:
	var q: Vector3 = rede.posicao(id)
	return q.is_finite() and rede.dirigindo(id) and Vector2(q.x - p.x, q.z - p.z).length() < RAIO


@rpc("authority", "call_local", "reliable")
func _ganhar(valor: int) -> void:
	if rede.entregas != null:
		rede.entregas.dinheiro += valor


func _process(delta: float) -> void:
	if not rede.ativo:
		return
	if rede.menu._estado != "jogo":
		_painel.visible = false
	if not multiplayer.is_server() or _missao.is_empty():
		return
	_missao.tempo += delta
	_relogio += delta
	var passo: float = _relogio
	if _relogio < 0.25:
		return
	_relogio = 0.0
	var tipo: int = _missao.tipo
	var abertas: int = 0
	for d: Dictionary in _missao.duplas:
		if d.fim:
			continue
		var ids: Array = []
		for id: int in d.ids:
			if rede.jogadores.has(id):
				ids.append(id)
		if ids.is_empty():
			d.fim = true
			continue
		var alvo: Vector3 = _ponto(_missao.z + (800.0 if tipo == 0 else 900.0))
		var texto: String = ""
		if tipo == 2:
			alvo = _ponto(_missao.z + (400.0 if d.fase == 0 else 800.0))
			if d.fase == 0:
				texto = "Bastão: os dois até o ponto de troca"
				if ids.all(func(id: int) -> bool: return _no_ponto(id, alvo)):
					d.fase = 1
			else:
				var ultimo: int = ids[ids.size() - 1]
				texto = "Bastão com %s: leve até o fim" % rede.jogadores[ultimo].nome
				if _no_ponto(ultimo, alvo):
					_fim(d, ids, "Bastão entregue! + R$ 50", 50)
					continue
		else:
			for id: int in ids:
				if _no_ponto(id, alvo):
					d.chegou[id] = true
			texto = "%s: chegaram %d de %d" % [TIPOS[tipo], d.chegou.size(), ids.size()]
			if tipo == 0 and ids.size() == 2:
				var a: Vector3 = rede.posicao(ids[0])
				var b: Vector3 = rede.posicao(ids[1])
				var longe: bool = a.is_finite() and b.is_finite() and a.distance_to(b) > DISTANCIA_COMBOIO
				d.longe = d.longe + passo if longe else 0.0
				if longe:
					texto = "Fiquem juntos! %d s" % ceili(8.0 - d.longe)
				if d.longe > 8.0:
					_fim(d, ids, "Vocês se separaram. Missão perdida.", 0)
					continue
			if ids.all(func(id: int) -> bool: return d.chegou.has(id)):
				if tipo == 0:
					_fim(d, ids, "Comboio completo! + R$ 40", 40)
				else:
					_fim(d, ids, "Sua dupla VENCEU em %d s! + R$ 60" % int(_missao.tempo), 60)
					for outra: Dictionary in _missao.duplas:
						if not outra.fim:
							_fim(outra, outra.ids, "A outra dupla chegou primeiro. + R$ 15", 15)
					break
				continue
		if _missao.tempo > TEMPO_LIMITE:
			_fim(d, ids, "Tempo esgotado.", 0)
			continue
		abertas += 1
		for id: int in ids:
			_mostrar.rpc_id(id, texto, alvo, true, int(TEMPO_LIMITE - _missao.tempo))
	if abertas == 0 and _missao.duplas.all(func(d: Dictionary) -> bool: return d.fim):
		_missao = {}


func _fim(d: Dictionary, ids: Array, texto: String, premio: int) -> void:
	d.fim = true
	for id: int in ids:
		if rede.jogadores.has(id):
			_mostrar.rpc_id(id, texto, Vector3.ZERO, false, 0)
			if premio > 0:
				_ganhar.rpc_id(id, premio)


var _apagar: int = 0

@rpc("authority", "call_local", "reliable")
func _mostrar(texto: String, alvo: Vector3, com_marca: bool, resta: int) -> void:
	_marca.visible = com_marca
	_marca.global_position = alvo + Vector3.UP * 15.0
	_texto.text = "%s\n%d:%02d" % [texto, resta / 60, resta % 60] if com_marca else texto
	_apagar += 1
	if not com_marca and texto != "":
		var esta: int = _apagar
		await get_tree().create_timer(6.0).timeout
		if esta == _apagar:
			_texto.text = ""
