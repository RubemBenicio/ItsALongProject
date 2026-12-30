extends RefCounted
## Colisao para cenario que so tinha desenho. Tudo e feito por codigo, sem
## arquivo novo de modelo.

## Cria uma parede invisivel com o formato das pecas filhas de "pai". Pisos
## baixos e enfeites pendurados no alto ficam de fora para nao enroscar.
static func solido(pai: Node3D, baixo: float = 0.25, alto: float = 3.0) -> void:
	var faces := PackedVector3Array()
	for filho: Node in pai.get_children():
		var peca := filho as MeshInstance3D
		if peca == null or peca.mesh == null:
			continue
		var todas: PackedVector3Array = peca.mesh.get_faces()
		for i: int in range(0, todas.size(), 3):
			var a: Vector3 = peca.transform * todas[i]
			var b: Vector3 = peca.transform * todas[i + 1]
			var c: Vector3 = peca.transform * todas[i + 2]
			if maxf(a.y, maxf(b.y, c.y)) < baixo or minf(a.y, minf(b.y, c.y)) > alto:
				continue
			faces.append_array([a, b, c])
	if faces.is_empty():
		return
	var forma := ConcavePolygonShape3D.new()
	forma.backface_collision = true
	forma.set_faces(faces)
	_corpo(pai, forma, Transform3D.IDENTITY)


## Poste, pilar ou coluna: uma caixa simples (bem mais leve que o formato).
static func coluna(pai: Node3D, pos: Vector3, largura: float, altura: float) -> void:
	var forma := BoxShape3D.new()
	forma.size = Vector3(largura, altura, largura)
	_corpo(pai, forma, Transform3D(Basis.IDENTITY, pos + Vector3(0, altura * 0.5, 0)))


static func _corpo(pai: Node3D, forma: Shape3D, onde: Transform3D) -> void:
	var corpo := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.transform = onde
	corpo.add_child(colisao)
	pai.add_child(corpo)


## Bloco macico invisivel de tamanho livre, com o centro em "pos".
static func bloco(pai: Node3D, pos: Vector3, tam: Vector3) -> void:
	var forma := BoxShape3D.new()
	forma.size = tam
	_corpo(pai, forma, Transform3D(Basis.IDENTITY, pos))


## Troncos, pedras e cactos desenhados em lote (MultiMesh): um corpo so por
## lote, com a mesma forma repetida. "pontos" estao em coordenadas do mundo.
static func lote(pai: Node3D, pontos: Array[Vector3], forma: Shape3D) -> void:
	if pontos.is_empty():
		return
	var corpo := StaticBody3D.new()
	pai.add_child(corpo)
	corpo.global_position = Vector3.ZERO
	for p: Vector3 in pontos:
		var dono: int = corpo.create_shape_owner(corpo)
		corpo.shape_owner_set_transform(dono, Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.z)))
		corpo.shape_owner_add_shape(dono, forma)
