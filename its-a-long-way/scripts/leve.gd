extends Node
## Ajustes de desempenho. Para comparar, mude os valores abaixo.

const ESCALA_3D: float = 0.8          # 1.0 = nitidez total (mais pesado)
const TAMANHO_SOMBRA: int = 2048      # o padrao no PC e 4096
const SOMBRA_SIMPLES_CARRO: bool = true

var _relogio: float = 0.0


func _ready() -> void:
	get_viewport().scaling_3d_scale = ESCALA_3D
	RenderingServer.directional_shadow_atlas_set_size(TAMANHO_SOMBRA, true)


func _process(delta: float) -> void:
	_relogio -= delta
	if _relogio > 0.0 or not SOMBRA_SIMPLES_CARRO:
		return
	_relogio = 1.0  # repete porque o carro pode ser trocado no menu
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if carro == null:
		return
	# O modelo detalhado nao projeta sombra; duas caixas invisiveis projetam.
	for no: Node in carro.find_children("*", "MeshInstance3D", true, false):
		if not no.has_meta("sombra"):
			(no as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not carro.has_meta("sombra"):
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
