extends Node
## Pneu furado e borracharia no posto. Criado pelo viagem.gd.
## R parado ao lado da borracharia: conserta. R a pe, ao lado do carro: estepe.

const Colisao = preload("res://scripts/colisao.gd")
const Montar = preload("res://scripts/montar.gd")
const Texturas = preload("res://scripts/texturas.gd")
const Sons = preload("res://scripts/sons.gd")
const PRECO: int = 15
const FURA_DE: float = 3000.0      # metros (sorteado entre os dois)
const FURA_ATE: float = 7000.0
const VEL_FURADO: float = 7.0      # m/s (25 km/h)
const LOCAL := Vector3(3.9, 0.1, 7.8)  # no patio do posto

signal furou        ## o pneu acabou de furar (nao dispara ao carregar um save)
signal consertado   ## o borracheiro consertou

var viagem: Node
var furado: bool = false
var estepe: int = 1
var _falta: float = 5000.0
var _ultima := Vector3.ZERO
var _troca: float = 0.0
var _bate: float = 0.0
var _relogio: float = 0.0
var _texto := Label.new()
var _som := AudioStreamPlayer.new()
var _malha: ArrayMesh


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 101
	_falta = randf_range(FURA_DE, FURA_ATE)
	_som.stream = Sons.criar("tabela")
	add_child(_som)
	var camada := CanvasLayer.new()
	add_child(camada)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.add_theme_font_size_override("font_size", 22)
	_texto.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	_texto.add_theme_constant_override("outline_size", 8)
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_texto.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_texto.offset_top = -120.0


func exportar() -> Dictionary:
	return {"furado": furado, "estepe": estepe}


func importar(dados: Dictionary) -> void:
	furado = bool(dados.get("furado", false))
	estepe = int(dados.get("estepe", 1))
	_falta = randf_range(FURA_DE, FURA_ATE)


func _borracharia_perto(carro: Node3D) -> float:
	var g: Node3D = viagem._gerador
	var i: int = int(floor(carro.global_position.z / 40.0))
	var menor: float = INF
	for k: int in [i - 1, i, i + 1]:
		var chunk: Node = g._chunks.get(k)
		var posto: Node3D = chunk.get_node_or_null("PostoCombustivel") as Node3D if chunk != null else null
		if posto != null:
			menor = minf(menor, posto.to_global(LOCAL).distance_to(carro.global_position))
	return menor


func _process(delta: float) -> void:
	var carro: CharacterBody3D = viagem._carro
	if carro == null or viagem._gerador == null:
		return
	_relogio -= delta
	if _relogio <= 0.0:
		_relogio = 1.0
		_construir()
	if not viagem._ativo:
		_texto.text = ""
		return
	var dirigindo: bool = carro.get("_dirigindo") == true
	var passo: float = Vector2(carro.global_position.x - _ultima.x, carro.global_position.z - _ultima.z).length()
	_ultima = carro.global_position
	var parado: bool = absf(float(carro.get("_velocidade_atual"))) < 0.5
	if dirigindo and passo < 5.0 and not furado and viagem.slot >= 0 and carro.velocity.length() > 5.0:
		_falta -= passo
		if _falta <= 0.0:
			furar()
	var texto: String = ""
	var apertando: bool = Input.is_physical_key_pressed(KEY_R)
	var loja: float = _borracharia_perto(carro)
	var jogador: Node3D = viagem._jogador
	if loja < 6.5 and dirigindo and (furado or estepe < 1):
		texto = "Borracharia: pare e aperte R (R$ %d)" % PRECO
		if apertando and parado:
			_consertar()
	elif furado and dirigindo:
		texto = "PNEU FURADO! Pare, saia (E) e segure R do lado do carro" if estepe > 0 else "PNEU FURADO e sem estepe: siga devagar até um posto"
	elif furado and not dirigindo and jogador != null and jogador.global_position.distance_to(carro.global_position) < 4.0:
		if estepe < 1:
			texto = "Sem estepe: leve o carro até a borracharia do posto"
		else:
			_troca = _troca + delta if apertando else 0.0
			texto = "Segure R para pôr o estepe  %d%%" % roundi(_troca / 3.0 * 100.0)
			if _troca >= 3.0:
				furado = false
				estepe -= 1
				_troca = 0.0
				_falta = randf_range(FURA_DE, FURA_ATE)
	_texto.text = texto
	# barulho do pneu batendo
	if furado and dirigindo and not parado:
		_bate -= delta
		if _bate <= 0.0:
			_bate = 0.35
			_som.play()


