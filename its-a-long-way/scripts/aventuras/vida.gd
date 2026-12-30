extends "res://scripts/aventuras/modulo.gd"
## Lava-jato (sujeira), pet e festa de interior.

const Colisao = preload("res://scripts/colisao.gd")
const Festa = preload("res://scripts/aventuras/festa_area.gd")
const SUJA_METROS: float = 6000.0
const PET_METROS: float = 1800.0
## posicoes dentro do patio do posto (a estrada fica no lado -X)
const LAVAJATO := Vector3(-3.5, 0.1, 11.5)

var sujeira: float = 0.0
var _ultima := Vector3.ZERO
var _relogio: float = 0.0
var _barro: StandardMaterial3D
var _pintados: Array[MeshInstance3D] = []
var _pet_falta: float = PET_METROS
var _pet_quer: bool = false
var _latiu: bool = false
var _festas: Dictionary = {}    # indice da cidade -> Node3D
var _forro: AudioStreamWAV


func exportar() -> Dictionary:
	return {"sujeira": sujeira}


func importar(dados: Dictionary) -> void:
	sujeira = float(dados.get("sujeira", 0.0))
	_pet_quer = false
	_pet_falta = PET_METROS


func passo(delta: float) -> void:
	var andou: float = Vector2(base.carro.global_position.x - _ultima.x, base.carro.global_position.z - _ultima.z).length()
	_ultima = base.carro.global_position
	if andou < 5.0 and base.dirigindo():
		var chuva: bool = _clima() in ["Chuva", "Tempestade"]
		sujeira = clampf(sujeira + andou / SUJA_METROS * (3.0 if chuva else 1.0), 0.0, 1.0)
		if _nome_pet() != "" and not _pet_quer:
			_pet_falta -= andou
			if _pet_falta <= 0.0:
				_pet_quer = true
				_latiu = false
				base.avisar("Seu %s quer esticar as patas. Pare o carro." % _nome_pet())
	_relogio -= delta
	if _relogio <= 0.0:
		_relogio = 1.0
		_sujar()
		_construir_postos()
		_construir_festas()
	# o pet responde a buzina
	if _pet_quer and not _latiu and base.dirigindo() and Input.is_physical_key_pressed(KEY_F):
		_latiu = true
		base.avisar("Au au! (ele também quer passear)", 3.0)


func _clima() -> String:
	var no: Node = get_tree().current_scene.find_child("Clima", true, false)
	return str(no.get("atual")) if no != null else ""


var _cabine: Node


func _nome_pet() -> String:
	if _cabine == null:
		for no: Node in get_tree().root.find_children("*", "Node", true, false):
			var s: Script = no.get_script()
			if s != null and s.resource_path.ends_with("cabine.gd"):
				_cabine = no
				break
	if _cabine == null:
		return ""
	var nome: String = _cabine.PETS[int(_cabine.ajuste.pet)]
	return "" if nome == "nenhum" else nome


# ---------------- Sujeira no carro ----------------

func _sujar() -> void:
	if _barro == null:
		var ruido := FastNoiseLite.new()
		ruido.frequency = 0.03
		var rampa := Gradient.new()
		rampa.offsets = PackedFloat32Array([0.35, 0.75])
		rampa.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
		var textura := NoiseTexture2D.new()
		textura.width = 128
		textura.height = 128
		textura.seamless = true
		textura.noise = ruido
		textura.color_ramp = rampa
		_barro = StandardMaterial3D.new()
		_barro.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_barro.albedo_texture = textura
		_barro.uv1_triplanar = true
		_barro.uv1_scale = Vector3.ONE * 0.8
		_barro.roughness = 1.0
	_barro.albedo_color = Color(0.36, 0.23, 0.12, sujeira * 0.85)
	var usar: Material = _barro if sujeira > 0.2 else null
	for malha: MeshInstance3D in _pintados:
		if is_instance_valid(malha):
			malha.material_overlay = null
	_pintados.clear()
	if usar == null:
		return
	for no: Node in base.carro.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		if malha.is_visible_in_tree():
			malha.material_overlay = usar
			_pintados.append(malha)


# ---------------- Lava-jato no posto ----------------

