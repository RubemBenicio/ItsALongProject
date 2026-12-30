extends CharacterBody3D
## Controlador do jogador:
## - Movimentacao WASD relativa a camera (acoes mover_frente/tras/esquerda/direita
##   mapeadas automaticamente no InputMap em _ready()).
## - ESC (ui_cancel): libera o mouse e encerra o jogo.
## - Pulo com a acao "ui_accept".
## - Gravidade padrao do projeto (get_gravity()).
## - Rotacao suave da camera via InputEventMouseMotion (yaw no corpo, pitch no SpringArm3D).
## - E (KEY_E): entra no carro mais proximo (grupo "carro") dentro do raio
##   DISTANCIA_ENTRAR_CARRO, chamando entrar_no_carro(jogador).

const Personagens = preload("res://scripts/personagens.gd")
const VELOCIDADE_MOVIMENTO: float = 5.0
const VELOCIDADE_CORRIDA: float = 8.0
const VELOCIDADE_PULO: float = 4.5
const ACELERACAO: float = 28.0        # arranca e para com um pouco de peso
const CONTROLE_NO_AR: float = 0.3     # no ar quase nao da para mudar de rumo
const PESO_QUEDA: float = 1.5         # desce mais rapido do que sobe
const TOLERANCIA_PULO: float = 0.12   # ainda pula logo depois de sair da beirada
const VELOCIDADE_SUAVIZACAO: float = 15.0
const VELOCIDADE_GIRO_VISUAL: float = 12.0
const SENSIBILIDADE_MOUSE: float = 0.002
const LIMITE_PITCH_GRAUS: float = 80.0
const DISTANCIA_ENTRAR_CARRO: float = 3.5
const TEMPO_TRANSICAO_ANIMACAO: float = 0.2
const ANIM_IDLE: StringName = &"Idle"
const ANIM_ANDAR: StringName = &"Walk"
const ANIM_CORRER: StringName = &"Jog_Fwd"
const ANIM_PULAR: StringName = &"Jump"
const TECLAS_MOVIMENTO: Dictionary = {
	"mover_frente": KEY_W,
	"mover_tras": KEY_S,
	"mover_esquerda": KEY_A,
	"mover_direita": KEY_D,
	"correr": KEY_SHIFT,
}

var _alvo_yaw: float = 0.0
var _alvo_pitch: float = 0.0
var _pitch_min: float = -deg_to_rad(LIMITE_PITCH_GRAUS)
var _pitch_max: float = deg_to_rad(LIMITE_PITCH_GRAUS)
var _anim_atual: StringName = &""
var _fora_do_chao: float = 0.0

@onready var _spring_arm: SpringArm3D = $SpringArm3D
@onready var _corpo: Node3D = get_node_or_null("CorpoHumano") as Node3D
@onready var _animacao: AnimationPlayer = get_node_or_null("CorpoHumano/AnimationPlayer") as AnimationPlayer


func _ready() -> void:
	_registrar_acoes_movimento()
	_registrar_acao_entrar_carro()
	# A camera do jogador comeca ativa; o carro a desliga ao entrar.
	var camera: Camera3D = _spring_arm.get_child(0) as Camera3D
	if camera != null:
		camera.current = true
	_alvo_yaw = rotation.y
	_alvo_pitch = _spring_arm.rotation.x
	if Personagens.escolhido() != 0:  # 0 = manequim que ja esta na cena
		aplicar_personagem(Personagens.escolhido())
	else:
		_configurar_animacoes()
		_tocar_animacao(ANIM_IDLE)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Troca o corpo do jogador (usado pelo menu de personagem).
func aplicar_personagem(id: int) -> void:
	var novo: Node3D = Personagens.criar(id)
	novo.rotation.y = PI  # o GLB olha para +Z
	if _corpo != null:
		novo.rotation.y = _corpo.rotation.y
		remove_child(_corpo)
		_corpo.queue_free()
	novo.name = "CorpoHumano"
	add_child(novo)
	_corpo = novo
	_animacao = novo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_anim_atual = &""
	_configurar_animacoes()
	_tocar_animacao(ANIM_IDLE)
	_animacao.advance(0.0)  # aplica a pose mesmo com o jogo pausado


func _configurar_animacoes() -> void:
	if _animacao == null:
		return
	for nome: StringName in [ANIM_IDLE, ANIM_ANDAR, ANIM_CORRER]:
		if _animacao.has_animation(nome):
			_animacao.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	if _animacao.has_animation(ANIM_PULAR):
		_animacao.get_animation(ANIM_PULAR).loop_mode = Animation.LOOP_NONE


func _tocar_animacao(nome: StringName) -> void:
	if _animacao == null or _anim_atual == nome or not _animacao.has_animation(nome):
		return
	var tempo_transicao: float = TEMPO_TRANSICAO_ANIMACAO if _anim_atual != &"" else 0.0
	_anim_atual = nome
	_animacao.play(nome, tempo_transicao)


func _registrar_acoes_movimento() -> void:
	for nome_acao: String in TECLAS_MOVIMENTO:
		if InputMap.has_action(nome_acao):
			continue
		InputMap.add_action(nome_acao)
		var tecla := InputEventKey.new()
		tecla.keycode = TECLAS_MOVIMENTO[nome_acao]
		InputMap.action_add_event(nome_acao, tecla)


