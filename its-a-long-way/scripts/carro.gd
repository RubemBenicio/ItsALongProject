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

# Fisica (metros e segundos). Ajuste aqui se quiser.
const VELOCIDADE_MAXIMA: float = 45.0      # 162 km/h
const VELOCIDADE_RE: float = -8.0
const ARRANQUE: float = 3.8                # aceleracao em baixa velocidade
const POTENCIA_POR_KG: float = 50.0        # motor perde forca conforme ganha velocidade
const ARRASTO_AR: float = 0.00038
const ATRITO_RODAGEM: float = 0.15
const FREIO_MOTOR: float = 0.6
const FREIO: float = 8.5
const FREIO_DE_MAO: float = 4.0
const ENTRE_EIXOS: float = 2.53
const ANGULO_MAXIMO_GRAUS: float = 32.0
const RAPIDEZ_VOLANTE_GRAUS: float = 90.0
const ADERENCIA_PNEUS: float = 8.5         # quanto o pneu segura na curva
## Quao rapido o carro obedece as rodas (m/s2). Menor = escorrega mais.
const ADERENCIA_LATERAL: float = 26.0
const DISTANCIA_SAIDA: float = 2.2
## Fora do asfalto (terra e capim): menos aderencia e mais resistencia.
const MEIA_PISTA: float = 5.0
const ADERENCIA_TERRA: float = 0.7
const ATRITO_TERRA: float = 1.1
## Batidas mais fortes que isto (m/s contra o obstaculo) sacodem o carro.
const BATIDA_MINIMA: float = 3.0
const QUIQUE: float = 0.25               # quanto o carro volta na batida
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
## Rodas novas do HB20 (arquivo com as quatro rodas e animacao "drive").
const CENA_RODAS_HB20: String = "res://animacoes/hb20_preto_animado.glb"
const ANIMACAO_GIRO_RODAS: StringName = &"drive"
const ANGULO_DIRECAO_RODAS_GRAUS: float = 30.0
## Quebra-molas e suspensao.
const ALTURA_QUEBRA_MOLAS: float = 0.09
const LARGURA_QUEBRA_MOLAS: float = 0.9
const RIGIDEZ_MOLA: float = 95.0       # maior = suspensao mais dura
const AMORTECEDOR: float = 7.0         # menor = balanca mais
const INCLINACAO_CURVA: float = 0.16   # graus por m/s2 na curva (antes 0.38)
const INCLINACAO_1A_PESSOA: float = 0.25  # fracao disso na primeira pessoa (0 = nada)
const AMORTECEDOR_CURVA: float = 15.0  # segura o vai e volta lateral
const TECLAS_CARRO: Dictionary = {
	"carro_acelerar": KEY_W,
	"carro_re": KEY_S,
	"carro_esquerda": KEY_A,
	"carro_direita": KEY_D,
	"carro_freio": KEY_SPACE,
	"carro_sair": KEY_E,
}

