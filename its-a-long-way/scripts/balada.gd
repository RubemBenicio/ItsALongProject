extends Node3D
## Balada dos gatos na beira da estrada: DJ, pista colorida e globo.

const Gato = preload("res://scripts/gato.gd")
const Batidas = preload("res://scripts/batidas.gd")
const Montar = preload("res://scripts/montar.gd")
const Texturas = preload("res://scripts/texturas.gd")
const Fontes = preload("res://scripts/fontes.gd")
const AFASTAMENTO: float = 19.0
const ALCANCE: float = 45.0
const CORES: Array[Color] = [Color(1.0, 0.55, 0.75), Color(0.45, 0.7, 1.0), Color(0.55, 0.95, 0.55),
	Color(1.0, 0.8, 0.3), Color(0.75, 0.55, 1.0), Color(1.0, 0.45, 0.35), Color(0.4, 0.9, 0.9)]

var _gatos: Array[Node3D] = []
var _pisos: Array[StandardMaterial3D] = []
var _globo: Node3D
var _luzes: Array[OmniLight3D] = []
var _som: AudioStreamPlayer3D
var _tempo: float = 0.0
var _passo: int = -1
var _radio_parado: bool = false
var _chegou: bool = false      # o jogador chegou de carro
var _pulsando: bool = false
var _batida: float = 0.0

## Um so material para os 8 farois: piscar e so mudar um numero nele.
static var _farol: StandardMaterial3D
## Carros parados na frente, de bico para a estrada. O meio fica livre.
const VAGAS: Array[float] = [-6.8, -4.3, 4.3, 6.8]
const BRILHO_PARADO: float = 0.4


static func tem(g: Node3D, i: int) -> bool:
	return i > 0 and posmod(i, 36) == 2 and not g._cidade.eh_cidade(i) and not g._tem_posto(i)


static func lugar(g: Node3D, i: int) -> Vector3:
	var z: float = i * 40.0 + 20.0
	return Vector3(g._x_estrada(z) - AFASTAMENTO, 0.0, z)


static func bloqueia(g: Node3D, x: float, z: float, raio: float) -> bool:
	var i: int = int(floor(z / 40.0))
	if not tem(g, i):
		return false
	var c: Vector3 = lugar(g, i)
	return absf(x - c.x) < 11.0 + raio and absf(z - c.z) < 10.0 + raio


static func criar(g: Node3D, chunk: Node3D, i: int) -> void:
	var b: Node3D = load("res://scripts/balada.gd").new()
	b.name = "Balada"
	chunk.add_child(b)
	b.global_position = lugar(g, i)


