extends Node
## Tecla P: fogueira, futebol, pipa e pescaria. Vale sozinho e no multiplayer.

const Tema = preload("res://scripts/tema_painel.gd")
const Sons = preload("res://scripts/sons.gd")

const OPCOES: Array[String] = ["Fazer fogueira (assar milho)", "Bater bola (com gol)", "Soltar / guardar pipa", "Pescaria de São João"]
const PEIXES: Array[String] = ["uma traíra", "um tambaqui", "um piau", "uma bota velha", "um peixinho de plástico", "um prêmio: R$ 20!"]

var rede: Node
var _painel: PanelContainer
var _texto: Label
var _tempo_texto: float = 0.0
var _fogueira: Node3D
var _assando: float = 0.0
var _bola: MeshInstance3D
var _vel := Vector3.ZERO
var _chao: float = 0.0
var _trave: Node3D
var _chutei: bool = false
var _gols: Dictionary = {}
var _pipas: Dictionary = {}     # id -> Node3D
var _fisga: float = -100.0      # conta para baixo ate o peixe puxar
var _som := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_som.stream = Sons.criar("bola")
	add_child(_som)
	var camada := CanvasLayer.new()
	camada.layer = 16
	add_child(camada)
	_texto = Tema.texto("", 22, Tema.CREME)
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texto.offset_top = 130.0
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_painel = Tema.painel(camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("PASSATEMPOS  (P fecha)", 22, Tema.LARANJA))
	for i: int in range(OPCOES.size()):
		Tema.botao(coluna, OPCOES[i]).pressed.connect(_escolher.bind(i))
	_painel.visible = false


func _recado(texto: String) -> void:
	_texto.text = texto
	_tempo_texto = 4.0


func _abrir(sim: bool) -> void:
	_painel.visible = sim
	rede.travar(sim)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if sim else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var t := event as InputEventKey
	if t == null or not t.pressed or t.echo or t.keycode != KEY_P or rede.menu._estado != "jogo":
		return
	if _fisga > -100.0:
		_puxar()
	else:
		_abrir(not _painel.visible)


func _a_pe() -> bool:
	return rede._jogador.visible and rede._carro.get("_dirigindo") != true


func _escolher(i: int) -> void:
	_abrir(false)
	if not _a_pe():
		_recado("Desça do carro primeiro.")
		return
	var eu: Node3D = rede._jogador
	var raio := PhysicsRayQueryParameters3D.create(eu.global_position + Vector3.UP, eu.global_position + Vector3.DOWN * 4.0)
	raio.exclude = [(eu as CollisionObject3D).get_rid()]
	var bateu: Dictionary = rede._carro.get_world_3d().direct_space_state.intersect_ray(raio)
	var onde: Vector3 = bateu.position if not bateu.is_empty() else eu.global_position
	match i:
		0: _acender.rpc(onde + Vector3(1.5, 0, 0))
		1: _armar.rpc(onde)
		2: _pipa.rpc(not _pipas.has(multiplayer.get_unique_id()))
		3:
			_fisga = randf_range(3.0, 8.0)
			_recado("Linha na água... quando puxar, aperte P!")


func _peca(pai: Node, malha: Mesh, cor: Color, pos: Vector3) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	no.mesh = malha
	no.material_override = m
	no.position = pos
	pai.add_child(no)
	return no


func _caixa(tam: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = tam
	return b


@rpc("any_peer", "call_local", "reliable")
func _acender(onde: Vector3) -> void:
	if _fogueira != null:
		_fogueira.queue_free()
	_fogueira = Node3D.new()
	add_child(_fogueira)
	_fogueira.global_position = onde
	for i: int in range(3):
		_peca(_fogueira, _caixa(Vector3(1.0, 0.14, 0.14)), Color(0.3, 0.17, 0.06), Vector3(0, 0.1, 0)).rotation.y = i * PI / 3.0
	var chama := CPUParticles3D.new()
	var fagulha := _caixa(Vector3.ONE * 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.5, 0.05)
	fagulha.material = m
	chama.mesh = fagulha
	chama.amount = 30
	chama.direction = Vector3.UP
	chama.spread = 15.0
	chama.gravity = Vector3.UP
	chama.initial_velocity_max = 1.0
	_fogueira.add_child(chama)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.55, 0.2)
	luz.omni_range = 7.0
	luz.position.y = 0.8
	_fogueira.add_child(luz)
	_recado("Fogueira acesa. Fique perto para assar o milho.")


