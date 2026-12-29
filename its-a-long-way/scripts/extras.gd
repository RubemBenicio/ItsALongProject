extends Node
## Volante dos amigos, bebida juntos e easter eggs da viagem. Criado pelo brincadeiras.gd.

const Sons = preload("res://scripts/sons.gd")
const Bar = preload("res://scripts/bar.gd")
const Tema = preload("res://scripts/tema_painel.gd")

const METROS_BLOCO: float = 2000.0   # 50 chunks de 40 m
const OVOS_POR_BLOCO: int = 1        # aumente se quiser mais
const COMO: Array[String] = ["chegue perto", "buzine (F)", "pare o carro do lado", "vá até lá a pé"]
const PREMIO: Array[int] = [10, 15, 15, 25]
## nome | dica | fala ao conseguir | desafio | movimento | pecas (forma x y z largura altura fundo cor)
## desafio: indice de COMO. movimento: 0 parado, 1 foge, 2 flutua, 3 atravessa, 4 anda
const OVOS: Array[String] = [
	"Caramelo|Au au!|Ele abanou o rabo e te adotou.|3|1|b 0 .4 0 .4 .4 .9 c47f2a;b 0 .75 .5 .35 .35 .35 c47f2a;b 0 .7 -.55 .1 .4 .1 c47f2a",
	"Saci|Kkk, tenta me pegar!|O gorro caiu: agora ele te deve um desejo.|3|1|c 0 .6 0 .2 1 .2 3a2418;s 0 1.3 0 .4 .4 .4 3a2418;c 0 1.6 0 .3 .4 .3 d01010",
	"Curupira|Quem mexe na mata se perde...|Pegadas ao contrário somem no mato.|2|2|c 0 .6 0 .4 .9 .4 2e7d32;s 0 1.25 0 .4 .4 .4 a0522d;s 0 1.55 0 .45 .35 .45 ff5a00",
	"Boitatá|Um fogo serpenteia no escuro.|A cobra de fogo abriu caminho.|1|2|s 0 1 0 .8 .8 .8 ff8800;s 0 .9 -.9 .6 .6 .6 ff5500;s 0 .8 -1.6 .4 .4 .4 ff2200",
	"Cuca|Nana neném...|Você não dormiu. Ela desistiu.|1|0|b 0 .8 0 .7 1.4 .5 2f6b2f;b 0 1.7 .2 .4 .4 .8 4c9a3a;s 0 2 0 .6 .5 .6 e8d44a",
	"Mula sem cabeça|Cloc, cloc, cloc...|A buzina quebrou o encanto!|1|3|b 0 1 0 .6 .7 1.6 4a2c1a;c -.2 .35 .5 .15 .7 .15 222222;c .2 .35 -.5 .15 .7 .15 222222;s 0 1.7 .8 .6 .7 .6 ff6a00",
	"Iara|Uma voz canta na beira da estrada.|Você resistiu ao canto.|0|0|b 0 .4 0 .5 .8 .5 1fa58a;s 0 1.1 0 .4 .4 .4 d9a066;b 0 .9 -.2 .5 .8 .15 14100c",
	"Lobisomem|Auuuuu!|Era só o vizinho sem fazer a barba.|1|1|b 0 1 0 .7 1.2 .5 555555;s 0 1.85 0 .5 .5 .5 6b6b6b;b 0 1.8 .3 .2 .2 .3 333333",
	"Capivara|Ela atravessa sem pressa nenhuma.|Capivara não liga para nada.|2|3|b 0 .5 0 .6 .6 1.1 8a5a2b;b 0 .75 .7 .4 .4 .5 8a5a2b",
	"Jegue empacado|Ió! Daqui não saio.|Com jeitinho ele saiu.|3|0|b 0 .9 0 .5 .6 1.2 8d8d8d;b 0 1.4 .7 .3 .5 .4 8d8d8d;b .1 1.85 .7 .08 .4 .08 555555;b -.1 1.85 .7 .08 .4 .08 555555",
	"Carro da pamonha|Olha a pamonha!|Pamonha comprada. Ainda quente!|2|4|b 0 .9 0 1.7 1.2 3.4 f2d832;c 0 1.8 .8 .7 .5 .7 cccccc",
	"Carro do ovo|Trinta ovos, dez reais!|Levou a cartela sem quebrar nenhum.|1|4|b 0 .8 0 1.7 1 3.2 eeeeee;s 0 1.8 -.5 .8 1 .8 fff3d0",
	"Fusca azul|Fusca azul!|Sem revidar.|0|4|b 0 .6 0 1.6 .7 3 1a4fd0;s 0 1 -.1 1.5 1 1.9 1a4fd0",
	"ET de Varginha|Bip... carona?|Ele agradeceu e sumiu.|2|2|c 0 .5 0 .35 .8 .35 6a994e;s 0 1.2 0 .7 .6 .6 7cb35a;s .15 1.25 .28 .15 .2 .1 aa0000;s -.15 1.25 .28 .15 .2 .1 aa0000",
	"Chinelo virado|Cuidado com a mãe!|Desvirado. Todo mundo salvo.|3|0|b 0 .08 0 .5 .12 1.1 1e90ff;b 0 .18 .2 .4 .08 .08 ffffff",
	"Filtro de barro|Bateu uma sede...|Água geladinha sem geladeira.|3|0|c 0 .4 0 .7 .7 .7 a9502a;c 0 1 0 .6 .5 .6 b85c30;c 0 1.3 0 .3 .15 .3 8b3a1a",
	"Orelhão tocando|Trim! Trim!|Era engano: queriam falar com o Zé.|3|0|c 0 1 0 .12 2 .12 888888;s 0 2.1 0 1 1.1 1 ff7a00",
	"Vendedor de picolé|Picolé! Caseiro!|Saiu um de cajá, no capricho.|2|4|b 0 .7 0 .8 .8 1 ffffff;c .8 .9 0 .35 1.4 .35 2266cc;s .8 1.8 0 .35 .35 .35 c68642",
	"Fogueira de São João|Olha a cobra!|É mentira!|0|0|c 0 .15 0 1.2 .3 1.2 5a3310;s 0 .7 0 .8 1.1 .8 ff7b00;s 0 1.3 0 .4 .6 .4 ffd000",
	"Bumba meu boi|O boi quer brincar.|O boi levantou e dançou!|1|2|b 0 .9 0 .9 1 1.6 111111;b 0 1.5 .9 .6 .5 .5 111111;c .4 1.9 .9 .1 .5 .1 eeeeee;c -.4 1.9 .9 .1 .5 .1 eeeeee;b 0 1.45 0 .95 .1 1.6 d4202a",
	"Bode na parada|Béee! Cadê o ônibus?|O ônibus não veio. Normal.|2|0|b 0 .6 0 .4 .5 .9 dddddd;b 0 1 .5 .3 .3 .35 dddddd;c 1 1.2 0 .1 2.4 .1 777777;b 1 2.4 0 .8 .5 .08 1565c0",
	"Galinha apressada|Có có có!|Por que atravessou? Ninguém sabe.|0|3|s 0 .4 0 .5 .5 .6 ffffff;s 0 .75 .25 .28 .28 .28 ffffff;b 0 .95 .25 .06 .15 .2 d00000",
	"Cadeira na calçada|Senta aqui, meu filho.|Duas horas de fofoca depois...|3|0|b 0 .5 0 .6 .1 .6 ffffff;b 0 .95 -.3 .6 .8 .1 ffffff;b 0 .25 0 .5 .5 .5 dddddd",
	"Disco voador do sertão|Uma luz estranha paira...|Levaram só a rapadura.|1|2|c 0 3 0 3 .4 3 9e9e9e;s 0 3.3 0 1.4 .9 1.4 66ffcc",
]

