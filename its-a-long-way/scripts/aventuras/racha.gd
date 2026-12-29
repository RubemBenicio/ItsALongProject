extends Node
## Racha de 1 km (sozinho contra o relogio ou com os amigos) e bonus de comboio.
## Fica dentro do no "Multiplayer" para o nome ser igual em todos os PCs.

const Tema = preload("res://scripts/tema_painel.gd")
const DISTANCIA: float = 1000.0
const COMBOIO_RAIO: float = 40.0
const COMBOIO_METROS: float = 250.0
const COMBOIO_PREMIO: int = 3

var rede: Node
var _chegada: float = -1.0
var _tempo: float = 0.0       # negativo = contagem regressiva
var _recorde: float = 0.0
var _texto: Label
var _resto: float = 0.0
var _junto: float = 0.0
var _ultima := Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("racha")
	var camada := CanvasLayer.new()
	camada.layer = 18
	add_child(camada)
	_texto = Tema.texto("", 28, Tema.LARANJA)
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texto.offset_top = 250.0


func _viagem() -> Node:
	var no: Node = get_tree().get_first_node_in_group("aventuras")
	return no.viagem if no != null else null


func comecar() -> void:
	var v: Node = _viagem()
	if v == null or not v._ativo:
		return
	var z: float = v._carro.global_position.z + DISTANCIA
	if rede.ativo:
		_largar.rpc(z)
	else:
		_largar(z)


@rpc("any_peer", "call_local", "reliable")
func _largar(chegada: float) -> void:
	_chegada = chegada
	_tempo = -3.0


@rpc("any_peer", "call_local", "reliable")
func _venceu(tempo: float) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	var nome: String = str(rede.jogadores.get(id, {}).get("nome", "Jogador"))
	_chegada = -1.0
	_mostrar("%s venceu o racha em %.1f s!" % [nome, tempo], 6.0)


func _mostrar(texto: String, segundos: float) -> void:
	_texto.text = texto
	_resto = segundos


func _physics_process(delta: float) -> void:
	_resto -= delta
	if _resto <= 0.0:
		_texto.text = ""
	var v: Node = _viagem()
	if v == null or not v._ativo or v._carro == null:
		return
	_comboio(v)
	if _chegada < 0.0:
		return
	_tempo += delta
	var falta: float = _chegada - v._carro.global_position.z
	if _tempo < 0.0:
		_mostrar("Racha de 1 km em %d..." % ceili(-_tempo), 0.3)
		return
	_mostrar("VAI!  faltam %d m   %.1f s" % [maxi(roundi(falta), 0), _tempo], 0.3)
	if v._carro.get("_dirigindo") != true or falta > DISTANCIA + 100.0:
		return
	if falta <= 0.0:
		if rede.ativo:
			_venceu.rpc(_tempo)
		else:
			var melhor: bool = _recorde <= 0.0 or _tempo < _recorde
			if melhor:
				_recorde = _tempo
			_chegada = -1.0
			_mostrar("Chegou em %.1f s%s" % [_tempo, "  -  novo recorde!" if melhor else "  (recorde %.1f s)" % _recorde], 6.0)


## Andar junto com os amigos rende um trocado.
func _comboio(v: Node) -> void:
	var z: Vector3 = v._carro.global_position
	var passo: float = z.distance_to(_ultima)
	_ultima = z
	if not rede.ativo or rede.jogadores.size() < 2 or v._carro.get("_dirigindo") != true or passo > 5.0:
		return
	for id: int in rede.jogadores:
		if id != multiplayer.get_unique_id() and (not rede.dirigindo(id) or rede.posicao(id).distance_to(z) > COMBOIO_RAIO):
			return
	_junto += passo
	if _junto >= COMBOIO_METROS:
		_junto = 0.0
		if v.entregas != null:
			v.entregas.ganhar(COMBOIO_PREMIO)
		_mostrar("Comboio! +R$ %d" % COMBOIO_PREMIO, 3.0)