var _velocidade_atual: float = 0.0
## Ficha de cada carro, achada pelo nome do arquivo (o HB20 e o padrao).
## arranque e maxima em m/s2 e m/s; aderencia 1.0 = HB20; traseira = tracao atras.
const FICHAS: Dictionary = {
	"uno": {"arranque": 3.2, "maxima": 42.0, "aderencia": 0.95, "freio": 8.0},
	"celta": {"arranque": 3.4, "maxima": 44.0, "aderencia": 0.97, "freio": 8.0},
	"corcel": {"arranque": 3.0, "maxima": 40.0, "aderencia": 0.9, "freio": 7.2, "traseira": false},
	"escort": {"arranque": 3.5, "maxima": 45.0, "aderencia": 0.95, "freio": 8.0},
	"fusca": {"arranque": 2.8, "maxima": 35.0, "aderencia": 0.85, "freio": 7.0, "traseira": true},
	"kombi": {"arranque": 2.5, "maxima": 33.0, "aderencia": 0.82, "freio": 6.8, "traseira": true},
	"saveiro": {"arranque": 3.4, "maxima": 43.0, "aderencia": 0.92, "freio": 8.0},
	"bmw": {"arranque": 5.6, "maxima": 62.0, "aderencia": 1.15, "freio": 10.0, "traseira": true},
	"mclaren": {"arranque": 7.0, "maxima": 72.0, "aderencia": 1.32, "freio": 11.5, "traseira": true},
	"r34": {"arranque": 5.8, "maxima": 64.0, "aderencia": 1.2, "freio": 10.0, "traseira": true},
}
const FICHA_PADRAO: Dictionary = {"arranque": ARRANQUE, "maxima": VELOCIDADE_MAXIMA, "aderencia": 1.0, "freio": FREIO, "traseira": false}
var _ficha: Dictionary = FICHA_PADRAO
var _ficha_de: String = ""
var _solto: float = 0.0         # 0 = traseira presa, 1 = derrapando
var _giro: float = 0.0          # rad/s, com um pouco de inercia
var _carga_frente: float = 0.5  # peso no eixo da frente (freando vai para frente)
## A oficina.gd liga quando o pneu fura.
var pneu_furado: bool = false
var lado_furado: float = 1.0
## 1.0 = pista seca. O clima.gd diminui na chuva e na neve.
var aderencia: float = 1.0
var fora_da_pista: bool = false
var _gerador: Node
var _tremor: float = 0.0
var _espera_batida: float = 0.0
var _transform_visual: Transform3D
var _aceleracao_sentida: Vector2 = Vector2.ZERO
var _direcao_atual: float = 0.0
var _dirigindo: bool = false
var _momento_entrada_ms: int = 0
## Yaw/pitch alvo da orbita da camera (radianos).
var _alvo_orbita: Vector2 = Vector2.ZERO
## Jogador detectado pela Area3D de deteccao (ou null se ninguem perto).
var jogador_perto: Node3D = null
## Distancia rodada desde que tocou o quebra-molas (-1 = nenhum).
var _distancia_quebra_molas: float = -1.0
var _sentido_quebra_molas: float = 1.0
var _altura: float = 0.0
var _altura_vel: float = 0.0
var _arfagem: float = 0.0
var _arfagem_vel: float = 0.0
var _rolagem: float = 0.0
var _rolagem_vel: float = 0.0
var _estrada_antes: Vector2 = Vector2.ZERO
var _rodas_suspensao: Array = []
var _rodas_hb20: Array = []
## Rodas novas extraidas do GLB animado do HB20.
var _rodas_dianteiras: Array[Node3D] = []
var _rodas_giro_manual: Array[Node3D] = []
var _animacao_rodas: AnimationPlayer = null
var _usa_animacao_rodas: bool = false
var _circunferencia_roda: float = 1.0
var _duracao_animacao_rodas: float = 1.0
var _giro_manual_rodas: float = 0.0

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
	floor_snap_length = 0.4   # nao decola em emendas e lombadas
	_remover_meshes_de_outros_modelos()
	_adicionar_rodas_novas()
	_registrar_acoes_carro()
	if _visual_carro != null:
		_transform_visual = _visual_carro.transform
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


