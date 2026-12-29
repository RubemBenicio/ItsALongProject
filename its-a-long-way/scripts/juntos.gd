extends Node
## Tecla U: interacoes a dois. O outro aceita (Y) ou recusa (L).

const Sons = preload("res://scripts/sons.gd")
const Tema = preload("res://scripts/tema_painel.gd")

const ACOES: Array[String] = ["Beijo", "Abraço", "Toca aqui", "Dançar forró", "Tirar selfie", "Pegar carona"]
const NIVEIS: Array[String] = ["Conhecidos", "Camaradas", "Parceiros", "Unha e carne"]
const CARONA: int = 5
const FRENTE: float = 0.0   # troque para PI se os bonecos ficarem de costas

var rede: Node
var _painel: PanelContainer
var _texto: Label
var _tempo_texto: float = 0.0
var _meu_pedido: Array = []      # [id, acao]
var _pedido: Array = []          # [id, acao] recebido
var _prazo: float = 0.0
var _ignorar: bool = false
var _motorista: int = 0          # > 0 = estou de carona
var _caronas: Dictionary = {}    # id -> true (amigos de carona)
var _camera: Camera3D
var _camera_antes: Camera3D
var _cena: Dictionary = {}       # animacao em andamento
var _som := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_som.stream = Sons.criar("copo")
	add_child(_som)
	var camada := CanvasLayer.new()
	camada.layer = 22
	add_child(camada)
	_texto = Tema.texto("", 22, Tema.VERDE)
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texto.offset_top = 400.0
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_painel = Tema.painel(camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("FAZER JUNTO  (U fecha)", 22, Tema.LARANJA))
	for i: int in range(ACOES.size()):
		Tema.botao(coluna, ACOES[i]).pressed.connect(_pedir.bind(i))
	var nao := CheckButton.new()
	nao.text = "Não receber pedidos"
	nao.toggled.connect(func(v: bool) -> void: _ignorar = v)
	coluna.add_child(nao)
	_painel.visible = false


func _recado(texto: String, tempo: float = 4.0) -> void:
	_texto.text = texto
	_tempo_texto = tempo


func _abrir(sim: bool) -> void:
	_painel.visible = sim
	if _motorista == 0:
		rede.travar(sim)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if sim else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var t := event as InputEventKey
	if t == null or not t.pressed or t.echo or not rede.ativo or rede.menu._estado != "jogo":
		return
	if t.keycode == KEY_U:
		if _motorista > 0:
			_descer()
		else:
			_abrir(not _painel.visible)
	elif t.keycode == KEY_Y and not _pedido.is_empty():
		_aceitar()
	elif t.keycode == KEY_L and not _pedido.is_empty():
		_recusado.rpc_id(_pedido[0])
		_pedido = []
		_recado("Pedido recusado.")


## Amigo mais perto que serve para a acao (0 = ninguem).
func _perto(acao: int) -> int:
	var eu: Vector3 = rede.posicao(multiplayer.get_unique_id())
	var melhor: int = 0
	var menor: float = 7.0 if acao == CARONA else 4.0
	for id: int in rede.jogadores:
		if id == multiplayer.get_unique_id() or _caronas.has(id) or rede.dirigindo(id) != (acao == CARONA):
			continue
		var d: float = rede.posicao(id).distance_to(eu)
		if d < menor:
			melhor = id
			menor = d
	return melhor


func _pedir(acao: int) -> void:
	_abrir(false)
	var id: int = _perto(acao)
	if rede.dirigindo(multiplayer.get_unique_id()) or id == 0:
		_recado("Fique a pé, bem perto de um amigo" + (" que esteja ao volante." if acao == CARONA else "."))
		return
	_meu_pedido = [id, acao]
	_receber.rpc_id(id, acao)
	_recado("Pedido enviado para %s..." % rede.jogadores[id].nome)


@rpc("any_peer", "call_remote", "reliable")
func _receber(acao: int) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if acao < 0 or acao >= ACOES.size() or not rede.jogadores.has(id):
		return
	if _ignorar or not _pedido.is_empty() or not _cena.is_empty():
		_recusado.rpc_id(id)
		return
	_pedido = [id, acao]
	_prazo = 10.0