var rede: Node
var _aviso: Label
var _tempo_aviso: float = 0.0
var _rodando: Dictionary = {}   # bloco:n -> dados do ovo no mapa
var _feitos: Dictionary = {}
var _relogio: float = 0.0
var _bar: Node3D
var _bebia: bool = false
var _copos: Dictionary = {}     # id -> {no, levanta, qual}
var _brinde: float = 0.0
var _procura_ms: int = 0
var _som := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_som.stream = Sons.criar("copo")
	add_child(_som)
	var camada := CanvasLayer.new()
	camada.layer = 21
	add_child(camada)
	_aviso = Tema.texto("", 22, Tema.LARANJA)
	camada.add_child(_aviso)
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_aviso.offset_top = 320.0
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _recado(texto: String) -> void:
	_aviso.text = texto
	_tempo_aviso = 5.0


func _process(delta: float) -> void:
	_tempo_aviso -= delta
	_brinde -= delta
	if _tempo_aviso <= 0.0:
		_aviso.text = ""
	if rede._carro == null or rede.gerador == null:
		return
	_ovos(delta)
	for id: int in _copos.keys():
		if not rede.jogadores.has(id):
			_copos[id].no.queue_free()
			_copos.erase(id)
	if not rede.ativo:
		return
	_relogio += delta
	if _relogio < 0.07:
		return
	_relogio = 0.0
	if rede.jogadores.size() > 1:
		var dirigindo: bool = rede._carro.get("_dirigindo") == true
		if dirigindo:
			_volante.rpc(float(rede._carro.get("_direcao_atual")))
		_enviar_bebida(dirigindo)