## Substitui visualmente as rodas antigas do ModeloHB20 pelas rodas do GLB
## animado novo, mantendo a colisao do carro intacta.
func _adicionar_rodas_novas() -> void:
	var modelo: Node3D = find_child("ModeloHB20", true, false) as Node3D
	if modelo == null:
		return
	var pneus_antigos: Array[MeshInstance3D] = []
	var aros_antigos: Array[MeshInstance3D] = []
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var malha: MeshInstance3D = no as MeshInstance3D
		if malha == null or malha.mesh == null or malha.is_queued_for_deletion():
			continue
		var tem_pneu: bool = false
		var tem_aro: bool = false
		for superficie: int in range(malha.mesh.get_surface_count()):
			var material: Material = malha.get_active_material(superficie)
			if material == null:
				continue
			var nome_material: String = material.resource_name.to_lower()
			if nome_material.contains("pneu"):
				tem_pneu = true
			elif nome_material.contains("roda"):
				tem_aro = true
		if tem_pneu:
			pneus_antigos.append(malha)
		elif tem_aro:
			aros_antigos.append(malha)
	if pneus_antigos.is_empty() or aros_antigos.is_empty():
		push_warning("Carro: nao encontrei as rodas antigas do ModeloHB20.")
		return

	# Agrupa as malhas de pneu em quatro rodas e calcula o centro de cada uma
	# no espaco local do ModeloHB20 (dianteira = +Z, esquerda = +X).
	var caixas: Array[AABB] = []
	var centros: Array[Vector3] = []
	var soma_centros: Vector3 = Vector3.ZERO
	for malha: MeshInstance3D in pneus_antigos:
		var para_modelo: Transform3D = modelo.global_transform.affine_inverse() * malha.global_transform
		var caixa: AABB = para_modelo * malha.get_aabb()
		caixas.append(caixa)
		centros.append(caixa.get_center())
		soma_centros += caixa.get_center()
	var media: Vector3 = soma_centros / float(centros.size())
	# Ordem: 0 = dianteira esquerda, 1 = dianteira direita,
	# 2 = traseira esquerda, 3 = traseira direita.
	var caixas_rodas: Array[AABB] = [AABB(), AABB(), AABB(), AABB()]
	var tem_roda: Array[bool] = [false, false, false, false]
	for i: int in range(caixas.size()):
		var centro: Vector3 = centros[i]
		var esquerda: bool = centro.x > media.x
		var dianteira: bool = centro.z > media.z
		var indice: int = 0
		if esquerda and dianteira:
			indice = 0
		elif not esquerda and dianteira:
			indice = 1
		elif esquerda and not dianteira:
			indice = 2
		else:
			indice = 3
		if tem_roda[indice]:
			caixas_rodas[indice] = caixas_rodas[indice].merge(caixas[i])
		else:
			caixas_rodas[indice] = caixas[i]
			tem_roda[indice] = true
	for presente: bool in tem_roda:
		if not presente:
			push_warning("Carro: nao consegui separar as quatro rodas antigas.")
			return

	var cena_rodas: PackedScene = load(CENA_RODAS_HB20) as PackedScene
	if cena_rodas == null:
		push_warning("Carro: nao consegui carregar %s." % CENA_RODAS_HB20)
		return
	var rodas: Node3D = cena_rodas.instantiate() as Node3D
	if rodas == null:
		return
	rodas.name = "RodasHB20Novas"
	var carroceria: Node3D = rodas.get_node_or_null("Carroceria") as Node3D
	var direcao_esquerda: Node3D = rodas.get_node_or_null("DirecaoDE") as Node3D
	var direcao_direita: Node3D = rodas.get_node_or_null("DirecaoDD") as Node3D
	var roda_traseira_esquerda: Node3D = rodas.get_node_or_null("RodaTE") as Node3D
	var roda_traseira_direita: Node3D = rodas.get_node_or_null("RodaTD") as Node3D
	var roda_dianteira_esquerda: MeshInstance3D = (
		rodas.get_node_or_null("DirecaoDE/RodaDE") as MeshInstance3D
	)
	var roda_dianteira_direita: MeshInstance3D = (
		rodas.get_node_or_null("DirecaoDD/RodaDD") as MeshInstance3D
	)
	if (
		direcao_esquerda == null
		or direcao_direita == null
		or roda_traseira_esquerda == null
		or roda_traseira_direita == null
		or roda_dianteira_esquerda == null
		or roda_dianteira_direita == null
	):
		rodas.free()
		push_warning("Carro: o GLB de rodas novas nao tem os nos esperados.")
		return

	# Esconde as rodas antigas para nao duplicarem as novas.
	for malha: MeshInstance3D in pneus_antigos:
		malha.visible = false
	for malha: MeshInstance3D in aros_antigos:
		malha.visible = false

	modelo.add_child(rodas)
	if carroceria != null:
		carroceria.visible = false
	direcao_esquerda.position = caixas_rodas[0].get_center()
	direcao_direita.position = caixas_rodas[1].get_center()
	roda_traseira_esquerda.position = caixas_rodas[2].get_center()
	roda_traseira_direita.position = caixas_rodas[3].get_center()

	var raio_local: float = roda_dianteira_esquerda.get_aabb().size.y * 0.5
	var escala_mundo: float = modelo.global_transform.basis.get_scale().y
	_circunferencia_roda = TAU * raio_local * escala_mundo
	_rodas_dianteiras = [direcao_esquerda, direcao_direita]
	_rodas_giro_manual = [
		roda_dianteira_esquerda,
		roda_dianteira_direita,
		roda_traseira_esquerda,
		roda_traseira_direita,
	]
	var animacao: AnimationPlayer = rodas.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if animacao != null and animacao.has_animation(ANIMACAO_GIRO_RODAS):
		var anim: Animation = animacao.get_animation(ANIMACAO_GIRO_RODAS)
		anim.loop_mode = Animation.LOOP_LINEAR
		_duracao_animacao_rodas = maxf(anim.length, 0.001)
		_animacao_rodas = animacao
		_usa_animacao_rodas = true
		animacao.play(ANIMACAO_GIRO_RODAS)
		animacao.speed_scale = 0.0
	else:
		_usa_animacao_rodas = false
	_atualizar_rodas(0.0)
	_rodas_hb20 = []
	for roda: Node3D in [direcao_esquerda, direcao_direita, roda_traseira_esquerda, roda_traseira_direita]:
		var centro := Vector3.ZERO
		if roda is MeshInstance3D:
			centro = (roda as MeshInstance3D).get_aabb().get_center()
		_rodas_hb20.append({"no": roda, "centro": centro})
	usar_rodas_hb20.call_deferred()