func _construir_postos() -> void:
	for chunk: Node in base.gerador._chunks.values():
		var posto: Node = chunk.get_node_or_null("PostoCombustivel")
		if posto == null or posto.has_node("Parada"):
			continue
		var no := Node3D.new()
		no.name = "Parada"
		posto.add_child(no)
		# lava-jato
		for z: float in [-1.8, 1.8]:
			base.caixa(no, Color(0.1, 0.4, 0.8), LAVAJATO + Vector3(0, 1.5, z), Vector3(0.18, 3.0, 0.18))
		base.caixa(no, Color(0.1, 0.4, 0.8), LAVAJATO + Vector3(0, 3.0, 0), Vector3(0.18, 0.18, 3.8))
		base.placa(no, "LAVA-JATO  R$ 10", LAVAJATO + Vector3(0, 3.5, 0), Color(0.6, 0.9, 1.0), 0.004)
		base.juntar(no)
		Colisao.solido(no, 0.25, 2.8)
		base.npc(no, "Mecânico", "Deixo seu carro brilhando.", LAVAJATO + Vector3(1.6, 0, 1.8), -PI * 0.5)


## Ponto do posto mais proximo, em coordenadas do mundo.
func _no_posto(local: Vector3, raio: float) -> bool:
	var i: int = int(floor(base.eu().z / 40.0))
	for k: int in [i - 1, i, i + 1]:
		var chunk: Node = base.gerador._chunks.get(k)
		var posto: Node3D = chunk.get_node_or_null("PostoCombustivel") as Node3D if chunk != null else null
		if posto != null and posto.to_global(local).distance_to(base.eu()) < raio:
			return true
	return false


func _lavar() -> void:
	if not base.viagem.entregas.gastar(10):
		base.avisar("Lavar custa R$ 10.")
		return
	sujeira = 0.0
	_sujar()
	base.som("servir")
	base.avisar("Carro lavado, brilhando!")


func _passear() -> void:
	_pet_quer = false
	_pet_falta = PET_METROS
	base.ganhar(5)
	base.som("copo")
	base.avisar("Seu %s correu, cheirou tudo e achou R$ 5 no chão!" % _nome_pet())


func oferta() -> Dictionary:
	if base.viagem.entregas == null:
		return {}
	var quieto: bool = not base.dirigindo() or base.parado()
	if not quieto:
		return {}
	if sujeira > 0.1 and base.dirigindo() and _no_posto(LAVAJATO, 6.0):
		return {"texto": "lavar o carro (R$ 10)", "acao": _lavar}
	if _pet_quer and base.parado():
		return {"texto": "deixar o %s passear" % _nome_pet(), "acao": _passear}
	return {}


func status() -> String:
	if sujeira > 0.5:
		return "Carro sujo de barro (lava-jato no posto)"
	return ""


# ---------------- Festa de interior ----------------

func _z_festa(volta: int) -> float:
	var c: RefCounted = base.gerador._cidade
	return (c.PRIMEIRA + volta * c.PERIODO) * 40.0 - 40.0


func _construir_festas() -> void:
	var c: RefCounted = base.gerador._cidade
	var z: float = base.carro.global_position.z
	var volta: int = maxi(roundi((z / 40.0 - c.PRIMEIRA) / c.PERIODO), 0)
	var onde: float = _z_festa(volta)
	for k: int in _festas.keys():
		if k != volta or absf(onde - z) > 280.0:
			_festas[k].queue_free()
			_festas.erase(k)
	if absf(onde - z) <= 250.0 and not _festas.has(volta):
		_festas[volta] = _montar_festa(onde)


