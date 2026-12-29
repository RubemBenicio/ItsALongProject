extends RefCounted
## Personagens extras: qualquer .fbx/.gltf/.glb colocado em personagens/pacote/
## vira NPC, usando as animacoes que vierem no proprio arquivo.

const PASTA: String = "res://personagens/pacote"
const ALTURA_OSSOS: float = 1.6  # do pe ate o ultimo osso (cabeca)

static var _lista: PackedStringArray = []
static var _leu: bool = false


static func listar() -> PackedStringArray:
	if not _leu:
		_leu = true
		_procurar(PASTA)
	return _lista


static func _procurar(pasta: String) -> void:
	for nome: String in ResourceLoader.list_directory(pasta):
		if nome.ends_with("/"):
			_procurar(pasta.path_join(nome.trim_suffix("/")))
		elif nome.get_extension().to_lower() in ["fbx", "gltf", "glb"]:
			_lista.append(pasta.path_join(nome))


static func criar(caminho: String) -> Node3D:
	var cena := load(caminho) as PackedScene
	if cena == null:
		return null
	var molde := Node3D.new()
	var modelo := cena.instantiate() as Node3D
	molde.add_child(modelo)
	# ajusta o tamanho para altura de gente (cada pacote usa uma escala)
	var baixo: float = INF
	var alto: float = -INF
	for no: Node in modelo.find_children("*", "Skeleton3D", true, false):
		var esqueleto := no as Skeleton3D
		var t := Transform3D.IDENTITY
		var p: Node = esqueleto
		while p != molde:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		for osso: int in range(esqueleto.get_bone_count()):
			var y: float = (t * esqueleto.get_bone_global_rest(osso).origin).y
			baixo = minf(baixo, y)
			alto = maxf(alto, y)
	if alto - baixo > 0.01:
		modelo.scale *= ALTURA_OSSOS / (alto - baixo)
	return molde


## Acha no arquivo a animacao parecida com o nome pedido (ex.: "Man_Walk").
static func achar_animacao(anim: AnimationPlayer, nome: StringName) -> StringName:
	var procurar: Array = {&"Idle": ["idle"], &"Idle_Talking": ["talk", "wave", "idle"],
		&"Walk": ["walk", "run"], &"Dance": ["dance", "victory", "clap", "idle"],
		&"Sitting_Idle": ["sitting", "sit", "idle"]}.get(nome, ["idle"])
	for trecho: String in procurar:
		var achou: StringName = &""
		for a: StringName in anim.get_animation_list():
			# o nome mais curto e o mais "puro" (Idle antes de Idle_Gun)
			if trecho in String(a).to_lower() and (achou == &"" or String(a).length() < String(achou).length()):
				achou = a
		if achou != &"":
			return achou
	return nome