# ---------------- Volante dos amigos ----------------

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _volante(graus: float) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not rede._avatares.has(id):
		return
	var angulo: float = deg_to_rad(30.0 * clampf(graus / 32.0, -1.0, 1.0))
	var carro: Node3D = rede._avatares[id].carro
	for roda: Node in carro.find_children("DirecaoD*", "Node3D", true, false):
		(roda as Node3D).rotation.y = angulo


# ---------------- Beber junto ----------------

func _enviar_bebida(dirigindo: bool) -> void:
	# sentado no bar o boneco fica escondido sem estar no carro
	var sentado: bool = not dirigindo and not rede._jogador.visible
	# procura o bar no maximo 1 vez por segundo (o mundo e grande)
	if sentado and not is_instance_valid(_bar) and Time.get_ticks_msec() > _procura_ms:
		_procura_ms = Time.get_ticks_msec() + 1000
		for no: Node in get_tree().current_scene.find_children("*", "Node3D", true, false):
			if no.get_script() == Bar and no.get("_modo") == "balcao":
				_bar = no
	var copo: Variant = _bar.get("_copo") if sentado and is_instance_valid(_bar) else null
	if is_instance_valid(copo) and _bar.get("_modo") == "balcao":
		var levanta: float = _bar.get("_levanta")
		var onde: Vector3 = (copo as Node3D).global_position
		_bebida.rpc(int(_bar.get("_escolhida")), levanta, onde)
		_bebia = true
		if levanta > 0.6 and _brinde <= 0.0:
			for c: Dictionary in _copos.values():
				if c.levanta > 0.6 and c.no.global_position.distance_to(onde) < 4.0:
					_tim_tim.rpc(rede.eu_nome)
					break
	else:
		if _bebia:
			_bebida.rpc(-1, 0.0, Vector3.ZERO)
			_bebia = false
		if not sentado:
			_bar = null


@rpc("any_peer", "call_remote", "reliable")
func _bebida(qual: int, levanta: float, onde: Vector3) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if qual < 0 or qual >= Bar.BEBIDAS.size():
		if _copos.has(id):
			_copos[id].no.queue_free()
			_copos.erase(id)
		return
	if not _copos.has(id):
		var no := MeshInstance3D.new()
		var malha := CylinderMesh.new()
		malha.top_radius = 0.065
		malha.bottom_radius = 0.055
		malha.height = 0.22
		no.mesh = malha
		no.material_override = StandardMaterial3D.new()
		add_child(no)
		_copos[id] = {"no": no, "levanta": 0.0}
	var c: Dictionary = _copos[id]
	c.levanta = levanta
	c.no.global_position = onde + Vector3.UP * 0.1
	(c.no.material_override as StandardMaterial3D).albedo_color = Bar.BEBIDAS[qual][1]


@rpc("any_peer", "call_local", "reliable")
func _tim_tim(nome: String) -> void:
	_brinde = 4.0
	_som.play()
	_recado("Tim-tim! %s puxou o brinde. Saúde!" % nome)


# ---------------- Easter eggs ----------------

