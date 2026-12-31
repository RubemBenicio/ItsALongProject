extends Node
## Junta as aventuras: tecla Q, avisos na tela, dinheiro e save.
## Criado pelo viagem.gd.

const Estrada = preload("res://scripts/aventuras/estrada.gd")
const Trabalhos = preload("res://scripts/aventuras/trabalhos.gd")
const Vida = preload("res://scripts/aventuras/vida.gd")
const Transito = preload("res://scripts/aventuras/transito.gd")
const Longe = preload("res://scripts/aventuras/longe.gd")
const Caderno = preload("res://scripts/aventuras/caderno.gd")
const Garagem = preload("res://scripts/aventuras/garagem.gd")
const Desafios = preload("res://scripts/aventuras/desafios.gd")
const Npc = preload("res://scripts/npc.gd")
const Personagens = preload("res://scripts/personagens.gd")
const Sons = preload("res://scripts/sons.gd")
const Tema = preload("res://scripts/tema_painel.gd")
const Montar = preload("res://scripts/montar.gd")
const TECLA: Key = KEY_Q

var viagem: Node
var carro: CharacterBody3D
var jogador: Node3D
var gerador: Node3D
var modulos: Array[Node] = []
var caderno: Node
var garagem: Node
var desafios: Node
var _camada := CanvasLayer.new()
var _status: Label
var _dica: Label
var _recado: Label
var _tempo_recado: float = 0.0
var _oferta: Dictionary = {}
var _relogio_texto: float = 0.0
var _som := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 120  # depois do carro, do combustivel e do pneu
	add_to_group("aventuras")
	_camada.layer = 18
	add_child(_camada)
	_status = Tema.texto("", 16, Tema.CREME)
	_dica = Tema.texto("", 22, Color.WHITE)
	_recado = Tema.texto("", 24, Tema.LARANJA)
	_camada.add_child(_status)
	_camada.add_child(_dica)
	_camada.add_child(_recado)
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_status.position = Vector2(20, 130)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dica.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_dica.offset_top = -170.0
	_dica.offset_bottom = -140.0
	_recado.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_recado.offset_top = 190.0
	_recado.offset_left = 200.0
	_recado.offset_right = -200.0
	_recado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_camada.visible = false
	add_child(_som)
	caderno = Caderno.new()
	garagem = Garagem.new()
	desafios = Desafios.new()
	for m: Node in [Estrada.new(), Trabalhos.new(), Vida.new(), caderno, Transito.new(), Longe.new(), garagem, desafios]:
		m.base = self
		modulos.append(m)
		add_child(m)


func exportar() -> Dictionary:
	var dados: Dictionary = {}
	for m: Node in modulos:
		dados.merge(m.exportar())
	return {"aventuras": dados}


func importar(dados: Dictionary) -> void:
	var meus: Dictionary = dados.get("aventuras", {})
	_tempo_recado = 0.0
	for m: Node in modulos:
		m.importar(meus)


func _physics_process(delta: float) -> void:
	if viagem == null or not viagem._ativo or viagem._carro == null or viagem._gerador == null:
		_camada.visible = false
		return
	carro = viagem._carro
	jogador = viagem._jogador
	gerador = viagem._gerador
	_camada.visible = viagem.hud
	_tempo_recado -= delta
	_recado.visible = _tempo_recado > 0.0
	for m: Node in modulos:
		m.passo(delta)
	# textos e ofertas nao precisam ser refeitos 60 vezes por segundo
	_relogio_texto -= delta
	if _relogio_texto > 0.0:
		return
	_relogio_texto = 0.1
	var linhas: PackedStringArray = []
	_oferta = {}
	for m: Node in modulos:
		if _oferta.is_empty():
			_oferta = m.oferta()
		var s: String = m.status()
		if s != "":
			linhas.append(s)
	_status.text = "\n".join(linhas)
	_dica.text = "Q  -  %s" % _oferta.texto if not _oferta.is_empty() else ""


func _unhandled_key_input(evento: InputEvent) -> void:
	var t := evento as InputEventKey
	if t == null or not t.pressed or t.echo or t.keycode != TECLA:
		return
	if viagem == null or not viagem._ativo or _oferta.is_empty():
		return
	(_oferta.acao as Callable).call()
	_oferta = {}
	get_viewport().set_input_as_handled()


# ---------------- Ajudas usadas pelos modulos ----------------

func avisar(texto: String, segundos: float = 5.0) -> void:
	_recado.text = texto
	_tempo_recado = segundos


