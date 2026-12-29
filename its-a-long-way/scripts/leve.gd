extends Node
## Ajustes de desempenho. Para comparar, mude os valores abaixo.

const ESCALA_3D: float = 0.8          # 1.0 = nitidez total (mais pesado)
const TAMANHO_SOMBRA: int = 2048      # o padrao no PC e 4096
const SOMBRA_SIMPLES_CARRO: bool = true
const DETALHE_CARRO: float = 0.3      # 1.0 = carro com todos os triangulos possiveis
const LOD_PIXELS: float = 3.0         # 1.0 = maximo detalhe ao longe (mais pesado)

var _relogio: float = 0.0
var _materiais_prontos: bool = false


func _ready() -> void:
	get_viewport().scaling_3d_scale = ESCALA_3D
	get_tree().root.mesh_lod_threshold = LOD_PIXELS
	# Sombra de borda dura: menos leituras por pixel.
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.directional_shadow_atlas_set_size(TAMANHO_SOMBRA, true)


func _process(delta: float) -> void:
	if not _materiais_prontos:
		_materiais_prontos = true
		_aliviar_materiais()
	_relogio -= delta
	if _relogio > 0.0:
		return
	_relogio = 1.0  # repete porque o carro pode ser trocado no menu
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if carro == null:
		return
	# O modelo detalhado nao projeta sombra; duas caixas invisiveis projetam.
	for no: Node in carro.find_children("*", "MeshInstance3D", true, false):
		(no as MeshInstance3D).lod_bias = DETALHE_CARRO
		if SOMBRA_SIMPLES_CARRO and not no.has_meta("sombra"):
			(no as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if SOMBRA_SIMPLES_CARRO and not carro.has_meta("sombra"):
		carro.set_meta("sombra", true)
		_caixa(carro, Vector3(0.0, 0.65, 0.0), Vector3(1.7, 0.6, 3.8))
		_caixa(carro, Vector3(0.0, 1.2, 0.0), Vector3(1.5, 0.5, 2.0))


func _caixa(carro: Node3D, pos: Vector3, tam: Vector3) -> void:
	var peca := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = tam
	peca.mesh = malha
	peca.position = pos
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	peca.set_meta("sombra", true)
	carro.add_child(peca)


## Menos conta por pixel: chao e plantas sem reflexo especular, e folhas
## recortadas em vez de semitransparentes.
func _aliviar_materiais() -> void:
	var gerador: Node = get_parent()
	var materiais: Array = []
	materiais.append_array(gerador.get("_materiais_chao"))
	materiais.append_array(gerador.get("_materiais_acostamento"))
	for material: BaseMaterial3D in materiais:
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var modelos: Dictionary = gerador.get("_modelos")
	for tipo: String in modelos:
		for modelo: Dictionary in modelos[tipo]:
			var malha: Mesh = modelo["malha"]
			for i: int in range(malha.get_surface_count()):
				var m := malha.surface_get_material(i) as BaseMaterial3D
				if m == null:
					continue
				m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
