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
	var velho: Node = modelo.get_node_or_null("AnimationPlayer")
	if velho != null:
		modelo.remove_child(velho)
		velho.free()
	var anim := AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	modelo.add_child(anim)
	anim.add_animation_library(&"", _biblioteca(id, modelo))
	return modelo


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