func _registrar_acao_entrar_carro() -> void:
	if InputMap.has_action("entrar_no_carro"):
		return
	InputMap.add_action("entrar_no_carro")
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_E
	InputMap.action_add_event("entrar_no_carro", tecla)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("entrar_no_carro"):
		_tentar_entrar_no_carro()
		return

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().quit()
		return

	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		_alvo_yaw -= motion.relative.x * SENSIBILIDADE_MOUSE
		_alvo_pitch = clampf(
			_alvo_pitch - motion.relative.y * SENSIBILIDADE_MOUSE,
			_pitch_min,
			_pitch_max
		)


func _physics_process(delta: float) -> void:
	# Gravidade padrao definida nas configuricoes do projeto.
	if not is_on_floor():
		velocity += get_gravity() * (PESO_QUEDA if velocity.y < 0.0 else 1.0) * delta
	_fora_do_chao = 0.0 if is_on_floor() else _fora_do_chao + delta

	# Pulo.
	var pulou: bool = Input.is_action_just_pressed("ui_accept") and _fora_do_chao < TOLERANCIA_PULO
	if pulou:
		velocity.y = VELOCIDADE_PULO
		_fora_do_chao = TOLERANCIA_PULO

	# Rotacao suave: yaw no corpo (arrasta a camera junto) e pitch no SpringArm3D.
	rotation.y = lerp_angle(rotation.y, _alvo_yaw, VELOCIDADE_SUAVIZACAO * delta)
	_spring_arm.rotation.x = lerpf(_spring_arm.rotation.x, _alvo_pitch, VELOCIDADE_SUAVIZACAO * delta)

	# Movimentacao WASD relativa a orientacao da camera.
	var entrada: Vector2 = Input.get_vector("mover_esquerda", "mover_direita", "mover_frente", "mover_tras")
	var base_camera: Basis = _spring_arm.global_transform.basis
	var direcao: Vector3 = base_camera * Vector3(entrada.x, 0.0, entrada.y)
	direcao.y = 0.0
	direcao = direcao.normalized()
	var correndo: bool = Input.is_action_pressed("correr")
	var velocidade_atual: float = VELOCIDADE_CORRIDA if correndo else VELOCIDADE_MOVIMENTO

	var passo: float = ACELERACAO * (1.0 if is_on_floor() else CONTROLE_NO_AR) * delta
	var plano := Vector2(velocity.x, velocity.z).move_toward(Vector2(direcao.x, direcao.z) * velocidade_atual, passo)
	velocity.x = plano.x
	velocity.z = plano.y

	_atualizar_orientacao_visual(direcao, delta)
	_atualizar_animacao(direcao, correndo, pulou or not is_on_floor())
	move_and_slide()


## Mantem o visual do corpo virado para a direcao do movimento. O GLB olha
## para +Z e ja esta girado em 180 graus no CorpoHumano (para -Z, frente do
## jogador); aqui so ajustamos o yaw local para compensar o yaw da camera.
func _atualizar_orientacao_visual(direcao: Vector3, delta: float) -> void:
	if _corpo == null or direcao == Vector3.ZERO:
		return
	var yaw_global_alvo: float = atan2(direcao.x, direcao.z)
	var yaw_local_alvo: float = wrapf(yaw_global_alvo - global_rotation.y, -PI, PI)
	_corpo.rotation.y = lerp_angle(
		_corpo.rotation.y,
		yaw_local_alvo,
		clampf(VELOCIDADE_GIRO_VISUAL * delta, 0.0, 1.0)
	)


func _atualizar_animacao(direcao: Vector3, correndo: bool, no_ar: bool) -> void:
	if no_ar:
		_tocar_animacao(ANIM_PULAR)
	elif direcao == Vector3.ZERO:
		_tocar_animacao(ANIM_IDLE)
	elif correndo:
		_tocar_animacao(ANIM_CORRER)
	else:
		_tocar_animacao(ANIM_ANDAR)


## Procura o carro do grupo "carro" mais proximo dentro do raio e chama
## entrar_no_carro(self). O proprio carro desativa visibilidade/colisao do
## jogador e liga a camera do SpringArm3D; ao sair (KEY_E no carro), o
## jogador reaparece ao lado do carro.
func _tentar_entrar_no_carro() -> void:
	var carro_mais_perto: Node3D = null
	var menor_distancia: float = DISTANCIA_ENTRAR_CARRO
	for no: Node in get_tree().get_nodes_in_group("carro"):
		var carro: Node3D = no as Node3D
		if carro == null or not carro.has_method("entrar_no_carro"):
			continue
		# Ignora o mesmo toque de E que fez o jogador sair do carro.
		if carro.has_meta("_momento_saida_ms"):
			if Time.get_ticks_msec() - int(carro.get_meta("_momento_saida_ms")) < 350:
				continue
		var distancia: float = global_position.distance_to(carro.global_position)
		if distancia < menor_distancia:
			menor_distancia = distancia
			carro_mais_perto = carro
	if carro_mais_perto != null:
		carro_mais_perto.call("entrar_no_carro", self)