## A frente da balada (+X local) olha para a estrada.
func _ready() -> void:
	var m := Montar.new()
	var parede: Material = Texturas.material(Color(0.22, 0.09, 0.27), "tijolo", 0.7)
	var preto: Material = Texturas.material(Color(0.05, 0.04, 0.07))
	var metal: Material = Texturas.material(Color(0.5, 0.52, 0.58))
	m.caixa(preto, Vector3(0, 0.06, 0), Vector3(11.0, 0.12, 12.0))
	m.caixa(parede, Vector3(-5.4, 2.2, 0), Vector3(0.3, 4.4, 12.0))
	for z: float in [-5.85, 5.85]:
		m.caixa(parede, Vector3(-1.4, 2.2, z), Vector3(8.0, 4.4, 0.3))
	m.caixa(preto, Vector3(-3.0, 4.5, 0), Vector3(5.1, 0.18, 12.0))
	for z: float in [-5.6, 5.6]:
		m.caixa(metal, Vector3(5.2, 2.0, z), Vector3(0.18, 4.0, 0.18))
	m.caixa(metal, Vector3(5.2, 4.05, 0), Vector3(0.18, 0.18, 11.4))
	# cabine do DJ e caixas de som
	m.caixa(Texturas.material(Color(0.62, 0.24, 0.42)), Vector3(-3.6, 0.55, 0), Vector3(1.0, 0.95, 2.8))
	m.caixa(metal, Vector3(-3.6, 1.06, 0), Vector3(1.05, 0.08, 2.9))
	for z: float in [-0.75, 0.75]:
		m.cilindro(preto, Vector3(-3.6, 1.13, z), 0.38, 0.06)
	for z: float in [-4.6, 4.6]:
		m.caixa(preto, Vector3(-4.4, 1.35, z), Vector3(1.0, 2.5, 1.5))
		for y: float in [0.85, 1.9]:
			m.cilindro(metal, Vector3(-3.87, y, z), 0.5, 0.06, Basis(Vector3.BACK, PI * 0.5))
	var predio := MeshInstance3D.new()
	predio.mesh = m.pronta()
	predio.visibility_range_end = 170.0
	add_child(predio)
	_piso()
	_estacionados()
	_parede_solida(Vector3(-5.4, 2.2, 0), Vector3(0.3, 4.4, 12.0))
	_parede_solida(Vector3(-1.4, 2.2, -5.85), Vector3(8.0, 4.4, 0.3))
	_parede_solida(Vector3(-1.4, 2.2, 5.85), Vector3(8.0, 4.4, 0.3))
	_parede_solida(Vector3(-3.6, 0.55, 0), Vector3(1.0, 1.1, 2.8))
	var letreiro := Label3D.new()
	letreiro.text = "BALADA DOS GATOS"
	letreiro.font = Fontes.TITULO
	letreiro.font_size = 120
	letreiro.pixel_size = 0.0062
	letreiro.modulate = Color(1.0, 0.62, 0.9)
	letreiro.outline_size = 30
	letreiro.outline_modulate = Color(0.19, 0.08, 0.22)
	letreiro.position = Vector3(5.35, 4.7, 0)
	letreiro.rotation.y = PI * 0.5
	add_child(letreiro)
	_globo = MeshInstance3D.new()
	var bola := SphereMesh.new()
	bola.radius = 0.45
	bola.height = 0.9
	bola.radial_segments = 14
	bola.rings = 8
	var espelho := StandardMaterial3D.new()
	espelho.albedo_color = Color(0.85, 0.9, 1.0)
	espelho.metallic = 0.9
	espelho.roughness = 0.15
	espelho.emission_enabled = true
	espelho.emission = Color(0.25, 0.28, 0.35)
	(_globo as MeshInstance3D).mesh = bola
	(_globo as MeshInstance3D).material_override = espelho
	(_globo as MeshInstance3D).set_surface_override_material(0, espelho)
	_globo.position = Vector3(0.6, 3.9, 0)
	add_child(_globo)
	for i: int in range(2):
		var luz := OmniLight3D.new()
		luz.omni_range = 8.0
		luz.light_energy = 2.0
		luz.shadow_enabled = false
		luz.position = Vector3(0.5, 3.2, -2.8 + i * 5.6)
		luz.visible = false
		add_child(luz)
		_luzes.append(luz)
	_criar_gatos()
	_som = AudioStreamPlayer3D.new()
	_som.stream = Batidas.som("balada" if ResourceLoader.exists("res://musicas/dancas/balada.mp3") else "coxa", 128.0)
	_som.unit_size = 9.0
	_som.max_distance = 55.0
	_som.position = Vector3(-3.6, 2.0, 0)
	add_child(_som)


func _piso() -> void:
	for i: int in range(3):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pisos.append(mat)
	var telha := BoxMesh.new()
	telha.size = Vector3(1.25, 0.04, 1.25)
	for x: int in range(5):
		for z: int in range(7):
			var peca := MeshInstance3D.new()
			peca.mesh = telha
			peca.material_override = _pisos[(x + z * 2) % 3]
			peca.position = Vector3(-2.0 + x * 1.3, 0.14, -3.9 + z * 1.3)
			peca.visibility_range_end = 90.0
			peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(peca)
	_colorir(0)


func _colorir(passo: int) -> void:
	for i: int in range(_pisos.size()):
		_pisos[i].albedo_color = CORES[(passo + i * 2) % CORES.size()].darkened(0.35)


func _criar_gatos() -> void:
	var lugares: Array = [Vector3(-4.45, 0.12, 0), Vector3(-0.6, 0.16, -3.0), Vector3(-0.4, 0.16, 0.0),
		Vector3(-0.6, 0.16, 3.0), Vector3(1.4, 0.16, -1.6), Vector3(1.4, 0.16, 1.6), Vector3(3.0, 0.16, -3.2), Vector3(3.0, 0.16, 3.2)]
	var dancas: Array[String] = ["", "coxa", "jamal", "samba", "bh", "forro", "frevo", "jamal"]
	for i: int in range(lugares.size()):
		var g: Node3D = Gato.new()
		g.dj = i == 0
		g.cor = CORES[i % CORES.size()].lightened(0.25)
		g.danca = dancas[i]
		g.atraso = i * 0.5
		g.position = lugares[i]
		if g.dj:
			g.position.y = 0.45
		g.rotation.y = PI * 0.5  # de frente para a estrada
		g.scale = Vector3.ONE * (0.95 if g.dj else 0.8)
		add_child(g)
		_gatos.append(g)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var distancia: float = camera.global_position.distance_to(global_position)
	var perto: bool = distancia < ALCANCE
	for luz: OmniLight3D in _luzes:
		luz.visible = perto
	_radio(distancia < 16.0)
	if not perto:
		_chegou = false
		_apagar_farois()
		_som.stop()
		return
	_pulsar(delta, distancia)
	if not _som.playing:
		_som.play()
	_tempo += delta
	_globo.rotation.y += delta * 1.2
	var passo: int = int(_tempo * 128.0 / 60.0)
	if passo != _passo:
		_passo = passo
		_colorir(passo)
		for i: int in range(_luzes.size()):
			_luzes[i].light_color = CORES[(passo + i * 3) % CORES.size()]
	for g: Node3D in _gatos:
		g.dancar(delta)


