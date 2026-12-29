extends Node3D
## Carros feitos de formas simples (frente = +Z, como os outros modelos).
## Saveiro com paredao, Fusca e Kombi. O paredao pulsa com o som do jogo.

const Montar = preload("res://scripts/montar.gd")
const Texturas = preload("res://scripts/texturas.gd")

@export_enum("saveiro", "fusca", "kombi") var tipo: String = "saveiro"

var _cones: Array[Node3D] = []
var _led: StandardMaterial3D
var _nivel: float = 0.0


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_SCENE_INSTANTIATED:
		set_meta("junto", true)
		_montar()


func _tinta(cor: Color, liso: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.25 if liso else 0.9
	m.metallic = 0.3 if liso else 0.0
	return m


func _montar() -> void:
	var m := Montar.new()
	var preto: Material = _tinta(Color(0.03, 0.03, 0.035), false)
	var vidro: Material = _tinta(Color(0.08, 0.14, 0.2))
	var cromo: Material = _tinta(Color(0.75, 0.76, 0.78))
	var farol: Material = _tinta(Color(1.0, 0.95, 0.75))
	var freio: Material = _tinta(Color(0.8, 0.05, 0.03))
	var eixos: Array = [1.35, -1.35]
	match tipo:
		"saveiro":
			var cor: Material = _tinta(Color(0.75, 0.04, 0.05))
			m.caixa(cor, Vector3(0, 0.68, 0), Vector3(1.72, 0.45, 4.3))      # base
			m.caixa(cor, Vector3(0, 0.96, 1.55), Vector3(1.66, 0.14, 1.2), Basis(Vector3.RIGHT, 0.06))
			m.caixa(vidro, Vector3(0, 1.22, 0.25), Vector3(1.55, 0.55, 1.15))  # cabine
			m.caixa(cor, Vector3(0, 1.55, 0.15), Vector3(1.6, 0.1, 1.05))
			m.caixa(vidro, Vector3(0, 1.22, 0.92), Vector3(1.5, 0.66, 0.06), Basis(Vector3.RIGHT, -0.6))
			for x: float in [-0.77, 0.77]:
				m.caixa(cor, Vector3(x, 1.22, -0.32), Vector3(0.09, 0.62, 0.12))
				m.caixa(cor, Vector3(x, 1.22, 0.28), Vector3(0.09, 0.62, 0.08))
				m.caixa(cor, Vector3(x * 1.05, 1.0, -1.4), Vector3(0.1, 0.22, 1.5))  # cacamba
			m.caixa(cor, Vector3(0, 1.0, -2.12), Vector3(1.72, 0.22, 0.08))
			_paredao(m, preto, cromo)
		"fusca":
			var cor: Material = _tinta(Color(0.08, 0.3, 0.75))
			eixos = [1.2, -1.15]
			m.caixa(cor, Vector3(0, 0.65, 0), Vector3(1.5, 0.45, 3.5))
			for dados: Array in [[Vector3(0, 0.82, 1.15), Vector3(1.3, 0.7, 1.7)], [Vector3(0, 0.88, -1.0), Vector3(1.45, 0.9, 1.8)],
					[Vector3(0, 1.15, -0.1), Vector3(1.4, 1.05, 2.0)]]:
				var bola := SphereMesh.new()
				bola.radius = 0.5
				bola.height = 1.0
				bola.radial_segments = 20
				bola.rings = 10
				m.forma(bola, cor, Transform3D(Basis.from_scale(dados[1]), dados[0]))
			m.caixa(vidro, Vector3(0, 1.32, -0.05), Vector3(1.32, 0.34, 1.15))
			m.caixa(cor, Vector3(0, 1.55, -0.1), Vector3(1.15, 0.1, 1.0))
			for x: float in [-0.74, 0.74]:
				for z: float in eixos:
					m.cilindro(cor, Vector3(x, 0.55, z), 0.46, 0.34, Basis(Vector3.BACK, PI * 0.5))
		"kombi":
			var cor: Material = _tinta(Color(0.1, 0.55, 0.5))
			var creme: Material = _tinta(Color(0.93, 0.9, 0.78))
			m.caixa(cor, Vector3(0, 0.85, 0), Vector3(1.75, 0.85, 4.1))
			m.caixa(vidro, Vector3(0, 1.55, 0), Vector3(1.68, 0.55, 3.95))
			m.caixa(creme, Vector3(0, 1.98, 0), Vector3(1.75, 0.32, 4.1))
			for x: float in [-0.84, 0.84]:
				for z: float in [-1.95, -0.65, 0.65, 1.95]:
					m.caixa(creme, Vector3(x, 1.55, z), Vector3(0.09, 0.56, 0.12))
			m.caixa(creme, Vector3(0, 1.0, 2.06), Vector3(0.9, 0.45, 0.04))
	var comprimento: float = 1.78 if tipo == "fusca" else 2.17
	for x: float in [-0.55, 0.55]:
		m.cilindro(farol, Vector3(x, 0.72, comprimento), 0.13, 0.08, Basis(Vector3.RIGHT, PI * 0.5))
		m.caixa(freio, Vector3(x * 1.2, 0.78, -comprimento), Vector3(0.22, 0.16, 0.06))
	for z: float in [-comprimento - 0.03, comprimento + 0.03]:
		m.caixa(cromo if tipo == "fusca" else preto, Vector3(0, 0.5, z), Vector3(1.65, 0.16, 0.12))
	var lataria := MeshInstance3D.new()
	lataria.name = "Lataria"
	lataria.mesh = m.pronta()
	add_child(lataria)
	var roda := Montar.new()
	var deitado := Basis(Vector3.BACK, PI * 0.5)
	roda.cilindro(preto, Vector3.ZERO, 0.33, 0.24, deitado)
	roda.cilindro(cromo, Vector3.ZERO, 0.19, 0.26, deitado)
	roda.caixa(preto, Vector3.ZERO, Vector3(0.27, 0.3, 0.05))  # para ver a roda girar
	var malha_roda: ArrayMesh = roda.pronta()
	var i: int = 0
	for x: float in [-0.79, 0.79]:
		for z: float in eixos:
			var no := MeshInstance3D.new()
			no.name = "roda_%d" % i
			no.mesh = malha_roda
			no.position = Vector3(x, 0.33, z)
			add_child(no)
			i += 1


func _paredao(m: RefCounted, preto: Material, cromo: Material) -> void:
	_led = StandardMaterial3D.new()
	_led.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.caixa(preto, Vector3(0, 1.55, -1.45), Vector3(1.62, 1.3, 0.55))
	m.caixa(_led, Vector3(0, 2.23, -1.73), Vector3(1.55, 0.05, 0.03))
	m.caixa(_led, Vector3(0, 0.93, -1.73), Vector3(1.55, 0.05, 0.03))
	var deitado := Basis(Vector3.RIGHT, PI * 0.5)
	var cone := Montar.new()
	cone.cilindro(_tinta(Color(0.16, 0.16, 0.18), false), Vector3.ZERO, 0.21, 0.07, deitado)
	cone.cilindro(cromo, Vector3(0, 0, -0.05), 0.07, 0.04, deitado)
	var malha_cone: ArrayMesh = cone.pronta()
	for x: float in [-0.52, 0.0, 0.52]:
		for y: float in [1.22, 1.68]:
			m.cilindro(cromo, Vector3(x, y, -1.73), 0.235, 0.03, deitado)
			var no := MeshInstance3D.new()
			no.name = "Falante"
			no.mesh = malha_cone
			no.position = Vector3(x, y, -1.75)
			add_child(no)
			_cones.append(no)
	for x: float in [-0.5, 0.0, 0.5]:  # cornetas em cima
		m.cilindro(cromo, Vector3(x, 2.05, -1.8), 0.14, 0.2, Basis(Vector3.RIGHT, -PI * 0.5), 0.05)


func _process(delta: float) -> void:
	if _cones.is_empty() or not is_visible_in_tree():
		return
	var db: float = AudioServer.get_bus_peak_volume_left_db(0, 0)
	_nivel = lerpf(_nivel, clampf((db + 40.0) / 40.0, 0.0, 1.0), minf(delta * 20.0, 1.0))
	for cone: Node3D in _cones:
		cone.scale = Vector3.ONE * (1.0 + _nivel * 0.16)
	_led.albedo_color = Color.from_hsv(fmod(Time.get_ticks_msec() * 0.0002, 1.0), 0.9, 0.35 + _nivel * 0.65)
