extends Node
## Coloca propagandas brasileiras (marcas inventadas) nas placas iluminadas.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, e anexe este script.
## Uma placa e reconhecida como: malha com material emissivo, alta, larga e fina.

# [titulo, frase, cor do fundo, cor do titulo]
const ANUNCIOS: Array = [
	["CAJUÍNA CARIRI", "Geladinha que só ela!", Color("f4a51c"), Color("5a1e06")],
	["TAPIOCA DA DONA ZEFA", "Coco, queijo e carne de sol", Color("fff3d6"), Color("a3361f")],
	["BORRACHARIA DO TOINHO", "Furou? Chama o Toinho! 24h", Color("15161a"), Color("ffd21f")],
	["REDES SERTÃO", "Arme a sua e descanse", Color("0f7a6c"), Color("fff0c2")],
	["PÃO DE QUEIJO TREM BÃO", "Quentin, uai! Próxima saída", Color("ffe27a"), Color("6b3b0c")],
	["AÇAÍ DO NORTE", "Do Pará pra sua estrada", Color("3d0f4f"), Color("ffd9f5")],
	["CHURRASCARIA GAÚCHA", "Rodízio de beira de pista", Color("8c1c13"), Color("ffffff")],
	["FORRÓ DO SEU LUA", "Sábado tem sanfona!", Color("0b3d91"), Color("ffe14d")],
	["CALDO DE CANA DO ZÉ", "Com pastel é melhor", Color("2f8f2f"), Color("fdfbe8")],
	["POUSADA LUAR", "Cama boa e café regional", Color("1b2a4a"), Color("ffc98a")],
]

var _proximo: int = 0


func _ready() -> void:
	get_tree().node_added.connect(_ao_adicionar)
	for no: Node in get_parent().find_children("*", "MeshInstance3D", true, false):
		_ao_adicionar(no)


func _ao_adicionar(no: Node) -> void:
	if no is MeshInstance3D:
		_verificar.call_deferred(no.get_instance_id())


func _verificar(id: int) -> void:
	var malha := instance_from_id(id) as MeshInstance3D
	if malha == null or not malha.is_inside_tree() or malha.mesh == null:
		return
	if malha.has_meta("anuncio"):
		return
	var material := malha.material_override as StandardMaterial3D
	if material == null:
		material = malha.get_active_material(0) as StandardMaterial3D
	if material == null or not material.emission_enabled:
		return
	var caixa: AABB = malha.get_aabb()
	var tamanho: Vector3 = caixa.size * malha.global_basis.get_scale().abs()
	var largura: float = maxf(tamanho.x, tamanho.z)
	if tamanho.y < 1.4 or largura < 2.2 or minf(tamanho.x, tamanho.z) > 0.7:
		return
	malha.set_meta("anuncio", true)

	var painel := Node3D.new()
	painel.top_level = true
	malha.add_child(painel)
	var base: Basis = malha.global_basis.orthonormalized()
	if tamanho.x < tamanho.z:
		base = base * Basis(Vector3.UP, PI * 0.5)
	painel.global_transform = Transform3D(base, malha.global_transform * caixa.get_center())

	var dados: Array = ANUNCIOS[_proximo % ANUNCIOS.size()]
	_proximo += 1
	var metade: float = minf(tamanho.x, tamanho.z) * 0.5
	for giro: float in [0.0, PI]:
		var face := Node3D.new()
		face.rotation.y = giro
		painel.add_child(face)
		_montar_face(face, dados, largura, tamanho.y, metade)


func _montar_face(face: Node3D, dados: Array, largura: float, altura: float, metade: float) -> void:
	var cor_fundo: Color = dados[2]
	var cor_titulo: Color = dados[3]
	_retangulo(face, Vector2(largura * 0.97, altura * 0.95), Vector3(0.0, 0.0, metade + 0.02), cor_fundo)
	_retangulo(face, Vector2(largura * 0.85, altura * 0.04), Vector3(0.0, -altura * 0.04, metade + 0.03), cor_titulo)
	_escrever(face, dados[0], Vector3(0.0, altura * 0.18, metade + 0.05), largura * 0.9, altura * 0.28, cor_titulo)
	_escrever(face, dados[1], Vector3(0.0, -altura * 0.25, metade + 0.05), largura * 0.85, altura * 0.18, cor_titulo)


func _retangulo(pai: Node3D, tamanho: Vector2, posicao: Vector3, cor: Color) -> void:
	var quadro := QuadMesh.new()
	quadro.size = tamanho
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = cor
	var instancia := MeshInstance3D.new()
	instancia.set_meta("anuncio", true)
	instancia.mesh = quadro
	instancia.material_override = material
	instancia.position = posicao
	pai.add_child(instancia)


func _escrever(pai: Node3D, texto: String, posicao: Vector3, largura: float, altura: float, cor: Color) -> void:
	var rotulo := Label3D.new()
	rotulo.text = texto
	rotulo.font_size = 96
	rotulo.outline_size = 0
	rotulo.modulate = cor
	rotulo.double_sided = false
	var pixels: float = ThemeDB.fallback_font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	rotulo.pixel_size = minf(largura / pixels, altura / 96.0)
	rotulo.position = posicao
	pai.add_child(rotulo)