## Rodas que ficam no chao enquanto a carroceria balanca na suspensao.
func registrar_rodas(lista: Array) -> void:
	_rodas_suspensao = []
	if _visual_carro == null:
		return
	for roda: Dictionary in lista:
		var no: Node3D = roda.no
		if not no.has_meta("posicao_original"):
			no.set_meta("posicao_original", no.position)
		no.position = no.get_meta("posicao_original")
		var repouso: Vector3 = _visual_carro.global_transform.affine_inverse() * (no.global_transform * (roda.centro as Vector3))
		_rodas_suspensao.append({"no": no, "centro": roda.centro, "repouso": repouso})


func usar_rodas_hb20() -> void:
	registrar_rodas(_rodas_hb20)


func _atualizar_rodas(delta: float) -> void:
	var fator_direcao: float = 0.0
	fator_direcao = clampf(_direcao_atual / ANGULO_MAXIMO_GRAUS, -1.0, 1.0)
	var angulo: float = deg_to_rad(ANGULO_DIRECAO_RODAS_GRAUS * fator_direcao)
	for roda: Node3D in _rodas_dianteiras:
		roda.rotation.y = angulo
	if _usa_animacao_rodas and _animacao_rodas != null:
		if _circunferencia_roda > 0.001:
			_animacao_rodas.speed_scale = (
				(_velocidade_atual / _circunferencia_roda) * _duracao_animacao_rodas
			)
		else:
			_animacao_rodas.speed_scale = 0.0
	elif _circunferencia_roda > 0.001:
		_giro_manual_rodas += (
			(_velocidade_atual / (_circunferencia_roda / TAU)) * delta
		)
		for roda: Node3D in _rodas_giro_manual:
			roda.rotation.x = _giro_manual_rodas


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

	if not is_on_floor():
		velocity += get_gravity() * delta

	var frente: Vector3 = -global_basis.z
	var lado: Vector3 = global_basis.x
	var plano := Vector3(velocity.x, 0.0, velocity.z)
	var v: float = plano.dot(frente)
	var derrapagem: float = plano.dot(lado)
	var v_antes: float = v
	fora_da_pista = _esta_na_terra()
	var piso: float = aderencia * (ADERENCIA_TERRA if fora_da_pista else 1.0)

	var acelerando: bool = Input.is_action_pressed("carro_acelerar")
	var re: bool = Input.is_action_pressed("carro_re")
	var freio_mao: bool = Input.is_action_pressed("carro_freio")
	_ler_ficha()
	var arranque: float = _ficha.arranque
	var freio: float = _ficha.freio
	var forca_motor: float = minf(arranque, POTENCIA_POR_KG * arranque / ARRANQUE / maxf(absf(v), 1.0))

	# W acelera (ou freia a re). S freia e, parado, engata a re.
	if acelerando:
		if v < -0.3:
			v = move_toward(v, 0.0, freio * piso * delta)
		else:
			v += forca_motor * minf(piso + 0.2, 1.0) * delta
	elif re:
		if v > 0.3:
			v = move_toward(v, 0.0, freio * piso * delta)
		else:
			v = maxf(v - arranque * 0.6 * delta, VELOCIDADE_RE)

	# Resistencias: ar, rodagem e freio motor.
	var resistencia: float = ARRASTO_AR * v * v + ATRITO_RODAGEM
	if not acelerando and not re:
		resistencia += FREIO_MOTOR
	if fora_da_pista:
		resistencia += ATRITO_TERRA * clampf(absf(v) / 10.0, 0.0, 1.0)
	if freio_mao:
		resistencia += FREIO_DE_MAO * piso
	v = move_toward(v, 0.0, resistencia * delta)
	v = minf(v, float(_ficha.maxima))

	# Volante: leva um tempo para virar e vira menos em alta velocidade.
	var entrada: float = Input.get_axis("carro_direita", "carro_esquerda")
	var limite: float = ANGULO_MAXIMO_GRAUS / (1.0 + absf(v) / 14.0)
	# solta o volante e ele volta mais depressa; correndo, tudo fica mais suave
	var rapidez_volante: float = RAPIDEZ_VOLANTE_GRAUS * (1.8 if is_zero_approx(entrada) else 1.0)
	rapidez_volante /= 1.0 + absf(v) / 45.0
	_direcao_atual = move_toward(_direcao_atual, entrada * limite, rapidez_volante * delta)

	# Transferencia de peso: freando, a frente ganha aderencia e a traseira perde.
	_carga_frente = lerpf(_carga_frente, clampf(0.5 - _aceleracao_sentida.x * 0.015, 0.38, 0.63), 1.0 - exp(-8.0 * delta))
	var grip: float = piso * float(_ficha.aderencia)
	var segura_frente: float = ADERENCIA_PNEUS * grip * sqrt(_carga_frente * 2.0) * (0.65 if pneu_furado else 0.95)
	var segura_tras: float = ADERENCIA_PNEUS * grip * sqrt((1.0 - _carga_frente) * 2.0)

	var rotacao: float = 0.0  # rad/s
	var quer_soltar: float = 0.0
	if absf(v) > 0.1:
		var pedido: float = v * tan(deg_to_rad(_direcao_atual)) / ENTRE_EIXOS
		var limite_frente: float = segura_frente / maxf(absf(v), 1.0)
		# perto do limite o carro vai "saindo de frente" aos poucos
		rotacao = _saturar(pedido, limite_frente)
		if freio_mao and absf(v) > 4.0:
			rotacao = clampf(pedido, -limite_frente * 1.7, limite_frente * 1.7)
			quer_soltar = 1.0
		else:
			quer_soltar = clampf((absf(v * rotacao) - segura_tras * 0.92) / (segura_tras * 0.25), 0.0, 0.7)
			if _ficha.get("traseira", false) and acelerando and absf(_direcao_atual) > 9.0 and absf(v) > 3.0 and absf(v) < 18.0:
				quer_soltar = maxf(quer_soltar, 0.4)
			rotacao *= 1.0 + 0.2 * _solto
		if pneu_furado:
			rotacao += lado_furado * 0.012 * absf(v)  # o carro puxa para um lado
	_solto = move_toward(_solto, quer_soltar, (5.0 if quer_soltar > _solto else 1.6) * delta)
	_giro = lerpf(_giro, rotacao, 1.0 - exp(-14.0 * delta)) if absf(v) > 0.1 else 0.0
	rotation.y += _giro * delta

	# Modelo pelas rodas: preso, o eixo de tras nao anda de lado; solto, a
	# velocidade mantem a direcao antiga e o carro desliza.
	var novo_plano: Vector3 = frente * v + lado * derrapagem
	frente = -global_basis.z
	lado = global_basis.x
	v = lerpf(v, novo_plano.dot(frente), _solto)
	derrapagem = lerpf(derrapagem, novo_plano.dot(lado), _solto)
	var alvo_lateral: float = -_giro * ENTRE_EIXOS * 0.5 * (1.0 - _solto)
	var pega: float = lerpf(ADERENCIA_LATERAL * float(_ficha.aderencia), 4.5, _solto) * piso
	derrapagem = move_toward(derrapagem, alvo_lateral, pega * delta)
	var escorrega_max: float = maxf(absf(v), 3.0) * 0.7
	derrapagem = clampf(derrapagem, -escorrega_max, escorrega_max)

	velocity.x = frente.x * v + lado.x * derrapagem
	velocity.z = frente.z * v + lado.z * derrapagem
	var antes_de_bater: Vector3 = velocity
	move_and_slide()
	_tratar_batidas(antes_de_bater, delta)
	# Relendo depois da colisao: bater em algo faz o carro perder velocidade.
	_velocidade_atual = velocity.dot(-global_basis.z)

	_aceleracao_sentida.x = lerpf(
		_aceleracao_sentida.x, (_velocidade_atual - v_antes) / delta, minf(6.0 * delta, 1.0)
	)
	_atualizar_suspensao(delta)
	_atualizar_camera(delta)
	_atualizar_rodas(delta)


