extends Node
## Junta as arvores e arbustos parados de cada trecho (mesma malha) em um so
## MultiMeshInstance3D: mesma imagem, muito menos draw calls. A colisao de cada
## um continua no seu StaticBody3D. Criado pelo desempenho.gd.

const ESPERA_MS: int = 800        # junta quando o trecho para de receber coisas
const FOLGA_ALCANCE: float = 14.0 # o grupo some um pouco depois, nunca antes

var _gerador: Node
var _sujos: Dictionary = {}       # id do trecho -> quando mudou


func _ready() -> void:
	_gerador = get_tree().current_scene.get_node_or_null("GeradorMundo")
	if _gerador == null:
		set_process(false)
		return
	for trecho: Node in _gerador.get_children():
		_sujos[trecho.get_instance_id()] = 0
	get_tree().node_added.connect(_entrou)


func _entrou(no: Node) -> void:
	if not no is MeshInstance3D:
		return
	var atual: Node = no
	while atual != null and atual.get_parent() != _gerador:
		atual = atual.get_parent()
	if atual != null:
		_sujos[atual.get_instance_id()] = Time.get_ticks_msec()
		set_process(true)


func _process(_delta: float) -> void:
	if _sujos.is_empty():
		set_process(false)  # dorme ate chegar coisa nova
		return
	var agora: int = Time.get_ticks_msec()
	for id: int in _sujos:
		if agora - int(_sujos[id]) >= ESPERA_MS:
			_sujos.erase(id)
			var trecho := instance_from_id(id) as Node3D
			if trecho != null and trecho.is_inside_tree():
				_juntar(trecho)
			return   # um trecho por quadro, para nao engasgar


## So entra o que e comprovadamente parado: malha solta dentro de um corpo fixo.
func _serve(m: MeshInstance3D) -> bool:
	var corpo := m.get_parent() as StaticBody3D
	return corpo != null and corpo.get_script() == null and m.mesh != null and m.visible \
		and m.get_script() == null and m.get_child_count() == 0 and m.get_groups().is_empty() \
		and m.skin == null and String(m.name).begins_with("@") \
		and m.material_overlay == null and m.visibility_range_begin == 0.0


func _juntar(trecho: Node3D) -> void:
	var grupos: Dictionary = {}
	for no: Node in trecho.find_children("*", "MeshInstance3D", true, false):
		var m := no as MeshInstance3D
		if not _serve(m):
			continue
		var proprios: Array = []
		for s: int in m.mesh.get_surface_count():
			proprios.append(m.get_surface_override_material(s))
		var chave: Array = [m.mesh, m.material_override, proprios, m.cast_shadow,
			float(m.get_meta("alcance", m.visibility_range_end))]
		if not grupos.has(chave):
			grupos[chave] = []
		grupos[chave].append(m)

	var volta: Transform3D = trecho.global_transform.affine_inverse()
	for chave: Array in grupos:
		var lista: Array = grupos[chave]
		if lista.size() < 2 or chave[2].any(func(x: Variant) -> bool: return x != null):
			continue
		var varios := MultiMesh.new()
		varios.transform_format = MultiMesh.TRANSFORM_3D
		varios.mesh = chave[0]
		varios.instance_count = lista.size()
		var junto := MultiMeshInstance3D.new()
		junto.multimesh = varios
		junto.material_override = chave[1]
		junto.cast_shadow = chave[3]
		var alcance: float = chave[4]
		if alcance > 0.0:
			alcance += FOLGA_ALCANCE
			junto.set_meta("alcance", alcance)
			junto.visibility_range_end = lista[0].visibility_range_end + FOLGA_ALCANCE
		for i: int in lista.size():
			var m: MeshInstance3D = lista[i]
			var onde: Transform3D = volta * m.global_transform
			varios.set_instance_transform(i, onde)
			# se o jogo apagar essa arvore depois, some tambem do grupo
			var corpo: Node = m.get_parent()
			var lugares: Array = corpo.get_meta("grupos", [])
			if lugares.is_empty():   # um corpo pode ter varias malhas
				corpo.tree_exiting.connect(_apagar.bind(corpo), CONNECT_ONE_SHOT)
			lugares.append([junto, i])
			corpo.set_meta("grupos", lugares)
			m.visible = false
			m.queue_free()
		trecho.add_child(junto)


func _apagar(corpo: Node) -> void:
	for lugar: Array in corpo.get_meta("grupos", []):
		var junto: Variant = lugar[0]
		if is_instance_valid(junto) and not junto.is_queued_for_deletion():
			junto.multimesh.set_instance_transform(lugar[1],
				Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
