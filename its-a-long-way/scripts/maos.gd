extends Node3D
## Maos moldadas em volta do aro: os dedos abracam o volante de verdade, na
## medida (raio e grossura) do volante de cada carro.
## No espaco de cada mao: X = para fora do volante, Y = ao longo do aro (para
## o lado do polegar), Z = para o motorista. A origem e o meio do tubo do aro.

const PELE := Color(0.60, 0.39, 0.28)
const UNHA := Color(0.72, 0.50, 0.44)
const MANGA := Color(0.12, 0.16, 0.30)
const LADOS: int = 8

var _maos: Array[MeshInstance3D] = []     # esquerda, direita
var _bracos: Array[MeshInstance3D] = []   # antebraco (pele)
var _mangas: Array[MeshInstance3D] = []
var _grossura: float = -1.0


func _ready() -> void:
	for i: int in 2:
		var mao := MeshInstance3D.new()
		_preparar(mao)
		_maos.append(mao)
		for destino: Array in [[_bracos, PELE, 0.025, 0.034], [_mangas, MANGA, 0.036, 0.047]]:
			var braco := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = destino[2]
			cone.bottom_radius = destino[3]
			cone.height = 1.0
			cone.radial_segments = 12
			cone.rings = 1
			braco.mesh = cone
			braco.material_override = _material(destino[1])
			_preparar(braco)
			(destino[0] as Array).append(braco)


