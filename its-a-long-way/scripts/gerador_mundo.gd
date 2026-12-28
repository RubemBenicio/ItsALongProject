extends Node3D
## Gerador de mundo procedural em chunks (pecas):
## - Gera chunks de TAMANHO_CHUNK metros a frente do alvo (carro ou jogador)
##   e apaga os chunks que ficarem muito para tras, economizando RAM.
## - Estrada continua com curvas suaves (seno somado, sem ruido bruto):
##   a posicao X da estrada e uma funcao continua de Z, entao os chunks
##   sempre se encaixam. Asfalto cinza escuro + faixas amarelas + chao largo.
## - Biomas mudam gradualmente conforme a distancia (Z), em ciclos de
##   CHUNKS_POR_BIOMA chunks: floresta -> deserto -> selva -> neve.
## - Todos os Mesh, StandardMaterial3D (albedo via material_override) e
##   CollisionShape3D sao CRIADOS UMA UNIQUE vez e compartilhados entre
##   todos os chunks (apenas nos Nodes sao liberados ao apagar um chunk).

const TAMANHO_CHUNK: float = 40.0
const LARGURA_CHAO: float = 120.0
const LARGURA_ESTRADA: float = 8.0
const SEGMENTOS_POR_CHUNK: int = 4
const CURVA_AMPLITUDE: float = 6.0
const CURVA_FREQUENCIA: float = 0.02
const CHUNKS_POR_BIOMA: int = 6
const INTERVALO_ATUALIZACAO: float = 0.5

const BIOMES: Array[String] = ["floresta", "deserto", "selva", "neve"]
const COR_CHAO: Array[Color] = [
	Color(0.18, 0.55, 0.2, 1),   # floresta: verde grama
	Color(0.85, 0.72, 0.4, 1),   # deserto: areia
	Color(0.1, 0.42, 0.15, 1),   # selva: verde escuro
	Color(0.9, 0.95, 1.0, 1),    # neve: branco azulado
]
const COR_ASFALTO: Color = Color(0.15, 0.15, 0.17, 1)
const COR_FAIXA: Color = Color(0.95, 0.8, 0.1, 1)
const COR_TRONCO: Color = Color(0.4, 0.25, 0.12, 1)
const COR_COPA: Color = Color(0.1, 0.42, 0.15, 1)
const COR_COPA_SELVA: Color = Color(0.07, 0.35, 0.12, 1)
const COR_CACTO: Color = Color(0.2, 0.55, 0.25, 1)
const COR_PEDRA: Color = Color(0.45, 0.4, 0.35, 1)
const COR_ARBUSTO: Color = Color(0.15, 0.5, 0.2, 1)
const COR_PINHEIRO: Color = Color(0.05, 0.25, 0.12, 1)

## Quantos chunks manter a frente e a tras do alvo.
@export var chunks_frente: int = 3
@export var chunks_atras: int = 2

## indice do chunk -> no Node3D gerado.
var _chunks: Dictionary = {}
var _acumulador: float = 0.0

# --- Recursos compartilhados (criados uma unica vez em _ready) ---
var _material_asfalto: StandardMaterial3D
var _material_faixa: StandardMaterial3D
var _material_tronco: StandardMaterial3D
var _material_copa: StandardMaterial3D
var _material_copa_selva: StandardMaterial3D
var _material_cacto: StandardMaterial3D
var _material_pedra: StandardMaterial3D
var _material_arbusto: StandardMaterial3D
var _material_pinheiro: StandardMaterial3D
var _materiais_chao: Array[StandardMaterial3D] = []

var _mesh_chao: BoxMesh
var _mesh_estrada: BoxMesh
var _mesh_faixa: BoxMesh
var _mesh_tronco: CylinderMesh
var _mesh_copa: CylinderMesh
var _mesh_cacto: CylinderMesh
var _mesh_pedra: BoxMesh
var _mesh_arbusto: SphereMesh
var _mesh_pinheiro: CylinderMesh

var _forma_chao: BoxShape3D
var _forma_tronco: CylinderShape3D
var _forma_cacto: CylinderShape3D
var _forma_pedra: BoxShape3D
var _forma_arbusto: CylinderShape3D
var _forma_pinheiro: CylinderShape3D


func _ready() -> void:
	_construir_recursos()
	_gerar_chunks_iniciais()