## Na porta da balada o radio do carro da lugar ao som do DJ.
func _radio(entrou: bool) -> void:
	if entrou == _radio_parado:
		return
	var radio: Node = get_tree().current_scene.get_node_or_null("Musica")
	if radio == null:
		return
	_radio_parado = entrou
	radio.call("abafar", entrou)


func _exit_tree() -> void:
	_radio(false)
	_apagar_farois()


## Quatro carrinhos de caixa numa malha so (sem sombra e sem luz).
func _estacionados() -> void:
	if _farol == null:
		_farol = StandardMaterial3D.new()
		_farol.albedo_color = Color(1.0, 0.95, 0.75)
		_farol.emission_enabled = true
		_farol.emission = Color(1.0, 0.86, 0.5)
		_farol.emission_energy_multiplier = BRILHO_PARADO
	var m := Montar.new()
	var vidro: Material = Texturas.material(Color(0.08, 0.1, 0.16))
	var pneu: Material = Texturas.material(Color(0.04, 0.04, 0.045))
	var lanterna: Material = Texturas.material(Color(0.6, 0.04, 0.04))
	var tintas: Array[Material] = [Texturas.material(Color(0.75, 0.12, 0.1)), Texturas.material(Color(0.12, 0.3, 0.75))]
	for i: int in range(VAGAS.size()):
		var z: float = VAGAS[i]
		var tinta: Material = tintas[i % 2]
		m.caixa(tinta, Vector3(8.7, 0.64, z), Vector3(3.7, 0.55, 1.7))
		m.caixa(vidro, Vector3(8.4, 1.14, z), Vector3(1.9, 0.45, 1.55))
		m.caixa(tinta, Vector3(8.4, 1.4, z), Vector3(1.7, 0.08, 1.6))
		for x: float in [7.55, 9.85]:
			for lado: float in [-0.8, 0.8]:
				m.cilindro(pneu, Vector3(x, 0.32, z + lado), 0.32, 0.22, Basis(Vector3.RIGHT, PI * 0.5))
		for lado: float in [-0.55, 0.55]:
			m.caixa(_farol, Vector3(10.57, 0.7, z + lado), Vector3(0.06, 0.16, 0.34))
			m.caixa(lanterna, Vector3(6.83, 0.7, z + lado), Vector3(0.06, 0.14, 0.3))
		_parede_solida(Vector3(8.7, 0.75, z), Vector3(3.7, 1.3, 1.7))
	var carros := MeshInstance3D.new()
	carros.mesh = m.pronta()
	carros.visibility_range_end = 90.0
	carros.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(carros)


## Farois no ritmo da estacao do radio: so depois de o jogador chegar de carro,
## de tardinha ou de noite, com o radio ligado. So roda com a balada por perto.
func _pulsar(delta: float, distancia: float) -> void:
	if not _chegou and distancia < 24.0:
		var carro: Node = get_tree().get_first_node_in_group("carro")
		_chegou = carro != null and carro.get("_dirigindo") == true
	var radio: Node = get_tree().current_scene.get_node_or_null("Musica") if _chegou else null
	if radio == null or not radio.call("ligado") or not _de_tardinha():
		_apagar_farois()
		return
	_pulsando = true
	_batida = fposmod(_batida + delta * float(radio.call("bpm")) / 60.0, 1.0)
	_farol.emission_energy_multiplier = BRILHO_PARADO + 2.2 * pow(1.0 - _batida, 2.0)


func _de_tardinha() -> bool:
	var clima: Node = get_tree().current_scene.get_node_or_null("Clima")
	return clima == null or str(clima.get("atual")) in ["Por do sol", "Noite"]


## Volta ao brilho fraco uma vez so e para de mexer no material.
func _apagar_farois() -> void:
	if _pulsando:
		_pulsando = false
		_farol.emission_energy_multiplier = BRILHO_PARADO


func _parede_solida(pos: Vector3, tam: Vector3) -> void:
	var corpo := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	colisao.shape = forma
	corpo.position = pos
	corpo.add_child(colisao)
	add_child(corpo)
