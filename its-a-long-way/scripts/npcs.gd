extends Node
## Povoa o mundo: gente no posto e pedestres nas calcadas da cidade.
## Cada NPC e filho do chunk, entao some junto com ele.

const Npc = preload("res://scripts/npc.gd")
const Pacote = preload("res://scripts/pacote_personagens.gd")
const Personagens = preload("res://scripts/personagens.gd")
const PEDESTRES_POR_CHUNK: int = 2  # aumente com cuidado: cada um pesa
const AFASTAMENTO_CALCADA: float = 6.4

const FALAS_FRENTISTA: Array[String] = ["Vai completar o tanque?", "Boa viagem, chefe!", "Calibra os pneus antes de sair."]
const FALAS_POSTO: Array[String] = ["A estrada hoje tá boa.", "Você vai pros lados de Tarrafas?", "Esse pôr do sol não acaba nunca."]
const FALAS_RUA: Array[String] = ["Boa tarde!", "Opa, tudo bom?", "Já passou no bar do Celso?", "Calor danado, né?"]

var _gerador: Node3D


func _ready() -> void:
	_gerador = get_parent().get_node_or_null("GeradorMundo") as Node3D
	if _gerador == null:
		return
	_gerador.child_entered_tree.connect(_chunk_novo)
	for filho: Node in _gerador.get_children():
		_chunk_novo(filho)


func _chunk_novo(no: Node) -> void:
	if no is Node3D and String(no.name).begins_with("Chunk_"):
		_povoar.call_deferred(no, String(no.name).get_slice("_", 1).to_int())


func _povoar(chunk: Variant, indice: int) -> void:
	if not is_instance_valid(chunk) or (chunk as Node).has_meta("povoado"):
		return
	var no := chunk as Node3D
	no.set_meta("povoado", true)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = indice * 7919 + 13
	var posto := no.get_node_or_null("PostoCombustivel") as Node3D
	if posto != null:  # na frente da lojinha, virados para a estrada
		_parado(posto, Vector3(2.8, 0.1, 1.0), sorte, FALAS_FRENTISTA, &"Idle")
		_parado(posto, Vector3(2.8, 0.1, -3.4), sorte, FALAS_POSTO, &"Idle_Talking")
	if _gerador._cidade.eh_cidade(indice):
		var z_base: float = float(indice) * float(_gerador.TAMANHO_CHUNK)
		for i: int in range(PEDESTRES_POR_CHUNK):
			var pedestre: Node3D = _criar(sorte, FALAS_RUA)
			pedestre.gerador = _gerador
			pedestre.lado = 1.0 if i % 2 == 0 else -1.0
			pedestre.afastamento = AFASTAMENTO_CALCADA
			pedestre.z_min = z_base + 1.0
			pedestre.z_max = z_base + float(_gerador.TAMANHO_CHUNK) - 1.0
			pedestre.z_atual = sorte.randf_range(pedestre.z_min, pedestre.z_max)
			pedestre.sentido = 1.0 if sorte.randf() < 0.5 else -1.0
			no.add_child(pedestre)


func _criar(sorte: RandomNumberGenerator, falas: Array[String]) -> Node3D:
	var npc: Node3D = Npc.new()
	npc.personagem = sorte.randi_range(1, Personagens.LISTA.size() - 1)  # o manequim nao vira NPC
	npc.fala = falas[sorte.randi() % falas.size()]
	var extras: PackedStringArray = Pacote.listar()
	if not extras.is_empty() and sorte.randf() < 0.7:
		npc.arquivo = extras[sorte.randi() % extras.size()]
	return npc


func _parado(pai: Node3D, pos: Vector3, sorte: RandomNumberGenerator, falas: Array[String], animacao: StringName) -> void:
	var npc: Node3D = _criar(sorte, falas)
	npc.animacao_parado = animacao
	npc.position = pos
	npc.rotation.y = -PI * 0.5
	pai.add_child(npc)