## Gera os chunks iniciais ANTES do primeiro frame de fisica (de
## Z = -40 ate Z = +200), para jogador e carro nunca cairem no vazio
## enquanto o _process ainda nao rodou.
func _gerar_chunks_iniciais() -> void:
	var indice_min: int = int(floor(-40.0 / TAMANHO_CHUNK))
	var indice_max: int = int(floor(200.0 / TAMANHO_CHUNK))
	for indice: int in range(indice_min, indice_max + 1):
		if not _chunks.has(indice):
			var chunk: Node3D = _gerar_chunk(indice)
			_chunks[indice] = chunk
			add_child(chunk)


func _process(delta: float) -> void:
	_acumulador += delta
	if _acumulador < INTERVALO_ATUALIZACAO:
		return
	_acumulador = 0.0
	_atualizar_chunks()


## ------------------------------------------------------------------
## Curva da estrada: funcao continua de Z (seno + harmnico suave).
## ------------------------------------------------------------------

func _x_estrada(z: float) -> float:
	# Sem fase no segundo termo: em z = 0 a estrada passa por x = 0,
	# alinhando o spawn do jogador/carro com o centro da pista.
	return (
		sin(z * CURVA_FREQUENCIA) * CURVA_AMPLITUDE
		+ sin(z * CURVA_FREQUENCIA * 2.7) * CURVA_AMPLITUDE * 0.35
	)


func _bioma_do_chunk(indice: int) -> int:
	return posmod(int(floor(float(indice) / float(CHUNKS_POR_BIOMA))), BIOMES.size())


## ------------------------------------------------------------------
## Gestao dos chunks: gera a frente, apaga o que ficou para tras.
## ------------------------------------------------------------------

func _obter_alvo() -> Node3D:
	var carro: Node3D = get_tree().get_first_node_in_group("carro") as Node3D
	if carro != null:
		return carro
	return get_tree().get_first_node_in_group("jogador") as Node3D


func _atualizar_chunks() -> void:
	var alvo: Node3D = _obter_alvo()
	if alvo == null:
		return
	var chunk_atual: int = int(floor(alvo.global_position.z / TAMANHO_CHUNK))
	# Gera o chunk atual (se faltar) e os chunks a frente.
	for deslocamento: int in range(0, chunks_frente + 1):
		var indice: int = chunk_atual + deslocamento
		if not _chunks.has(indice):
			var chunk: Node3D = _gerar_chunk(indice)
			_chunks[indice] = chunk
			add_child(chunk)
	# Apaga os chunks muito para tras.
	var limite_tras: int = chunk_atual - chunks_atras
	for indice: Variant in _chunks.keys():
		if int(indice) < limite_tras:
			var chunk_velho: Node3D = _chunks[indice]
			chunk_velho.queue_free()
			_chunks.erase(indice)


## ------------------------------------------------------------------
## Geracao de um chunk.
## ------------------------------------------------------------------

func _gerar_chunk(indice: int) -> Node3D:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d" % indice
	var z_base: float = float(indice) * TAMANHO_CHUNK
	var z_meio: float = z_base + TAMANHO_CHUNK * 0.5
	var bioma: int = _bioma_do_chunk(indice)

	# Chao largo com colisao (cor do bioma).
	var chao := StaticBody3D.new()
	chao.position = Vector3(0.0, -0.5, z_meio)
	var colisao_chao := CollisionShape3D.new()
	colisao_chao.shape = _forma_chao
	chao.add_child(colisao_chao)
	var malha_chao := MeshInstance3D.new()
	malha_chao.mesh = _mesh_chao
	malha_chao.material_override = _materiais_chao[bioma]
	chao.add_child(malha_chao)
	chunk.add_child(chao)

	# Estrada em segmentos retos que seguem a curva (encaixa com os vizinhos).
	var comprimento_segmento: float = TAMANHO_CHUNK / float(SEGMENTOS_POR_CHUNK)
	for segmento: int in range(SEGMENTOS_POR_CHUNK):
		var z_inicio: float = z_base + float(segmento) * comprimento_segmento
		var x_inicio: float = _x_estrada(z_inicio)
		var x_fim: float = _x_estrada(z_inicio + comprimento_segmento)
		var angulo: float = atan2(x_fim - x_inicio, comprimento_segmento)
		var centro := Vector3(
			(x_inicio + x_fim) * 0.5,
			0.03,
			z_inicio + comprimento_segmento * 0.5
		)
		var asfalto := MeshInstance3D.new()
		asfalto.mesh = _mesh_estrada
		asfalto.material_override = _material_asfalto
		asfalto.position = centro
		asfalto.rotation.y = angulo
		chunk.add_child(asfalto)
		# Faixa amarela central (um traco por segmento).
		var faixa := MeshInstance3D.new()
		faixa.mesh = _mesh_faixa
		faixa.material_override = _material_faixa
		faixa.position = centro + Vector3(0.0, 0.02, 0.0)
		faixa.rotation.y = angulo
		chunk.add_child(faixa)

	# Decorações do bioma (com colisao, fora da pista).
	_gerar_decoracoes(chunk, indice, z_base, bioma)
	return chunk


