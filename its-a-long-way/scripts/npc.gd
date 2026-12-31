extends Node3D
## Um NPC: fica parado ou anda pela calcada, para e fala quando voce chega.

const Opcoes = preload("res://scripts/opcoes.gd")
const Personagens = preload("res://scripts/personagens.gd")
const Pacote = preload("res://scripts/pacote_personagens.gd")
const VELOCIDADE: float = 1.2
const DISTANCIA_FALA: float = 3.0
const DISTANCIA_ATIVA: float = 40.0

var personagem: int = 1
var arquivo: String = ""  # modelo de personagens/pacote (com as animacoes dele)
var _nomes: Dictionary = {}
var fala: String = ""
var animacao_parado: StringName = &"Idle"
# pedestre (gerador nulo = parado)
var gerador: Node3D
var lado: float = 1.0
var afastamento: float = 6.4
var z_min: float = 0.0
var z_max: float = 0.0
var z_atual: float = 0.0
var sentido: float = 1.0

var _modelo: Node3D
var _acumulado: float = 0.0
var _intervalo: float = 0.066
var _anim: AnimationPlayer
var _balao: Label3D
var _giro_base: float = 0.0


var _montado: bool = false
var _essencial: bool = false  # o passageiro da carona aparece sempre


func _ready() -> void:
	_essencial = get_parent().has_meta("essencial")
	if not _essencial:
		add_to_group("npc")
	ligar(_essencial or Opcoes.npcs())


## Desligado, o boneco nem e criado: nao gasta memoria nem placa de video.
func ligar(sim: bool) -> void:
	visible = sim
	process_mode = Node.PROCESS_MODE_INHERIT if sim else Node.PROCESS_MODE_DISABLED
	if sim and not _montado:
		_montado = true
		_montar()
	for corpo: Node in find_children("*", "AnimatableBody3D", false, false):
		(corpo as AnimatableBody3D).collision_layer = 2 if sim else 0


func _montar() -> void:
	if arquivo != "":
		_modelo = Pacote.criar(arquivo)
		# arquivo sem animacao ficaria de bracos abertos: usa um personagem do jogo
		if _modelo != null and _modelo.find_child("AnimationPlayer", true, false) == null:
			_modelo.free()
			_modelo = null
	if _modelo == null:
		arquivo = ""
		_modelo = Personagens.criar(personagem)
	add_child(_modelo)
	for malha: Node in _modelo.find_children("*", "MeshInstance3D", true, false):
		var m := malha as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = DISTANCIA_ATIVA
	_anim = _modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for nome: StringName in [&"Idle", &"Idle_Talking", &"Walk", &"Dance", &"Sitting_Idle"]:
		var real: StringName = nome
		if arquivo != "" and _anim != null:
			real = Pacote.achar_animacao(_anim, nome)
		_nomes[nome] = real
		if _anim != null and _anim.has_animation(real):
			_anim.get_animation(real).loop_mode = Animation.LOOP_LINEAR
	_criar_corpo()
	_balao = Label3D.new()
	_balao.text = fala
	_balao.position.y = 2.1
	_balao.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_balao.pixel_size = 0.004
	_balao.font_size = 40
	_balao.outline_size = 10
	_balao.visible = false
	add_child(_balao)
	_giro_base = rotation.y
	if gerador != null:
		_colocar_na_calcada()
	_tocar(&"Walk" if gerador != null else animacao_parado)
	if _anim != null:
		_anim.advance(0.0)


## Camada 2: barra o jogador a pe, mas nao trava o carro.
func _criar_corpo() -> void:
	# intervalos um pouco diferentes: nem todos atualizam no mesmo quadro
	_intervalo = randf_range(0.06, 0.075)
	var corpo := AnimatableBody3D.new()
	corpo.sync_to_physics = false
	corpo.collision_layer = 2
	corpo.collision_mask = 0
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.32
	capsula.height = 1.75
	var forma := CollisionShape3D.new()
	forma.shape = capsula
	forma.position.y = 0.875
	corpo.add_child(forma)
	add_child(corpo)


## Perto: animacao a cada quadro. Longe: 15 vezes por segundo.
## Atras da camera (e longe) ou alem do alcance: parada.
func _animar(delta: float, distancia: float) -> void:
	if _anim == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	var atras: bool = distancia > 18.0 and camera != null \
		and camera.is_position_behind(global_position + Vector3.UP)
	_anim.active = distancia < DISTANCIA_ATIVA and not atras
	if not _anim.active:
		return
	var modo: int = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	if distancia > 18.0:
		modo = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if _anim.callback_mode_process != modo:
		_anim.callback_mode_process = modo
	if modo == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_acumulado += delta
		if _acumulado >= _intervalo:
			_anim.advance(_acumulado)
			_acumulado = 0.0


func _tocar(nome: StringName) -> void:
	var real: StringName = _nomes.get(nome, nome)
	if _anim != null and _anim.current_animation != real and _anim.has_animation(real):
		_anim.play(real, 0.25)


func _colocar_na_calcada() -> void:
	var x: float = gerador._x_estrada(z_atual)
	var inclinacao: float = gerador._x_estrada(z_atual + 0.5) - gerador._x_estrada(z_atual - 0.5)
	var angulo: float = atan2(inclinacao, 1.0)
	global_position = Vector3(x, 0.1, z_atual) + Vector3(cos(angulo), 0.0, -sin(angulo)) * lado * afastamento
	rotation.y = angulo if sentido > 0.0 else angulo + PI


var _jogador: Node3D


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_jogador):  # procura uma vez so
		_jogador = get_tree().get_first_node_in_group("jogador") as Node3D
	var jogador: Node3D = _jogador
	if jogador == null:
		return
	var ate: Vector3 = jogador.global_position - global_position
	var distancia: float = ate.length()
	_animar(delta, distancia)
	var perto: bool = jogador.is_visible_in_tree() and distancia < DISTANCIA_FALA
	_balao.visible = perto
	if perto:  # vira para o jogador
		var alvo: float = atan2(ate.x, ate.z) - (get_parent() as Node3D).global_rotation.y
		rotation.y = lerp_angle(rotation.y, alvo, minf(delta * 6.0, 1.0))
		_tocar(&"Idle_Talking")
		return
	if gerador == null:
		rotation.y = lerp_angle(rotation.y, _giro_base, minf(delta * 3.0, 1.0))
		_tocar(animacao_parado)
		return
	if distancia >= DISTANCIA_ATIVA:
		return
	_tocar(&"Walk")
	z_atual += sentido * VELOCIDADE * delta
	if z_atual > z_max or z_atual < z_min:
		sentido = -sentido
		z_atual = clampf(z_atual, z_min, z_max)
	_colocar_na_calcada()