## Linear ate 70% do limite; depois arredonda (perda de tracao suave).
func _saturar(valor: float, limite: float) -> float:
	var a: float = absf(valor) / maxf(limite, 0.001)
	if a <= 0.7:
		return valor
	return signf(valor) * limite * (0.7 + 0.3 * tanh((a - 0.7) / 0.3))


## Troca a ficha quando o seletor troca o modelo do carro.
func _ler_ficha() -> void:
	var modelo: String = String(get_meta("modelo", "")).get_file().to_lower()
	if modelo == _ficha_de:
		return
	_ficha_de = modelo
	_ficha = FICHA_PADRAO
	for chave: String in FICHAS:
		if modelo.contains(chave):
			_ficha = FICHAS[chave]


## So o asfalto da estrada principal conta; dentro da cidade tudo e calcado.
func _esta_na_terra() -> bool:
	if _gerador == null or not is_instance_valid(_gerador):
		_gerador = get_parent().get_node_or_null("GeradorMundo")
		if _gerador == null:
			return false
	var z: float = global_position.z
	if _gerador._cidade.eh_cidade(int(floor(z / 40.0))):
		return false
	return absf(global_position.x - _gerador._x_estrada(z)) > MEIA_PISTA


## Batida de verdade: o carro quica um pouco, gira conforme o canto que
## bateu e a carroceria sacode. Raspar de leve so faz deslizar.
func _tratar_batidas(antes: Vector3, delta: float) -> void:
	_espera_batida -= delta
	for i: int in range(get_slide_collision_count()):
		var batida: KinematicCollision3D = get_slide_collision(i)
		var normal: Vector3 = batida.get_normal()
		if absf(normal.y) > 0.5:
			continue
		normal.y = 0.0
		normal = normal.normalized()
		var forca: float = -antes.dot(normal)
		if forca < BATIDA_MINIMA or _espera_batida > 0.0:
			continue
		var onde: Vector3 = batida.get_position() - global_position
		onde.y = 0.0
		empurrar(normal * forca * QUIQUE, onde)
		return