func _gerar_decoracoes(chunk: Node3D, indice: int, z_base: float, bioma: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = indice * 7919 + 13
	match BIOMES[bioma]:
		"floresta":
			for i: int in range(8):
				chunk.add_child(_criar_arvore(_posicao_decoracao(rng, z_base), rng.randf_range(0.8, 1.3), _material_copa))
		"deserto":
			for i: int in range(4):
				chunk.add_child(_criar_cacto(_posicao_decoracao(rng, z_base)))
			for i: int in range(3):
				chunk.add_child(_criar_pedra(_posicao_decoracao(rng, z_base), rng))
		"selva":
			for i: int in range(10):
				chunk.add_child(_criar_arvore(_posicao_decoracao(rng, z_base), rng.randf_range(1.4, 2.0), _material_copa_selva))
			for i: int in range(6):
				chunk.add_child(_criar_arbusto(_posicao_decoracao(rng, z_base)))
		"neve":
			for i: int in range(8):
				chunk.add_child(_criar_pinheiro(_posicao_decoracao(rng, z_base)))


## Posicao X/Z aleatoria fora da pista, dentro do chunk.
func _posicao_decoracao(rng: RandomNumberGenerator, z_base: float) -> Vector3:
	var z: float = z_base + rng.randf_range(1.0, TAMANHO_CHUNK - 1.0)
	var lado: float = 1.0 if rng.randf() < 0.5 else -1.0
	var afastamento: float = rng.randf_range(7.0, 25.0)
	return Vector3(_x_estrada(z) + lado * afastamento, 0.0, z)


## Arvore: StaticBody3D com colisao no tronco + tronco marrom e copa em cone.
func _criar_arvore(posicao: Vector3, escala: float, material_copa: StandardMaterial3D) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	corpo.scale = Vector3(escala, escala, escala)
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_tronco
	colisao.position = Vector3(0.0, 1.0, 0.0)
	corpo.add_child(colisao)
	var tronco := MeshInstance3D.new()
	tronco.mesh = _mesh_tronco
	tronco.material_override = _material_tronco
	tronco.position = Vector3(0.0, 1.0, 0.0)
	corpo.add_child(tronco)
	var copa := MeshInstance3D.new()
	copa.mesh = _mesh_copa
	copa.material_override = material_copa
	copa.position = Vector3(0.0, 3.3, 0.0)
	corpo.add_child(copa)
	return corpo


## Cacto verde com dois bracos (apenas o tronco tem colisao).
func _criar_cacto(posicao: Vector3) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_cacto
	colisao.position = Vector3(0.0, 1.1, 0.0)
	corpo.add_child(colisao)
	var tronco := MeshInstance3D.new()
	tronco.mesh = _mesh_cacto
	tronco.material_override = _material_cacto
	tronco.position = Vector3(0.0, 1.1, 0.0)
	corpo.add_child(tronco)
	for lado: float in [-1.0, 1.0]:
		var braco := MeshInstance3D.new()
		braco.mesh = _mesh_cacto
		braco.material_override = _material_cacto
		braco.scale = Vector3(0.5, 0.4, 0.5)
		braco.position = Vector3(lado * 0.35, 1.3, 0.0)
		braco.rotation.z = lado * -0.6
		corpo.add_child(braco)
	return corpo


## Pedra marrom/cinza com colisao de caixa.
func _criar_pedra(posicao: Vector3, rng: RandomNumberGenerator) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	corpo.rotation.y = rng.randf_range(0.0, TAU)
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_pedra
	colisao.position = Vector3(0.0, 0.35, 0.0)
	corpo.add_child(colisao)
	var malha := MeshInstance3D.new()
	malha.mesh = _mesh_pedra
	malha.material_override = _material_pedra
	malha.position = Vector3(0.0, 0.35, 0.0)
	malha.scale = Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.3))
	corpo.add_child(malha)
	return corpo