func _preparar(no: MeshInstance3D) -> void:
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func _material(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.7
	return m


## olhos: camera olhando para a frente. centro/eixo: meio do aro e eixo do
## volante (aponta para o motorista). raio: raio ate o MEIO do tubo do aro.
func segurar(olhos: Transform3D, centro: Vector3, eixo: Vector3, raio: float,
		giro: float, grossura: float = 0.018) -> void:
	if _maos.is_empty():
		return
	if absf(grossura - _grossura) > 0.001:
		_grossura = grossura
		_maos[0].mesh = _modelar(grossura, true)
		_maos[1].mesh = _modelar(grossura, false)
	var lado: Vector3 = olhos.basis.y.cross(eixo).normalized()   # direita do motorista
	var cima: Vector3 = eixo.cross(lado).normalized()
	var limite: float = clampf(giro * 0.3, -0.4, 0.4)   # acompanham um pouco, sem cruzar
	for i: int in 2:
		var sinal: float = -1.0 if i == 0 else 1.0
		# 9h15 / 2h45: um pouco acima do meio do volante
		var a: float = (PI - 0.12 if i == 0 else 0.12) + limite
		var fora: Vector3 = lado * cos(a) + cima * sin(a)
		var polegar: Vector3 = (-lado * sin(a) + cima * cos(a)) * sinal
		var base := Basis(fora, polegar, eixo)
		# a mao esquerda e a direita sao espelho: (fora, polegar, eixo) troca o
		# sentido sozinho, por isso cada lado tem a sua malha
		var origem: Vector3 = centro + fora * raio
		_maos[i].global_transform = Transform3D(base, origem)
		var pulso: Vector3 = origem + base * _pulso(grossura)
		var cotovelo: Vector3 = olhos.origin + olhos.basis.x * 0.34 * sinal \
			- olhos.basis.y * 0.62 - olhos.basis.z * 0.10
		var meio: Vector3 = cotovelo.lerp(pulso, 0.55)
		_esticar(_bracos[i], meio, pulso)
		_esticar(_mangas[i], cotovelo, meio.lerp(pulso, 0.12))


func _esticar(no: MeshInstance3D, de: Vector3, ate: Vector3) -> void:
	var eixo: Vector3 = ate - de
	var comprimento: float = maxf(eixo.length(), 0.01)
	var gira := Quaternion(Vector3.UP, eixo / comprimento)
	no.global_transform = Transform3D(
		Basis(gira) * Basis.from_scale(Vector3(1.0, comprimento, 1.0)), (de + ate) * 0.5)


func _pulso(g: float) -> Vector3:
	return Vector3(g + 0.030, -0.052, g + 0.050)


## Ponto em volta do tubo: 90 graus = lado do motorista, 0 = lado de fora.
func _volta(graus: float, distancia: float, y: float) -> Vector3:
	var a: float = deg_to_rad(graus)
	return Vector3(cos(a) * distancia, y, sin(a) * distancia)


func _modelar(g: float, esquerda: bool) -> ArrayMesh:
	var pele := SurfaceTool.new()
	pele.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unhas := SurfaceTool.new()
	unhas.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Quatro dedos: saem do no (lado de fora), passam pela frente e fecham por dentro.
	# [altura no aro, raio do dedo, angulo final]
	var dedos: Array = [[0.028, 0.0100, -175.0], [0.008, 0.0105, -190.0],
		[-0.012, 0.0100, -180.0], [-0.030, 0.0088, -160.0]]
	var nos: Array[Vector3] = []
	for d: Array in dedos:
		var y: float = d[0]
		var r: float = d[1]
		var dist: float = g + r * 0.85
		var pontos: Array[Vector3] = []
		var raios: Array[float] = []
		for k: int in 13:
			var t: float = k / 12.0
			var graus: float = lerpf(35.0, float(d[2]), t)
			# leve inchaco nas juntas
			var junta: float = 1.0 + 0.10 * maxf(0.0, 1.0 - absf(t - 0.38) * 8.0) \
				+ 0.07 * maxf(0.0, 1.0 - absf(t - 0.70) * 8.0)
			pontos.append(_volta(graus, dist, y * lerpf(1.0, 0.94, t)))
			raios.append(r * lerpf(1.08, 0.80, t) * junta)
		_tubo(pele, pontos, raios)
		nos.append(pontos[0])

	# Palma: do pulso ate os nos dos dedos (achatada, larga nos dedos).
	var pulso: Vector3 = _pulso(g)
	var junto: Vector3 = _volta(48.0, g + 0.012, -0.002)
	var meio: Vector3 = pulso.lerp(junto, 0.5) + Vector3(0.008, 0.0, 0.006)
	_tubo(pele, [pulso, meio, junto] as Array[Vector3], [0.026, 0.027, 0.020] as Array[float])
	for i: int in 4:
		var de: Vector3 = pulso + Vector3(0.0, 0.012 - 0.008 * i, 0.0)
		var ate: Vector3 = nos[i]
		var curva: Vector3 = de.lerp(ate, 0.55) + Vector3(0.006, 0.0, 0.005)
		_tubo(pele, [de, curva, ate] as Array[Vector3], [0.017, 0.0145, 0.0115] as Array[float])

	# Polegar: apoiado na face do aro, subindo e abracando por dentro.
	var p: Array[Vector3] = [
		pulso + Vector3(-0.006, 0.020, -0.006),
		_volta(92.0, g + 0.015, -0.002),
		_volta(118.0, g + 0.011, 0.026),
		_volta(152.0, g + 0.008, 0.044),
		_volta(178.0, g + 0.007, 0.054),
	]
	_tubo(pele, p, [0.018, 0.0155, 0.0128, 0.0110, 0.0088] as Array[float])
	var fora: Vector3 = Vector3(p[4].x, 0.0, p[4].z).normalized()
	_tubo(unhas, [p[3].lerp(p[4], 0.35) + fora * 0.0062, p[4] + fora * 0.0045] as Array[Vector3],
		[0.0062, 0.0050] as Array[float])

	var malha: ArrayMesh = pele.commit()
	malha = unhas.commit(malha)
	malha.surface_set_material(0, _material(PELE))
	malha.surface_set_material(1, _material(UNHA))
	# Na mao esquerda o eixo X do no aponta ao contrario; o conjunto (fora,
	# polegar, motorista) e espelhado, entao o culling tem de ser invertido.
	if esquerda:
		for s: int in 2:
			(malha.surface_get_material(s) as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	return malha


## Tubo liso que passa pelos pontos, com pontas arredondadas.
func _tubo(st: SurfaceTool, pontos: Array[Vector3], raios: Array[float]) -> void:
	var p: Array[Vector3] = []
	var r: Array[float] = []
	var n: int = pontos.size()
	var d0: Vector3 = (pontos[1] - pontos[0]).normalized()
	var d1: Vector3 = (pontos[n - 1] - pontos[n - 2]).normalized()
	for k: Array in [[1.0, 0.05], [0.8, 0.6], [0.45, 0.9]]:   # calota do inicio
		p.append(pontos[0] - d0 * raios[0] * float(k[0]))
		r.append(raios[0] * float(k[1]))
	p.append_array(pontos)
	r.append_array(raios)
	for k: Array in [[0.45, 0.9], [0.8, 0.6], [1.0, 0.05]]:
		p.append(pontos[n - 1] + d1 * raios[n - 1] * float(k[0]))
		r.append(raios[n - 1] * float(k[1]))

	var aneis: Array = []
	var u := Vector3.ZERO
	for i: int in p.size():
		var direcao: Vector3 = (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		if i == 0:
			u = direcao.cross(Vector3.UP if absf(direcao.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			u = (u - direcao * u.dot(direcao)).normalized()
		var v: Vector3 = direcao.cross(u)
		var anel: Array = []
		for j: int in LADOS:
			var a: float = TAU * j / LADOS
			var normal: Vector3 = u * cos(a) + v * sin(a)
			anel.append([p[i] + normal * r[i], normal])
		aneis.append(anel)
	for i: int in aneis.size() - 1:
		for j: int in LADOS:
			var k: int = (j + 1) % LADOS
			for q: Array in [aneis[i][j], aneis[i + 1][j], aneis[i][k], aneis[i][k], aneis[i + 1][j], aneis[i + 1][k]]:
				st.set_normal(q[1])
				st.add_vertex(q[0])
