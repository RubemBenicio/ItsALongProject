extends Node
## Pinta a lataria do carro de preto brilhante, sem alterar o arquivo .glb.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, e anexe este script.

## Se pintar a peca errada, escreva aqui o nome do material da lataria
## (a lista aparece na aba Output da Godot ao rodar o jogo).
const MATERIAL_DA_LATARIA: String = ""

const COR: Color = Color(0.008, 0.008, 0.011)
const NOMES_LATARIA: Array[String] = ["paint", "pintura", "lataria", "body", "carroc", "exterior"]
const IGNORAR: Array[String] = [
	"glass", "vidro", "window", "tire", "tyre", "pneu", "wheel", "rim", "roda",
	"light", "lamp", "farol", "chrome", "crom", "interior", "seat", "plate",
	"placa", "logo", "mirror", "black", "plastic", "rubber", "brake", "grill",
]


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var carro: Node = get_tree().get_first_node_in_group("carro")
	if carro == null:
		return

	# nome do material -> lista de [malha, superficie, material]
	var usos: Dictionary = {}
	var tamanhos: Dictionary = {}
	for no: Node in carro.find_children("*", "MeshInstance3D", true, false):
		var peca := no as MeshInstance3D
		var malha := peca.mesh as ArrayMesh
		if malha == null or not peca.is_visible_in_tree():
			continue
		for s: int in range(malha.get_surface_count()):
			var material := peca.get_active_material(s) as BaseMaterial3D
			if material == null:
				continue
			var nome: String = material.resource_name
			if not usos.has(nome):
				usos[nome] = []
				tamanhos[nome] = 0
			usos[nome].append([peca, s, material])
			tamanhos[nome] += malha.surface_get_array_len(s)

	print("Materiais do carro (nome: vertices): ", tamanhos)
	for nome: String in _escolher(usos, tamanhos):
		for uso: Array in usos[nome]:
			_pintar(uso[0], uso[1], uso[2])
		print("Pintado de preto: ", nome)


func _escolher(usos: Dictionary, tamanhos: Dictionary) -> Array[String]:
	var escolhidos: Array[String] = []
	if MATERIAL_DA_LATARIA != "":
		if usos.has(MATERIAL_DA_LATARIA):
			escolhidos.append(MATERIAL_DA_LATARIA)
		return escolhidos

	var candidatos: Array[String] = []
	for nome: String in usos:
		var material: BaseMaterial3D = usos[nome][0][2]
		if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if not _contem(nome, IGNORAR):
			candidatos.append(nome)
	for nome: String in candidatos:
		if _contem(nome, NOMES_LATARIA):
			escolhidos.append(nome)
	# Sem nome conhecido: a maior peca opaca costuma ser a lataria.
	if escolhidos.is_empty() and not candidatos.is_empty():
		var maior: String = candidatos[0]
		for nome: String in candidatos:
			if tamanhos[nome] > tamanhos[maior]:
				maior = nome
		escolhidos.append(maior)
	return escolhidos


func _contem(nome: String, palavras: Array[String]) -> bool:
	for palavra: String in palavras:
		if nome.to_lower().contains(palavra):
			return true
	return false


func _pintar(peca: MeshInstance3D, superficie: int, original: BaseMaterial3D) -> void:
	var tinta := original.duplicate() as BaseMaterial3D
	tinta.albedo_color = COR
	tinta.albedo_texture = null
	tinta.vertex_color_use_as_albedo = false
	tinta.metallic = 0.55
	tinta.metallic_texture = null
	tinta.metallic_specular = 0.9
	tinta.roughness = 0.1
	tinta.roughness_texture = null
	peca.set_surface_override_material(superficie, tinta)
