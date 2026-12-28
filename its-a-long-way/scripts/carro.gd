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
## Camera orbital com mouse enquanto dirige.
const SENSIBILIDADE_MOUSE: float = 0.002
const VELOCIDADE_ORBITA: float = 12.0
## Limite de pitch (graus): negativo = camera acima olhando para baixo;
## positivo = camera baixa (limitado para nao atravessar o chao).
const LIMITE_PITCH_MIN_GRAUS: float = -60.0
const LIMITE_PITCH_MAX_GRAUS: float = 10.0
const MATERIAL_HB20: String = "HB20"
## Quebra-molas: limita a velocidade e faz o visual dar um pequeno pulo.
const VELOCIDADE_QUEBRA_MOLAS: float = 6.0
const DURACAO_LIMITE_QUEBRA_MOLAS: float = 0.6
const DURACAO_PULO_QUEBRA_MOLAS: float = 0.45
const ALTURA_PULO_QUEBRA_MOLAS: float = 0.28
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
## Yaw/pitch alvo da orbita da camera (radianos).
var _alvo_orbita: Vector2 = Vector2.ZERO
## Jogador detectado pela Area3D de deteccao (ou null se ninguem perto).
var jogador_perto: Node3D = null
## Tempo restante com a velocidade limitada pelo quebra-molas.
var _tempo_limite_quebra_molas: float = 0.0
## Progresso do pulo visual do quebra-molas (-1 = parado).
var _tempo_pulo_quebra_molas: float = -1.0
var _altura_base_visual: float = 0.0

@onready var _visual_carro: Node3D = get_node_or_null("VisualCarro") as Node3D
@onready var _spring_arm: SpringArm3D = get_node_or_null("SpringArm3D") as SpringArm3D
@onready var _camera_carro: Camera3D = (
	_spring_arm.get_child(0) as Camera3D if _spring_arm != null else null
)


func _ready() -> void:
	# O PackedScene do GLB importado trouxe o script do carro na raiz; se este
	# no for apenas a malha instanciada, deixa o CharacterBody3D "Carro" cuidar
	# da inicializacao.
	if _e_malha_instanciada_do_carro():
		return
	_remover_meshes_de_outros_modelos()
	_registrar_acoes_carro()
	if _visual_carro != null:
		_altura_base_visual = _visual_carro.position.y
	# A camera do carro comeca desativada; o jogador entra no carro depois.
	if _spring_arm != null:
		_spring_arm.visible = false
	if _camera_carro != null:
		_camera_carro.current = false


## O GLB do HB20 traz malhas residuais de outros modelos (pneus de Honda
## Civic e pequenos objetos "visionarq"/"Material") que inflam o AABB para
## ~26 x 4 x 33 m. Remove apenas essas malhas em tempo de execucao.
func _remover_meshes_de_outros_modelos() -> void:
	var malhas: Array[Node] = find_children("*", "MeshInstance3D", true, false)
	var para_remover: Array[Node3D] = []
	for no: Node in malhas:
		var malha: MeshInstance3D = no as MeshInstance3D
		if malha == null or malha.mesh == null or malha.is_queued_for_deletion():
			continue
		var pertence_ao_hb20: bool = false
		for superficie: int in range(malha.mesh.get_surface_count()):
			var material: Material = malha.get_active_material(superficie)
			if material != null and material.resource_name.contains(MATERIAL_HB20):
				pertence_ao_hb20 = true
				break
		if not pertence_ao_hb20:
			para_remover.append(malha)
	for no: Node3D in para_remover:
		no.visible = false
		no.queue_free()
	# Garante que o ModeloHB20 nao execute o script do carro (herdado do
	# PackedScene importado) como se fosse um segundo veiculo.
	var modelo: Node = find_child("ModeloHB20", true, false)
	if modelo != null and modelo.get_script() == get_script():
		modelo.set_script(null)