func _montar_festa(z: float) -> Node3D:
	var no := Node3D.new()
	no.position = base.ponto(z)
	add_child(no)
	var cores: Array[Color] = [Color(0.9, 0.15, 0.2), Color(1.0, 0.8, 0.1), Color(0.1, 0.55, 0.9), Color(0.15, 0.7, 0.3)]
	base.placa(no, "FESTA DE SÃO JOÃO", Vector3(8.0, 4.6, -12.0), Color(1.0, 0.75, 0.3), 0.008)
	# barracas
	for i: int in range(4):
		var p := Vector3(20.0, 0, -9.0 + i * 6.0)
		base.caixa(no, Color(0.55, 0.35, 0.15), p + Vector3(0, 0.55, 0), Vector3(1.2, 1.1, 2.8))
		base.caixa(no, cores[i], p + Vector3(0, 2.6, 0), Vector3(2.2, 0.25, 3.2))
		base.caixa(no, Color(0.3, 0.2, 0.1), p + Vector3(0.8, 1.3, 0), Vector3(0.12, 2.6, 0.12))
		base.placa(no, ["CANJICA", "MILHO", "QUENTÃO", "PESCARIA"][i], p + Vector3(-0.2, 3.0, 0), Color.WHITE, 0.003)
	# bandeirinhas
	for linha: float in [-10.0, 0.0, 10.0]:
		for i: int in range(24):
			base.caixa(no, cores[i % 4], Vector3(8.0 + i * 0.5, 3.7 - sin(i / 23.0 * PI) * 0.45, linha), Vector3(0.28, 0.34, 0.02))
		for x: float in [7.8, 19.8]:
			base.caixa(no, Color(0.3, 0.2, 0.1), Vector3(x, 1.95, linha), Vector3(0.12, 3.9, 0.12))
	# fogueira
	for i: int in range(3):
		var tora: MeshInstance3D = base.caixa(no, Color(0.3, 0.17, 0.07), Vector3(11.0, 0.3, 0), Vector3(1.4, 0.2, 0.2))
		tora.rotation.y = i * PI / 3.0
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.55, 0.15)
	luz.light_energy = 2.5
	luz.omni_range = 10.0
	luz.position = Vector3(11.0, 1.4, 0)
	no.add_child(luz)
	var fogo: MeshInstance3D = base.caixa(no, Color(1.0, 0.5, 0.05), Vector3(11.0, 0.85, 0), Vector3(0.45, 0.9, 0.45))
	fogo.rotation.y = PI * 0.25
	# povo dancando
	var povo: Array[String] = ["Forrozeiro", "Vaqueiro", "Prefeito", "Romeiro", "Pescador"]
	for i: int in range(povo.size()):
		var a: float = i * TAU / povo.size()
		base.npc(no, povo[i], "Bora dançar forró!", Vector3(14.0 + cos(a) * 2.6, 0.1, sin(a) * 2.6), -a - PI * 0.5, &"Dance")
	var musica := AudioStreamPlayer3D.new()
	if _forro == null:
		_forro = _criar_forro()
	musica.stream = _forro
	musica.unit_size = 9.0
	musica.max_distance = 80.0
	musica.position = Vector3(14.0, 2.0, 0)
	no.add_child(musica)
	musica.play.call_deferred()
	base.juntar(no)
	Colisao.solido(no)
	return no


## Xote curtinho feito por codigo: zabumba, triangulo e uma sanfona simples.
func _criar_forro() -> AudioStreamWAV:
	const TAXA: int = 22050
	const COMPASSO: float = 1.2
	var notas: Array[float] = [392.0, 440.0, 494.0, 440.0, 392.0, 330.0, 349.0, 392.0]
	var total: int = int(TAXA * COMPASSO * 4)
	var dados := PackedByteArray()
	dados.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in range(total):
		var t: float = float(i) / TAXA
		var na_batida: float = fmod(t, COMPASSO * 0.5)
		var v: float = sin(TAU * 75.0 * na_batida) * exp(-na_batida * 16.0) * 0.55
		var tri: float = fmod(t, COMPASSO * 0.125)
		v += rng.randf_range(-1.0, 1.0) * exp(-tri * 90.0) * 0.12
		var n: float = notas[int(t / (COMPASSO * 0.5)) % notas.size()]
		var fole: float = 0.6 + 0.4 * sin(PI * fmod(t, COMPASSO * 0.25) / (COMPASSO * 0.25))
		v += (sin(TAU * n * t) + sin(TAU * n * 2.0 * t) * 0.4 + sin(TAU * n * 1.26 * t) * 0.3) * 0.11 * fole
		dados.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_16_BITS
	som.mix_rate = TAXA
	som.data = dados
	som.loop_mode = AudioStreamWAV.LOOP_FORWARD
	som.loop_end = total
	return som
