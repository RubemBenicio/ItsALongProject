extends RefCounted
## Junta as pecas paradas de um carro que usam o mesmo material. Menos pecas =
## menos "draw calls" (trabalho do processador). Gera LOD para a malha junta.
## Rodas, pecas animadas, com esqueleto, farois e lentes ficam como estao.

const FORA: Array[String] = ["light", "lamp", "farol", "lente", "lanterna", "headlight"]


static func juntar(modelo: Node3D, excluir: Array) -> void:
	if modelo == null or modelo.has_meta("junto") or not modelo.is_inside_tree():
		return
	modelo.set_meta("junto", true)
	var animados: Array = _animados(modelo)
	var grupos: Dictionary = {}   # [material, sombra] -> dados
	var usadas: Array[MeshInstance3D] = []
	var vistos: Dictionary = {}   # aparencia -> primeiro material com ela
	var para_modelo: Transform3D = modelo.global_transform.affine_inverse()
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var peca := no as MeshInstance3D
		if peca.mesh == null or peca.is_queued_for_deletion() or not peca.is_visible_in_tree():
			continue
		if peca.skin != null or peca.get_child_count() > 0 or _dentro(peca, excluir + animados):
			continue
		var malha := peca.mesh as ArrayMesh
		if malha == null or malha.get_blend_shape_count() > 0:
			continue
		var t: Transform3D = para_modelo * peca.global_transform
		if t.basis.determinant() <= 0.0:
			continue  # peca espelhada: deixa como esta
		var serve: bool = true
		for s: int in range(malha.get_surface_count()):
			var m: Material = peca.get_active_material(s)
			if m == null or malha.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or _proibido(m.resource_name + " " + str(peca.name)):
				serve = false
		if not serve:
			continue
		for s: int in range(malha.get_surface_count()):
			_somar(grupos, _igual(peca.get_active_material(s), vistos), malha.surface_get_arrays(s), t)
		usadas.append(peca)
	if usadas.size() <= grupos.size():
		return  # nao compensa
	var junta := ImporterMesh.new()
	for material: Material in grupos:
		var g: Dictionary = grupos[material]
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g.v
		a[Mesh.ARRAY_NORMAL] = g.n
		a[Mesh.ARRAY_TEX_UV] = g.uv
		a[Mesh.ARRAY_INDEX] = g.i
		if g.tem_tan:
			a[Mesh.ARRAY_TANGENT] = g.tan
		junta.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, material)
	junta.generate_lods(60.0, 25.0, [])
	var nova := MeshInstance3D.new()
	nova.name = "CarroJunto"
	nova.mesh = junta.get_mesh()
	modelo.add_child(nova)
	for peca: MeshInstance3D in usadas:
		peca.visible = false
		peca.queue_free()
	print("Otimizar: ", usadas.size(), " pecas viraram ", grupos.size(), " superficies em ", modelo.name)


## Materiais com nomes diferentes mas identicos viram um so desenho.
## Material que emite luz fica separado (o jogo pode acender ou apagar).
static func _igual(m: Material, vistos: Dictionary) -> Material:
	var base := m as BaseMaterial3D
	if base == null or base.emission_enabled:
		return m
	var aparencia: Array = [base.get_class()]
	for p: Dictionary in base.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_STORAGE and not String(p.name).begins_with("resource_") and p.name != "script":
			aparencia.append(base.get(p.name))
	if not vistos.has(aparencia):
		vistos[aparencia] = m
	return vistos[aparencia]


static func _somar(grupos: Dictionary, material: Material, a: Array, t: Transform3D) -> void:
	if not grupos.has(material):
		grupos[material] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
			"tan": PackedFloat32Array(), "i": PackedInt32Array(), "tem_tan": true}
	var g: Dictionary = grupos[material]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var total: int = v.size()
	var base: int = g.v.size()
	g.v.append_array(t * v)
	var giro := Transform3D(t.basis.inverse().transposed(), Vector3.ZERO)
	if a[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = giro * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		for k: int in range(n.size()):
			n[k] = n[k].normalized()
		g.n.append_array(n)
	else:
		var vazio := PackedVector3Array()
		vazio.resize(total)
		vazio.fill(Vector3.UP)
		g.n.append_array(vazio)
	if a[Mesh.ARRAY_TEX_UV] != null:
		g.uv.append_array(a[Mesh.ARRAY_TEX_UV])
	else:
		var sem := PackedVector2Array()
		sem.resize(total)
		g.uv.append_array(sem)
	if a[Mesh.ARRAY_TANGENT] != null:
		var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var rot: Basis = t.basis.orthonormalized()
		for k: int in range(0, tg.size(), 4):
			var d: Vector3 = rot * Vector3(tg[k], tg[k + 1], tg[k + 2])
			tg[k] = d.x
			tg[k + 1] = d.y
			tg[k + 2] = d.z
		g.tan.append_array(tg)
	else:
		g.tem_tan = false
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(total))
	for k: int in range(idx.size()):
		idx[k] += base
	g.i.append_array(idx)


static func _proibido(nome: String) -> bool:
	var n: String = nome.to_lower()
	for palavra: String in FORA:
		if n.contains(palavra):
			return true
	return false


static func _dentro(no: Node, lista: Array) -> bool:
	for dono: Variant in lista:
		if is_instance_valid(dono) and (no == dono or (dono as Node).is_ancestor_of(no)):
			return true
	return false


static func _animados(modelo: Node) -> Array:
	var achados: Array = []
	for tocador: AnimationPlayer in modelo.find_children("*", "AnimationPlayer", true, false):
		var raiz: Node = tocador.get_node_or_null(tocador.root_node)
		for nome: StringName in tocador.get_animation_list():
			var anim: Animation = tocador.get_animation(nome)
			for i: int in range(anim.get_track_count()):
				var alvo: Node = raiz.get_node_or_null(NodePath(anim.track_get_path(i).get_concatenated_names())) if raiz != null else null
				if alvo != null and alvo != modelo:
					achados.append(alvo)
	return achados
