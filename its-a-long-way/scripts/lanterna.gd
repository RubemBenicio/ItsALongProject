extends Node
## Lanternas traseiras em vermelho translucido, sem alterar o arquivo .glb.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, DEPOIS do no Pintura.

## Se errar a peca, escreva aqui os nomes dos materiais da lanterna,
## por exemplo: ["nome1", "nome2"]. A lista aparece na aba Output.
const MATERIAIS_DA_LANTERNA: Array[String] = []
const IGNORAR: Array[String] = [
	"paint", "pintura", "lataria", "body", "tire", "tyre", "pneu", "wheel",
	"rim", "roda", "interior", "seat", "plate", "placa", "logo", "window", "vidro",
]


func _ready() -> void:
	for i: int in range(4):
		await get_tree().process_frame
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if carro == null:
		return

	var pecas: Array = []  # [malha, superficie, material, caixa no espaco do carro]
	var total := AABB()
	for no: Node in carro.find_children("*", "MeshInstance3D", true, false):
		var peca := no as MeshInstance3D
		var malha := peca.mesh as ArrayMesh
		if malha == null or not peca.is_visible_in_tree():
			continue
		var para_carro: Transform3D = carro.global_transform.affine_inverse() * peca.global_transform
		for s: int in range(malha.get_surface_count()):
			var material := peca.get_active_material(s) as BaseMaterial3D
			var vertices: PackedVector3Array = malha.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			if material == null or vertices.is_empty():
				continue
			var caixa := AABB(para_carro * vertices[0], Vector3.ZERO)
			for v: Vector3 in vertices:
				caixa = caixa.expand(para_carro * v)
			total = caixa if pecas.is_empty() else total.merge(caixa)
			pecas.append([peca, s, material, caixa])

	# Se o modelo ja tem a lente separada (HB20), usa so ela.
	var tem_lente: bool = false
	for item: Array in pecas:
		if (item[2] as BaseMaterial3D).resource_name.to_lower().contains("vidros_vermelhos"):
			tem_lente = true
	for item: Array in pecas:
		var nome: String = (item[2] as BaseMaterial3D).resource_name
		var caixa: AABB = item[3]
		var centro: Vector3 = caixa.get_center()
		var altura: float = centro.y - total.position.y
		var atras: bool = centro.z > total.end.z - 0.7
		if atras:
			print("Traseira: ", nome, " | centro ", centro, " | tamanho ", caixa.size)
		var escolhida: bool
		if tem_lente:
			escolhida = atras and nome.to_lower().contains("vidros_vermelhos")
		elif not MATERIAIS_DA_LANTERNA.is_empty():
			escolhida = atras and nome in MATERIAIS_DA_LANTERNA
		else:
			# Altura de lanterna, e nos dois cantos (ou em um deles).
			var par: bool = caixa.size.x > 1.1 and caixa.size.y < 0.6
			var canto: bool = absf(centro.x) > 0.45 and caixa.size.x < 0.55
			escolhida = atras and altura > 0.65 and altura < 1.3 and (par or canto) and not _ignorar(nome)
		if escolhida:
			_pintar(item[0], item[1], item[2])
			print("Lanterna vermelha: ", nome)


func _ignorar(nome: String) -> bool:
	for palavra: String in IGNORAR:
		if nome.to_lower().contains(palavra):
			return true
	return false


func _pintar(peca: MeshInstance3D, superficie: int, original: BaseMaterial3D) -> void:
	var lente := original.duplicate() as BaseMaterial3D
	lente.albedo_color = Color(0.72, 0.01, 0.015, 0.8)
	lente.albedo_texture = null
	lente.vertex_color_use_as_albedo = false
	lente.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lente.cull_mode = BaseMaterial3D.CULL_DISABLED
	lente.metallic = 0.2
	lente.metallic_texture = null
	lente.roughness = 0.06
	lente.roughness_texture = null
	lente.emission_enabled = true
	lente.emission = Color(0.45, 0.0, 0.0)
	lente.emission_energy_multiplier = 0.6
	lente.emission_texture = null
	peca.set_surface_override_material(superficie, lente)