func _e_malha_instanciada_do_carro() -> bool:
	var atual: Node = get_parent()
	while atual != null:
		if atual.get_script() == get_script():
			return true
		atual = atual.get_parent()
	return false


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
	if event is InputEventMouseMotion:
		# Camera orbital livre: yaw no SpringArm3D (horizontal) e pitch
		# (vertical, com limite para nao atravessar o chao).
		var motion: InputEventMouseMotion = event
		# Mouse direita -> camera gira para a direita (rotacao Y negativa);
		# mouse baixo -> olha para baixo (rotacao X negativa).
		_alvo_orbita.x -= motion.relative.x * SENSIBILIDADE_MOUSE
		_alvo_orbita.y = clampf(
			_alvo_orbita.y - motion.relative.y * SENSIBILIDADE_MOUSE,
			deg_to_rad(LIMITE_PITCH_MIN_GRAUS),
			deg_to_rad(LIMITE_PITCH_MAX_GRAUS)
		)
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

	# Quebra-molas: mantem a velocidade em no maximo 6 m/s ao passar.
	if _tempo_limite_quebra_molas > 0.0:
		_velocidade_atual = clampf(
			_velocidade_atual,
			-VELOCIDADE_QUEBRA_MOLAS,
			VELOCIDADE_QUEBRA_MOLAS
		)
		_tempo_limite_quebra_molas = maxf(_tempo_limite_quebra_molas - delta, 0.0)

	# Pulo visual do quebra-molas (arco parabolico curto).
	if _visual_carro != null:
		if _tempo_pulo_quebra_molas >= 0.0:
			_tempo_pulo_quebra_molas += delta
			var progresso: float = _tempo_pulo_quebra_molas / DURACAO_PULO_QUEBRA_MOLAS
			if progresso >= 1.0:
				_tempo_pulo_quebra_molas = -1.0
				_visual_carro.position.y = _altura_base_visual
			else:
				_visual_carro.position.y = (
					_altura_base_visual
					+ 4.0 * ALTURA_PULO_QUEBRA_MOLAS * progresso * (1.0 - progresso)
				)

	# Direcao (A/D): girar o corpo proporcional a velocidade atual.
	# A = esquerda (rotacao Y positiva); D = direita (rotacao Y negativa).
	var entrada_direcao: float = 0.0
	if Input.is_action_pressed("carro_esquerda"):
		entrada_direcao += 1.0
	if Input.is_action_pressed("carro_direita"):
		entrada_direcao -= 1.0
	var alvo_direcao: float = entrada_direcao * VELOCIDADE_DIRECAO_GRAUS
	_direcao_atual = lerpf(_direcao_atual, alvo_direcao, SUAVIZACAO_DIRECAO * delta)
	if absf(_velocidade_atual) > 0.1:
		var sentido: float = 1.0 if _velocidade_atual >= 0.0 else -1.0
		rotation.y += deg_to_rad(_direcao_atual) * sentido * delta

	# Camera orbital: suaviza yaw/pitch do SpringArm3D em volta do carro.
	if _spring_arm != null:
		_spring_arm.rotation.y = lerpf(_spring_arm.rotation.y, _alvo_orbita.x, VELOCIDADE_ORBITA * delta)
		_spring_arm.rotation.x = lerpf(_spring_arm.rotation.x, _alvo_orbita.y, VELOCIDADE_ORBITA * delta)

	# Mover na frente do carro.
	var frente: Vector3 = -global_basis.z
	velocity.x = frente.x * _velocidade_atual
	velocity.z = frente.z * _velocidade_atual

	move_and_slide()


## Chamada pela Area3D do quebra-molas: limita a velocidade e inicia o pulo.
func aplicar_quebra_molas() -> void:
	if not _dirigindo:
		return
	_tempo_limite_quebra_molas = DURACAO_LIMITE_QUEBRA_MOLAS
	if absf(_velocidade_atual) > VELOCIDADE_QUEBRA_MOLAS:
		_velocidade_atual = signf(_velocidade_atual) * VELOCIDADE_QUEBRA_MOLAS
	if _tempo_pulo_quebra_molas < 0.0:
		_tempo_pulo_quebra_molas = 0.0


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
	# Camera volta atras do carro, sem inclinacao.
	_alvo_orbita = Vector2.ZERO
	if _spring_arm != null:
		_spring_arm.rotation = Vector3.ZERO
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
		_spring_arm.rotation = Vector3.ZERO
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
