extends Node
## Tecla K: brincadeiras. Carrega tambem extras.gd e juntos.gd.

const Sons = preload("res://scripts/sons.gd")
const Tema = preload("res://scripts/tema_painel.gd")

const JOGOS: Array[String] = ["Racha com semáforo", "Corrida a pé", "Pega-pega", "Esconde-esconde",
	"Batata quente", "Estátua", "Caça aos cajus", "Rei do pedaço", "Pé na tábua", "Entrega em dupla"]
const FRASES: Array[String] = ["Me segue!", "Espera aí!", "Oxe!", "Bora!", "Arretado!", "Foi mal!"]
const EXTRAS: Array[String] = ["Jogar dado", "Cara ou coroa", "Quem paga a cajuína?", "Fogos de São João", "Confete de Carnaval", "Guincho (voltar à vaga)"]
var rede: Node
var _painel: PanelContainer
var _texto: Label
var _aviso: Label
var _marca: MeshInstance3D
var _r: Dictionary = {}      # rodada (so no host)
var _relogio: float = 0.0
var _aviso_tempo: float = 0.0
var _buzina := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_buzina.stream = Sons.criar("buzina")
	add_child(_buzina)
	var camada := CanvasLayer.new()
	camada.layer = 17
	add_child(camada)
	_texto = _rotulo(camada, 170.0)
	_aviso = _rotulo(camada, 250.0)
	_painel = Tema.painel(camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("BRINCADEIRAS  (K fecha)", 22, Tema.LARANJA))
	var grade := GridContainer.new()
	grade.columns = 3
	coluna.add_child(grade)
	for i: int in range(JOGOS.size()):
		Tema.botao(grade, JOGOS[i]).pressed.connect(_clicou.bind("jogo", i))
	for i: int in range(FRASES.size()):
		Tema.botao(grade, FRASES[i]).pressed.connect(_clicou.bind("frase", i))
	for i: int in range(EXTRAS.size()):
		Tema.botao(grade, EXTRAS[i]).pressed.connect(_clicou.bind("extra", i))
	_painel.visible = false
	_marca = _bloco(self, Color(1.0, 0.8, 0.1), Vector3(1.0, 20.0, 1.0))
	_marca.visible = false
	for par: Array in [["Extras", "res://scripts/extras.gd"], ["Juntos", "res://scripts/juntos.gd"]]:
		var no: Node = load(par[1]).new()
		no.name = par[0]
		no.rede = rede
		add_child(no)


func _rotulo(camada: CanvasLayer, altura: float) -> Label:
	var r: Label = Tema.texto("", 20, Tema.CREME)
	camada.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	r.offset_top = altura
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return r


func _bloco(pai: Node, cor: Color, tam: Vector3) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tam
	no.mesh = caixa
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	no.material_override = m
	pai.add_child(no)
	return no


func _jogando() -> bool:
	return rede._carro != null and rede.menu._estado == "jogo"


func _eu() -> Node3D:
	return rede._carro if rede._carro.get("_dirigindo") == true else rede._jogador


func _ponto(z: float, lado: float = 0.0) -> Vector3:
	return Vector3(rede.gerador._x_estrada(z) + lado, 0.0, z)


func _abrir(sim: bool) -> void:
	_painel.visible = sim
	rede.travar(sim)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if sim else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var t := event as InputEventKey
	if t == null or t.echo or not _jogando():
		return
	if t.pressed and t.keycode == KEY_K:
		_abrir(not _painel.visible)
	elif t.pressed and t.keycode == KEY_F and rede.ativo and rede._carro.get("_dirigindo") == true:
		_buzinar.rpc(rede._carro.global_position)


func _clicou(tipo: String, i: int) -> void:
	_abrir(false)
	if tipo == "extra" and i == 5:
		if rede.ativo:
			rede._carro.global_transform = rede.lugar_da_vaga(rede.minha_vaga)
			rede._carro.velocity = Vector3.ZERO
	elif not rede.ativo:
		if tipo == "jogo":
			_recado("Brincadeiras em grupo precisam do multiplayer.")
		else:
			_fazer(tipo, i, "Você", _eu().global_position, randi())
	elif tipo == "jogo":
		_comecar.rpc_id(1, i)
	else:
		_fazer.rpc(tipo, i, rede.eu_nome, _eu().global_position, randi())


@rpc("any_peer", "call_remote", "unreliable")
func _buzinar(onde: Vector3) -> void:
	if rede._carro != null and _eu().global_position.distance_to(onde) < 80.0:
		_buzina.play()
		get_tree().create_timer(0.6).timeout.connect(_buzina.stop)


