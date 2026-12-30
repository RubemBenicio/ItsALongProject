extends Node
## Multiplayer em ate 4 pessoas (host + 3). O menu.gd cria este no sozinho.
## Cada jogo manda a propria posicao; o host distribui vagas e comanda as missoes.

const Missoes = preload("res://scripts/missoes_dupla.gd")
const Saves = preload("res://scripts/saves.gd")
const Dancas = preload("res://scripts/dancas.gd")

const PORTA: int = 24565
const VERSAO: int = 5
const Personagens = preload("res://scripts/personagens.gd")
const MAXIMO: int = 4
const ARQUIVO: String = "user://multiplayer.cfg"
const ENVIOS_POR_SEGUNDO: float = 20.0
## Vagas do posto. Ajuste se uma vaga ficar dentro de parede ou na pista.
const LARGURA_VAGA: float = 3.2
const AJUSTE_VAGAS := Vector3.ZERO   # move todas (x = lado, z = frente/tras)
const LADO_VAGAS: float = 0.0        # 0 = automatico (longe das bombas), 1 ou -1 = forcar
const CORES_PADRAO: Array[Color] = [Color(1, 0.2, 0.2), Color(0.2, 0.55, 1), Color(0.2, 0.9, 0.3), Color(1, 0.85, 0.1)]

signal mensagem(texto: String)

static var aviso_pendente: String = ""  # sobrevive ao recarregar a cena

var menu: Node
var viagem: Node
var entregas: Node
var gerador: Node3D
var missoes: Node
var ativo: bool = false
var eu_nome: String = "Jogador"
var eu_cor: Color = CORES_PADRAO[0]
var eu_forma: int = 0        # 0 = triangulo, 1 = bolinha
var eu_ip: String = ""
var carros_simples: bool = false
var minha_vaga: int = 0
var jogadores: Dictionary = {}   # id -> {nome, cor, forma, vaga}

var _carro: CharacterBody3D
var _jogador: Node3D
var _inicio := Transform3D.IDENTITY
var _lado: float = 1.0
var _avatares: Dictionary = {}   # id -> dados do boneco e carro remotos
var _meu_marcador: MeshInstance3D
var _vagas: Node3D
var _relogio: float = 0.0
var _espera: float = -1.0
var _travado: bool = false
var _modo_carro: int = 0
var _modo_jogador: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_carregar_perfil()
	missoes = Missoes.new()
	missoes.name = "Missoes"
	missoes.rede = self
	add_child(missoes)
	var brinca: Node = load("res://scripts/brincadeiras.gd").new()
	brinca.name = "Brincadeiras"
	brinca.rede = self
	add_child(brinca)
	var racha: Node = load("res://scripts/aventuras/racha.gd").new()
	racha.name = "Racha"
	racha.rede = self
	add_child(racha)
	multiplayer.peer_disconnected.connect(_saiu)
	multiplayer.connected_to_server.connect(_conectado)
	multiplayer.connection_failed.connect(_falhou)
	multiplayer.server_disconnected.connect(_host_caiu)


func preparar(carro: Node3D, jogador: Node3D) -> void:
	_carro = carro as CharacterBody3D
	_jogador = jogador
	for no: Node in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if no.has_method("_x_estrada"):
			gerador = no
			break
	if _carro != null:
		_inicio = _carro.global_transform
	if aviso_pendente != "":
		get_tree().create_timer(1.5).timeout.connect(_mostrar_aviso)


func _mostrar_aviso() -> void:
	menu._tela_multi.abrir()
	mensagem.emit(aviso_pendente)
	aviso_pendente = ""


# ---------------- Perfil ----------------

func _carregar_perfil() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO) != OK:
		return
	eu_nome = str(cfg.get_value("eu", "nome", eu_nome))
	eu_cor = cfg.get_value("eu", "cor", eu_cor)
	eu_forma = int(cfg.get_value("eu", "forma", 0))
	eu_ip = str(cfg.get_value("eu", "ip", ""))
	carros_simples = bool(cfg.get_value("eu", "simples", false))