## Pancada vinda de fora (parede, outro carro, bicho). "impulso" e a mudanca
## de velocidade em m/s; "onde" e o ponto atingido em relacao ao carro.
func empurrar(impulso: Vector3, onde: Vector3 = Vector3.ZERO) -> void:
	velocity += Vector3(impulso.x, 0.0, impulso.z)
	_velocidade_atual = velocity.dot(-global_basis.z)
	var forca: float = impulso.length()
	rotation.y += clampf(onde.cross(impulso).y * 0.012, -0.16, 0.16)
	_arfagem_vel += clampf(impulso.dot(-global_basis.z) * 0.09, -1.2, 1.2)
	_rolagem_vel += clampf(impulso.dot(global_basis.x) * 0.09, -1.0, 1.0)
	_tremor = minf(_tremor + forca * 0.02, 0.18)
	_espera_batida = 0.35


## Suspensao de mola e amortecedor: afunda na freada, inclina na curva
## e cada eixo sobe no quebra-molas (primeiro o da frente, depois o outro).
func _atualizar_suspensao(delta: float) -> void:
	if _visual_carro == null:
		return
	var frente: float = 0.0
	var tras: float = 0.0
	if _distancia_quebra_molas >= 0.0:
		_distancia_quebra_molas += absf(_velocidade_atual) * delta
		var primeiro: float = _altura_lombada(_distancia_quebra_molas - 0.6)
		var segundo: float = _altura_lombada(_distancia_quebra_molas - 0.6 - ENTRE_EIXOS)
		frente = primeiro if _sentido_quebra_molas > 0.0 else segundo
		tras = segundo if _sentido_quebra_molas > 0.0 else primeiro
		if _distancia_quebra_molas > 0.6 + ENTRE_EIXOS + LARGURA_QUEBRA_MOLAS:
			_distancia_quebra_molas = -1.0

	if fora_da_pista:  # trepida na terra
		var forca_terra: float = clampf(absf(_velocidade_atual) / 25.0, 0.0, 1.0) * 0.018
		frente += randf_range(-forca_terra, forca_terra)
		tras += randf_range(-forca_terra, forca_terra)
	var estrada := Vector2((frente + tras) * 0.5, atan((frente - tras) / ENTRE_EIXOS))
	var estrada_vel: Vector2 = (estrada - _estrada_antes) / delta
	_estrada_antes = estrada

	var lateral: float = clampf(_velocidade_atual * _velocidade_atual * tan(deg_to_rad(_direcao_atual)) / ENTRE_EIXOS, -9.0, 9.0)
	var alvo_arfagem: float = estrada.y + deg_to_rad(clampf(_aceleracao_sentida.x * 0.35, -2.5, 2.0))
	var alvo_rolagem: float = deg_to_rad(-lateral * INCLINACAO_CURVA)
	# outra camera ativa enquanto dirige = primeira pessoa
	if _camera_carro != null and not _camera_carro.current:
		alvo_rolagem *= INCLINACAO_1A_PESSOA

	_altura_vel += (RIGIDEZ_MOLA * (estrada.x - _altura) + AMORTECEDOR * (estrada_vel.x * 0.5 - _altura_vel)) * delta
	_altura = clampf(_altura + _altura_vel * delta, -0.12, 0.16)
	_arfagem_vel += (RIGIDEZ_MOLA * (alvo_arfagem - _arfagem) + AMORTECEDOR * (estrada_vel.y * 0.5 - _arfagem_vel)) * delta
	_arfagem = clampf(_arfagem + _arfagem_vel * delta, -0.12, 0.12)
	_rolagem_vel += (RIGIDEZ_MOLA * (alvo_rolagem - _rolagem) - AMORTECEDOR_CURVA * _rolagem_vel) * delta
	_rolagem = clampf(_rolagem + _rolagem_vel * delta, -0.1, 0.1)

	var giro := Basis.from_euler(Vector3(_arfagem, 0.0, _rolagem))
	var pivo := Vector3(0.0, 0.6, 0.0)
	# sem rodas separadas, o carro inteiro nao pode afundar no asfalto
	var altura: float = _altura if not _rodas_suspensao.is_empty() else maxf(_altura, 0.0)
	_visual_carro.transform = (
		Transform3D(giro, pivo + Vector3(0.0, altura, 0.0))
		* Transform3D(Basis.IDENTITY, -pivo)
		* _transform_visual
	)
	_assentar_rodas(frente, tras)