@rpc("any_peer", "call_local", "reliable")
func _fazer(tipo: String, i: int, nome: String, onde: Vector3, sorte: int) -> void:
	if tipo == "frase":
		_recado("%s: %s" % [nome, FRASES[i]])
		return
	match i:
		0: _recado("%s jogou o dado: %d" % [nome, sorte % 6 + 1])
		1: _recado("%s: %s" % [nome, "cara" if sorte % 2 == 0 else "coroa"])
		2:
			var nomes: Array = [nome]
			if rede.ativo:
				nomes = rede.jogadores.values().map(func(j: Dictionary) -> String: return j.nome)
			nomes.sort()
			_recado("Quem paga a cajuína: %s!" % nomes[sorte % nomes.size()])
		3, 4:
			_festa(onde, i == 3)


func _festa(onde: Vector3, fogos: bool) -> void:
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.15
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	cubo.material = m
	p.mesh = cubo
	p.amount = 120
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 2.5
	p.direction = Vector3.UP
	p.spread = 180.0 if fogos else 40.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	var cores := Gradient.new()
	cores.colors = PackedColorArray([Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN])
	cores.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	p.color_initial_ramp = cores
	add_child(p)
	p.global_position = onde + Vector3.UP * (14.0 if fogos else 3.0)
	p.emitting = true
	get_tree().create_timer(4.0).timeout.connect(p.queue_free)


func _recado(texto: String) -> void:
	_aviso.text = texto
	_aviso_tempo = 5.0


# ---------------- Rodadas (host) ----------------

@rpc("any_peer", "call_local", "reliable")
func _comecar(tipo: int) -> void:
	if not multiplayer.is_server() or not _r.is_empty() or rede.jogadores.size() < 2:
		return
	var ids: Array = rede.jogadores.keys()
	var z: float = rede.posicao(1).z
	var alvo: float = [500.0, 80.0, 0.0, 0.0, 0.0, 60.0, 30.0, 40.0, 0.0, 300.0][tipo]
	_r = {"tipo": tipo, "ids": ids, "t": -4.0, "z": z, "alvo": z + alvo, "dono": ids.pick_random(),
		"fora": [], "pontos": {}, "fase": 0, "fim": randf_range(30.0, 45.0), "troca": 0.0}


func _perto(id: int, p: Vector3, raio: float) -> bool:
	var q: Vector3 = rede.posicao(id)
	return q.is_finite() and Vector2(q.x - p.x, q.z - p.z).length() < raio


func _nome(id: int) -> String:
	return rede.jogadores[id].nome if rede.jogadores.has(id) else "?"


