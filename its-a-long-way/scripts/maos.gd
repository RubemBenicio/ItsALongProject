extends Node3D
## Bracos e maos com dedos, tirados do manequim UAL1 que ja esta no projeto.
## Os dedos sao dobrados por codigo e o braco segue o aro (IK de dois ossos).

const CENA := "res://animacoes/UAL1_Standard.glb"
const PELE := Color(0.62, 0.40, 0.28)
const MANGA := Color(0.12, 0.16, 0.30)

var _modelo: Node3D
var _esqueleto: Skeleton3D
var _meio_ombros := Vector3.ZERO   # no espaco do _modelo
var _para_modelo := Basis.IDENTITY # gira o manequim para olhar para -Z


func _ready() -> void:
	var cena := load(CENA) as PackedScene
	if cena == null:
		push_warning("Maos: nao consegui carregar " + CENA)
		return
	_modelo = cena.instantiate() as Node3D
	for tocador: Node in _modelo.find_children("*", "AnimationPlayer", true, false):
		tocador.free()
	add_child(_modelo)
	var achados: Array[Node] = _modelo.find_children("*", "Skeleton3D", true, false)
	if achados.is_empty():
		return
	_esqueleto = achados[0] as Skeleton3D
	for item: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		_so_bracos(item as MeshInstance3D)
	var para_modelo: Transform3D = _modelo.global_transform.affine_inverse() * _esqueleto.global_transform
	var esq: Vector3 = para_modelo * _ponto("upperarm_l")
	var dir: Vector3 = para_modelo * _ponto("upperarm_r")
	_meio_ombros = (esq + dir) * 0.5
	var lado: Vector3 = (dir - esq).normalized()
	var frente: Vector3 = Vector3.UP.cross(lado).normalized()
	_para_modelo = Basis.looking_at(frente, Vector3.UP).inverse()
	_fechar_dedos("l")
	_fechar_dedos("r")


func _ponto(osso: String) -> Vector3:
	return _esqueleto.get_bone_global_rest(_esqueleto.find_bone(osso)).origin


func _palma(s: String) -> Vector3:
	var f: Vector3 = _ponto("middle_01_" + s) - _ponto("hand_" + s)
	var t: Vector3 = _ponto("index_01_" + s) - _ponto("pinky_01_" + s)
	return (t.cross(f) if s == "r" else f.cross(t)).normalized()


## Fica so com os triangulos dos bracos; ombros para cima somem.
func _so_bracos(peca: MeshInstance3D) -> void:
	var malha := peca.mesh as ArrayMesh
	var pele_skin: Skin = peca.skin
	if malha == null or pele_skin == null:
		peca.visible = false
		return
	var tipo := PackedInt32Array()   # por bind: 0 fora, 1 mao, 2 braco
	for i: int in range(pele_skin.get_bind_count()):
		var nome: String = pele_skin.get_bind_name(i)
		if nome.is_empty():
			nome = _esqueleto.get_bone_name(pele_skin.get_bind_bone(i))
		var t: int = 0
		if nome.begins_with("upperarm") or nome.begins_with("lowerarm"):
			t = 2
		for dedo: String in ["hand_", "thumb", "index", "middle", "ring", "pinky"]:
			if nome.begins_with(dedo):
				t = 1
		tipo.append(t)
	var nova := ArrayMesh.new()
	var mats: Array[StandardMaterial3D] = []
	for cor: Color in [PELE, MANGA]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cor
		mat.roughness = 0.75
		mats.append(mat)
	for s: int in range(malha.get_surface_count()):
		var a: Array = malha.surface_get_arrays(s)
		var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ossos: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var pesos: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var por: int = ossos.size() / vertices.size()
		var dono := PackedInt32Array()
		dono.resize(vertices.size())
		for v: int in range(vertices.size()):
			var maior: int = v * por
			for k: int in range(1, por):
				if pesos[v * por + k] > pesos[maior]:
					maior = v * por + k
			dono[v] = tipo[ossos[maior]]
		var grupos: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
		for i: int in range(0, indices.size(), 3):
			var x: int = dono[indices[i]]
			var y: int = dono[indices[i + 1]]
			var z: int = dono[indices[i + 2]]
			if x == 0 or y == 0 or z == 0:
				continue
			var g: int = 0 if x == 1 else 1
			grupos[g].append(indices[i])
			grupos[g].append(indices[i + 1])
			grupos[g].append(indices[i + 2])
		for g: int in range(2):
			if grupos[g].is_empty():
				continue
			a[Mesh.ARRAY_INDEX] = grupos[g]
			var flags: int = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if por == 8 else 0
			nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
			nova.surface_set_material(nova.get_surface_count() - 1, mats[g])
	peca.mesh = nova
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peca.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))