@rpc("any_peer", "call_remote", "reliable")
func _recusado() -> void:
	_meu_pedido = []
	_recado("Agora não deu.")


func _aceitar() -> void:
	var de: int = _pedido[0]
	var acao: int = _pedido[1]
	_pedido = []
	var eu: int = multiplayer.get_unique_id()
	var vale: bool = rede.dirigindo(eu) == (acao == CARONA) and not rede.dirigindo(de)
	if not vale or rede.posicao(de).distance_to(rede.posicao(eu)) > 8.0:
		_recado("Vocês se afastaram.")
		_recusado.rpc_id(de)
		return
	_encenar.rpc(de, eu, acao, rede.posicao(de), rede.posicao(eu))


@rpc("any_peer", "call_local", "reliable")
func _encenar(a: int, b: int, acao: int, pa: Vector3, pb: Vector3) -> void:
	var eu: int = multiplayer.get_unique_id()
	if multiplayer.get_remote_sender_id() != b:
		return
	# quem pediu so obedece se realmente pediu
	if eu == a and _meu_pedido != [b, acao]:
		return
	if eu == a:
		_meu_pedido = []
	if acao == CARONA:
		if eu == a:
			_subir(b)
		return
	var meio: Vector3 = (pa + pb) * 0.5
	var direcao: Vector3 = Vector3(pa.x - pb.x, 0.0, pa.z - pb.z).normalized()
	if direcao == Vector3.ZERO:
		direcao = Vector3.RIGHT
	_cena = {"a": a, "b": b, "acao": acao, "meio": meio, "dir": direcao, "t": 0.0, "foto": false}
	if eu == a or eu == b:
		rede.travar(true)
		_pontuar(b if eu == a else a, acao)
	if acao < 3:
		_efeito(meio, [Color(1, 0.15, 0.35), Color(1, 0.55, 0.2), Color(1, 0.9, 0.2)][acao])
		_som.play()


func _efeito(onde: Vector3, cor: Color) -> void:
	for i: int in range(10):
		var l := Label3D.new()
		l.text = "♥" if cor.r > 0.9 and cor.g < 0.7 else "★"
		l.modulate = cor
		l.font_size = 90
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(l)
		l.global_position = onde + Vector3(randf_range(-0.4, 0.4), 1.6, randf_range(-0.4, 0.4))
		var voo: Tween = l.create_tween()
		voo.tween_property(l, "position:y", l.position.y + randf_range(1.0, 2.2), 2.0).set_delay(i * 0.12)
		voo.tween_callback(l.queue_free)


## Cada um move o proprio boneco; os outros veem pela sincronizacao.
func _animar_cena(delta: float) -> void:
	_cena.t += delta
	var t: float = _cena.t
	var acao: int = _cena.acao
	var eu: int = multiplayer.get_unique_id()
	var participo: bool = eu == _cena.a or eu == _cena.b
	var fim: float = 6.0 if acao == 3 else 3.0
	if participo:
		var lado: float = 1.0 if eu == _cena.a else -1.0
		var dir: Vector3 = _cena.dir
		if acao == 3:
			dir = dir.rotated(Vector3.UP, t * 2.0)
		var folga: float = [0.22, 0.2, 0.45, 0.5, 0.35][acao]
		var alvo: Vector3 = _cena.meio + dir * lado * folga
		alvo.y = rede._jogador.global_position.y
		rede._jogador.global_position = rede._jogador.global_position.lerp(alvo, minf(delta * 6.0, 1.0))
		# na selfie os dois olham para o mesmo lado
		var olhar: Vector3 = dir.cross(Vector3.UP) if acao == 4 else -dir * lado
		rede._jogador.rotation.y = atan2(-olhar.x, -olhar.z) + FRENTE
		rede._jogador.rotation.x = -0.14 * sin(minf(t / fim, 1.0) * PI) if acao < 2 else 0.0
		if acao == 4 and not _cena.foto and t > 1.5:
			_cena.foto = true
			_fotografar(_cena.meio, olhar)
	if acao == 3 and fmod(t, 1.0) < delta:
		_efeito(_cena.meio, Color(0.3, 1.0, 0.6))
		_som.play()
	if t > fim:
		if participo:
			rede._jogador.rotation.x = 0.0
			rede.travar(false)
		_cena = {}