@rpc("any_peer", "call_local", "reliable")
func _armar(onde: Vector3) -> void:
	for velho: Node in [_bola, _trave]:
		if velho != null:
			velho.queue_free()
	var esfera := SphereMesh.new()
	esfera.radius = 0.22
	esfera.height = 0.44
	_chao = onde.y + 0.22
	_bola = _peca(self, esfera, Color.WHITE, Vector3.ZERO)
	_bola.global_position = Vector3(onde.x, _chao, onde.z + 1.5)
	_vel = Vector3.ZERO
	_trave = Node3D.new()
	add_child(_trave)
	_trave.global_position = onde + Vector3(0, 0, 10.0)
	for x: float in [-1.8, 1.8]:
		_peca(_trave, _caixa(Vector3(0.12, 2.0, 0.12)), Color.WHITE, Vector3(x, 1.0, 0))
	_peca(_trave, _caixa(Vector3(3.72, 0.12, 0.12)), Color.WHITE, Vector3(0, 2.0, 0))
	_gols.clear()
	_recado("Bola no chão! Chute encostando nela.")


@rpc("any_peer", "call_local", "reliable")
func _chute(pos: Vector3, vel: Vector3) -> void:
	if _bola == null:
		return
	_bola.global_position = pos
	_vel = vel
	_chutei = multiplayer.get_remote_sender_id() == multiplayer.get_unique_id()
	_som.play()


@rpc("any_peer", "call_local", "reliable")
func _gol(nome: String) -> void:
	_gols[nome] = _gols.get(nome, 0) + 1
	var placar: String = ""
	for quem: String in _gols:
		placar += "  %s %d" % [quem, _gols[quem]]
	_recado("GOOOL de %s!\n%s" % [nome, placar])
	if _bola != null:
		_bola.global_position = _trave.global_position + Vector3(0, 0.22, -8.0)
		_vel = Vector3.ZERO


@rpc("any_peer", "call_local", "reliable")
func _pipa(solta: bool) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if _pipas.has(id):
		_pipas[id].queue_free()
		_pipas.erase(id)
	if not solta:
		return
	var no := Node3D.new()
	add_child(no)
	var cor: Color = rede.jogadores[id].cor if rede.jogadores.has(id) else rede.eu_cor
	_peca(no, _caixa(Vector3(0.9, 0.9, 0.05)), cor, Vector3.ZERO).rotation.z = PI / 4.0
	for k: int in range(1, 5):
		_peca(no, _caixa(Vector3(0.15, 0.15, 0.04)), Color.WHITE, Vector3(sin(k) * 0.2, -0.6 - k * 0.4, 0))
	_pipas[id] = no


func _puxar() -> void:
	if _fisga > 0.0:
		_recado("Puxou cedo demais, o peixe fugiu.")
	else:
		var i: int = randi() % PEIXES.size()
		if i == 5 and rede.entregas != null:
			rede.entregas.dinheiro += 20
		_recado("Você pescou %s" % PEIXES[i])
	_fisga = -100.0


func _process(delta: float) -> void:
	_tempo_texto -= delta
	if _tempo_texto <= 0.0:
		_texto.text = ""
	if rede._carro == null:
		return
	if _fisga > -100.0:
		var antes: float = _fisga
		_fisga -= delta
		if antes > 0.0 and _fisga <= 0.0:
			_recado("PUXOU! Aperte P!")
		if _fisga < -1.2:
			_fisga = -100.0
			_recado("Demorou, o peixe foi embora.")
	var eu: Vector3 = rede._jogador.global_position
	if _fogueira != null and _a_pe() and eu.distance_to(_fogueira.global_position) < 2.5:
		_assando += delta
		if _assando > 8.0:
			_assando = 0.0
			_recado("Milho assado no ponto!")
	for id: int in _pipas.keys():
		var dono: Vector3 = eu if id == multiplayer.get_unique_id() else rede.posicao(id)
		if id != multiplayer.get_unique_id() and not rede.jogadores.has(id):
			_pipas[id].queue_free()
			_pipas.erase(id)
			continue
		var t: float = Time.get_ticks_msec() / 1000.0 + id
		_pipas[id].global_position = dono + Vector3(sin(t) * 2.0, 9.0 + sin(t * 1.7), 6.0)
	if _bola == null:
		return
	var quem: Node3D = rede._jogador if _a_pe() else rede._carro
	var d: Vector3 = _bola.global_position - quem.global_position
	d.y = 0.0
	if d.length() < (0.7 if _a_pe() else 2.0) and _vel.length() < 3.0:
		var forca: float = 9.0 if _a_pe() else 16.0
		_chute.rpc(_bola.global_position, d.normalized() * forca + Vector3.UP * 3.0)
	_vel.y -= 9.8 * delta
	var antes_z: float = _bola.global_position.z
	_bola.global_position += _vel * delta
	if _bola.global_position.y < _chao:
		_bola.global_position.y = _chao
		_vel.y = absf(_vel.y) * 0.5
		_vel.x = move_toward(_vel.x, 0.0, delta * 6.0)
		_vel.z = move_toward(_vel.z, 0.0, delta * 6.0)
	var linha: Vector3 = _trave.global_position
	if _chutei and antes_z < linha.z and _bola.global_position.z >= linha.z and absf(_bola.global_position.x - linha.x) < 1.8 and _bola.global_position.y < linha.y + 2.0:
		_chutei = false
		_gol.rpc(rede.eu_nome)
