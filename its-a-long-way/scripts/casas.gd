extends RefCounted
## Casas de sitio na beira da estrada, com reboco, telha e caixa d'agua.

const Colisao = preload("res://scripts/colisao.gd")
const Montar = preload("res://scripts/montar.gd")
const Texturas = preload("res://scripts/texturas.gd")
const Festa = preload("res://scripts/aventuras/festa_area.gd")
const AFASTAMENTO: float = 19.0
const PAREDES: Array[Color] = [Color(0.95, 0.75, 0.35), Color(0.45, 0.72, 0.85), Color(0.92, 0.55, 0.50), Color(0.93, 0.91, 0.82)]

static var _malhas: Dictionary = {}


static func tem(g: Node3D, i: int) -> bool:
	return i > 1 and posmod(i, 3) == 1 and not Festa.no_chunk(g._cidade, i) and not g._cidade.eh_cidade(i) and not g._tem_posto(i)


static func lugar(g: Node3D, i: int) -> Vector3:
	var z: float = i * 40.0 + 20.0
	var lado: float = 1.0 if posmod(i * 7, 5) < 2 else -1.0
	return Vector3(g._x_estrada(z) + lado * AFASTAMENTO, 0.0, z)


## A vegetacao nao nasce onde ha casa (inclui o quintal na frente).
static func bloqueia(g: Node3D, x: float, z: float, raio: float) -> bool:
	var i: int = int(floor(z / 40.0))
	if Festa.no_chunk(g._cidade, i) and x > g._x_estrada(z) + 7.0 and x < g._x_estrada(z) + 27.0 + raio:
		return true  # terreiro da festa
	if not tem(g, i):
		return false
	var c: Vector3 = lugar(g, i)
	return absf(x - c.x) < 8.0 + raio and absf(z - c.z) < 8.0 + raio


static func criar(g: Node3D, chunk: Node3D, i: int) -> void:
	var onde: Vector3 = lugar(g, i)
	var casa := StaticBody3D.new()
	casa.name = "Casa"
	chunk.add_child(casa)
	casa.global_position = onde
	# a frente da casa (+X) olha para a estrada
	casa.rotation.y = 0.0 if onde.x < g._x_estrada(onde.z) else PI
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(5.0, 3.0, 7.0)
	colisao.shape = forma
	colisao.position.y = 1.5
	casa.add_child(colisao)
	var peca := MeshInstance3D.new()
	peca.mesh = _malha(posmod(i, PAREDES.size()))
	peca.visibility_range_end = 150.0
	casa.add_child(peca)
	for z: float in [-3.4, -1.1, 1.1, 3.4]:  # colunas da varanda
		Colisao.coluna(casa, Vector3(4.25, 0.0, z), 0.18, 2.6)


static func _malha(cor: int) -> ArrayMesh:
	if _malhas.has(cor):
		return _malhas[cor]
	var m := Montar.new()
	var parede: Material = Texturas.material(PAREDES[cor], "reboco", 0.6)
	var telha: Material = Texturas.material(Color(0.75, 0.30, 0.17), "telha", 0.8)
	var madeira: Material = Texturas.material(Color(0.36, 0.20, 0.10))
	var vidro: Material = Texturas.material(Color(0.12, 0.20, 0.30))
	var branco: Material = Texturas.material(Color(0.95, 0.95, 0.92))
	m.caixa(Texturas.material(Color(0.62, 0.3, 0.2), "tijolo", 0.8), Vector3(0, 0.2, 0), Vector3(5.2, 0.4, 7.2))
	m.caixa(parede, Vector3(0, 1.7, 0), Vector3(5.0, 2.8, 7.0))
	# telhado de duas aguas e os oitoes
	for s: float in [-1.0, 1.0]:
		m.caixa(telha, Vector3(s * 1.45, 3.75, 0), Vector3(3.3, 0.14, 7.8), Basis(Vector3.BACK, -s * 0.46))
	for z: float in [-3.45, 3.45]:
		var oitao := PrismMesh.new()
		oitao.size = Vector3(5.0, 1.25, 0.1)
		m.forma(oitao, parede, Transform3D(Basis.IDENTITY, Vector3(0, 3.72, z)))
	# varanda
	m.caixa(telha, Vector3(3.4, 2.75, 0), Vector3(2.0, 0.1, 7.4), Basis(Vector3.BACK, -0.16))
	for z: float in [-3.4, -1.1, 1.1, 3.4]:
		m.caixa(branco, Vector3(4.25, 1.3, z), Vector3(0.16, 2.6, 0.16))
	m.caixa(Texturas.material(Color(0.6, 0.55, 0.5), "reboco"), Vector3(3.4, 0.1, 0), Vector3(2.0, 0.2, 7.2))
	m.caixa(madeira, Vector3(2.52, 1.45, 0), Vector3(0.08, 2.1, 1.1))
	for z: float in [-2.2, 2.2]:
		m.caixa(madeira, Vector3(2.52, 1.7, z), Vector3(0.06, 1.25, 1.45))
		m.caixa(vidro, Vector3(2.56, 1.7, z), Vector3(0.04, 1.05, 1.25))
		m.caixa(madeira, Vector3(2.59, 1.7, z), Vector3(0.02, 1.05, 0.07))
	# caixa d'agua
	m.caixa(branco, Vector3(-3.6, 1.9, 2.4), Vector3(0.2, 3.8, 0.2))
	m.cilindro(Texturas.material(Color(0.18, 0.4, 0.8)), Vector3(-3.6, 4.3, 2.4), 0.75, 1.0)
	_malhas[cor] = m.pronta()
	return _malhas[cor]
