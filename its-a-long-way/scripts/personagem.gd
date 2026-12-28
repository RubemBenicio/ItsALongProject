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

const VELOCIDADE_MOVIMENTO: float = 5.0
const VELOCIDADE_PULO: float = 4.5
const VELOCIDADE_SUAVIZACAO: float = 15.0
const SENSIBILIDADE_MOUSE: float = 0.002
const LIMITE_PITCH_GRAUS: float = 80.0
const DISTANCIA_ENTRAR_CARRO: float = 3.5
const TECLAS_MOVIMENTO: Dictionary = {
	"mover_frente": KEY_W,
	"mover_tras": KEY_S,
	"mover_esquerda": KEY_A,
	"mover_direita": KEY_D,
}
## Velocidades (m/s) em que os pes nao deslizam em cada animacao.
const VELOCIDADE_ANIM_ANDAR: float = 1.2
const VELOCIDADE_ANIM_CORRER: float = 5.0
const GIRO_MODELO: float = 12.0

var _alvo_yaw: float = 0.0
var _alvo_pitch: float = 0.0
var _pitch_min: float = -deg_to_rad(LIMITE_PITCH_GRAUS)
var _pitch_max: float = deg_to_rad(LIMITE_PITCH_GRAUS)

var _yaw_modelo: float = 0.0

@onready var _spring_arm: SpringArm3D = $SpringArm3D
@onready var _modelo: Node3D = $Modelo
@onready var _anim: AnimationPlayer = $Modelo.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	_registrar_acoes_movimento()
	_registrar_acao_entrar_carro()
	# A camera do jogador comeca ativa; o carro a desliga ao entrar.
	var camera: Camera3D = _spring_arm.get_child(0) as Camera3D
	if camera != null:
		camera.current = true
	_alvo_yaw = rotation.y
	_alvo_pitch = _spring_arm.rotation.x
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for nome: String in ["idle", "walk", "run"]:
		_anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	_anim.play("idle")
	# O modelo olha para +Z; o jogo usa -Z como frente.
	_yaw_modelo = rotation.y + PI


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
		velocity += get_gravity() * delta

	# Pulo.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = VELOCIDADE_PULO

	# Rotacao suave: yaw no corpo (arrasta a camera junto) e pitch no SpringArm3D.
	rotation.y = lerp_angle(rotation.y, _alvo_yaw, VELOCIDADE_SUAVIZACAO * delta)
	_spring_arm.rotation.x = lerpf(_spring_arm.rotation.x, _alvo_pitch, VELOCIDADE_SUAVIZACAO * delta)

	# Movimentacao WASD relativa a orientacao da camera.
	var entrada: Vector2 = Input.get_vector("mover_esquerda", "mover_direita", "mover_frente", "mover_tras")
	var base_camera: Basis = _spring_arm.global_transform.basis
	var direcao: Vector3 = base_camera * Vector3(entrada.x, 0.0, entrada.y)
	direcao.y = 0.0
	direcao = direcao.normalized()

	if direcao != Vector3.ZERO:
		velocity.x = direcao.x * VELOCIDADE_MOVIMENTO
		velocity.z = direcao.z * VELOCIDADE_MOVIMENTO
	else:
		velocity.x = move_toward(velocity.x, 0.0, VELOCIDADE_MOVIMENTO)
		velocity.z = move_toward(velocity.z, 0.0, VELOCIDADE_MOVIMENTO)

	move_and_slide()
	_animar(direcao, delta)


## Vira o modelo para onde o jogador anda e escolhe idle, walk ou run.
func _animar(direcao: Vector3, delta: float) -> void:
	if direcao != Vector3.ZERO:
		_yaw_modelo = lerp_angle(_yaw_modelo, atan2(direcao.x, direcao.z), GIRO_MODELO * delta)
	# Parado, o modelo nao gira junto quando o mouse move a camera.
	_modelo.global_rotation.y = _yaw_modelo

	var real: Vector3 = get_real_velocity()
	var velocidade: float = Vector2(real.x, real.z).length()
	var nome: String = "idle"
	var ritmo: float = 1.0
	if velocidade > 2.5:
		nome = "run"
		ritmo = velocidade / VELOCIDADE_ANIM_CORRER
	elif velocidade > 0.2:
		nome = "walk"
		ritmo = velocidade / VELOCIDADE_ANIM_ANDAR
	if _anim.current_animation != nome:
		_anim.play(nome, 0.2)
	_anim.speed_scale = ritmo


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