## Arbusto verde baixo com colisao.
func _criar_arbusto(posicao: Vector3) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_arbusto
	colisao.position = Vector3(0.0, 0.5, 0.0)
	corpo.add_child(colisao)
	var malha := MeshInstance3D.new()
	malha.mesh = _mesh_arbusto
	malha.material_override = _material_arbusto
	malha.position = Vector3(0.0, 0.5, 0.0)
	malha.scale = Vector3(1.0, 0.8, 1.0)
	corpo.add_child(malha)
	return corpo


## Pinheiro escuro (cone alto) com colisao.
func _criar_pinheiro(posicao: Vector3) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_pinheiro
	colisao.position = Vector3(0.0, 1.6, 0.0)
	corpo.add_child(colisao)
	var pinheiro := MeshInstance3D.new()
	pinheiro.mesh = _mesh_pinheiro
	pinheiro.material_override = _material_pinheiro
	pinheiro.position = Vector3(0.0, 1.6, 0.0)
	corpo.add_child(pinheiro)
	return corpo


## ------------------------------------------------------------------
## Criacao unica de todos os recursos compartilhados.
## ------------------------------------------------------------------

func _construir_recursos() -> void:
	_materiais_chao.clear()
	for cor: Color in COR_CHAO:
		var material := _criar_material(cor)
		_materiais_chao.append(material)
	_material_asfalto = _criar_material(COR_ASFALTO)
	_material_faixa = _criar_material(COR_FAIXA)
	_material_tronco = _criar_material(COR_TRONCO)
	_material_copa = _criar_material(COR_COPA)
	_material_copa_selva = _criar_material(COR_COPA_SELVA)
	_material_cacto = _criar_material(COR_CACTO)
	_material_pedra = _criar_material(COR_PEDRA)
	_material_arbusto = _criar_material(COR_ARBUSTO)
	_material_pinheiro = _criar_material(COR_PINHEIRO)

	_mesh_chao = BoxMesh.new()
	_mesh_chao.size = Vector3(LARGURA_CHAO, 1.0, TAMANHO_CHUNK)
	_mesh_estrada = BoxMesh.new()
	_mesh_estrada.size = Vector3(LARGURA_ESTRADA, 0.06, TAMANHO_CHUNK / float(SEGMENTOS_POR_CHUNK))
	_mesh_faixa = BoxMesh.new()
	_mesh_faixa.size = Vector3(0.35, 0.02, 4.0)
	_mesh_tronco = CylinderMesh.new()
	_mesh_tronco.top_radius = 0.22
	_mesh_tronco.bottom_radius = 0.28
	_mesh_tronco.height = 2.0
	_mesh_tronco.radial_segments = 8
	_mesh_copa = CylinderMesh.new()
	_mesh_copa.top_radius = 0.0
	_mesh_copa.bottom_radius = 1.1
	_mesh_copa.height = 2.6
	_mesh_copa.radial_segments = 8
	_mesh_cacto = CylinderMesh.new()
	_mesh_cacto.top_radius = 0.25
	_mesh_cacto.bottom_radius = 0.25
	_mesh_cacto.height = 2.2
	_mesh_cacto.radial_segments = 8
	_mesh_pedra = BoxMesh.new()
	_mesh_pedra.size = Vector3(1.0, 0.7, 1.0)
	_mesh_arbusto = SphereMesh.new()
	_mesh_arbusto.radius = 0.6
	_mesh_arbusto.height = 1.2
	_mesh_arbusto.radial_segments = 8
	_mesh_arbusto.rings = 4
	_mesh_pinheiro = CylinderMesh.new()
	_mesh_pinheiro.top_radius = 0.0
	_mesh_pinheiro.bottom_radius = 0.9
	_mesh_pinheiro.height = 3.2
	_mesh_pinheiro.radial_segments = 8

	_forma_chao = BoxShape3D.new()
	_forma_chao.size = Vector3(LARGURA_CHAO, 1.0, TAMANHO_CHUNK)
	_forma_tronco = CylinderShape3D.new()
	_forma_tronco.radius = 0.28
	_forma_tronco.height = 2.0
	_forma_cacto = CylinderShape3D.new()
	_forma_cacto.radius = 0.25
	_forma_cacto.height = 2.2
	_forma_pedra = BoxShape3D.new()
	_forma_pedra.size = Vector3(1.0, 0.7, 1.0)
	_forma_arbusto = CylinderShape3D.new()
	_forma_arbusto.radius = 0.6
	_forma_arbusto.height = 1.0
	_forma_pinheiro = CylinderShape3D.new()
	_forma_pinheiro.radius = 0.3
	_forma_pinheiro.height = 3.2


func _criar_material(cor: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	return material