func _altura_lombada(distancia: float) -> float:
	if distancia <= 0.0 or distancia >= LARGURA_QUEBRA_MOLAS:
		return 0.0
	return ALTURA_QUEBRA_MOLAS * sin(PI * distancia / LARGURA_QUEBRA_MOLAS)


func _assentar_rodas(frente: float, tras: float) -> void:
	for roda: Dictionary in _rodas_suspensao:
		if not is_instance_valid(roda.no):
			continue
		var no: Node3D = roda.no
		var alvo: Vector3 = _transform_visual * (roda.repouso as Vector3)
		alvo.y += frente if alvo.z < 0.0 else tras
		no.global_position += global_transform * alvo - no.global_transform * (roda.centro as Vector3)


## Camera orbital, com campo de visao abrindo em alta velocidade.
func _atualizar_camera(delta: float) -> void:
	if _spring_arm != null:
		_spring_arm.rotation.y = lerp_angle(_spring_arm.rotation.y, _alvo_orbita.x, VELOCIDADE_ORBITA * delta)
		_spring_arm.rotation.x = lerpf(_spring_arm.rotation.x, _alvo_orbita.y, VELOCIDADE_ORBITA * delta)
	if _camera_carro != null:
		var rapidez: float = clampf(absf(_velocidade_atual) / VELOCIDADE_MAXIMA, 0.0, 1.0)
		_camera_carro.fov = lerpf(_camera_carro.fov, 75.0 + 14.0 * rapidez, minf(4.0 * delta, 1.0))
		_tremor = move_toward(_tremor, 0.0, 0.6 * delta)
		_camera_carro.h_offset = randf_range(-_tremor, _tremor)
		_camera_carro.v_offset = randf_range(-_tremor, _tremor)


