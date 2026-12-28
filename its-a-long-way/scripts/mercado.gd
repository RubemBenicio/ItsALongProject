extends Node3D
## Supermercado Bom Preco: entra a pe, E no caixa para comprar.
## O cidade.gd cria o predio e este no.

## nome, preco, combustivel que ganha, fala
const PRODUTOS: Array = [
	["Galão de gasolina", 18, 0.25, "Cuidado pra não derramar!"],
	["Pão de queijo", 5, 0.0, "Quentinho, saiu agora."],
	["Paçoca", 2, 0.0, "Essa esfarela que é uma beleza."],
	["Rapadura", 4, 0.0, "Doce que só!"],
	["Cuscuz", 7, 0.0, "Com manteiga fica melhor."],
	["Coxinha", 6, 0.0, "De frango com catupiry."],
]
const Tema = preload("res://scripts/tema_painel.gd")

var f: float = 1.0      # sentido da rua
var caixa := Vector3.ZERO
var _aberto: bool = false
var _jogador: Node3D
var _camada: CanvasLayer
var _painel: PanelContainer
var _dica: Label
var _saldo: Label
var _fala: Label
var _botoes: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_camada = CanvasLayer.new()
	_camada.layer = 20
	add_child(_camada)
	_dica = Tema.dica(_camada)
	_painel = Tema.painel(_camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("SUPERMERCADO BOM PREÇO", 22, Tema.LARANJA))
	_saldo = Tema.texto("", 20, Tema.VERDE)
	coluna.add_child(_saldo)
	for i: int in range(PRODUTOS.size()):
		var b: Button = Tema.botao(coluna, "%s   —   R$ %d" % [PRODUTOS[i][0], PRODUTOS[i][1]])
		b.pressed.connect(_comprar.bind(i))
		_botoes.append(b)
	_fala = Tema.texto("", 16, Tema.VERDE)
	coluna.add_child(_fala)
	Tema.botao(coluna, "Sair do caixa  (E)").pressed.connect(_fechar)
	_painel.visible = false


func _entregas() -> Node:
	return get_tree().get_first_node_in_group("entregas")


func _perto() -> bool:
	_jogador = get_tree().get_first_node_in_group("jogador") as Node3D
	return _jogador != null and _jogador.is_visible_in_tree() and to_local(_jogador.global_position).distance_to(caixa) < 2.0


func _abrir() -> void:
	_aberto = true
	_jogador.process_mode = Node.PROCESS_MODE_DISABLED
	_fala.text = "Caixa: Boa tarde! CPF na nota?"
	_painel.visible = true


func _fechar() -> void:
	_aberto = false
	_painel.visible = false
	if _jogador != null and is_instance_valid(_jogador):
		_jogador.process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _comprar(i: int) -> void:
	var e: Node = _entregas()
	if e == null:
		return
	var p: Array = PRODUTOS[i]
	if p[2] > 0.0 and e.tanque_cheio():
		_fala.text = "Caixa: Seu tanque já está cheio!"
	elif not e.gastar(p[1]):
		_fala.text = "Caixa: Faltou dinheiro. Faça umas entregas!"
	else:
		if p[2] > 0.0:
			e.abastecer(p[2])
		_fala.text = "Caixa: " + p[3]


func _input(event: InputEvent) -> void:
	var tecla := event as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo or tecla.keycode != KEY_E:
		return
	if _aberto:
		_fechar()
		get_viewport().set_input_as_handled()
	elif _perto():
		_abrir()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_dica.text = "E  -  comprar no caixa" if not _aberto and _perto() else ""
	if _aberto:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var e: Node = _entregas()
		if e != null:
			_saldo.text = "Seu dinheiro: R$ %d" % e.dinheiro


func _notification(o_que: int) -> void:
	if _camada != null and (o_que == NOTIFICATION_PAUSED or o_que == NOTIFICATION_UNPAUSED):
		_camada.visible = o_que == NOTIFICATION_UNPAUSED


func _exit_tree() -> void:
	if _aberto:
		_fechar()
