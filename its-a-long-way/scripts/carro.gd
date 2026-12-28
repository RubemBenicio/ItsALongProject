extends CharacterBody3D
## Controlador do carro (CharacterBody3D):
## - Aceleracao/re com W/S (KEY_W e KEY_S).
## - Direcao com A/D (KEY_A e KEY_D), proporcional a velocidade.
## - Freio com Espaco (KEY_SPACE).
## - Gravidade padrao do projeto (get_gravity()).
## - Camera em SpringArm3D propria (no "SpringArm3D"), comeca desativada
##   (current = false) e so vira current quando o jogador entra.
## - E (KEY_E): sair_do_carro() quando dirigindo; entrar_no_carro(jogador)
##   e chamada de fora (ex.: pelo script do jogador ao se aproximar).
## - Cooldown entre entrar e sair para o mesmo toque de E nao fazer
##   entrar/sair no mesmo frame (ordem de propagacao de _unhandled_input).
## - Acoes do InputMap registradas em _ready() no padrao do projeto.

const VELOCIDADE_MAXIMA: float = 20.0
const VELOCIDADE_RE: float = -8.0
const ACELERACAO: float = 12.0
const FREIO: float = 25.0
const ATRITO: float = 6.0
const VELOCIDADE_DIRECAO_GRAUS: float = 40.0
const SUAVIZACAO_DIRECAO: float = 8.0
const DISTANCIA_SAIDA: float = 2.2
## Tempo minimo (ms) entre entrar no carro e poder sair com E de novo.
const COOLDOWN_TROCA_MS: int = 350
const TECLAS_CARRO: Dictionary = {
	"carro_acelerar": KEY_W,
	"carro_re": KEY_S,
	"carro_esquerda": KEY_A,
	"carro_direita": KEY_D,
	"carro_freio": KEY_SPACE,
	"carro_sair": KEY_E,
}

var _velocidade_atual: float = 0.0
var _direcao_atual: float = 0.0
var _dirigindo: bool = false
var _momento_entrada_ms: int = 0
## Jogador detectado pela Area3D de deteccao (ou null se ninguem perto).
var jogador_perto: Node3D = null

@onready var _spring_arm: SpringArm3D = get_node_or_null("SpringArm3D") as SpringArm3D
@onready var _camera_carro: Camera3D = (
	_spring_arm.get_child(0) as Camera3D if _spring_arm != null else null
)


func _ready() -> void:
	_registrar_acoes_carro()
	# A camera do carro comeca desativada; o jogador entra no carro depois.
	if _spring_arm != null:
		_spring_arm.visible = false
	if _camera_carro != null:
		_camera_carro.current = false


func _registrar_acoes_carro() -> void:
	for nome_acao: String in TECLAS_CARRO:
		if InputMap.has_action(nome_acao):
			continue
		InputMap.add_action(nome_acao)
		var tecla := InputEventKey.new()
		tecla.keycode = TECLAS_CARRO[nome_acao]
		InputMap.action_add_event(nome_acao, tecla)


func _unhandled_input(event: InputEvent) -> void:
	if not _dirigindo:
		return
	if event.is_action_pressed("carro_sair"):
		# Cooldown: ignora o mesmo toque de E que fez o jogador entrar.
		if Time.get_ticks_msec() - _momento_entrada_ms >= COOLDOWN_TROCA_MS:
			sair_do_carro()


func _physics_process(delta: float) -> void:
	if not _dirigindo:
		return

	# Gravidade padrao definida nas configuracoes do projeto.
	if not is_on_floor():
		velocity += get_gravity() * delta

	var acelerando: bool = Input.is_action_pressed("carro_acelerar")
	var re: bool = Input.is_action_pressed("carro_re")
	var freando: bool = Input.is_action_pressed("carro_freio")

	# Aceleracao (W) e re (S).
	if acelerando:
		_velocidade_atual = minf(_velocidade_atual + ACELERACAO * delta, VELOCIDADE_MAXIMA)
	elif re:
		_velocidade_atual = maxf(_velocidade_atual - ACELERACAO * delta, VELOCIDADE_RE)
	elif freando:
		_velocidade_atual = move_toward(_velocidade_atual, 0.0, FREIO * delta)
	else:
		_velocidade_atual = move_toward(_velocidade_atual, 0.0, ATRITO * delta)

	# Direcao (A/D): girar o corpo proporcional a velocidade atual.
	var entrada_direcao: float = Input.get_axis("carro_esquerda", "carro_direita")
	var alvo_direcao: float = entrada_direcao * VELOCIDADE_DIRECAO_GRAUS
	_direcao_atual = lerpf(_direcao_atual, alvo_direcao, SUAVIZACAO_DIRECAO * delta)
	if absf(_velocidade_atual) > 0.1:
		var sentido: float = 1.0 if _velocidade_atual >= 0.0 else -1.0
		rotation.y -= deg_to_rad(_direcao_atual) * sentido * delta

	# Mover na frente do carro.
	var frente: Vector3 = -global_basis.z
	velocity.x = frente.x * _velocidade_atual
	velocity.z = frente.z * _velocidade_atual

	move_and_slide()


func _ao_jogador_area_entrar(corpo: Node3D) -> void:
	if corpo.is_in_group("jogador"):
		jogador_perto = corpo


func _ao_jogador_area_sair(corpo: Node3D) -> void:
	if corpo == jogador_perto:
		jogador_perto = null


## Coloca o jogador dentro do carro: desativa e esconde o no do jogador
## e liga a camera do carro (SpringArm3D + Camera3D current = true).
func entrar_no_carro(jogador: Node3D) -> void:
	if _dirigindo or jogador == null:
		return
	_dirigindo = true
	_momento_entrada_ms = Time.get_ticks_msec()
	set_meta("_jogador_dentro", jogador)
	jogador.process_mode = Node.PROCESS_MODE_DISABLED
	jogador.visible = false
	jogador.set_physics_process(false)
	if _spring_arm != null:
		_spring_arm.visible = true
	if _camera_carro != null:
		_camera_carro.current = true


## Faz o jogador sair do carro, posicionando-o ao lado e reativando-o.
## A camera do jogador volta a ser a atual.
func sair_do_carro() -> void:
	if not _dirigindo:
		return
	_dirigindo = false
	# Marca o momento da saida para o jogador ignorar o mesmo toque de E.
	set_meta("_momento_saida_ms", Time.get_ticks_msec())
	_velocidade_atual = 0.0
	_direcao_atual = 0.0
	velocity = Vector3.ZERO
	if _spring_arm != null:
		_spring_arm.visible = false
	if _camera_carro != null:
		_camera_carro.current = false
	# Devolve o controle ao ultimo jogador que entrou, se ainda existir.
	var jogador: Node3D = get_meta("_jogador_dentro") as Node3D
	if jogador != null and is_instance_valid(jogador):
		jogador.global_position = global_position + global_basis * Vector3(DISTANCIA_SAIDA, 0.0, 0.0)
		jogador.rotation.y = rotation.y
		jogador.process_mode = Node.PROCESS_MODE_INHERIT
		jogador.visible = true
		jogador.set_physics_process(true)
		# Reativa a camera do jogador.
		var spring_jogador: SpringArm3D = jogador.get_node_or_null("SpringArm3D") as SpringArm3D
		if spring_jogador != null:
			var camera_jogador: Camera3D = spring_jogador.get_child(0) as Camera3D
			if camera_jogador != null:
				camera_jogador.current = true
	remove_meta("_jogador_dentro")
