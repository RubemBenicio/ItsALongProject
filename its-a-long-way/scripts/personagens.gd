extends RefCounted
## Lista de personagens (jogador e NPCs). Todos usam o esqueleto da UAL1,
## entao as animacoes do manequim sao reaproveitadas por codigo.

const CENA_UAL := "res://animacoes/UAL1_Standard.glb"
const ARQUIVO: String = "user://dados.cfg"
const OSSO_QUADRIL: String = "pelvis"
const LISTA: Array[Dictionary] = [
	{"nome": "Manequim", "cena": CENA_UAL},
	{"nome": "Executivo", "cena": "res://personagens/executivo.glb"},
	{"nome": "Barbudo", "cena": "res://personagens/barbudo.glb"},
	{"nome": "Joe", "cena": "res://personagens/joe.glb"},
	{"nome": "Soldado", "cena": "res://personagens/soldado.glb"},
	# mesmos modelos com roupa de outra cor (nao pesa nada a mais no disco)
	{"nome": "Vaqueiro", "cena": "res://personagens/barbudo.glb", "tinta": {"barbudo_3": Color(1.3, 0.75, 0.4)}},
	{"nome": "Pescador", "cena": "res://personagens/barbudo.glb", "tinta": {"barbudo_3": Color(0.55, 1.0, 0.65)}},
	{"nome": "Forrozeiro", "cena": "res://personagens/barbudo.glb", "tinta": {"barbudo_3": Color(1.6, 0.35, 0.3)}},
	{"nome": "Prefeito", "cena": "res://personagens/executivo.glb", "tinta": {"executivo_8": Color(4.0, 3.8, 3.3)}},
	{"nome": "Vendedor", "cena": "res://personagens/executivo.glb", "tinta": {"executivo_8": Color(4.5, 1.6, 0.8)}},
	{"nome": "Policial", "cena": "res://personagens/executivo.glb", "tinta": {"executivo_8": Color(0.9, 1.3, 3.2)}},
	{"nome": "Romeiro", "cena": "res://personagens/joe.glb", "tinta": {"joe_7": Color(1.4, 1.35, 1.3)}},
	{"nome": "Mecânico", "cena": "res://personagens/joe.glb", "tinta": {"joe_7": Color(0.45, 0.6, 1.1)}},
]

## id -> AnimationLibrary ja adaptada (montada uma vez so).
static var _bibliotecas: Dictionary = {}


static func escolhido() -> int:
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO)
	return clampi(int(cfg.get_value("jogo", "personagem", 0)), 0, LISTA.size() - 1)


static func escolher(id: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO)
	cfg.set_value("jogo", "personagem", clampi(id, 0, LISTA.size() - 1))
	cfg.save(ARQUIVO)


## Devolve o modelo (olhando para +Z) com um filho "AnimationPlayer".
static func criar(id: int) -> Node3D:
	id = clampi(id, 0, LISTA.size() - 1)
	var caminho: String = LISTA[id].cena
	var cena: PackedScene = null
	if ResourceLoader.exists(caminho):
		cena = load(caminho) as PackedScene
	if cena == null:  # arquivo ausente ou nao importado: usa o manequim
		push_error("Personagem não carregou: %s (confira se o arquivo existe e foi importado)" % caminho)
		id = 0
		cena = load(CENA_UAL) as PackedScene
	var modelo := cena.instantiate() as Node3D
	if id == 0:
		return modelo
	if LISTA[id].has("tinta"):
		_pintar(modelo, LISTA[id].tinta)
	var velho: Node = modelo.get_node_or_null("AnimationPlayer")
	if velho != null:
		modelo.remove_child(velho)
		velho.free()
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	modelo.add_child(anim)
	anim.add_animation_library(&"", _biblioteca(id, modelo))
	return modelo


## material original -> {cor -> copia pintada}: cada cor e criada uma vez so.
static var _pintados: Dictionary = {}


static func _pintar(modelo: Node3D, tintas: Dictionary) -> void:
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha := no as MeshInstance3D
		for s: int in range(malha.mesh.get_surface_count()):
			var original := malha.get_active_material(s) as BaseMaterial3D
			if original == null or not tintas.has(original.resource_name):
				continue
			var cor: Color = tintas[original.resource_name]
			var chave: String = "%d %s" % [original.get_instance_id(), cor]
			if not _pintados.has(chave):
				var copia := original.duplicate() as BaseMaterial3D
				copia.albedo_color = cor
				_pintados[chave] = copia
			malha.set_surface_override_material(s, _pintados[chave])


## Copia as animacoes da UAL1: so as rotacoes, mais o quadril na proporcao
## do personagem (assim cada um mantem o proprio tamanho de ossos).
static func _biblioteca(id: int, modelo: Node3D) -> AnimationLibrary:
	if _bibliotecas.has(id):
		return _bibliotecas[id]
	var ual := (load(CENA_UAL) as PackedScene).instantiate() as Node3D
	var origem := ual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var esq_ual := ual.find_child("Skeleton3D", true, false) as Skeleton3D
	var esq := modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	var repouso_ual: Vector3 = esq_ual.get_bone_rest(esq_ual.find_bone(OSSO_QUADRIL)).origin
	var repouso: Vector3 = esq.get_bone_rest(esq.find_bone(OSSO_QUADRIL)).origin
	var proporcao: float = repouso.length() / maxf(repouso_ual.length(), 0.001)
	var biblioteca := AnimationLibrary.new()
	for nome: StringName in origem.get_animation_list():
		var a := origem.get_animation(nome).duplicate(true) as Animation
		for t: int in range(a.get_track_count() - 1, -1, -1):
			var tipo: Animation.TrackType = a.track_get_type(t)
			if tipo == Animation.TYPE_ROTATION_3D:
				continue
			var caminho: NodePath = a.track_get_path(t)
			if tipo == Animation.TYPE_POSITION_3D and String(caminho.get_concatenated_subnames()) == OSSO_QUADRIL:
				for k: int in range(a.track_get_key_count(t)):
					var p: Vector3 = a.track_get_key_value(t, k)
					a.track_set_key_value(t, k, repouso + (p - repouso_ual) * proporcao)
				continue
			a.remove_track(t)
		biblioteca.add_animation(nome, a)
	ual.free()
	_bibliotecas[id] = biblioteca
	return biblioteca
