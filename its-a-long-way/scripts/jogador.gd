extends CharacterBody3D
## Controlador do jogador:
## - Movimentacao WASD relativa a camera (acoes mover_frente/tras/esquerda/direita
##   mapeadas automaticamente no InputMap em _ready()).
## - ESC (ui_cancel): libera o mouse e encerra o jogo.
## - Pulo com a acao "ui_accept".
## - Gravidade padrao do projeto (get_gravity()).
## - Rotacao suave da camera via InputEventMouseMotion (yaw no corpo, pitch no SpringArm3D).

const VELOCIDADE_MOVIMENTO: float = 5.0
const VELOCIDADE_PULO: float = 4.5
const VELOCIDADE_SUAVIZACAO: float = 15.0
const SENSIBILIDADE_MOUSE: float = 0.002
const LIMITE_PITCH_GRAUS: float = 80.0
const TECLAS_MOVIMENTO: Dictionary = {
	"mover_frente": KEY_W,
	"mover_tras": KEY_S,
	"mover_esquerda": KEY_A,
	"mover_direita": KEY_D,
}

var _alvo_yaw: float = 0.0
var _alvo_pitch: float = 0.0
var _pitch_min: float = -deg_to_rad(LIMITE_PITCH_GRAUS)
var _pitch_max: float = deg_to_rad(LIMITE_PITCH_GRAUS)

@onready var _spring_arm: SpringArm3D = $SpringArm3D


func _ready() -> void:
	_registrar_acoes_movimento()
	_alvo_yaw = rotation.y
	_alvo_pitch = _spring_arm.rotation.x
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _registrar_acoes_movimento() -> void:
	for nome_acao: String in TECLAS_MOVIMENTO:
		if InputMap.has_action(nome_acao):
			continue
		InputMap.add_action(nome_acao)
		var tecla := InputEventKey.new()
		tecla.keycode = TECLAS_MOVIMENTO[nome_acao]
		InputMap.action_add_event(nome_acao, tecla)


func _unhandled_input(event: InputEvent) -> void:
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