func salvar_perfil() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("eu", "nome", eu_nome)
	cfg.set_value("eu", "cor", eu_cor)
	cfg.set_value("eu", "forma", eu_forma)
	cfg.set_value("eu", "ip", eu_ip)
	cfg.set_value("eu", "simples", carros_simples)
	cfg.save(ARQUIVO)
	if ativo:
		var id: int = multiplayer.get_unique_id()
		if jogadores.has(id):
			jogadores[id].nome = eu_nome
			jogadores[id].cor = eu_cor
			jogadores[id].forma = eu_forma
			_info.rpc(eu_nome, eu_cor, eu_forma)
			_refazer(_meu_marcador)


func _perfil() -> Dictionary:
	return {"nome": eu_nome, "cor": eu_cor, "forma": eu_forma, "personagem": Personagens.escolhido()}


# ---------------- Conexao ----------------

func criar() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORTA, MAXIMO - 1) != OK:
		mensagem.emit("Não deu para criar. A porta %d já está em uso?" % PORTA)
		return
	multiplayer.multiplayer_peer = peer
	ativo = true
	jogadores = {1: _perfil()}
	jogadores[1].vaga = 0
	_comecar(0)


func entrar(ip: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if ip.strip_edges() == "" or peer.create_client(ip.strip_edges(), PORTA) != OK:
		mensagem.emit("IP inválido.")
		return
	multiplayer.multiplayer_peer = peer
	_espera = 12.0
	mensagem.emit("Conectando...")


func desconectar() -> void:
	_espera = -1.0
	ativo = false
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _exit_tree() -> void:
	desconectar()


func _conectado() -> void:
	_pedir_entrada.rpc_id(1, VERSAO, Saves.cidade_nova(), _perfil())


func _falhou() -> void:
	desconectar()
	mensagem.emit("Não encontrei o host. Confira o IP, a VPN e o firewall.")


func _host_caiu() -> void:
	desconectar()
	aviso_pendente = "O host saiu da sala."
	get_tree().paused = false
	get_tree().reload_current_scene()


@rpc("any_peer", "call_remote", "reliable")
func _pedir_entrada(versao: int, cidade: bool, perfil: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if versao != VERSAO:
		_recusado.rpc_id(id, "Versões diferentes do jogo. Atualizem os dois pelo GitHub.")
		return
	if cidade != Saves.cidade_nova():
		_recusado.rpc_id(id, "A opção Cidade nova precisa estar igual à do host (%s)." % ("ligada" if Saves.cidade_nova() else "desligada"))
		return
	var usadas: Array = []
	for j: Dictionary in jogadores.values():
		usadas.append(j.vaga)
	var vaga: int = 0
	while usadas.has(vaga):
		vaga += 1
	jogadores[id] = {
		"nome": str(perfil.get("nome", "Jogador")).left(16),
		"cor": perfil.get("cor", CORES_PADRAO[vaga % 4]),
		"forma": int(perfil.get("forma", 0)),
		"personagem": int(perfil.get("personagem", 0)),
		"vaga": vaga,
	}
	_aceito.rpc_id(id, vaga)
	_lista.rpc(jogadores)


@rpc("authority", "call_remote", "reliable")
func _recusado(motivo: String) -> void:
	desconectar()
	mensagem.emit(motivo)


@rpc("authority", "call_remote", "reliable")
func _aceito(vaga: int) -> void:
	_espera = -1.0
	ativo = true
	_comecar(vaga)


@rpc("authority", "call_local", "reliable")
func _lista(todos: Dictionary) -> void:
	jogadores = todos
	for id: int in _avatares.keys():
		_remover_avatar(id)  # recriados com os dados novos
	_refazer(_meu_marcador)
	_pintar_vagas()


@rpc("any_peer", "call_remote", "reliable")
func _info(nome: String, cor: Color, forma: int) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not jogadores.has(id):
		return
	jogadores[id].nome = nome.left(16)
	jogadores[id].cor = cor
	jogadores[id].forma = forma
	_remover_avatar(id)
	_pintar_vagas()


func _saiu(id: int) -> void:
	_remover_avatar(id)
	if jogadores.erase(id) and multiplayer.is_server():
		_lista.rpc(jogadores)


# ---------------- Inicio e vagas ----------------

func _comecar(vaga: int) -> void:
	minha_vaga = vaga
	_lado = LADO_VAGAS if LADO_VAGAS != 0.0 else _lado_livre()
	_criar_vagas()
	_meu_marcador = _criar_marcador()
	add_child(_meu_marcador)
	_refazer(_meu_marcador)
	menu.iniciar_multiplayer(lugar_da_vaga(vaga))


## Escolhe o lado contrario ao das bombas de combustivel.
func _lado_livre() -> float:
	var soma := Vector3.ZERO
	var quantas: int = 0
	for posto: Node in get_tree().current_scene.find_children("PostoCombustivel*", "Node3D", true, false):
		for no: Node in posto.get_children():
			if no is StaticBody3D and (no as Node3D).position.x < 0.0:
				var p: Vector3 = (no as Node3D).global_position
				if p.distance_to(_inicio.origin) < 40.0:
					soma += p
					quantas += 1
	if quantas == 0:
		return 1.0
	var rumo: Vector3 = soma / float(quantas) - _inicio.origin
	return -1.0 if rumo.dot(_inicio.basis.x) > 0.0 else 1.0


func lugar_da_vaga(vaga: int) -> Transform3D:
	var t: Transform3D = _inicio
	t.origin += t.basis * (AJUSTE_VAGAS + Vector3(_lado * LARGURA_VAGA * vaga, 0.0, 0.0))
	return t


func _criar_vagas() -> void:
	if _vagas != null:
		return
	_vagas = Node3D.new()
	add_child(_vagas)
	var espaco := _carro.get_world_3d().direct_space_state
	for i: int in range(MAXIMO):
		var t: Transform3D = lugar_da_vaga(i)
		var raio := PhysicsRayQueryParameters3D.create(t.origin + Vector3.UP * 2.0, t.origin + Vector3.DOWN * 4.0)
		raio.exclude = [_carro.get_rid()]
		var bateu: Dictionary = espaco.intersect_ray(raio)
		var chao: float = bateu.position.y if not bateu.is_empty() else t.origin.y
		var vaga := Node3D.new()
		_vagas.add_child(vaga)
		vaga.global_transform = Transform3D(t.basis.orthonormalized(), Vector3(t.origin.x, chao + 0.03, t.origin.z))
		var material := _material(Color.WHITE)
		vaga.set_meta("material", material)
		for lado: float in [-1.0, 1.0]:
			_bloco(vaga, material, Vector3(lado * LARGURA_VAGA * 0.45, 0, 0), Vector3(0.1, 0.02, 5.0))
		_bloco(vaga, material, Vector3(0, 0, -2.5), Vector3(LARGURA_VAGA * 0.9, 0.02, 0.1))
	_pintar_vagas()


func _pintar_vagas() -> void:
	if _vagas == null:
		return
	for i: int in range(_vagas.get_child_count()):
		var cor := Color.WHITE
		for j: Dictionary in jogadores.values():
			if j.vaga == i:
				cor = j.cor
		(_vagas.get_child(i).get_meta("material") as StandardMaterial3D).albedo_color = cor


func _material(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _bloco(pai: Node3D, material: Material, pos: Vector3, tam: Vector3) -> void:
	var caixa := BoxMesh.new()
	caixa.size = tam
	var no := MeshInstance3D.new()
	no.mesh = caixa
	no.material_override = material
	no.position = pos
	pai.add_child(no)


# ---------------- Localizador ----------------

func _criar_marcador() -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var m := _material(Color.WHITE)
	m.no_depth_test = true   # aparece mesmo atras de morros e predios
	m.disable_fog = true
	m.render_priority = 10
	no.material_override = m
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return no


func _refazer(no: MeshInstance3D) -> void:
	if no == null:
		return
	var id: int = multiplayer.get_unique_id()
	_vestir(no, jogadores.get(id, _perfil()))


func _vestir(no: MeshInstance3D, dados: Dictionary) -> void:
	if int(dados.forma) == 1:
		var bola := SphereMesh.new()
		bola.radius = 0.25
		bola.height = 0.5
		bola.radial_segments = 12
		bola.rings = 6
		no.mesh = bola
	else:
		var cone := CylinderMesh.new()  # triangulo apontando para baixo
		cone.top_radius = 0.35
		cone.bottom_radius = 0.0
		cone.height = 0.6
		cone.radial_segments = 4
		no.mesh = cone
	(no.material_override as StandardMaterial3D).albedo_color = dados.cor


# ---------------- Copias dos outros jogadores ----------------

func _copiar(origem: Node3D) -> Node3D:
	var copia := origem.duplicate(0) as Node3D  # sem scripts, sinais e grupos
	var sobras: Array[Node] = []
	for tipo: String in ["Camera3D", "SpringArm3D", "CollisionShape3D", "Area3D", "Light3D", "AudioStreamPlayer3D", "AudioStreamPlayer"]:
		sobras.append_array(copia.find_children("*", tipo, true, false))
	for no: Node in sobras:
		if is_instance_valid(no):
			no.free()
	return copia


func _criar_avatar(id: int) -> Dictionary:
	var dados: Dictionary = jogadores[id]
	var carro := Node3D.new()
	add_child(carro)
	var visual := _carro.get_node_or_null("VisualCarro") as Node3D
	if carros_simples or visual == null:
		var pintura := _material(dados.cor)
		var preto := _material(Color(0.05, 0.05, 0.06))
		_bloco(carro, pintura, Vector3(0, 0.65, 0), Vector3(1.75, 0.55, 3.9))
		_bloco(carro, pintura, Vector3(0, 1.15, 0.2), Vector3(1.6, 0.5, 2.0))
		for x: float in [-0.85, 0.85]:
			for z: float in [-1.3, 1.3]:
				_bloco(carro, preto, Vector3(x, 0.32, z), Vector3(0.25, 0.62, 0.62))
	else:
		carro.add_child(_copiar(visual))
	var corpo := AnimatableBody3D.new()  # para os carros baterem
	corpo.sync_to_physics = false
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(1.7, 1.1, 3.8)
	forma.shape = caixa
	forma.position.y = 0.85
	corpo.add_child(forma)
	carro.add_child(corpo)
	var boneco: Node3D = _copiar(_jogador)
	boneco.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(boneco)
	_trocar_corpo(boneco, int(dados.get("personagem", 0)))
	var marcador := _criar_marcador()
	add_child(marcador)
	_vestir(marcador, dados)
	var nome := Label3D.new()
	nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nome.no_depth_test = true
	nome.fixed_size = true
	nome.pixel_size = 0.001
	nome.font_size = 26
	nome.outline_size = 8
	nome.modulate = dados.cor
	add_child(nome)
	return {"carro": carro, "boneco": boneco, "marcador": marcador, "nome": nome,
		"alvo_carro": Transform3D.IDENTITY, "alvo_boneco": Transform3D.IDENTITY, "dirigindo": false, "novo": true,
		"danca": -1, "rumo": 0.0, "batida": 0.0, "dancando": false}


## O boneco e uma copia do seu; troca pelo personagem que o outro escolheu.
func _trocar_corpo(boneco: Node3D, id: int) -> void:
	var velho: Node = boneco.get_node_or_null("CorpoHumano")
	if velho != null:
		boneco.remove_child(velho)
		velho.queue_free()
	var corpo: Node3D = Personagens.criar(id)
	corpo.name = "CorpoHumano"
	corpo.rotation.y = PI
	boneco.add_child(corpo)
	var anim := corpo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for nome: StringName in [&"Idle", &"Walk"]:
		anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	anim.play(&"Idle")


## Chamado pelo menu quando voce troca de personagem.
func mudar_personagem(id: int) -> void:
	var eu: int = multiplayer.get_unique_id()
	if ativo and jogadores.has(eu):
		jogadores[eu]["personagem"] = id
		_personagem.rpc(id)


@rpc("any_peer", "call_remote", "reliable")
func _personagem(id: int) -> void:
	var quem: int = multiplayer.get_remote_sender_id()
	if jogadores.has(quem):
		jogadores[quem]["personagem"] = id
		_remover_avatar(quem)  # recriado com o novo corpo


## Anda ou fica parado conforme o boneco se move.
func _animar_boneco(boneco: Node3D, falta: Vector3) -> void:
	var corpo := boneco.get_node_or_null("CorpoHumano") as Node3D
	if corpo == null:
		return
	var anim := corpo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	falta.y = 0.0
	var andando: bool = falta.length() > 0.12
	if andando:
		corpo.rotation.y = atan2(falta.x, falta.z) - boneco.global_rotation.y
	var nome: StringName = &"Walk" if andando else &"Idle"
	if anim.current_animation != nome:
		anim.play(nome, 0.2)


## Repete no boneco do outro a danca que ele escolheu (tecla virgula).
## Devolve false quando ele nao esta dancando.
func _dancar_boneco(a: Dictionary, delta: float) -> bool:
	var corpo := (a.boneco as Node3D).get_node_or_null("CorpoHumano") as Node3D
	if corpo == null:
		return false
	var anim := corpo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var esq := corpo.find_child("Skeleton3D", true, false) as Skeleton3D
	var qual: int = a.danca
	if esq == null or a.dirigindo or qual < 0 or qual >= Dancas.LISTA.size():
		if a.dancando:  # parou: volta a andar e ficar parado
			a.dancando = false
			if esq != null:
				esq.reset_bone_poses()
			anim.active = true
		return false
	a.dancando = true
	anim.active = false
	var danca: Dictionary = Dancas.LISTA[qual]
	a.batida += delta * float(danca.bpm) / 60.0
	corpo.rotation.y = wrapf(float(a.rumo) - (a.boneco as Node3D).global_rotation.y, -PI, PI)
	Dancas.aplicar(esq, Dancas.UAL, Dancas.pose(danca.id, a.batida), corpo)
	return true


func _remover_avatar(id: int) -> void:
	if not _avatares.has(id):
		return
	for chave: String in ["carro", "boneco", "marcador", "nome"]:
		(_avatares[id][chave] as Node).queue_free()
	_avatares.erase(id)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _estado(carro: Transform3D, boneco: Transform3D, dirigindo: bool, danca: int, rumo: float, batida: float) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not ativo or not jogadores.has(id) or _carro == null:
		return
	if not _avatares.has(id):
		_avatares[id] = _criar_avatar(id)
	var a: Dictionary = _avatares[id]
	a.alvo_carro = carro
	a.alvo_boneco = boneco
	a.dirigindo = dirigindo
	a.danca = danca
	a.rumo = rumo
	a.batida = batida
	if a.novo:
		a.novo = false
		(a.carro as Node3D).global_transform = carro
		(a.boneco as Node3D).global_transform = boneco


## Posicao de um jogador (usada pelo host nas missoes).
func posicao(id: int) -> Vector3:
	if id == multiplayer.get_unique_id():
		return (_carro if dirigindo(id) else _jogador).global_position
	if not _avatares.has(id):
		return Vector3.INF
	var a: Dictionary = _avatares[id]
	var t: Transform3D = a.alvo_carro if a.dirigindo else a.alvo_boneco
	return t.origin


func dirigindo(id: int) -> bool:
	if id == multiplayer.get_unique_id():
		return _carro.get("_dirigindo") == true
	return _avatares.has(id) and _avatares[id].dirigindo == true


## No multiplayer o mundo nao pausa: so o seu carro e boneco ficam parados.
func travar(sim: bool) -> void:
	if sim == _travado or _carro == null or _jogador == null:
		return
	_travado = sim
	if sim:
		_modo_carro = _carro.process_mode
		_modo_jogador = _jogador.process_mode
		_carro.process_mode = Node.PROCESS_MODE_DISABLED
		_jogador.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		_carro.process_mode = _modo_carro as Node.ProcessMode
		_jogador.process_mode = _modo_jogador as Node.ProcessMode


func _process(delta: float) -> void:
	if _espera > 0.0:
		_espera -= delta
		if _espera <= 0.0:
			_falhou()
	if not ativo or _carro == null or viagem == null or viagem.slot != -1:
		return
	_relogio += delta
	if _relogio >= 1.0 / ENVIOS_POR_SEGUNDO and jogadores.size() > 1:
		_relogio = 0.0
		var qual: int = -1
		var rumo: float = 0.0
		var batida: float = 0.0
		var dancas: Node = menu.get_node_or_null("Dancas")
		var corpo := _jogador.get_node_or_null("CorpoHumano") as Node3D
		if dancas != null and corpo != null and int(dancas.get("dancando")) >= 0:
			qual = dancas.get("dancando")
			rumo = corpo.global_rotation.y
			batida = dancas.get("_b")
		_estado.rpc(_carro.global_transform, _jogador.global_transform, _carro.get("_dirigindo") == true, qual, rumo, batida)
	var eu: Node3D = _carro if _carro.get("_dirigindo") == true else _jogador
	if _meu_marcador != null:
		_meu_marcador.global_position = eu.global_position + Vector3.UP * 2.6
		_meu_marcador.rotate_y(delta * 2.0)
	var peso: float = minf(delta * 14.0, 1.0)
	for id: int in _avatares:
		var a: Dictionary = _avatares[id]
		var carro: Node3D = a.carro
		var boneco: Node3D = a.boneco
		for par: Array in [[carro, a.alvo_carro], [boneco, a.alvo_boneco]]:
			var no: Node3D = par[0]
			var alvo: Transform3D = par[1]
			if no.global_position.distance_to(alvo.origin) > 15.0:
				no.global_transform = alvo
			else:
				no.global_transform = no.global_transform.interpolate_with(alvo, peso)
		boneco.visible = not a.dirigindo
		if not _dancar_boneco(a, delta):
			_animar_boneco(boneco, (a.alvo_boneco as Transform3D).origin - boneco.global_position)
		var foco: Vector3 = (carro if a.dirigindo else boneco).global_position
		(a.marcador as Node3D).global_position = foco + Vector3.UP * 2.6
		(a.marcador as Node3D).rotate_y(delta * 2.0)
		var nome: Label3D = a.nome
		nome.global_position = foco + Vector3.UP * 3.3
		nome.text = "%s  %d m" % [jogadores[id].nome, roundi(foco.distance_to(eu.global_position))]


# ---------------- Frases rapidas (F1 a F4) ----------------

const FRASES: Array[String] = ["Bibi! Bora!", "Espera eu!", "Vamos parar no posto?", "Kkkkk, boa!"]
var _fala: Label


func _unhandled_key_input(evento: InputEvent) -> void:
	if not ativo or not evento.pressed or evento.echo:
		return
	var n: int = evento.keycode - KEY_F1
	if n >= 0 and n < FRASES.size():
		_frase.rpc(n)


@rpc("any_peer", "call_local", "reliable")
func _frase(n: int) -> void:
	if n < 0 or n >= FRASES.size():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id()
	var nome: String = str(jogadores.get(id, {}).get("nome", "Jogador"))
	if _fala == null:
		var camada := CanvasLayer.new()
		add_child(camada)
		_fala = Label.new()
		_fala.add_theme_font_size_override("font_size", 24)
		_fala.add_theme_constant_override("outline_size", 8)
		_fala.add_theme_color_override("font_outline_color", Color.BLACK)
		camada.add_child(_fala)
		_fala.position = Vector2(32.0, 200.0)
	var texto: String = "%s: %s" % [nome, FRASES[n]]
	_fala.text = texto
	await get_tree().create_timer(4.0).timeout
	if _fala.text == texto:
		_fala.text = ""