## Chamada pela Area3D do quebra-molas: as rodas sobem e a mola reage.
func aplicar_quebra_molas() -> void:
	if not _dirigindo or _distancia_quebra_molas >= 0.0:
		return
	_distancia_quebra_molas = 0.0
	_sentido_quebra_molas = 1.0 if _velocidade_atual >= 0.0 else -1.0
	# a pancada tira um pouco da velocidade, mais quanto mais rapido
	var perda: float = minf(absf(_velocidade_atual) * 0.12, 3.0)
	var nova: float = move_toward(_velocidade_atual, 0.0, perda)
	velocity += -global_basis.z * (nova - _velocidade_atual)
	_velocidade_atual = nova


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
	_giro = 0.0
	_solto = 0.0
	_atualizar_rodas(0.0)
	velocity = Vector3.ZERO
	_tremor = 0.0
	if _camera_carro != null:
		_camera_carro.h_offset = 0.0
		_camera_carro.v_offset = 0.0
	_distancia_quebra_molas = -1.0
	_altura = 0.0
	_altura_vel = 0.0
	_arfagem = 0.0
	_arfagem_vel = 0.0
	_rolagem = 0.0
	_rolagem_vel = 0.0
	_estrada_antes = Vector2.ZERO
	if _visual_carro != null:
		_visual_carro.transform = _transform_visual
		_assentar_rodas(0.0, 0.0)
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