func _rodada(passo: float) -> void:
	_r.t += passo
	var tipo: int = _r.tipo
	var t: float = _r.t
	var ids: Array = _r.ids.filter(func(id: int) -> bool: return rede.jogadores.has(id))
	if ids.size() < 2:
		_acabar("Rodada cancelada.")
		return
	if not ids.has(_r.dono):
		_r.dono = ids[0]
	if t < 0.0:
		_mandar("%s em %d..." % [JOGOS[tipo], ceili(-t)], Vector3.INF)
		return
	var dono: int = _r.dono
	var alvo: Vector3 = _ponto(_r.alvo)
	var texto: String = JOGOS[tipo]
	var marca: Vector3 = Vector3.INF
	match tipo:
		0, 1, 5:
			marca = alvo
			var verde: bool = int(t / 3.0) % 2 == 0
			if tipo == 5:
				texto = "VERDE: ande!" if verde else "VERMELHO: estátua!"
			for id: int in ids:
				var p: Vector3 = rede.posicao(id)
				if _r.fora.has(id) or not p.is_finite():
					continue
				# 1 s de tolerancia depois que o sinal fecha
				if tipo == 5 and not verde and fmod(t, 3.0) > 1.0 and _r.pontos.has(id) and p.distance_to(_r.pontos[id]) > 0.3:
					_r.fora.append(id)
				_r.pontos[id] = p
				if _perto(id, alvo, 10.0) and rede.dirigindo(id) == (tipo == 0) and not _r.fora.has(id):
					_acabar("%s venceu: %s!" % [_nome(id), JOGOS[tipo]])
					return
		2, 4:
			texto = ("Está com %s" % _nome(dono))
			if t > _r.troca:
				for id: int in ids:
					if id != dono and _perto(id, rede.posicao(dono), 4.0):
						_r.dono = id
						_r.troca = t + 3.0
						break
			if tipo == 4 and t > _r.fim:
				_acabar("BUM! A batata estourou com %s." % _nome(dono))
				return
			if tipo == 2 and t > 90.0:
				_acabar("Fim! %s ficou de pegador." % _nome(dono))
				return
		3:
			texto = "%s está procurando. Escondam-se!" % _nome(dono)
			if t > 15.0:
				for id: int in ids:
					if id != dono and not _r.fora.has(id) and _perto(id, rede.posicao(dono), 6.0):
						_r.fora.append(id)
			if _r.fora.size() >= ids.size() - 1:
				_acabar("%s achou todo mundo!" % _nome(dono))
				return
			if t > 105.0:
				_acabar("Quem se escondeu venceu!")
				return
		6, 7:
			marca = alvo
			var dentro: Array = ids.filter(func(id: int) -> bool: return _perto(id, alvo, 6.0))
			if dentro.size() == 1:
				var quem: int = dentro[0]
				_r.pontos[quem] = _r.pontos.get(quem, 0.0) + (1.0 if tipo == 6 else passo)
				if tipo == 6:
					_r.alvo = _r.z + randf_range(-60.0, 90.0)
				if _r.pontos[quem] >= (3.0 if tipo == 6 else 15.0):
					_acabar("%s venceu: %s!" % [_nome(quem), JOGOS[tipo]])
					return
			for id: int in _r.pontos:
				texto += "  |  %s %d" % [_nome(id), int(_r.pontos[id])]
		8:
			texto = "Pé na tábua: %d s" % ceili(30.0 - t)
			for id: int in ids:
				var p: Vector3 = rede.posicao(id)
				if _r.pontos.has(id) and rede.dirigindo(id):
					var v: float = p.distance_to(_r.pontos[id].onde) / passo * 3.6
					if v < 200.0:
						_r.pontos[id].max = maxf(_r.pontos[id].max, v)
				_r.pontos[id] = {"onde": p, "max": _r.pontos.get(id, {}).get("max", 0.0)}
			if t > 30.0:
				var melhor: int = ids[0]
				for id: int in ids:
					if _r.pontos[id].max > _r.pontos[melhor].max:
						melhor = id
				_acabar("%s venceu a %d km/h!" % [_nome(melhor), int(_r.pontos[melhor].max)])
				return
		9:
			# motorista leva ate a rua, o parceiro leva a pe ate a porta
			var parceiro: int = ids[1] if ids[0] == dono else ids[0]
			if _r.fase == 0:
				marca = alvo
				texto = "%s: leve a encomenda de carro" % _nome(dono)
				if rede.dirigindo(dono) and _perto(dono, alvo, 10.0):
					_r.fase = 1
			else:
				marca = _ponto(_r.alvo, 10.0)
				texto = "%s: leve a pé até a porta" % _nome(parceiro)
				if not rede.dirigindo(parceiro) and _perto(parceiro, marca, 4.0):
					for id: int in [dono, parceiro]:
						_pagar.rpc_id(id, 30)
					_acabar("Entrega em dupla feita! R$ 30 para cada.")
					return
	if t > 240.0:
		_acabar("Tempo esgotado.")
		return
	_mandar(texto, marca)


@rpc("authority", "call_local", "reliable")
func _pagar(valor: int) -> void:
	if rede.entregas != null:
		rede.entregas.dinheiro += valor


func _mandar(texto: String, marca: Vector3) -> void:
	_estado.rpc(texto, marca, _r.tipo == 3)


func _acabar(texto: String) -> void:
	_r = {}
	_estado.rpc("", Vector3.INF, false)
	_fim.rpc(texto)


@rpc("authority", "call_local", "reliable")
func _fim(texto: String) -> void:
	_recado(texto)


@rpc("authority", "call_local", "reliable")
func _estado(texto: String, marca: Vector3, esconder: bool) -> void:
	_texto.text = texto
	_marca.visible = marca.is_finite()
	if _marca.visible:
		_marca.global_position = marca + Vector3.UP * 10.0
	for a: Dictionary in rede._avatares.values():
		a.marcador.visible = not esconder
		a.nome.visible = not esconder


func _process(delta: float) -> void:
	_aviso_tempo -= delta
	if _aviso_tempo <= 0.0:
		_aviso.text = ""
	if rede._carro == null or rede.gerador == null:
		return
	if not _jogando():
		_painel.visible = false
		return
	if _r.is_empty() or not rede.ativo or not multiplayer.is_server():
		return
	_relogio += delta
	if _relogio >= 0.25:
		var passo: float = _relogio
		_relogio = 0.0
		_rodada(passo)