func _fechar_dedos(s: String) -> void:
	var palma: Vector3 = _palma(s)
	var graus: Dictionary = {"index": [55, 70, 45], "middle": [60, 75, 45],
		"ring": [62, 75, 45], "pinky": [65, 72, 45], "thumb": [12, 25, 35]}
	for dedo: String in graus:
		for k: int in range(3):
			var osso: int = _esqueleto.find_bone("%s_0%d_%s" % [dedo, k + 1, s])
			if osso < 0:
				continue
			var filhos: PackedInt32Array = _esqueleto.get_bone_children(osso)
			if filhos.is_empty():
				continue
			var rest: Transform3D = _esqueleto.get_bone_global_rest(osso)
			var direcao: Vector3 = (_esqueleto.get_bone_global_rest(filhos[0]).origin - rest.origin).normalized()
			var eixo: Vector3 = direcao.cross(palma).normalized()
			var local: Vector3 = (rest.basis.orthonormalized().inverse() * eixo).normalized()
			var base: Quaternion = _esqueleto.get_bone_rest(osso).basis.get_rotation_quaternion()
			_esqueleto.set_bone_pose_rotation(osso, base * Quaternion(local, deg_to_rad(float(graus[dedo][k]))))


## olhos: camera olhando para a frente. centro/eixo/raio: o volante no mundo.
func segurar(olhos: Transform3D, centro: Vector3, eixo: Vector3, raio: float, giro: float) -> void:
	if _esqueleto == null:
		return
	var base: Basis = olhos.basis * _para_modelo
	var ombros: Vector3 = olhos.origin - olhos.basis.y * 0.23 + olhos.basis.z * 0.06
	_modelo.global_transform = Transform3D(base, ombros - base * _meio_ombros)
	var lado: Vector3 = olhos.basis.y.cross(eixo).normalized()
	var cima: Vector3 = eixo.cross(lado).normalized()
	var limite: float = clampf(giro, -1.2, 1.2)
	for s: String in ["l", "r"]:
		var sinal: float = -1.0 if s == "l" else 1.0
		# posicao "10 para as 2"
		var a: float = (PI - 0.2 if s == "l" else 0.2) + limite
		var fora: Vector3 = lado * cos(a) + cima * sin(a)
		var tangente: Vector3 = (-lado * sin(a) + cima * cos(a)) * sinal
		var pulso: Vector3 = centro + fora * (raio + 0.025) + eixo * 0.07 - tangente * 0.015
		var dedos: Vector3 = (-eixo - fora * 0.25).normalized()
		var cotovelo: Vector3 = olhos.origin + olhos.basis.x * 0.42 * sinal - olhos.basis.y * 0.7
		_braco(s, pulso, cotovelo, dedos, tangente)


func _braco(s: String, pulso: Vector3, dica: Vector3, dedos: Vector3, polegar: Vector3) -> void:
	var inv: Transform3D = _esqueleto.global_transform.affine_inverse()
	var i_cima: int = _esqueleto.find_bone("upperarm_" + s)
	var i_baixo: int = _esqueleto.find_bone("lowerarm_" + s)
	var i_mao: int = _esqueleto.find_bone("hand_" + s)
	var r_cima: Transform3D = _esqueleto.get_bone_global_rest(i_cima)
	var r_baixo: Transform3D = _esqueleto.get_bone_global_rest(i_baixo)
	var r_mao: Transform3D = _esqueleto.get_bone_global_rest(i_mao)
	var ombro: Vector3 = _esqueleto.get_bone_global_pose(i_cima).origin
	var a: float = r_cima.origin.distance_to(r_baixo.origin)
	var b: float = r_baixo.origin.distance_to(r_mao.origin)
	var alvo: Vector3 = inv * pulso
	var ate: Vector3 = alvo - ombro
	var d: float = clampf(ate.length(), absf(a - b) + 0.001, a + b - 0.001)
	var reta: Vector3 = ate.normalized()
	var dobra: Vector3 = inv * dica - ombro
	dobra = (dobra - reta * dobra.dot(reta)).normalized()
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var cotovelo: Vector3 = ombro + reta * x + dobra * sqrt(maxf(a * a - x * x, 0.0))
	var q1 := Quaternion((r_baixo.origin - r_cima.origin).normalized(), (cotovelo - ombro).normalized())
	_esqueleto.set_bone_global_pose(i_cima, Transform3D(Basis(q1) * r_cima.basis, ombro))
	var q2 := Quaternion((r_mao.origin - r_baixo.origin).normalized(), (alvo - cotovelo).normalized())
	_esqueleto.set_bone_global_pose(i_baixo, Transform3D(Basis(q2) * r_baixo.basis, cotovelo))
	# orienta a mao: dedos para frente, polegar acompanhando o aro
	var f0: Vector3 = _ponto("middle_01_" + s) - r_mao.origin
	var t0: Vector3 = _ponto("index_01_" + s) - _ponto("pinky_01_" + s)
	var antes: Basis = _quadro(f0, t0)
	var depois: Basis = _quadro(inv.basis * dedos, inv.basis * polegar)
	_esqueleto.set_bone_global_pose(i_mao, Transform3D(depois * antes.transposed() * r_mao.basis, alvo))


func _quadro(f: Vector3, t: Vector3) -> Basis:
	var x: Vector3 = f.normalized()
	var y: Vector3 = (t - x * t.dot(x)).normalized()
	return Basis(x, y, x.cross(y))