## Mesmo sorteio em todos os PCs no mesmo dia; muda a cada dia.
func _criar(bloco: int, n: int) -> Dictionary:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash("%s:%d:%d" % [Time.get_date_string_from_system(), bloco, n])
	var d: PackedStringArray = OVOS[sorte.randi_range(0, OVOS.size() - 1)].split("|")
	var z: float = bloco * METROS_BLOCO + sorte.randf_range(150.0, METROS_BLOCO - 150.0)
	if rede.gerador._cidade.eh_cidade(int(floor(z / 40.0))):
		z += 400.0  # nao nasce dentro de predio
	var lado: float = 8.5 if sorte.randf() < 0.5 else -8.5
	var no := Node3D.new()
	add_child(no)
	no.global_position = Vector3(rede.gerador._x_estrada(z) + lado, 0.0, z)
	for peca: String in d[5].split(";"):
		var p: PackedStringArray = peca.split(" ")
		var tam := Vector3(float(p[4]), float(p[5]), float(p[6]))
		var malha: PrimitiveMesh
		if p[0] == "b":
			var caixa := BoxMesh.new()
			caixa.size = tam
			malha = caixa
		elif p[0] == "s":
			var bola := SphereMesh.new()
			bola.radius = 0.5
			bola.height = 1.0
			malha = bola
		else:
			var tubo := CylinderMesh.new()
			tubo.top_radius = 0.5
			tubo.bottom_radius = 0.5
			tubo.height = 1.0
			malha = tubo
		var m := MeshInstance3D.new()
		var tinta := StandardMaterial3D.new()
		tinta.albedo_color = Color.html(p[7])
		m.mesh = malha
		m.material_override = tinta
		m.position = Vector3(float(p[1]), float(p[2]), float(p[3]))
		if p[0] != "b":
			m.scale = tam
		no.add_child(m)
	return {"no": no, "d": d, "z": z, "lado": lado, "t": 0.0, "parado": 0.0, "avisou": false}


func _ovos(delta: float) -> void:
	var dirigindo: bool = rede._carro.get("_dirigindo") == true
	var eu: Vector3 = (rede._carro if dirigindo else rede._jogador).global_position
	var atual: int = int(floor(eu.z / METROS_BLOCO))
	for bloco: int in [atual, atual + 1]:
		for n: int in range(OVOS_POR_BLOCO):
			var chave: String = "%d:%d" % [bloco, n]
			if not _rodando.has(chave) and not _feitos.has(chave):
				_rodando[chave] = _criar(bloco, n)
	for chave: String in _rodando.keys():
		var o: Dictionary = _rodando[chave]
		var no: Node3D = o.no
		var d: PackedStringArray = o.d
		var longe: float = Vector2(no.global_position.x - eu.x, no.global_position.z - eu.z).length()
		if longe > METROS_BLOCO * 1.5:
			no.queue_free()
			_rodando.erase(chave)
			continue
		if longe > 150.0:
			continue
		o.t += delta
		var desafio: int = int(d[3])
		match int(d[4]):
			1:  # foge devagar, da para alcancar
				if longe < 10.0 and longe > 2.0 and o.t < 12.0:
					o.z += delta * 2.0 * signf(no.global_position.z - eu.z)
			2:
				no.position.y = 0.5 + sin(o.t * 2.0) * 0.4
				no.rotate_y(delta)
			3:
				o.lado = sin(o.t * 0.25) * 9.0
			4:
				if longe > 12.0:
					o.z += delta * 3.0
		no.global_position.x = rede.gerador._x_estrada(o.z) + o.lado
		no.global_position.z = o.z
		if longe < 30.0 and not o.avisou:
			o.avisou = true
			_recado("%s\n%s  (%s)" % [d[0], d[1], COMO[desafio]])
		var parado: bool = dirigindo and longe < 11.0 and absf(float(rede._carro.get("_velocidade_atual"))) < 0.5
		o.parado = o.parado + delta if parado else 0.0
		var conseguiu: bool = false
		match desafio:
			0: conseguiu = longe < 9.0
			1: conseguiu = dirigindo and longe < 15.0 and Input.is_physical_key_pressed(KEY_F)
			2: conseguiu = o.parado > 2.0
			3: conseguiu = not dirigindo and longe < 3.5
		if conseguiu:
			_premiar(d[0], d[2], PREMIO[desafio])
			_feitos[chave] = true
			no.queue_free()
			_rodando.erase(chave)


func _premiar(nome: String, fala: String, valor: int) -> void:
	var album := ConfigFile.new()
	album.load("user://album.cfg")
	album.set_value("ovos", nome, int(album.get_value("ovos", nome, 0)) + 1)
	album.save("user://album.cfg")
	if rede.entregas != null:
		rede.entregas.dinheiro += valor
	_som.play()
	_recado("%s\n%s\n+ R$ %d  ·  Álbum: %d de %d" % [nome, fala, valor, album.get_section_keys("ovos").size(), OVOS.size()])