func furar() -> void:
	furado = true
	_som.play()
	furou.emit()


## A garagem chama ao trocar de carro: cada carro tem os seus pneus.
func por_pneus(novo_furado: bool, novo_estepe: int) -> void:
	furado = novo_furado
	estepe = novo_estepe
	_troca = 0.0


func _consertar() -> void:
	# sem dinheiro o borracheiro faz fiado
	if viagem.entregas != null:
		viagem.entregas.gastar(PRECO)
	furado = false
	estepe = 1
	_falta = randf_range(FURA_DE, FURA_ATE)
	consertado.emit()


func _physics_process(_delta: float) -> void:
	if viagem != null and viagem._carro != null:
		viagem._carro.set("pneu_furado", furado and viagem._ativo)  # o carro.gd puxa e perde aderencia
	if not furado or viagem == null or not viagem._ativo:
		return
	var carro: CharacterBody3D = viagem._carro
	var plano := Vector2(carro.velocity.x, carro.velocity.z)
	if plano.length() > VEL_FURADO:
		plano = plano.limit_length(VEL_FURADO)
		carro.velocity.x = plano.x
		carro.velocity.z = plano.y


## Poe a borracharia nos postos que acabaram de nascer.
func _construir() -> void:
	for chunk: Node in viagem._gerador._chunks.values():
		var posto: Node = chunk.get_node_or_null("PostoCombustivel")
		if posto == null or posto.has_node("Borracharia"):
			continue
		var casa := Node3D.new()
		casa.name = "Borracharia"
		casa.position = LOCAL
		posto.add_child(casa)
		if _malha == null:
			_malha = _montar()
		var peca := MeshInstance3D.new()
		peca.mesh = _malha
		peca.visibility_range_end = 120.0
		casa.add_child(peca)
		Colisao.solido(casa, 0.25, 2.6)
		var nome := Label3D.new()
		nome.text = "BORRACHARIA"
		nome.font_size = 96
		nome.pixel_size = 0.004
		nome.position = Vector3(-1.56, 2.75, 0)
		nome.rotation.y = -PI * 0.5
		nome.visibility_range_end = 60.0
		casa.add_child(nome)


func _montar() -> ArrayMesh:
	var m := Montar.new()
	var parede: Material = Texturas.material(Color(0.95, 0.72, 0.15), "tijolo", 0.9)
	var zinco: Material = Texturas.material(Color(0.6, 0.62, 0.65), "telha", 1.2)
	var borracha: Material = Texturas.material(Color(0.04, 0.04, 0.045))
	m.caixa(parede, Vector3(1.4, 1.2, 0), Vector3(0.2, 2.4, 3.6))
	for z: float in [-1.7, 1.7]:
		m.caixa(parede, Vector3(0.0, 1.2, z), Vector3(2.8, 2.4, 0.2))
	m.caixa(zinco, Vector3(0, 2.45, 0), Vector3(3.2, 0.1, 4.0))
	m.caixa(Texturas.material(Color(0.1, 0.1, 0.12)), Vector3(-1.52, 2.75, 0), Vector3(0.06, 0.55, 2.7))
	m.caixa(Texturas.material(Color(0.7, 0.1, 0.08)), Vector3(0.9, 0.45, -0.9), Vector3(0.6, 0.9, 1.0))
	for i: int in range(4):  # pilha de pneus na porta
		var pneu := TorusMesh.new()
		pneu.inner_radius = 0.18
		pneu.outer_radius = 0.38
		pneu.rings = 16
		pneu.ring_segments = 8
		m.forma(pneu, borracha, Transform3D(Basis.IDENTITY, Vector3(-1.2, 0.1 + i * 0.19, 1.25)))
	return m.pronta()
