extends RefCounted
## Rodas dos carros trocados no menu: giram, e as da frente viram.

## Separa em duas as rodas que vieram juntas no mesmo objeto (Mirage, Uno).
static func separar(lista: Array[Dictionary], carro: Node3D) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	var para_carro: Transform3D = carro.global_transform.affine_inverse()
	for roda: Dictionary in lista:
		var no: Node3D = roda.no
		var malhas: Array[Node] = no.find_children("*", "MeshInstance3D", true, false)
		if no is MeshInstance3D:
			malhas.append(no)
		var caixa := AABB()
		var primeiro: bool = true
		for item: Node in malhas:
			var c: AABB = para_carro * (item as MeshInstance3D).global_transform * (item as MeshInstance3D).get_aabb()
			caixa = c if primeiro else caixa.merge(c)
			primeiro = false
		if primeiro or caixa.size.x < 0.9:
			saida.append(roda)
			continue
		var meio: float = caixa.get_center().x
		for sinal: float in [-1.0, 1.0]:
			var dono := Node3D.new()
			dono.name = "RodaSeparada"
			no.get_parent().add_child(dono)
			dono.transform = no.transform
			var total := AABB()
			var vazio: bool = true
			for item: Node in malhas:
				var peca := item as MeshInstance3D
				var metade: ArrayMesh = _metade(peca, para_carro * peca.global_transform, meio, sinal)
				if metade.get_surface_count() == 0:
					continue
				var nova := MeshInstance3D.new()
				nova.mesh = metade
				dono.add_child(nova)
				nova.global_transform = peca.global_transform
				var c: AABB = nova.global_transform * metade.get_aabb()
				total = c if vazio else total.merge(c)
				vazio = false
			if vazio:
				dono.queue_free()
				continue
			saida.append({"no": dono, "centro": dono.global_transform.affine_inverse() * total.get_center(),
				"raio": total.size.y / 2.0})
		no.visible = false
		no.queue_free()
	return saida


static func _metade(peca: MeshInstance3D, t: Transform3D, meio: float, sinal: float) -> ArrayMesh:
	var saida := ArrayMesh.new()
	for s: int in range(peca.mesh.get_surface_count()):
		var a: Array = peca.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var usados: int = 0
		for i: int in range(0, indices.size(), 3):
			var c: Vector3 = t * ((v[indices[i]] + v[indices[i + 1]] + v[indices[i + 2]]) / 3.0)
			if (c.x - meio) * sinal <= 0.0:
				continue
			for k: int in range(3):
				var n: int = indices[i + k]
				if a[Mesh.ARRAY_NORMAL] != null:
					st.set_normal(a[Mesh.ARRAY_NORMAL][n])
				if a[Mesh.ARRAY_TEX_UV] != null:
					st.set_uv(a[Mesh.ARRAY_TEX_UV][n])
				st.add_vertex(v[n])
				usados += 1
		if usados > 0:
			st.index()
			st.commit(saida)
			saida.surface_set_material(saida.get_surface_count() - 1, peca.get_active_material(s))
	return saida


## Cada canto do carro ganha um centro so (o do pneu), para aro e pneu nao se soltarem.
static func preparar(lista: Array[Dictionary], carro: Node3D) -> void:
	if lista.is_empty():
		return
	var para_carro: Transform3D = carro.global_transform.affine_inverse()
	var meio := Vector3.ZERO
	for roda: Dictionary in lista:
		roda.ponto = para_carro * ((roda.no as Node3D).global_transform * (roda.centro as Vector3))
		meio += roda.ponto as Vector3
	meio /= lista.size()
	var maiores: Dictionary = {}
	for roda: Dictionary in lista:
		var canto := Vector2i(1 if roda.ponto.x > meio.x else -1, 1 if roda.ponto.z > meio.z else -1)
		roda.canto = canto
		if not maiores.has(canto) or roda.raio > maiores[canto].raio:
			maiores[canto] = roda
	for roda: Dictionary in lista:
		var pneu: Dictionary = maiores[roda.canto]
		var no: Node3D = roda.no
		roda.centro = no.global_transform.affine_inverse() * (carro.global_transform * (pneu.ponto as Vector3))
		roda.raio = pneu.raio
		roda.base = para_carro.basis * no.global_basis
		roda.frente = (roda.canto as Vector2i).y < 0   # frente do carro = -Z
		roda.giro = 0.0


static func mover(lista: Array[Dictionary], carro: Node3D, velocidade: float, direcao: float, delta: float) -> void:
	for roda: Dictionary in lista:
		var no: Node3D = roda.no
		if not is_instance_valid(no) or not roda.has("base"):
			continue
		roda.giro = fmod(float(roda.giro) - velocidade * delta / maxf(float(roda.raio), 0.1), TAU)
		var vira: float = deg_to_rad(direcao) if roda.frente else 0.0
		var base: Basis = carro.global_basis * Basis(Vector3.UP, vira) * Basis(Vector3.RIGHT, float(roda.giro)) * (roda.base as Basis)
		var ponto: Vector3 = no.global_transform * (roda.centro as Vector3)
		no.global_transform = Transform3D(base, ponto - base * (roda.centro as Vector3))
