extends RefCounted
## Monta uma malha unica a partir de formas simples (uma superficie por
## material), para casas e carros custarem poucas chamadas de desenho.

var _partes: Dictionary = {}


func forma(malha: PrimitiveMesh, material: Material, onde: Transform3D) -> void:
	if not _partes.has(material):
		_partes[material] = SurfaceTool.new()
	(_partes[material] as SurfaceTool).append_from(malha, 0, onde)


func caixa(material: Material, pos: Vector3, tam: Vector3, giro: Basis = Basis.IDENTITY) -> void:
	var m := BoxMesh.new()
	m.size = tam
	forma(m, material, Transform3D(giro, pos))


func cilindro(material: Material, pos: Vector3, raio: float, altura: float, giro: Basis = Basis.IDENTITY, topo: float = -1.0) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = raio
	m.top_radius = raio if topo < 0.0 else topo
	m.height = altura
	m.radial_segments = 14
	m.rings = 1
	forma(m, material, Transform3D(giro, pos))


func pronta() -> ArrayMesh:
	var malha := ArrayMesh.new()
	for material: Material in _partes:
		(_partes[material] as SurfaceTool).commit(malha)
		malha.surface_set_material(malha.get_surface_count() - 1, material)
	return malha