func som(tipo: String) -> void:
	_som.stream = Sons.criar(tipo)
	_som.play()


func ganhar(valor: int) -> void:
	if viagem.entregas != null:
		# bonus de direcao limpa (velocimetro)
		var combo: float = float(carro.get_meta("combo", 1.0)) if carro != null else 1.0
		viagem.entregas.ganhar(roundi(valor * combo))


## Cobra o que der (nunca fica negativo). Devolve true se pagou tudo.
func pagar(valor: int) -> bool:
	if viagem.entregas == null:
		return true
	if viagem.entregas.gastar(valor):
		return true
	viagem.entregas.gastar(viagem.entregas.dinheiro)
	return false


func dirigindo() -> bool:
	return carro.get("_dirigindo") == true


## Onde o jogador esta: no carro ou a pe.
func eu() -> Vector3:
	return carro.global_position if dirigindo() else jogador.global_position


func kmh() -> float:
	return Vector2(carro.velocity.x, carro.velocity.z).length() * 3.6


func parado() -> bool:
	return kmh() < 2.0


## Ponto na estrada. lado > 0 = esquerda de quem vai rumo ao por do sol.
func ponto(z: float, lado: float = 0.0, altura: float = 0.0) -> Vector3:
	return Vector3(gerador._x_estrada(z) + lado, altura, z)


func giro_estrada(z: float) -> float:
	return atan2(gerador._x_estrada(z + 0.5) - gerador._x_estrada(z - 0.5), 1.0)


func na_cidade(z: float) -> bool:
	return gerador._cidade.eh_cidade(int(floor(z / 40.0)))


func npc(pai: Node3D, personagem: String, fala: String, pos: Vector3, giro: float, animacao: StringName = &"Idle") -> Node3D:
	var no: Node3D = Npc.new()
	for i: int in range(Personagens.LISTA.size()):
		if Personagens.LISTA[i].nome == personagem:
			no.personagem = i
	no.fala = fala
	no.animacao_parado = animacao
	no.position = pos
	no.rotation.y = giro
	pai.add_child(no)
	return no


func placa(pai: Node3D, texto: String, pos: Vector3, cor: Color = Color(1.0, 0.95, 0.8), tamanho: float = 0.006) -> Label3D:
	var l := Label3D.new()
	l.text = texto
	l.font_size = 96
	l.outline_size = 24
	l.pixel_size = tamanho
	l.modulate = cor
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	l.visibility_range_end = 120.0
	pai.add_child(l)
	return l


func caixa(pai: Node3D, cor: Color, pos: Vector3, tam: Vector3) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tam
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.material_override = tinta(cor)
	peca.position = pos
	peca.visibility_range_end = 150.0
	pai.add_child(peca)
	return peca


## Junta as caixas e cones parados de um cenario numa malha so (menos chamadas
## de desenho). Chame depois de montar; NPCs, placas e luzes ficam como estao.
func juntar(pai: Node3D) -> void:
	var montar: RefCounted = Montar.new()
	var usadas: Array[MeshInstance3D] = []
	for filho: Node in pai.get_children():
		var peca := filho as MeshInstance3D
		if peca == null or not peca.mesh is PrimitiveMesh or peca.material_override == null:
			continue
		montar.forma(peca.mesh, peca.material_override, peca.transform)
		usadas.append(peca)
	if usadas.size() < 2:
		return
	var nova := MeshInstance3D.new()
	nova.mesh = montar.pronta()
	nova.visibility_range_end = 150.0
	nova.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(nova)
	for peca: MeshInstance3D in usadas:
		pai.remove_child(peca)
		peca.queue_free()


## Corpo para coisas que andam: segura quem esta a pe. O carro fica de fora
## porque a batida dele e calculada com impulso, no proprio modulo.
func corpo_movel(no: Node3D, tam: Vector3) -> void:
	var corpo := AnimatableBody3D.new()
	corpo.sync_to_physics = false
	var forma := BoxShape3D.new()
	forma.size = tam
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.position.y = tam.y * 0.5
	corpo.add_child(colisao)
	no.add_child(corpo)
	corpo.add_collision_exception_with(carro)
	carro.add_collision_exception_with(corpo)


var _tintas: Dictionary = {}


func tinta(cor: Color) -> StandardMaterial3D:
	if not _tintas.has(cor):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.9
		_tintas[cor] = m
	return _tintas[cor]