func _fotografar(meio: Vector3, frente: Vector3) -> void:
	var antes: Camera3D = get_viewport().get_camera_3d()
	var camera := Camera3D.new()
	add_child(camera)
	camera.global_position = meio + frente * 2.6 + Vector3.UP * 1.5
	camera.look_at(meio + Vector3.UP * 1.1)
	camera.current = true
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var nome: String = "user://selfie_%d.png" % int(Time.get_unix_time_from_system())
	get_viewport().get_texture().get_image().save_png(nome)
	if antes != null and is_instance_valid(antes):
		antes.current = true
	camera.queue_free()
	_recado("Selfie salva! " + ProjectSettings.globalize_path(nome), 6.0)


func _pontuar(outro: int, acao: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://amizade.cfg")
	var nome: String = rede.jogadores[outro].nome
	var pontos: int = int(cfg.get_value("amizade", nome, 0)) + (3 if acao == 3 else 1)
	cfg.set_value("amizade", nome, pontos)
	cfg.save("user://amizade.cfg")
	_recado("%s com %s  ·  %s (%d pontos)" % [ACOES[acao], nome, NIVEIS[mini(pontos / 10, 3)], pontos])


# ---------------- Carona ----------------

func _subir(motorista: int) -> void:
	_motorista = motorista
	_camera_antes = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.current = true
	_aviso_carona.rpc(true)
	_recado("De carona! Aperte U para descer.")


func _descer() -> void:
	var carro: CharacterBody3D = rede._carro
	carro.global_position += carro.global_basis.x * 3.0 + Vector3.UP * 0.3
	rede._jogador.global_position = carro.global_position + carro.global_basis.x * 2.0
	carro.visible = true
	carro.process_mode = Node.PROCESS_MODE_INHERIT
	rede._jogador.process_mode = Node.PROCESS_MODE_INHERIT
	rede._jogador.visible = true
	_motorista = 0
	_camera.queue_free()
	if _camera_antes != null and is_instance_valid(_camera_antes):
		_camera_antes.current = true
	_aviso_carona.rpc(false)


@rpc("any_peer", "call_remote", "reliable")
func _aviso_carona(sim: bool) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if sim:
		_caronas[id] = true
		return
	_caronas.erase(id)
	if rede._avatares.has(id):
		_mostrar_carro(rede._avatares[id], true)


func _mostrar_carro(a: Dictionary, sim: bool) -> void:
	a.carro.visible = sim
	a.marcador.visible = sim
	a.nome.visible = sim
	for forma: Node in a.carro.find_children("*", "CollisionShape3D", true, false):
		(forma as CollisionShape3D).disabled = not sim


func _process(delta: float) -> void:
	_tempo_texto -= delta
	if _tempo_texto <= 0.0:
		_texto.text = ""
	if not rede.ativo or rede._carro == null:
		return
	if not _pedido.is_empty():
		_prazo -= delta
		if _prazo <= 0.0 or not rede.jogadores.has(_pedido[0]):
			_pedido = []
		else:
			var quem: String = rede.jogadores[_pedido[0]].nome
			_recado("%s pediu: %s\nY aceita   ·   L recusa  (%d)" % [quem, ACOES[_pedido[1]], ceili(_prazo)], 0.1)
	if not _cena.is_empty():
		_animar_cena(delta)
	for id: int in _caronas:
		if rede._avatares.has(id):
			_mostrar_carro(rede._avatares[id], false)
			rede._avatares[id].boneco.visible = false
	if _motorista > 0:
		if not rede.dirigindo(_motorista) or not rede._avatares.has(_motorista):
			_descer()
			return
		var alvo: Node3D = rede._avatares[_motorista].carro
		rede._carro.process_mode = Node.PROCESS_MODE_DISABLED
		rede._jogador.process_mode = Node.PROCESS_MODE_DISABLED
		rede._carro.visible = false
		rede._jogador.visible = false
		# o meu carro escondido vai junto, para o mundo continuar carregando
		rede._carro.global_transform = alvo.global_transform
		rede._jogador.global_position = alvo.global_position
		_camera.global_position = alvo.global_transform * Vector3(0.0, 2.7, 6.5)
		_camera.look_at(alvo.global_position + Vector3.UP * 1.0)
