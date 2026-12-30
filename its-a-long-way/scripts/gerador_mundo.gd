extends Node3D
## Gerador de mundo procedural em chunks (pecas), leve para GPUs modestas (MX230):
## - Gera chunks de TAMANHO_CHUNK metros ao redor do alvo (carro ou jogador):
##   chunks_atras atras e chunks_frente a frente, apagando os demais.
## - Estrada continua com curvas suaves: asfalto, acostamento, faixa amarela
##   tracejada, faixas brancas laterais e postes coloridos.
## - Biomas em ciclos de CHUNKS_POR_BIOMA: floresta -> deserto -> selva -> neve.
## - Arvores e decoracoes usam poucas malhas de baixa contagem de poligonos
##   (esfera, cone, cilindro e caixa) e materiais coloridos compartilhados.
## - Perto da estrada: poucos nos com colisao. Longe: MultiMeshInstance3D
##   (sem colisao, com cores por instancia, sem sombra e com alcance reduzido).
## - Posto de combustivel simples a cada 12 chunks, com patio, acessos,
##   cobertura, bombas, loja e placa emissiva (sem novas luzes).
## - Nada de transparencia, luzes extras, sombras em vegetacao distante ou
##   texturas: o custo fica em poucos draw calls e poucos triangulos.

const Colisao = preload("res://scripts/colisao.gd")
const TAMANHO_CHUNK: float = 40.0
const LARGURA_CHAO: float = 300.0
const LARGURA_ESTRADA: float = 8.0
const LARGURA_ACOSTAMENTO: float = 2.4
const SEGMENTOS_POR_CHUNK: int = 10
const CURVA_AMPLITUDE: float = 24.0
const CURVA_FREQUENCIA: float = 0.018
const CHUNKS_POR_BIOMA: int = 6
const INTERVALO_ATUALIZACAO: float = 0.5

## Alturas modeladas: folhosa = 5,325 m; pinheiro = 4,85 m. A escala base leva
## a folhosa a 5 m e o pinheiro a 6 m na escala 1.0.
const ESCALA_BASE_ARVORE: float = 5.0 / 5.325
const ESCALA_BASE_PINHEIRO: float = 6.0 / 4.85

## Dimensoes da folhosa (largura, altura, largura) e altura do centro.
const FOLHOSA_BAIXA: Vector3 = Vector3(3.0, 2.3, 3.0)
const FOLHOSA_BAIXA_Y: float = 3.0
const FOLHOSA_MEDIA: Vector3 = Vector3(2.3, 1.9, 2.3)
const FOLHOSA_MEDIA_Y: float = 4.0
const FOLHOSA_TOPO: Vector3 = Vector3(1.65, 1.35, 1.65)
const FOLHOSA_TOPO_Y: float = 4.65

## Tiers do pinheiro: [raio da base, altura, altura da base].
const PINHEIRO_BAIXO: Vector3 = Vector3(1.45, 1.9, 1.05)
const PINHEIRO_MEDIO: Vector3 = Vector3(1.10, 1.65, 2.25)
const PINHEIRO_TOPO: Vector3 = Vector3(0.80, 1.50, 3.35)
## Capas de neve sobre os dois tiers inferiores: [raio da base, altura, base].
const NEVE_BAIXA: Vector3 = Vector3(0.62, 0.80, 2.15)
const NEVE_MEDIA: Vector3 = Vector3(0.50, 0.70, 3.20)

const AFASTAMENTO_MIN: float = 8.0
const AFASTAMENTO_COLISAO: float = 22.0
const AFASTAMENTO_MAX: float = 120.0
const AFASTAMENTO_POSTE: float = 5.0
const ESPACO_POSTES: float = 10.0
const DISTANCIA_MIN_ESTRADA: float = 8.0
const INTERVALO_QUEBRA_MOLAS_CHUNKS: int = 4

## Posto de combustivel: um a cada 12 chunks, sempre no lado +X da estrada.
## O patio fica a POSTO_AFASTAMENTO_ESTRADA metros do centro da pista.
const INTERVALO_POSTO_CHUNKS: int = 12
const POSTO_AFASTAMENTO_ESTRADA: float = 11.0
const POSTO_LARGURA_X: float = 14.0
const POSTO_COMPRIMENTO_Z: float = 20.0
const POSTO_ACESSO_OFFSET_Z: float = 5.5
const POSTO_ACESSO_LARGURA: float = 4.4
const POSTO_ACESSO_FOLGA_PISTA: float = 0.12
const POSTO_BASE_Y: float = 0.10
const POSTO_ACESSO_BASE_Y: float = 0.07

## Alcances de visibilidade (metros) para esconder o que esta longe.
const VISIBILIDADE_CHAO: float = 180.0
const VISIBILIDADE_ESTRADA: float = 160.0
const VISIBILIDADE_OBJETO_PERTO: float = 100.0
const VISIBILIDADE_VEGETACAO: float = 125.0
const VISIBILIDADE_DETALHE: float = 80.0

const BIOMES: Array[String] = ["floresta", "deserto", "selva", "neve"]
const COR_CHAO: Array[Color] = [
	Color(0.18, 0.54, 0.22, 1),   # floresta: verde grama
	Color(0.86, 0.71, 0.42, 1),   # deserto: areia dourada
	Color(0.09, 0.41, 0.16, 1),   # selva: verde escuro
	Color(0.90, 0.95, 1.0, 1),    # neve: branco azulado
]
const COR_ACOSTAMENTO: Array[Color] = [
	Color(0.42, 0.34, 0.21, 1),
	Color(0.70, 0.53, 0.30, 1),
	Color(0.24, 0.22, 0.12, 1),
	Color(0.66, 0.76, 0.86, 1),
]
const COR_ASFALTO: Color = Color(0.15, 0.16, 0.19, 1)
const COR_FAIXA: Color = Color(1.0, 0.78, 0.12, 1)
const COR_FAIXA_BRANCA: Color = Color(0.92, 0.94, 0.95, 1)
const COR_POSTE: Color = Color(0.93, 0.93, 0.88, 1)
const COR_POSTE_FAIXA: Color = Color(0.95, 0.30, 0.16, 1)

const COR_TRONCO: Color = Color(0.38, 0.24, 0.12, 1)
const COR_TRONCO_SELVA: Color = Color(0.25, 0.17, 0.10, 1)
const COR_COPA_ESCURA: Color = Color(0.08, 0.36, 0.16, 1)
const COR_COPA: Color = Color(0.14, 0.48, 0.20, 1)
const COR_COPA_CLARA: Color = Color(0.32, 0.66, 0.25, 1)
const COR_COPA_SELVA_ESCURA: Color = Color(0.04, 0.29, 0.12, 1)
const COR_COPA_SELVA: Color = Color(0.07, 0.42, 0.15, 1)
const COR_COPA_SELVA_CLARA: Color = Color(0.18, 0.58, 0.20, 1)
const COR_PINHEIRO: Color = Color(0.04, 0.27, 0.14, 1)
const COR_PINHEIRO_CLARO: Color = Color(0.08, 0.38, 0.18, 1)
const COR_NEVE: Color = Color(0.88, 0.94, 0.98, 1)
const COR_CACTO: Color = Color(0.16, 0.55, 0.28, 1)
const COR_PEDRA: Color = Color(0.46, 0.42, 0.36, 1)
const COR_PEDRA_QUENTE: Color = Color(0.68, 0.42, 0.26, 1)
const COR_PEDRA_CLARA: Color = Color(0.72, 0.65, 0.52, 1)
const COR_GELO: Color = Color(0.50, 0.78, 0.95, 1)
const COR_ARBUSTO: Color = Color(0.14, 0.48, 0.20, 1)
const COR_ARBUSTO_SELVA: Color = Color(0.11, 0.52, 0.22, 1)
const COR_ARBUSTO_SECO: Color = Color(0.62, 0.52, 0.25, 1)
const COR_FLOR_ROSA: Color = Color(0.95, 0.30, 0.55, 1)
const COR_FLOR_AMARELA: Color = Color(1.0, 0.82, 0.18, 1)
const COR_FLOR_BRANCA: Color = Color(0.96, 0.96, 0.90, 1)
const COR_FLOR_VIOLETA: Color = Color(0.62, 0.40, 0.90, 1)
const COR_FLOR_CACTO: Color = Color(0.98, 0.38, 0.52, 1)

## Texturas (res://texturas) e modelos de natureza (res://natureza).
## Se o jogo ficar lento, diminua DENSIDADE_MODELOS.
const PASTA_TEXTURAS: String = "res://texturas"
const PASTA_NATUREZA: String = "res://natureza"
var DENSIDADE_MODELOS: float = 0.2  # o menu Graficos muda este valor
const VARIANTES_POR_TIPO: int = 2
## Desempenho: fracao de capim e flores (modelos) e sombra das arvores/pinheiros (modelos).
var DENSIDADE_DETALHE: float = 0.25
const SOMBRA_MODELOS: bool = false
## true = neve usa os pinheiros da Quaternius (sem neve em cima).
const NEVE_USA_MODELOS: bool = true
## Tempo maximo por quadro gasto decorando (milissegundos).
const ORCAMENTO_MS: float = 3.0
## Mostra no painel Saida o FPS e as travadas. Desligue depois dos testes.
const MEDIR: bool = false
var _tempo_medida: float = 0.0
## tipo -> comeco do nome dos arquivos do pack da Quaternius
const TIPOS_NATUREZA: Dictionary = {
	"folhosa": ["commontree"],
	"selva": ["twistedtree"],
	"pinheiro": ["pine"],
	"arbusto": ["bush", "fern"],
	"pedra": ["rock_medium", "rockmedium"],
	"capim": ["grass_", "grasscommon", "grasswispy"],
	"flor": ["flower"],
}
var _modelos: Dictionary = {}
const Cidade = preload("res://scripts/cidade.gd")
const Casas = preload("res://scripts/casas.gd")
const Balada = preload("res://scripts/balada.gd")
var _cidade := Cidade.new()
var _trans_chao: Array[StandardMaterial3D] = []
var _trans_acostamento: Array[StandardMaterial3D] = []

## Quantos chunks manter a frente e a tras do alvo (reduzido para MX230).
@export var chunks_frente: int = 4
@export var chunks_atras: int = 1

## indice do chunk -> no Node3D gerado.
var _chunks: Dictionary = {}
var _acumulador: float = 0.0
## Chunks que ja tem chao e estrada e ainda esperam a decoracao.
var _fila_decoracoes: Array[Dictionary] = []

## Estado temporario do posto durante a geracao do chunk atual.
var _posto_ativo: bool = false
var _posto_x_estrada: float = 0.0
var _posto_z_centro: float = 0.0
var _posto_angulo: float = 0.0
var _posto_centro: Vector2 = Vector2.ZERO
var _posto_acessos: Array[Dictionary] = []

# --- Recursos compartilhados (criados uma unica vez em _ready) ---
var _material_asfalto: StandardMaterial3D
var _material_faixa: StandardMaterial3D
var _material_faixa_branca: StandardMaterial3D
var _material_pintura_preta: StandardMaterial3D
var _material_poste: StandardMaterial3D
var _material_poste_faixa: StandardMaterial3D
var _material_posto_estrutura: StandardMaterial3D
var _material_posto_cobertura: StandardMaterial3D
var _material_posto_loja: StandardMaterial3D
var _material_posto_telhado: StandardMaterial3D
var _material_posto_bomba: StandardMaterial3D
var _material_posto_detalhe: StandardMaterial3D
var _material_posto_vidro: StandardMaterial3D
var _material_posto_faixa: StandardMaterial3D
var _material_placa_iluminada: StandardMaterial3D
var _material_tronco: StandardMaterial3D
var _material_tronco_selva: StandardMaterial3D
var _material_copa: StandardMaterial3D
var _material_copa_clara: StandardMaterial3D
var _material_copa_escura: StandardMaterial3D
var _material_copa_selva: StandardMaterial3D
var _material_copa_selva_clara: StandardMaterial3D
var _material_copa_selva_escura: StandardMaterial3D
var _material_pinheiro: StandardMaterial3D
var _material_pinheiro_claro: StandardMaterial3D
var _material_neve: StandardMaterial3D
var _material_cacto: StandardMaterial3D
var _material_flor_cacto: StandardMaterial3D
var _material_pedra: StandardMaterial3D
var _material_pedra_quente: StandardMaterial3D
var _material_pedra_clara: StandardMaterial3D
var _material_gelo: StandardMaterial3D
var _material_arbusto: StandardMaterial3D
var _material_arbusto_selva: StandardMaterial3D
var _material_arbusto_seco: StandardMaterial3D
var _material_flor_rosa: StandardMaterial3D
var _material_flor_amarela: StandardMaterial3D
var _material_flor_branca: StandardMaterial3D
var _material_flor_violeta: StandardMaterial3D
## Materiais com cor por instancia (MultiMesh) para variacao barata.
var _material_mm_tronco: StandardMaterial3D
var _material_mm_folhagem: StandardMaterial3D
var _material_mm_pedra: StandardMaterial3D
var _materiais_chao: Array[StandardMaterial3D] = []
var _materiais_acostamento: Array[StandardMaterial3D] = []

var _mesh_chao: BoxMesh
var _mesh_caixa: BoxMesh
var _mesh_tronco: CylinderMesh
var _mesh_esfera: SphereMesh
var _mesh_cone: CylinderMesh
var _mesh_pedra: SphereMesh
var _mesh_cacto: CylinderMesh
var _mesh_cacto_braco: CylinderMesh

var _forma_chao: BoxShape3D
var _forma_tronco: CylinderShape3D
var _forma_cacto: CylinderShape3D
var _forma_pedra: BoxShape3D
var _forma_arbusto: CylinderShape3D
var _forma_pinheiro: CylinderShape3D


func _ready() -> void:
	add_child(preload("res://scripts/leve.gd").new())
	get_tree().node_added.connect(_ao_adicionar_no)
	_ligar_botoes.call_deferred()
	_construir_recursos()
	_aplicar_texturas()
	_criar_materiais_transicao()
	_carregar_natureza()
	_cidade.preparar(self)
	chunks_frente = 9  # na capa a camera ve longe; volta a 4 ao jogar
	_gerar_chunks_iniciais()
	_posicionar_inicio.call_deferred()  # depois que carro e jogador existem


## Gera os chunks iniciais ANTES do primeiro frame de fisica (chunks_atras
## atras e chunks_frente a frente do inicio), para jogador e carro nunca
## cairem no vazio enquanto o _process ainda nao rodou.
func _gerar_chunks_iniciais() -> void:
	for indice: int in range(-chunks_atras, chunks_frente + 1):
		_adicionar_chunk(indice)
	# No comeco decora tudo de uma vez, antes do jogo aparecer.
	while not _fila_decoracoes.is_empty():
		_decorar_proximo()
	_aquecer_shaders()


func _adicionar_chunk(indice: int) -> void:
	if _chunks.has(indice):
		return
	var chunk: Node3D = _gerar_chunk(indice)
	_chunks[indice] = chunk
	add_child(chunk)


func _process(delta: float) -> void:
	if MEDIR:
		_medir(delta)
	# Decora aos poucos, sem passar muito do orcamento de cada quadro.
	if not _fila_decoracoes.is_empty():
		var inicio: int = Time.get_ticks_usec()
		while not _fila_decoracoes.is_empty():
			_decorar_proximo()
			if float(Time.get_ticks_usec() - inicio) >= ORCAMENTO_MS * 1000.0:
				break
		return
	_acumulador += delta
	if _acumulador < INTERVALO_ATUALIZACAO:
		return
	_acumulador = 0.0
	# O mapa grande (9 chunks a frente) e so da capa. Vale para qualquer forma
	# de entrar no jogo: Jogar, Novo jogo, Carregar ou Multiplayer.
	if chunks_frente > 4:
		var menu: Node = get_parent().get_node_or_null("Menu")
		if menu != null and str(menu.get("_estado")) == "jogo":
			chunks_frente = 4
	_atualizar_chunks()


## Curva da estrada: funcao continua de Z (seno + harmonico suave).
func _x_estrada(z: float) -> float:
	# Sem fase no segundo termo: em z = 0 a estrada passa por x = 0,
	# alinhando o spawn do jogador/carro com o centro da pista.
	return (
		sin(z * CURVA_FREQUENCIA) * CURVA_AMPLITUDE
		+ sin(z * CURVA_FREQUENCIA * 2.7) * CURVA_AMPLITUDE * 0.35
	) * (0.65 + 0.35 * sin(z * 0.004))


func _bioma_do_chunk(indice: int) -> int:
	return posmod(int(floor(float(indice) / float(CHUNKS_POR_BIOMA))), BIOMES.size())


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
	var limite_tras: int = chunk_atual - chunks_atras
	var limite_frente: int = chunk_atual + chunks_frente
	# Mantem exatamente a janela de chunks_atras atras e chunks_frente a frente.
	for indice: int in range(limite_tras, limite_frente + 1):
		_adicionar_chunk(indice)
	# Apaga todos os chunks fora dessa janela (tanto atras quanto a frente).
	for indice: Variant in _chunks.keys():
		var indice_chunk: int = int(indice)
		if indice_chunk < limite_tras or indice_chunk > limite_frente:
			var chunk_velho: Node3D = _chunks[indice] as Node3D
			chunk_velho.queue_free()
			_chunks.erase(indice)


func _gerar_chunk(indice: int) -> Node3D:
	var chunk := Node3D.new()
	chunk.name = "Chunk_%d" % indice
	var z_base: float = float(indice) * TAMANHO_CHUNK
	var z_meio: float = z_base + TAMANHO_CHUNK * 0.5
	var bioma: int = _bioma_do_chunk(indice)
	var centro_chunk := Vector3(_x_estrada(z_meio), 0.0, z_meio)
	_posto_ativo = _tem_posto(indice)
	_posto_acessos.clear()

	# Chao largo com colisao (cor do bioma).
	var chao := StaticBody3D.new()
	chao.position = Vector3(0.0, -0.5, z_meio)
	var colisao_chao := CollisionShape3D.new()
	colisao_chao.shape = _forma_chao
	chao.add_child(colisao_chao)
	var malha_chao := MeshInstance3D.new()
	malha_chao.mesh = _mesh_chao
	malha_chao.material_override = _materiais_chao[bioma]
	malha_chao.visibility_range_end = VISIBILIDADE_CHAO
	malha_chao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chao.add_child(malha_chao)
	chunk.add_child(chao)
	# Ultimo chunk do bioma: o proximo vai aparecendo em gradiente.
	var proximo: int = _bioma_do_chunk(indice + 1)
	if proximo != bioma:
		var meio: float = LARGURA_CHAO * 0.5
		_faixa_gradiente(chunk, z_base, -meio, meio, 0.004, false, _trans_chao[proximo])
		var borda: float = (LARGURA_ESTRADA + LARGURA_ACOSTAMENTO) * 0.5
		_faixa_gradiente(chunk, z_base, -borda, borda, 0.034, true, _trans_acostamento[proximo])

	# Estrada em segmentos retos que seguem a curva (encaixa com os vizinhos).
	# Tudo que usa a mesma malha/material vira um unico MultiMeshInstance3D.
	var acostamentos: Array[Transform3D] = []
	var asfalto: Array[Transform3D] = []
	var faixas_amarelas: Array[Transform3D] = []
	var faixas_brancas: Array[Transform3D] = []
	var comprimento_segmento: float = TAMANHO_CHUNK / float(SEGMENTOS_POR_CHUNK)
	for segmento: int in range(SEGMENTOS_POR_CHUNK):
		var z_inicio: float = z_base + float(segmento) * comprimento_segmento
		var x_inicio: float = _x_estrada(z_inicio)
		var x_fim: float = _x_estrada(z_inicio + comprimento_segmento)
		var angulo: float = atan2(x_fim - x_inicio, comprimento_segmento)
		var comprimento_real: float = Vector2(x_fim - x_inicio, comprimento_segmento).length()
		var centro := Vector3(
			(x_inicio + x_fim) * 0.5, 0.0, z_inicio + comprimento_segmento * 0.5
		)
		var rotacao := Basis(Vector3.UP, angulo)
		acostamentos.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(
				LARGURA_ESTRADA + LARGURA_ACOSTAMENTO, 0.04, comprimento_real + 0.04
			)),
			Vector3(centro.x, 0.012, centro.z)
		))
		asfalto.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(
				LARGURA_ESTRADA, 0.06, comprimento_real + 0.03
			)),
			Vector3(centro.x, 0.03, centro.z)
		))
		for lado: float in [-1.0, 1.0]:
			var deslocamento: Vector3 = rotacao * Vector3(
				lado * (LARGURA_ESTRADA * 0.5 - 0.35), 0.0, 0.0
			)
			faixas_brancas.append(Transform3D(
				rotacao * Basis.from_scale(Vector3(0.12, 0.02, comprimento_real + 0.02)),
				Vector3(centro.x + deslocamento.x, 0.064, centro.z + deslocamento.z)
			))
		faixas_amarelas.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(0.16, 0.02, 4.2)),
			Vector3(centro.x, 0.064, centro.z)
		))

	# Postes de beira de estrada: brancos com faixa laranja, a cada 10 m.
	var postes: Array[Transform3D] = []
	var faixas_poste: Array[Transform3D] = []
	for i: int in range(4):
		var z_poste: float = z_base + 5.0 + float(i) * ESPACO_POSTES
		var x_poste: float = _x_estrada(z_poste)
		var dx: float = _x_estrada(z_poste + 0.5) - _x_estrada(z_poste - 0.5)
		var rotacao_poste := Basis(Vector3.UP, atan2(dx, 1.0))
		for lado: float in [-1.0, 1.0]:
			if _posto_ativo and lado > 0.0 and _posto_bloqueia_z_acesso(z_poste, z_meio):
				continue
			var deslocamento: Vector3 = rotacao_poste * Vector3(
				lado * AFASTAMENTO_POSTE, 0.0, 0.0
			)
			var base := Vector3(x_poste + deslocamento.x, 0.0, z_poste + deslocamento.z)
			postes.append(Transform3D(
				rotacao_poste * Basis.from_scale(Vector3(0.13, 0.95, 0.13)),
				base + Vector3(0.0, 0.475, 0.0)
			))
			faixas_poste.append(Transform3D(
				rotacao_poste * Basis.from_scale(Vector3(0.18, 0.18, 0.18)),
				base + Vector3(0.0, 0.76, 0.0)
			))

	_criar_multimesh(chunk, "AcostamentoMM", _mesh_caixa, _materiais_acostamento[bioma], acostamentos, centro_chunk, VISIBILIDADE_ESTRADA)
	_criar_multimesh(chunk, "AsfaltoMM", _mesh_caixa, _material_asfalto, asfalto, centro_chunk, VISIBILIDADE_ESTRADA)
	_criar_multimesh(chunk, "FaixaAmarelaMM", _mesh_caixa, _material_faixa, faixas_amarelas, centro_chunk, VISIBILIDADE_ESTRADA)
	_criar_multimesh(chunk, "FaixaBrancaMM", _mesh_caixa, _material_faixa_branca, faixas_brancas, centro_chunk, VISIBILIDADE_ESTRADA)
	_criar_multimesh(chunk, "PostesMM", _mesh_caixa, _material_poste, postes, centro_chunk, VISIBILIDADE_OBJETO_PERTO)
	_criar_multimesh(chunk, "FaixasPostesMM", _mesh_caixa, _material_poste_faixa, faixas_poste, centro_chunk, VISIBILIDADE_OBJETO_PERTO)

	# Quebra-molas a cada 4 chunks, nunca no chunk inicial.
	if indice != 0 and posmod(indice, INTERVALO_QUEBRA_MOLAS_CHUNKS) == 0:
		_criar_quebra_molas(chunk, z_meio, centro_chunk)

	# Posto de combustivel a cada 12 chunks, antes das decoracoes para que
	# a vegetacao seja removida da area do posto e dos acessos.
	if _posto_ativo:
		_criar_posto_combustivel(chunk, z_meio)

	# Decoracoes do bioma (com colisao perto da pista, MultiMesh longe).
	# Ficam na fila, guardando os dados do posto deste chunk.
	_fila_decoracoes.append({
		"chunk": chunk, "indice": indice, "z_base": z_base, "bioma": bioma,
		"posto": _posto_ativo, "angulo": _posto_angulo, "centro": _posto_centro,
		"acessos": _posto_acessos.duplicate(),
	})
	_posto_ativo = false
	return chunk


## Executa UMA etapa da decoracao (um objeto ou um grupo).
func _decorar_proximo() -> void:
	var item: Dictionary = _fila_decoracoes[0]
	# O chunk pode ter sido apagado antes da sua vez.
	if not is_instance_valid(item["chunk"]):
		_fila_decoracoes.pop_front()
		return
	_posto_ativo = item["posto"]
	_posto_angulo = item["angulo"]
	_posto_centro = item["centro"]
	_posto_acessos.assign(item["acessos"])
	if not item.has("etapas"):
		item["etapas"] = _gerar_decoracoes(item["chunk"], item["indice"], item["z_base"], item["bioma"])
		var proximo: int = _bioma_do_chunk(item["indice"] + 1)
		if proximo != item["bioma"] and not _cidade.eh_cidade(item["indice"]):
			# Trecho de troca: metade da vegetacao de cada bioma.
			var atual: Array[Callable] = item["etapas"]
			var outro: Array[Callable] = _gerar_decoracoes(item["chunk"], item["indice"], item["z_base"], proximo)
			var mistura: Array[Callable] = []
			for i: int in range(maxi(atual.size(), outro.size())):
				var lista: Array[Callable] = atual if i % 2 == 0 else outro
				if i < lista.size():
					mistura.append(lista[i])
			item["etapas"] = mistura
	var etapas: Array[Callable] = item["etapas"]
	if not etapas.is_empty():
		var etapa: Callable = etapas.pop_front()
		etapa.call()
	if etapas.is_empty():
		_fila_decoracoes.pop_front()
	_posto_ativo = false


func _medir(delta: float) -> void:
	if delta > 0.05:
		print("Travada: %d ms" % int(delta * 1000.0))
	_tempo_medida += delta
	if _tempo_medida >= 3.0:
		_tempo_medida = 0.0
		print("FPS: ", Engine.get_frames_per_second())


## No renderizador Compatibility o shader compila na primeira vez que aparece.
## Mostra tudo por alguns quadros atras de uma tela preta, no carregamento.
func _aquecer_shaders() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 100
	var tela := ColorRect.new()
	tela.color = Color.BLACK
	camada.add_child(tela)
	add_child(camada)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var amostras := Node3D.new()
		amostras.position = Vector3(0.0, 0.0, -3.0)
		camera.add_child(amostras)
		var materiais: Array = []
		materiais.append_array(_materiais_chao)
		materiais.append_array(_materiais_acostamento)
		materiais.append_array([
			_material_asfalto, _material_faixa, _material_poste,
			_material_placa_iluminada, _material_cacto, _material_neve,
		])
		materiais.append_array(_trans_chao)
		materiais.append_array(_trans_acostamento)
		for material: Material in materiais:
			_amostra(amostras, _mesh_caixa, material, false)
		for material: Material in [_material_mm_tronco, _material_mm_folhagem, _material_mm_pedra]:
			_amostra(amostras, _mesh_esfera, material, true)
		for tipo: String in _modelos:
			for modelo: Dictionary in _modelos[tipo]:
				_amostra(amostras, modelo["malha"], null, false)
		for quadro: int in range(4):
			await get_tree().process_frame
		amostras.queue_free()
	camada.queue_free()


## Uma copia minuscula como malha comum e outra como MultiMesh.
func _amostra(pai: Node3D, malha: Mesh, material: Material, com_cor: bool) -> void:
	var escala: float = 0.1 / maxf(malha.get_aabb().get_longest_axis_size(), 0.001)
	var base := Basis.from_scale(Vector3.ONE * escala)
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.material_override = material
	peca.transform = Transform3D(base, Vector3.ZERO)
	pai.add_child(peca)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = malha
	multimesh.use_colors = com_cor
	multimesh.instance_count = 1
	multimesh.set_instance_transform(0, Transform3D(base, Vector3.ZERO))
	if com_cor:
		multimesh.set_instance_color(0, Color.WHITE)
	var instancia := MultiMeshInstance3D.new()
	instancia.multimesh = multimesh
	instancia.material_override = material
	pai.add_child(instancia)


func _criar_materiais_transicao() -> void:
	for lista: Array in [[_materiais_chao, _trans_chao], [_materiais_acostamento, _trans_acostamento]]:
		for original: StandardMaterial3D in lista[0]:
			var m := original.duplicate() as StandardMaterial3D
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.vertex_color_use_as_albedo = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			lista[1].append(m)


## Faixa de um chunk que vai de invisivel (inicio) a opaca (fim).
func _faixa_gradiente(chunk: Node3D, z_base: float, x_min: float, x_max: float, y: float, segue_estrada: bool, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var passo: float = TAMANHO_CHUNK / float(SEGMENTOS_POR_CHUNK)
	for i: int in range(SEGMENTOS_POR_CHUNK):
		var cantos: Array[Vector3] = []
		for j: int in [i, i + 1]:
			var z: float = z_base + float(j) * passo
			var centro: float = _x_estrada(z) if segue_estrada else 0.0
			cantos.append(Vector3(centro + x_min, y, z))
			cantos.append(Vector3(centro + x_max, y, z))
		for k: int in [0, 1, 2, 1, 3, 2]:
			var alfa: float = smoothstep(z_base, z_base + TAMANHO_CHUNK, cantos[k].z)
			st.set_color(Color(1.0, 1.0, 1.0, alfa))
			st.set_normal(Vector3.UP)
			st.add_vertex(cantos[k])
	var peca := MeshInstance3D.new()
	peca.mesh = st.commit()
	peca.material_override = material
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peca.visibility_range_end = VISIBILIDADE_CHAO
	chunk.add_child(peca)


## Transicao do menu: liga o esmaecimento ao botao de jogar.
func _ligar_botoes() -> void:
	for no: Node in get_tree().root.find_children("*", "Button", true, false):
		_ligar_botao(no)


func _ao_adicionar_no(no: Node) -> void:
	if no is Button:
		_ligar_botao.call_deferred(no)


func _ligar_botao(no: Variant) -> void:
	if not is_instance_valid(no):
		return
	var botao := no as Button
	var texto: String = botao.text.to_lower()
	if (texto.contains("jogar") or texto.contains("iniciar")) and not botao.pressed.is_connected(_esmaecer):
		botao.pressed.connect(_esmaecer)


func _esmaecer() -> void:
	chunks_frente = 4
	var camada := CanvasLayer.new()
	camada.layer = 101
	camada.process_mode = Node.PROCESS_MODE_ALWAYS
	var tela := ColorRect.new()
	tela.color = Color.BLACK
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(tela)
	add_child(camada)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	await get_tree().process_frame
	# Com a tela preta, termina de carregar o que falta do mapa.
	while not _fila_decoracoes.is_empty():
		_decorar_proximo()
	await get_tree().process_frame
	var animacao: Tween = camada.create_tween()
	animacao.tween_property(tela, "modulate:a", 0.0, 0.4)
	animacao.tween_callback(camada.queue_free)


## Comeca no posto do chunk 0, virado para +Z (o lado com mais mapa e o sol).
func _posicionar_inicio() -> void:
	if not _chunks.has(0):
		return
	var posto := (_chunks[0] as Node3D).get_node_or_null("PostoCombustivel") as Node3D
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if posto == null or carro == null or jogador == null:
		return
	var giro: float = posto.rotation.y + PI
	# Lado do patio perto da estrada: jogador atras, carro logo a frente dele.
	carro.global_transform = Transform3D(Basis(Vector3.UP, giro), posto.to_global(Vector3(-4.0, 0.2, 1.5)))
	jogador.global_position = posto.to_global(Vector3(-4.0, 0.3, -4.0))
	jogador.rotation.y = giro
	jogador.set("_alvo_yaw", giro)


func _tem_posto(indice: int) -> bool:
	return posmod(indice, INTERVALO_POSTO_CHUNKS) == 0 and not _cidade.eh_cidade(indice)


func _posto_bloqueia_z_acesso(z: float, z_centro: float) -> bool:
	var meia_largura: float = POSTO_ACESSO_LARGURA * 0.5 + 0.8
	return (
		absf(z - (z_centro - POSTO_ACESSO_OFFSET_Z)) <= meia_largura
		or absf(z - (z_centro + POSTO_ACESSO_OFFSET_Z)) <= meia_largura
	)


## Distancia horizontal de um ponto ate o centro da estrada, testando
## varios z proximos da curva de _x_estrada.
func _distancia_estrada(x: float, z: float) -> float:
	var menor: float = INF
	for passo: int in range(-8, 9):
		var z_teste: float = z + float(passo) * 0.5
		var dx: float = x - _x_estrada(z_teste)
		var dz: float = z - z_teste
		var d2: float = dx * dx + dz * dz
		if d2 < menor:
			menor = d2
	return sqrt(menor)


func _criar_quebra_molas(chunk: Node3D, z_quebra: float, centro_chunk: Vector3) -> void:
	var x_quebra: float = _x_estrada(z_quebra)
	var dx: float = _x_estrada(z_quebra + 0.5) - _x_estrada(z_quebra - 0.5)
	var angulo: float = atan2(dx, 1.0)
	var rotacao := Basis(Vector3.UP, angulo)
	var listras_amarelas: Array[Transform3D] = []
	var listras_pretas: Array[Transform3D] = []
	var quantidade_listras: int = 8
	var largura_listra: float = LARGURA_ESTRADA / float(quantidade_listras)
	for i: int in range(quantidade_listras):
		var x_local: float = -LARGURA_ESTRADA * 0.5 + (float(i) + 0.5) * largura_listra
		var deslocamento: Vector3 = rotacao * Vector3(x_local, 0.0, 0.0)
		var transformacao := Transform3D(
			rotacao * Basis.from_scale(Vector3(largura_listra, 0.08, 1.1)),
			Vector3(x_quebra + deslocamento.x, 0.09, z_quebra + deslocamento.z)
		)
		if i % 2 == 0:
			listras_amarelas.append(transformacao)
		else:
			listras_pretas.append(transformacao)
	_criar_multimesh(chunk, "QuebraMolasAmareloMM", _mesh_caixa, _material_faixa, listras_amarelas, centro_chunk, VISIBILIDADE_OBJETO_PERTO)
	_criar_multimesh(chunk, "QuebraMolasPretoMM", _mesh_caixa, _material_pintura_preta, listras_pretas, centro_chunk, VISIBILIDADE_OBJETO_PERTO)
	var area := Area3D.new()
	area.name = "QuebraMolasArea"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitoring = true
	area.monitorable = false
	area.position = Vector3(x_quebra, 1.0, z_quebra)
	area.rotation.y = angulo
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = Vector3(LARGURA_ESTRADA + 0.6, 2.4, 1.8)
	colisao.shape = forma
	area.add_child(colisao)
	area.body_entered.connect(_ao_corpo_entrar_quebra_molas)
	chunk.add_child(area)


func _ao_corpo_entrar_quebra_molas(corpo: Node3D) -> void:
	if corpo != null and corpo.has_method("aplicar_quebra_molas"):
		corpo.call("aplicar_quebra_molas")


## Posto de combustivel em formas simples: patio de asfalto, dois acessos
## ligados a pista, cobertura com quatro pilares, duas bombas com colisao,
## loja com colisao e placa com material emissivo (sem luzes novas).
func _criar_posto_combustivel(chunk: Node3D, z_centro: float) -> void:
	var x_estrada: float = _x_estrada(z_centro)
	var angulo: float = atan2(
		_x_estrada(z_centro + 0.5) - _x_estrada(z_centro - 0.5), 1.0
	)
	_posto_x_estrada = x_estrada
	_posto_z_centro = z_centro
	_posto_angulo = angulo
	var normal := Vector3(cos(angulo), 0.0, -sin(angulo))
	var centro_patio: Vector3 = (
		Vector3(x_estrada, 0.0, z_centro)
		+ normal * (POSTO_AFASTAMENTO_ESTRADA + POSTO_LARGURA_X * 0.5)
	)
	_posto_centro = Vector2(centro_patio.x, centro_patio.z)
	var posto := Node3D.new()
	posto.name = "PostoCombustivel"
	posto.position = centro_patio
	posto.rotation.y = angulo
	chunk.add_child(posto)
	var alcance: float = VISIBILIDADE_OBJETO_PERTO

	# Patio de asfalto.
	_adicionar_malha(
		posto, _mesh_caixa, _material_asfalto,
		Vector3(0.0, POSTO_BASE_Y - 0.06, 0.0),
		Vector3(POSTO_LARGURA_X, 0.12, POSTO_COMPRIMENTO_Z),
		alcance, false
	)

	# Entrada e saida: cada acesso nasce na borda da pista, segue a normal
	# local da estrada e termina sob o patio, sem invadir a pista.
	for deslocamento: float in [-POSTO_ACESSO_OFFSET_Z, POSTO_ACESSO_OFFSET_Z]:
		var acesso: Dictionary = _criar_dados_acesso_posto(
			z_centro, centro_patio.x, centro_patio.z, angulo,
			deslocamento, -POSTO_LARGURA_X * 0.5 + 0.5
		)
		_posto_acessos.append(acesso)
		var origem: Vector2 = acesso["origem"]
		var direcao: Vector2 = acesso["direcao"]
		var comprimento: float = acesso["comprimento"]
		var angulo_acesso: float = acesso["angulo"]
		var meio: Vector2 = origem + direcao * (comprimento * 0.5)
		_adicionar_malha(
			posto, _mesh_caixa, _material_asfalto,
			Vector3(meio.x, POSTO_ACESSO_BASE_Y * 0.5, meio.y),
			Vector3(comprimento, POSTO_ACESSO_BASE_Y, POSTO_ACESSO_LARGURA),
			alcance, false, Basis(Vector3.UP, angulo_acesso)
		)

	# Cobertura com quatro pilares e duas faixas de luz emissivas no teto.
	var x_cobertura: float = -1.7
	var largura_cobertura: float = 9.2
	var comprimento_cobertura: float = 11.0
	_adicionar_malha(
		posto, _mesh_caixa, _material_posto_cobertura,
		Vector3(x_cobertura, 5.35, 0.0),
		Vector3(largura_cobertura, 0.5, comprimento_cobertura),
		alcance, true
	)
	for lado_cobertura: float in [-1.0, 1.0]:
		_adicionar_malha(
			posto, _mesh_caixa, _material_posto_faixa,
			Vector3(
				x_cobertura + lado_cobertura * (largura_cobertura * 0.5 + 0.04),
				5.24, 0.0
			),
			Vector3(0.10, 0.30, comprimento_cobertura + 0.10),
			alcance, false
		)
	for x_pilar: float in [-5.6, 2.2]:
		for z_pilar: float in [-4.7, 4.7]:
			_adicionar_malha(
				posto, _mesh_caixa, _material_posto_estrutura,
				Vector3(x_pilar, 2.6, z_pilar),
				Vector3(0.45, 5.0, 0.45),
				alcance, false
			)
	for z_luz: float in [-3.6, 3.6]:
		_adicionar_malha(
			posto, _mesh_caixa, _material_placa_iluminada,
			Vector3(x_cobertura, 5.07, z_luz),
			Vector3(3.8, 0.06, 0.55),
			alcance, false
		)

	# Ilha e duas bombas de combustivel com colisao, sob a cobertura.
	var x_bomba: float = -1.7
	_adicionar_malha(
		posto, _mesh_caixa, _material_posto_detalhe,
		Vector3(x_bomba, 0.19, 0.0),
		Vector3(1.5, 0.18, 7.2),
		alcance, false
	)
	for z_bomba: float in [-2.2, 2.2]:
		var bomba := StaticBody3D.new()
		bomba.name = "BombaCombustivel"
		bomba.position = Vector3(x_bomba, 0.28, z_bomba)
		posto.add_child(bomba)
		var colisao_bomba := CollisionShape3D.new()
		var forma_bomba := BoxShape3D.new()
		forma_bomba.size = Vector3(0.9, 1.7, 0.7)
		colisao_bomba.shape = forma_bomba
		colisao_bomba.position = Vector3(0.0, 0.85, 0.0)
		bomba.add_child(colisao_bomba)
		_adicionar_malha(
			bomba, _mesh_caixa, _material_posto_bomba,
			Vector3(0.0, 0.85, 0.0), Vector3(0.9, 1.7, 0.7),
			alcance, true
		)
		_adicionar_malha(
			bomba, _mesh_caixa, _material_posto_faixa,
			Vector3(0.0, 0.95, 0.0), Vector3(0.94, 0.16, 0.74),
			alcance, false
		)
		_adicionar_malha(
			bomba, _mesh_caixa, _material_posto_detalhe,
			Vector3(0.0, 1.75, 0.0), Vector3(1.0, 0.16, 0.8),
			alcance, false
		)
		_adicionar_malha(
			bomba, _mesh_caixa, _material_posto_estrutura,
			Vector3(-0.47, 1.3, 0.0), Vector3(0.06, 0.5, 0.44),
			alcance, false
		)

	# Lojinha com colisao no fundo do patio, voltada para a estrada.
	var loja := StaticBody3D.new()
	loja.name = "LojaPosto"
	loja.position = Vector3(5.1, POSTO_BASE_Y, 0.0)
	posto.add_child(loja)
	var colisao_loja := CollisionShape3D.new()
	var forma_loja := BoxShape3D.new()
	forma_loja.size = Vector3(3.2, 3.0, 9.0)
	colisao_loja.shape = forma_loja
	colisao_loja.position = Vector3(0.0, 1.5, 0.0)
	loja.add_child(colisao_loja)
	_adicionar_malha(
		loja, _mesh_caixa, _material_posto_loja,
		Vector3(0.0, 1.5, 0.0), Vector3(3.2, 3.0, 9.0),
		alcance, true
	)
	_adicionar_malha(
		loja, _mesh_caixa, _material_posto_telhado,
		Vector3(0.0, 3.11, 0.0), Vector3(3.6, 0.22, 9.4),
		alcance, false
	)
	_adicionar_malha(
		loja, _mesh_caixa, _material_posto_faixa,
		Vector3(0.0, 2.72, 0.0), Vector3(3.30, 0.16, 9.08),
		alcance, false
	)
	_adicionar_malha(
		loja, _mesh_caixa, _material_posto_estrutura,
		Vector3(-1.62, 1.1, 2.6), Vector3(0.08, 2.0, 1.1),
		alcance, false
	)
	_adicionar_malha(
		loja, _mesh_caixa, _material_posto_vidro,
		Vector3(-1.62, 1.55, -1.7), Vector3(0.08, 1.4, 3.8),
		alcance, false
	)

	# Placa iluminada por emissao, junto a entrada do posto.
	var x_placa: float = -5.4
	var z_placa: float = -8.1
	_adicionar_malha(
		posto, _mesh_caixa, _material_posto_estrutura,
		Vector3(x_placa, 2.6, z_placa), Vector3(0.28, 5.0, 0.28),
		alcance, false
	)
	_adicionar_malha(
		posto, _mesh_caixa, _material_posto_estrutura,
		Vector3(x_placa, 5.45, z_placa), Vector3(0.44, 1.9, 3.4),
		alcance, false
	)
	for lado_face: float in [-0.25, 0.25]:
		_adicionar_malha(
			posto, _mesh_caixa, _material_placa_iluminada,
			Vector3(x_placa + lado_face, 5.45, z_placa),
			Vector3(0.06, 1.6, 3.0),
			alcance, false
		)
	for x_pilar: float in [-5.6, 2.2]:
		for z_pilar: float in [-4.7, 4.7]:
			Colisao.coluna(posto, Vector3(x_pilar, 0.0, z_pilar), 0.45, 5.0)
	Colisao.coluna(posto, Vector3(x_placa, 0.0, z_placa), 0.3, 5.0)
	_agrupar_posto(posto)


## O Compatibility desenha cada MeshInstance3D separado. Junta as caixas do
## posto que tem o mesmo material em um MultiMesh. As pecas emissivas ficam
## soltas, porque o placas.gd procura por elas.
func _agrupar_posto(posto: Node3D) -> void:
	var grupos: Dictionary = {}
	for no: Node in posto.find_children("*", "MeshInstance3D", true, false):
		var peca := no as MeshInstance3D
		var material := peca.material_override as StandardMaterial3D
		if peca.mesh != _mesh_caixa or material == null or material.emission_enabled:
			continue
		var xform: Transform3D = peca.transform
		var pai := peca.get_parent() as Node3D
		while pai != posto:
			xform = pai.transform * xform
			pai = pai.get_parent() as Node3D
		var chave: Array = [material, peca.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF]
		if not grupos.has(chave):
			var vazio: Array[Transform3D] = []
			grupos[chave] = vazio
		grupos[chave].append(xform)
		peca.free()
	for chave: Array in grupos:
		_criar_multimesh(posto, "PostoMM", _mesh_caixa, chave[0], grupos[chave], Vector3.ZERO, VISIBILIDADE_OBJETO_PERTO, [], chave[1])


## Dados de um acesso em coordenadas locais do posto: origem na borda da
## pista, direcao normal a estrada e comprimento ate o patio.
func _criar_dados_acesso_posto(z_centro: float, centro_x: float, centro_z: float, angulo_estacao: float, deslocamento_z: float, x_alvo_local: float) -> Dictionary:
	var z_acesso: float = z_centro + deslocamento_z
	var x_acesso: float = _x_estrada(z_acesso)
	var angulo_acesso: float = atan2(
		_x_estrada(z_acesso + 0.5) - _x_estrada(z_acesso - 0.5), 1.0
	)
	var borda_x: float = x_acesso + cos(angulo_acesso) * (
		LARGURA_ESTRADA * 0.5 + POSTO_ACESSO_FOLGA_PISTA
	)
	var borda_z: float = z_acesso - sin(angulo_acesso) * (
		LARGURA_ESTRADA * 0.5 + POSTO_ACESSO_FOLGA_PISTA
	)
	var dx: float = borda_x - centro_x
	var dz: float = borda_z - centro_z
	var cos_estacao: float = cos(angulo_estacao)
	var sin_estacao: float = sin(angulo_estacao)
	var origem_local := Vector2(
		dx * cos_estacao - dz * sin_estacao,
		dx * sin_estacao + dz * cos_estacao
	)
	var delta: float = angulo_acesso - angulo_estacao
	var direcao := Vector2(cos(delta), -sin(delta))
	return {
		"origem": origem_local,
		"direcao": direcao,
		"comprimento": (x_alvo_local - origem_local.x) / direcao.x,
		"angulo": delta,
	}


## Verdadeiro se o ponto (ou o raio do objeto) cai no patio do posto ou
## em um dos acessos, para remover toda a vegetacao dessas areas.
func _ponto_bloqueado_pelo_posto(x: float, z: float, raio_objeto: float = 0.0) -> bool:
	if Casas.bloqueia(self, x, z, raio_objeto) or Balada.bloqueia(self, x, z, raio_objeto):
		return true
	if not _posto_ativo:
		return false
	var margem: float = raio_objeto + 1.0
	var dx: float = x - _posto_centro.x
	var dz: float = z - _posto_centro.y
	var cos_estacao: float = cos(_posto_angulo)
	var sin_estacao: float = sin(_posto_angulo)
	var x_local: float = dx * cos_estacao - dz * sin_estacao
	var z_local: float = dx * sin_estacao + dz * cos_estacao
	if (
		absf(x_local) <= POSTO_LARGURA_X * 0.5 + margem
		and absf(z_local) <= POSTO_COMPRIMENTO_Z * 0.5 + 6.0 + margem  # lanchonete e rede
	):
		return true
	for acesso: Dictionary in _posto_acessos:
		var origem: Vector2 = acesso["origem"]
		var direcao: Vector2 = acesso["direcao"]
		var comprimento: float = acesso["comprimento"]
		var rel_x: float = x_local - origem.x
		var rel_z: float = z_local - origem.y
		var ao_longo: float = rel_x * direcao.x + rel_z * direcao.y
		var atraves: float = -rel_x * direcao.y + rel_z * direcao.x
		if (
			ao_longo >= -margem
			and ao_longo <= comprimento + margem
			and absf(atraves) <= POSTO_ACESSO_LARGURA * 0.5 + margem
		):
			return true
	return false


func _gerar_decoracoes(chunk: Node3D, indice: int, z_base: float, bioma: int) -> Array[Callable]:
	if _cidade.eh_cidade(indice):
		return _cidade.etapas(self, chunk, z_base)
	var etapas: Array[Callable] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = indice * 7919 + 13
	var z_meio: float = z_base + TAMANHO_CHUNK * 0.5
	var centro_chunk := Vector3(_x_estrada(z_meio), 0.0, z_meio)
	if Balada.tem(self, indice):
		etapas.append(Balada.criar.bind(self, chunk, indice))
	if Casas.tem(self, indice) and not Balada.tem(self, indice):
		etapas.append(Casas.criar.bind(self, chunk, indice))
	match BIOMES[bioma]:
		"floresta":
			for i: int in range(6):
				etapas.append(func() -> void:
					var pos_arvore: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_MIN, AFASTAMENTO_COLISAO, 2.2)
					chunk.add_child(_criar_arvore(pos_arvore, rng.randf_range(1.0, 1.3), _material_copa, "floresta")))
			for i: int in range(2):
				etapas.append(func() -> void:
					var pos_pinheiro: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_MIN, AFASTAMENTO_COLISAO, 2.2)
					chunk.add_child(_criar_pinheiro(pos_pinheiro, rng.randf_range(0.95, 1.2), false)))
			for i: int in range(3):
				etapas.append(func() -> void:
					var pos_arbusto: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_COLISAO, 1.2)
					chunk.add_child(_criar_arbusto(pos_arbusto, rng, "floresta")))
			for i: int in range(2):
				etapas.append(func() -> void:
					var pos_pedra: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_COLISAO, 1.0)
					chunk.add_child(_criar_pedra(pos_pedra, rng, "floresta")))
			etapas.append(_gerar_mm_folhosas.bind(chunk, rng, z_base, centro_chunk, 38, 1.0, 1.35, "floresta"))
			etapas.append(_gerar_mm_pinheiros.bind(chunk, rng, z_base, centro_chunk, 12, 0.95, 1.25, false))
			etapas.append(_gerar_mm_arbustos.bind(chunk, rng, z_base, centro_chunk, 24, "floresta"))
			etapas.append(_gerar_mm_pedras.bind(chunk, rng, z_base, centro_chunk, 20, "floresta"))
			etapas.append(_gerar_mm_flores.bind(chunk, rng, z_base, centro_chunk, 12, "floresta"))
			etapas.append(_gerar_mm_capim.bind(chunk, rng, z_base, centro_chunk, 24, "floresta"))
		"deserto":
			for i: int in range(4):
				etapas.append(func() -> void:
					var pos_cacto: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_MIN, AFASTAMENTO_COLISAO, 1.6)
					chunk.add_child(_criar_cacto(pos_cacto, rng)))
			for i: int in range(3):
				etapas.append(func() -> void:
					var pos_pedra_deserto: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_COLISAO, 1.0)
					chunk.add_child(_criar_pedra(pos_pedra_deserto, rng, "deserto")))
			etapas.append(_gerar_mm_cactos.bind(chunk, rng, z_base, centro_chunk, 22))
			etapas.append(_gerar_mm_pedras.bind(chunk, rng, z_base, centro_chunk, 30, "deserto"))
			etapas.append(_gerar_mm_arbustos.bind(chunk, rng, z_base, centro_chunk, 16, "deserto"))
			etapas.append(_gerar_mm_capim.bind(chunk, rng, z_base, centro_chunk, 14, "deserto"))
		"selva":
			for i: int in range(8):
				etapas.append(func() -> void:
					var pos_arvore_selva: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_MIN, AFASTAMENTO_COLISAO, 2.6)
					chunk.add_child(_criar_arvore(pos_arvore_selva, rng.randf_range(1.35, 1.6), _material_copa_selva, "selva")))
			for i: int in range(3):
				etapas.append(func() -> void:
					var pos_arbusto_selva: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_COLISAO, 1.2)
					chunk.add_child(_criar_arbusto(pos_arbusto_selva, rng, "selva")))
			for i: int in range(2):
				etapas.append(func() -> void:
					var pos_pedra_selva: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_COLISAO, 1.0)
					chunk.add_child(_criar_pedra(pos_pedra_selva, rng, "selva")))
			etapas.append(_gerar_mm_folhosas.bind(chunk, rng, z_base, centro_chunk, 40, 1.35, 1.65, "selva"))
			etapas.append(_gerar_mm_arbustos.bind(chunk, rng, z_base, centro_chunk, 28, "selva"))
			etapas.append(_gerar_mm_pedras.bind(chunk, rng, z_base, centro_chunk, 14, "selva"))
			etapas.append(_gerar_mm_flores.bind(chunk, rng, z_base, centro_chunk, 16, "selva"))
			etapas.append(_gerar_mm_capim.bind(chunk, rng, z_base, centro_chunk, 20, "selva"))
		"neve":
			for i: int in range(8):
				etapas.append(func() -> void:
					var pos_pinheiro_neve: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_MIN, AFASTAMENTO_COLISAO, 2.0)
					chunk.add_child(_criar_pinheiro(pos_pinheiro_neve, rng.randf_range(1.0, 1.25), true)))
			for i: int in range(3):
				etapas.append(func() -> void:
					var pos_gelo: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_COLISAO, 1.0)
					chunk.add_child(_criar_pedra(pos_gelo, rng, "neve")))
			etapas.append(_gerar_mm_pinheiros.bind(chunk, rng, z_base, centro_chunk, 42, 1.0, 1.3, true))
			etapas.append(_gerar_mm_pedras.bind(chunk, rng, z_base, centro_chunk, 24, "neve"))
	return etapas


## Posicao X/Z aleatoria em um dos dois lados da estrada, dentro do chunk.
## Rejeita posicoes a menos de DISTANCIA_MIN_ESTRADA do centro considerando
## o raio do objeto, para nada invadir a pista, e tambem posicoes sobre o
## patio do posto ou seus acessos.
func _posicao_decoracao(rng: RandomNumberGenerator, z_base: float, afastamento_min: float, afastamento_max: float, raio_objeto: float = 0.0) -> Vector3:
	var distancia_minima: float = DISTANCIA_MIN_ESTRADA + raio_objeto
	var minimo_efetivo: float = maxf(afastamento_min, distancia_minima + 0.5)
	var maximo_efetivo: float = maxf(afastamento_max, minimo_efetivo + 4.0)
	for tentativa: int in range(24):
		var z: float = z_base + rng.randf_range(1.0, TAMANHO_CHUNK - 1.0)
		var lado: float = 1.0 if rng.randf() < 0.5 else -1.0
		var afastamento: float = rng.randf_range(minimo_efetivo, maximo_efetivo)
		var inclinacao: float = _x_estrada(z + 0.5) - _x_estrada(z - 0.5)
		afastamento *= sqrt(1.0 + inclinacao * inclinacao)
		var x: float = _x_estrada(z) + lado * afastamento
		if _distancia_estrada(x, z) < distancia_minima:
			continue
		if _ponto_bloqueado_pelo_posto(x, z, raio_objeto):
			continue
		return Vector3(x, 0.0, z)
	# Fallback deterministico: procura fora do posto e a distancia segura.
	var lados: Array[float] = [1.0, -1.0]
	if _posto_ativo:
		lados = [-1.0, 1.0]
	for tentativa: int in range(32):
		var z_final: float = z_base + 2.0 + float((tentativa * 7) % 36)
		for lado_final: float in lados:
			for passo: int in range(12):
				var afastamento_final: float = distancia_minima + float(passo) * 5.0
				var x_final: float = _x_estrada(z_final) + lado_final * afastamento_final
				if _distancia_estrada(x_final, z_final) < distancia_minima:
					continue
				if _ponto_bloqueado_pelo_posto(x_final, z_final, raio_objeto):
					continue
				return Vector3(x_final, 0.0, z_final)
	var z_emergencia: float = z_base + TAMANHO_CHUNK * 0.5
	return Vector3(
		_x_estrada(z_emergencia) - (distancia_minima + 80.0), 0.0, z_emergencia
	)


## Vegetacao e pedras distantes tambem param o carro. So as que da para
## alcancar (perto da estrada); o resto e paisagem.
const ALCANCE_COLISAO: float = 45.0
var _formas_lote: Dictionary = {}


func _colidir_lote(pai: Node3D, nome: String, transformacoes: Array[Transform3D]) -> void:
	var raio: float = 0.0
	if nome.begins_with("Pedras") or nome.begins_with("pedra"):
		raio = 0.6
	elif nome == "CactosMM":
		raio = 0.35
	elif "Tronco" in nome or nome.begins_with("folhosa") or nome.begins_with("selva") or nome.begins_with("pinheiro"):
		raio = 0.3
	else:
		return
	if not _formas_lote.has(raio):
		var forma := CylinderShape3D.new()
		forma.radius = raio
		forma.height = 2.0
		_formas_lote[raio] = forma
	var pontos: Array[Vector3] = []
	for t: Transform3D in transformacoes:
		if _distancia_estrada(t.origin.x, t.origin.z) < ALCANCE_COLISAO:
			pontos.append(t.origin)
	Colisao.lote(pai, pontos, _formas_lote[raio])


## Cria um MultiMeshInstance3D com transformacoes em espaco de mundo (relativas
## ao centro do chunk). Cores opcionais variam cada instancia sem trocar material.
func _criar_multimesh(pai: Node3D, nome: String, malha: Mesh, material: Material, transformacoes: Array[Transform3D], centro_chunk: Vector3, alcance_visibilidade: float, cores: Array = [], projeta_sombra: bool = false) -> void:
	if transformacoes.is_empty():
		return
	_colidir_lote(pai, nome, transformacoes)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = malha
	# use_colors precisa ser definido antes de instance_count (exigencia do MultiMesh).
	multimesh.use_colors = not cores.is_empty()
	multimesh.instance_count = transformacoes.size()
	for i: int in range(transformacoes.size()):
		var xform: Transform3D = transformacoes[i]
		xform.origin -= centro_chunk
		multimesh.set_instance_transform(i, xform)
		if multimesh.use_colors and i < cores.size():
			multimesh.set_instance_color(i, cores[i] as Color)
	var instancia := MultiMeshInstance3D.new()
	instancia.name = nome
	instancia.multimesh = multimesh
	instancia.material_override = material
	instancia.position = centro_chunk
	instancia.visibility_range_end = alcance_visibilidade
	instancia.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if projeta_sombra
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	pai.add_child(instancia)


func _variar_cor(cor: Color, rng: RandomNumberGenerator, variacao: float) -> Color:
	var fator: float = 1.0 + rng.randf_range(-variacao, variacao)
	return Color(
		clampf(cor.r * fator, 0.0, 1.0),
		clampf(cor.g * fator, 0.0, 1.0),
		clampf(cor.b * fator, 0.0, 1.0),
		cor.a
	)


func _cores_copa(tema: String) -> Array[Color]:
	if tema == "selva":
		return [COR_COPA_SELVA_ESCURA, COR_COPA_SELVA, COR_COPA_SELVA_CLARA]
	return [COR_COPA_ESCURA, COR_COPA, COR_COPA_CLARA]


func _cor_pedra(tema: String, rng: RandomNumberGenerator) -> Color:
	match tema:
		"deserto":
			var escolha: int = rng.randi_range(0, 2)
			if escolha == 0:
				return COR_PEDRA_QUENTE
			if escolha == 1:
				return COR_PEDRA_CLARA
			return COR_PEDRA
		"neve":
			var escolha_gelo: int = rng.randi_range(0, 2)
			if escolha_gelo == 0:
				return COR_GELO
			if escolha_gelo == 1:
				return Color(0.78, 0.90, 0.98, 1.0)
			return COR_PEDRA_CLARA
		"selva":
			return COR_PEDRA_QUENTE if rng.randf() < 0.35 else COR_PEDRA
		_:
			return COR_PEDRA_CLARA if rng.randf() < 0.25 else COR_PEDRA


## Folhosas distantes: 2 draw calls por chunk (troncos e 3 camadas de copa
## compartilhando a mesma esfera de baixa contagem, com cor por instancia).
func _gerar_mm_folhosas(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int, escala_min: float, escala_max: float, tema: String) -> void:
	var tipo: String = "selva" if tema == "selva" else "folhosa"
	if _modelos.has(tipo):
		_gerar_mm_modelos(pai, rng, z_base, centro_chunk, tipo, roundi(quantidade * DENSIDADE_MODELOS), AFASTAMENTO_COLISAO, AFASTAMENTO_MAX, 2.4, 5.0 * escala_min, 5.0 * escala_max, VISIBILIDADE_VEGETACAO)
		return
	var troncos: Array[Transform3D] = []
	var copas: Array[Transform3D] = []
	var cores_tronco: Array[Color] = []
	var cores_copa: Array[Color] = []
	var cor_tronco: Color = COR_TRONCO_SELVA if tema == "selva" else COR_TRONCO
	var paleta: Array[Color] = _cores_copa(tema)
	var dimensoes: Array[Vector3] = [FOLHOSA_BAIXA, FOLHOSA_MEDIA, FOLHOSA_TOPO]
	var alturas: Array[float] = [FOLHOSA_BAIXA_Y, FOLHOSA_MEDIA_Y, FOLHOSA_TOPO_Y]
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_COLISAO, AFASTAMENTO_MAX, 2.4)
		var s: float = rng.randf_range(escala_min, escala_max) * ESCALA_BASE_ARVORE
		var rotacao := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		troncos.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(s, s, s)),
			pos + Vector3(0.0, 1.1 * s, 0.0)
		))
		cores_tronco.append(_variar_cor(cor_tronco, rng, 0.12))
		for camada: int in range(3):
			var dim: Vector3 = dimensoes[camada]
			copas.append(Transform3D(
				rotacao * Basis.from_scale(Vector3(dim.x * s, dim.y * s, dim.z * s)),
				pos + Vector3(0.0, alturas[camada] * s, 0.0)
			))
			cores_copa.append(_variar_cor(paleta[camada], rng, 0.10))
	_criar_multimesh(pai, "FolhosasTroncosMM", _mesh_tronco, _material_mm_tronco, troncos, centro_chunk, VISIBILIDADE_VEGETACAO, cores_tronco)
	_criar_multimesh(pai, "FolhosasCopasMM", _mesh_esfera, _material_mm_folhagem, copas, centro_chunk, VISIBILIDADE_VEGETACAO, cores_copa)


## Pinheiros distantes: tronco + copas verdes (1 MultiMesh) + neve (1 MultiMesh).
func _gerar_mm_pinheiros(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int, escala_min: float, escala_max: float, com_neve: bool) -> void:
	if (not com_neve or NEVE_USA_MODELOS) and _modelos.has("pinheiro"):
		_gerar_mm_modelos(pai, rng, z_base, centro_chunk, "pinheiro", roundi(quantidade * DENSIDADE_MODELOS), AFASTAMENTO_COLISAO, AFASTAMENTO_MAX, 2.4, 6.0 * escala_min, 6.0 * escala_max, VISIBILIDADE_VEGETACAO)
		return
	var troncos: Array[Transform3D] = []
	var verdes: Array[Transform3D] = []
	var neves: Array[Transform3D] = []
	var cores_tronco: Array[Color] = []
	var cores_verde: Array[Color] = []
	var cor_tronco: Color = Color(0.33, 0.25, 0.20, 1.0) if com_neve else COR_TRONCO
	var paleta_verde: Array[Color] = [COR_PINHEIRO, COR_PINHEIRO_CLARO, COR_PINHEIRO_CLARO]
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_COLISAO, AFASTAMENTO_MAX, 2.4)
		var s: float = rng.randf_range(escala_min, escala_max) * ESCALA_BASE_PINHEIRO
		var rotacao := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		troncos.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(s, s, s)),
			pos + Vector3(0.0, 1.1 * s, 0.0)
		))
		cores_tronco.append(_variar_cor(cor_tronco, rng, 0.12))
		if com_neve:
			var tiers_verdes: Array[Vector3] = [PINHEIRO_BAIXO, PINHEIRO_MEDIO]
			for camada: int in range(tiers_verdes.size()):
				var tier: Vector3 = tiers_verdes[camada]
				verdes.append(Transform3D(
					rotacao * Basis.from_scale(Vector3(tier.x * s, tier.y * s, tier.x * s)),
					pos + Vector3(0.0, (tier.z + tier.y * 0.5) * s, 0.0)
				))
				cores_verde.append(_variar_cor(paleta_verde[camada], rng, 0.10))
			var tiers_neve: Array[Vector3] = [PINHEIRO_TOPO, NEVE_BAIXA, NEVE_MEDIA]
			for tier_neve: Vector3 in tiers_neve:
				neves.append(Transform3D(
					rotacao * Basis.from_scale(Vector3(tier_neve.x * s, tier_neve.y * s, tier_neve.x * s)),
					pos + Vector3(0.0, (tier_neve.z + tier_neve.y * 0.5) * s, 0.0)
				))
		else:
			var tiers: Array[Vector3] = [PINHEIRO_BAIXO, PINHEIRO_MEDIO, PINHEIRO_TOPO]
			for camada: int in range(tiers.size()):
				var tier: Vector3 = tiers[camada]
				verdes.append(Transform3D(
					rotacao * Basis.from_scale(Vector3(tier.x * s, tier.y * s, tier.x * s)),
					pos + Vector3(0.0, (tier.z + tier.y * 0.5) * s, 0.0)
				))
				cores_verde.append(_variar_cor(paleta_verde[camada], rng, 0.10))
	_criar_multimesh(pai, "PinheirosTroncosMM", _mesh_tronco, _material_mm_tronco, troncos, centro_chunk, VISIBILIDADE_VEGETACAO, cores_tronco)
	_criar_multimesh(pai, "PinheirosCopasMM", _mesh_cone, _material_mm_folhagem, verdes, centro_chunk, VISIBILIDADE_VEGETACAO, cores_verde)
	_criar_multimesh(pai, "PinheirosNeveMM", _mesh_cone, _material_neve, neves, centro_chunk, VISIBILIDADE_VEGETACAO)


## Arbustos distantes em um unico MultiMesh (2 lobos por arbusto). Na selva e
## na floresta, alguns viram arbustos floridos rosas/amarelos/violetas.
func _gerar_mm_arbustos(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int, tema: String) -> void:
	if tema != "deserto" and _modelos.has("arbusto"):
		_gerar_mm_modelos(pai, rng, z_base, centro_chunk, "arbusto", roundi(quantidade * DENSIDADE_MODELOS), 6.5, AFASTAMENTO_MAX, 1.3, 0.8, 1.4, VISIBILIDADE_VEGETACAO)
		return
	var transformacoes: Array[Transform3D] = []
	var cores: Array[Color] = []
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_MAX, 1.3)
		var cor_base: Color = COR_ARBUSTO
		if tema == "deserto":
			cor_base = COR_ARBUSTO_SECO
		elif tema == "selva":
			cor_base = COR_ARBUSTO_SELVA
		if tema != "deserto" and rng.randf() < 0.22:
			var flores: Array[Color] = [COR_FLOR_ROSA, COR_FLOR_AMARELA, COR_FLOR_VIOLETA]
			cor_base = flores[rng.randi_range(0, flores.size() - 1)]
		var s: float = rng.randf_range(0.75, 1.35)
		transformacoes.append(Transform3D(
			Basis.from_scale(Vector3(1.15 * s, 0.85 * s, 1.15 * s)),
			pos + Vector3(0.0, 0.42 * s, 0.0)
		))
		cores.append(_variar_cor(cor_base, rng, 0.09))
		var s2: float = s * rng.randf_range(0.55, 0.75)
		transformacoes.append(Transform3D(
			Basis.from_scale(Vector3(1.10 * s2, 0.80 * s2, 1.10 * s2)),
			pos + Vector3(rng.randf_range(-0.45, 0.45), 0.58 * s, rng.randf_range(-0.45, 0.45))
		))
		cores.append(_variar_cor(cor_base, rng, 0.14))
	_criar_multimesh(pai, "ArbustosMM", _mesh_esfera, _material_mm_folhagem, transformacoes, centro_chunk, VISIBILIDADE_VEGETACAO, cores)


## Pedras distantes em um MultiMesh, com paleta terrosa, quente, gelo ou cinza.
func _gerar_mm_pedras(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int, tema: String) -> void:
	if tema != "neve" and _modelos.has("pedra"):
		_gerar_mm_modelos(pai, rng, z_base, centro_chunk, "pedra", roundi(quantidade * 0.5), 6.5, AFASTAMENTO_MAX, 0.9, 0.4, 1.0, VISIBILIDADE_VEGETACAO)
		return
	var transformacoes: Array[Transform3D] = []
	var cores: Array[Color] = []
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, 6.5, AFASTAMENTO_MAX, 0.9)
		var sx: float = rng.randf_range(0.7, 1.6)
		var sy: float = rng.randf_range(0.55, 1.1)
		var sz: float = rng.randf_range(0.7, 1.6)
		var rotacao := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		transformacoes.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(sx, sy, sz)),
			pos + Vector3(0.0, sy * 0.42, 0.0)
		))
		cores.append(_variar_cor(_cor_pedra(tema, rng), rng, 0.08))
	_criar_multimesh(pai, "PedrasMM", _mesh_pedra, _material_mm_pedra, transformacoes, centro_chunk, VISIBILIDADE_VEGETACAO, cores)


## Flores silvestres: pequenas esferas coloridas em grupos de 3 a 5.
func _gerar_mm_flores(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int, tema: String) -> void:
	if _modelos.has("flor"):
		_gerar_mm_modelos(pai, rng, z_base, centro_chunk, "flor", roundi(quantidade * DENSIDADE_DETALHE), 6.0, 45.0, 0.7, 0.35, 0.7, VISIBILIDADE_DETALHE)
		return
	var grupo_rosa: Array[Transform3D] = []
	var grupo_amarelo: Array[Transform3D] = []
	var grupo_extra: Array[Transform3D] = []
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, 6.0, 55.0, 0.7)
		var escolha: int = rng.randi_range(0, 2)
		var destino: Array[Transform3D] = grupo_rosa
		if escolha == 1:
			destino = grupo_amarelo
		elif escolha == 2:
			destino = grupo_extra
		var petalas: int = rng.randi_range(3, 5)
		for j: int in range(petalas):
			var tamanho: float = rng.randf_range(0.22, 0.34)
			destino.append(Transform3D(
				Basis.from_scale(Vector3(tamanho, tamanho * 1.15, tamanho)),
				pos + Vector3(
					rng.randf_range(-0.45, 0.45),
					rng.randf_range(0.18, 0.38),
					rng.randf_range(-0.45, 0.45)
				)
			))
	var material_extra: StandardMaterial3D = _material_flor_violeta
	if tema != "selva":
		material_extra = _material_flor_branca
	_criar_multimesh(pai, "FloresRosaMM", _mesh_esfera, _material_flor_rosa, grupo_rosa, centro_chunk, VISIBILIDADE_DETALHE)
	_criar_multimesh(pai, "FloresAmarelasMM", _mesh_esfera, _material_flor_amarela, grupo_amarelo, centro_chunk, VISIBILIDADE_DETALHE)
	_criar_multimesh(pai, "FloresExtraMM", _mesh_esfera, material_extra, grupo_extra, centro_chunk, VISIBILIDADE_DETALHE)


## Capim/arbustos rasteiros: 3 cones finos por touceira, 1 draw call por chunk.
func _gerar_mm_capim(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int, tema: String) -> void:
	if tema != "deserto" and _modelos.has("capim"):
		_gerar_mm_modelos(pai, rng, z_base, centro_chunk, "capim", roundi(quantidade * DENSIDADE_DETALHE), 6.0, 45.0, 0.6, 0.35, 0.6, VISIBILIDADE_DETALHE)
		return
	var paleta: Array[Color] = [COR_COPA_CLARA, COR_COPA]
	if tema == "deserto":
		paleta = [Color(0.72, 0.60, 0.30, 1.0), Color(0.58, 0.50, 0.24, 1.0)]
	elif tema == "selva":
		paleta = [COR_COPA_SELVA_CLARA, COR_COPA_SELVA]
	var transformacoes: Array[Transform3D] = []
	var cores: Array[Color] = []
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, 6.0, 70.0, 0.6)
		for j: int in range(3):
			var altura: float = rng.randf_range(0.45, 0.85)
			var raio: float = rng.randf_range(0.10, 0.16)
			var inclinacao := (
				Basis(Vector3(1.0, 0.0, 0.0), rng.randf_range(-0.18, 0.18))
				* Basis(Vector3(0.0, 0.0, 1.0), rng.randf_range(-0.18, 0.18))
			)
			transformacoes.append(Transform3D(
				inclinacao * Basis.from_scale(Vector3(raio, altura, raio)),
				pos + Vector3(
					rng.randf_range(-0.28, 0.28), altura * 0.5, rng.randf_range(-0.28, 0.28)
				)
			))
			cores.append(_variar_cor(paleta[rng.randi_range(0, paleta.size() - 1)], rng, 0.12))
	_criar_multimesh(pai, "CapimMM", _mesh_cone, _material_mm_folhagem, transformacoes, centro_chunk, VISIBILIDADE_DETALHE, cores)


## Cactos distantes: corpo, bracos e flor rosa/amarela em 3 draw calls.
func _gerar_mm_cactos(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, quantidade: int) -> void:
	var corpos: Array[Transform3D] = []
	var bracos: Array[Transform3D] = []
	var flores: Array[Transform3D] = []
	var cores_flor: Array[Color] = []
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, AFASTAMENTO_MIN, AFASTAMENTO_MAX, 1.3)
		var s: float = rng.randf_range(0.8, 1.15)
		var rotacao := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		corpos.append(Transform3D(
			rotacao * Basis.from_scale(Vector3(s, s, s)),
			pos + Vector3(0.0, 1.3 * s, 0.0)
		))
		for lado: float in [-1.0, 1.0]:
			if rng.randf() < 0.18:
				continue
			var giro_braco := Basis(Vector3(0.0, 0.0, 1.0), lado * PI * 0.5)
			bracos.append(Transform3D(
				giro_braco * Basis.from_scale(Vector3(s * 0.9, s * 0.85, s * 0.9)),
				pos + Vector3(lado * 0.43 * s, 1.45 * s, 0.0)
			))
			bracos.append(Transform3D(
				Basis.from_scale(Vector3(s * 0.9, s * 1.1, s * 0.9)),
				pos + Vector3(lado * 0.85 * s, 1.85 * s, 0.0)
			))
		flores.append(Transform3D(
			Basis.from_scale(Vector3(0.44 * s, 0.30 * s, 0.44 * s)),
			pos + Vector3(0.0, 2.62 * s, 0.0)
		))
		var cor_flor: Color = COR_FLOR_AMARELA if rng.randf() < 0.35 else COR_FLOR_CACTO
		cores_flor.append(_variar_cor(cor_flor, rng, 0.06))
	_criar_multimesh(pai, "CactosMM", _mesh_cacto, _material_cacto, corpos, centro_chunk, VISIBILIDADE_VEGETACAO)
	_criar_multimesh(pai, "CactosBracosMM", _mesh_cacto_braco, _material_cacto, bracos, centro_chunk, VISIBILIDADE_VEGETACAO)
	_criar_multimesh(pai, "CactosFloresMM", _mesh_esfera, _material_mm_folhagem, flores, centro_chunk, VISIBILIDADE_VEGETACAO, cores_flor)


func _adicionar_malha(pai: Node3D, malha: Mesh, material: Material, posicao: Vector3, escala_malha: Vector3, alcance: float, projeta_sombra: bool, rotacao: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var instancia := MeshInstance3D.new()
	instancia.mesh = malha
	instancia.material_override = material
	instancia.transform = Transform3D(rotacao * Basis.from_scale(escala_malha), posicao)
	instancia.visibility_range_end = alcance
	if not projeta_sombra:
		instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(instancia)
	return instancia


func _adicionar_cone(pai: Node3D, tier: Vector3, material: Material, escala_final: float, projeta_sombra: bool) -> MeshInstance3D:
	return _adicionar_malha(
		pai,
		_mesh_cone,
		material,
		Vector3(0.0, (tier.z + tier.y * 0.5) * escala_final, 0.0),
		Vector3(tier.x * escala_final, tier.y * escala_final, tier.x * escala_final),
		VISIBILIDADE_OBJETO_PERTO,
		projeta_sombra
	)


func _materiais_folhosa(tema: String) -> Array[StandardMaterial3D]:
	if tema == "selva":
		return [
			_material_copa_selva_escura, _material_copa_selva,
			_material_copa_selva_clara, _material_tronco_selva
		]
	return [_material_copa_escura, _material_copa, _material_copa_clara, _material_tronco]


## Arvore folhosa: StaticBody3D com colisao no tronco, tronco cilindrico e copa
## em 3 camadas de esferas achatadas (verde escuro -> medio -> claro).
func _criar_arvore(posicao: Vector3, escala: float, material_copa: StandardMaterial3D = null, tema: String = "floresta") -> StaticBody3D:
	if tema == "floresta" and material_copa == _material_copa_selva:
		tema = "selva"
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var escala_final: float = escala * ESCALA_BASE_ARVORE
	var forma_tronco := CylinderShape3D.new()
	forma_tronco.radius = _forma_tronco.radius * escala_final
	forma_tronco.height = _forma_tronco.height * escala_final
	var colisao := CollisionShape3D.new()
	colisao.shape = forma_tronco
	colisao.position = Vector3(0.0, 1.1 * escala_final, 0.0)
	corpo.add_child(colisao)
	var tipo: String = "selva" if tema == "selva" else "folhosa"
	if _visual_modelo(corpo, tipo, 5.0 * escala, VISIBILIDADE_OBJETO_PERTO, true):
		return corpo
	var materiais: Array[StandardMaterial3D] = _materiais_folhosa(tema)
	_adicionar_malha(
		corpo, _mesh_tronco, materiais[3],
		Vector3(0.0, 1.1 * escala_final, 0.0),
		Vector3(escala_final, escala_final, escala_final),
		VISIBILIDADE_OBJETO_PERTO, true
	)
	# So a camada baixa projeta sombra; as de cima ficam dentro dela e economizam GPU.
	_adicionar_malha(
		corpo, _mesh_esfera, materiais[0],
		Vector3(0.0, FOLHOSA_BAIXA_Y * escala_final, 0.0),
		FOLHOSA_BAIXA * escala_final,
		VISIBILIDADE_OBJETO_PERTO, true
	)
	_adicionar_malha(
		corpo, _mesh_esfera, materiais[1],
		Vector3(0.0, FOLHOSA_MEDIA_Y * escala_final, 0.0),
		FOLHOSA_MEDIA * escala_final,
		VISIBILIDADE_OBJETO_PERTO, false
	)
	_adicionar_malha(
		corpo, _mesh_esfera, materiais[2],
		Vector3(0.0, FOLHOSA_TOPO_Y * escala_final, 0.0),
		FOLHOSA_TOPO * escala_final,
		VISIBILIDADE_OBJETO_PERTO, false
	)
	return corpo


## Pinheiro: tronco + 3 tiers de cone. Com neve, o topo e duas capas ficam brancos.
func _criar_pinheiro(posicao: Vector3, escala: float = 1.0, com_neve: bool = true) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var escala_final: float = escala * ESCALA_BASE_PINHEIRO
	var forma_pinheiro := CylinderShape3D.new()
	forma_pinheiro.radius = _forma_pinheiro.radius * escala_final
	forma_pinheiro.height = _forma_pinheiro.height * escala_final
	var colisao := CollisionShape3D.new()
	colisao.shape = forma_pinheiro
	colisao.position = Vector3(0.0, 1.6 * escala_final, 0.0)
	corpo.add_child(colisao)
	# os pinheiros da neve continuam os do jogo, que tem neve em cima
	if (not com_neve or NEVE_USA_MODELOS) and _visual_modelo(corpo, "pinheiro", 6.0 * escala, VISIBILIDADE_OBJETO_PERTO, true):
		return corpo
	var material_tronco: StandardMaterial3D = _material_tronco
	_adicionar_malha(
		corpo, _mesh_tronco, material_tronco,
		Vector3(0.0, 1.1 * escala_final, 0.0),
		Vector3(escala_final, escala_final, escala_final),
		VISIBILIDADE_OBJETO_PERTO, true
	)
	_adicionar_cone(corpo, PINHEIRO_BAIXO, _material_pinheiro, escala_final, true)
	_adicionar_cone(corpo, PINHEIRO_MEDIO, _material_pinheiro_claro, escala_final, false)
	if com_neve:
		_adicionar_cone(corpo, PINHEIRO_TOPO, _material_neve, escala_final, false)
		_adicionar_cone(corpo, NEVE_BAIXA, _material_neve, escala_final, false)
		_adicionar_cone(corpo, NEVE_MEDIA, _material_neve, escala_final, false)
	else:
		_adicionar_cone(corpo, PINHEIRO_TOPO, _material_pinheiro_claro, escala_final, false)
	return corpo


## Cacto com tronco, dois bracos em L e flor colorida no topo (colisao so no tronco).
func _criar_cacto(posicao: Vector3, rng: RandomNumberGenerator) -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var s: float = rng.randf_range(0.85, 1.15)
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_cacto
	colisao.position = Vector3(0.0, 1.3 * s, 0.0)
	colisao.scale = Vector3(s, s, s)
	corpo.add_child(colisao)
	_adicionar_malha(
		corpo, _mesh_cacto, _material_cacto,
		Vector3(0.0, 1.3 * s, 0.0),
		Vector3(s, s, s),
		VISIBILIDADE_OBJETO_PERTO, true
	)
	for lado: float in [-1.0, 1.0]:
		var giro_braco := Basis(Vector3(0.0, 0.0, 1.0), lado * PI * 0.5)
		_adicionar_malha(
			corpo, _mesh_cacto_braco, _material_cacto,
			Vector3(lado * 0.43 * s, 1.45 * s, 0.0),
			Vector3(s * 0.9, s * 0.85, s * 0.9),
			VISIBILIDADE_OBJETO_PERTO, false, giro_braco
		)
		_adicionar_malha(
			corpo, _mesh_cacto_braco, _material_cacto,
			Vector3(lado * 0.85 * s, 1.85 * s, 0.0),
			Vector3(s * 0.9, s * 1.1, s * 0.9),
			VISIBILIDADE_OBJETO_PERTO, false
		)
	var material_flor: StandardMaterial3D = _material_flor_cacto
	if rng.randf() < 0.35:
		material_flor = _material_flor_amarela
	_adicionar_malha(
		corpo, _mesh_esfera, material_flor,
		Vector3(0.0, 2.62 * s, 0.0),
		Vector3(0.44 * s, 0.30 * s, 0.44 * s),
		VISIBILIDADE_OBJETO_PERTO, false
	)
	return corpo


func _material_pedra_do_tema(tema: String, rng: RandomNumberGenerator) -> StandardMaterial3D:
	match tema:
		"deserto":
			var escolha: int = rng.randi_range(0, 2)
			if escolha == 0:
				return _material_pedra_quente
			if escolha == 1:
				return _material_pedra_clara
			return _material_pedra
		"neve":
			return _material_gelo if rng.randf() < 0.65 else _material_pedra_clara
		"selva":
			return _material_pedra_quente if rng.randf() < 0.35 else _material_pedra
		_:
			return _material_pedra_clara if rng.randf() < 0.25 else _material_pedra


## Pedra baixa e arredondada com colisao de caixa; cor conforme o bioma.
func _criar_pedra(posicao: Vector3, rng: RandomNumberGenerator, tema: String = "floresta") -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	corpo.rotation.y = rng.randf_range(0.0, TAU)
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_pedra
	colisao.position = Vector3(0.0, 0.35, 0.0)
	corpo.add_child(colisao)
	var sx: float = rng.randf_range(0.8, 1.4)
	var sy: float = rng.randf_range(0.65, 1.05)
	var sz: float = rng.randf_range(0.8, 1.4)
	_adicionar_malha(
		corpo, _mesh_pedra, _material_pedra_do_tema(tema, rng),
		Vector3(0.0, sy * 0.42, 0.0),
		Vector3(sx, sy, sz),
		VISIBILIDADE_OBJETO_PERTO, false
	)
	return corpo


## Arbusto com 2 lobos e pequenas flores coloridas (mais flores na selva).
func _criar_arbusto(posicao: Vector3, rng: RandomNumberGenerator, tema: String = "floresta") -> StaticBody3D:
	var corpo := StaticBody3D.new()
	corpo.position = posicao
	var colisao := CollisionShape3D.new()
	colisao.shape = _forma_arbusto
	colisao.position = Vector3(0.0, 0.5, 0.0)
	corpo.add_child(colisao)
	var s: float = rng.randf_range(0.85, 1.25)
	if _visual_modelo(corpo, "arbusto", 1.1 * s, VISIBILIDADE_OBJETO_PERTO, false):
		return corpo
	var material_folha: StandardMaterial3D = _material_arbusto_selva if tema == "selva" else _material_arbusto
	_adicionar_malha(
		corpo, _mesh_esfera, material_folha,
		Vector3(0.0, 0.42 * s, 0.0),
		Vector3(1.15 * s, 0.85 * s, 1.15 * s),
		VISIBILIDADE_OBJETO_PERTO, false
	)
	var s2: float = s * rng.randf_range(0.6, 0.78)
	_adicionar_malha(
		corpo, _mesh_esfera, material_folha,
		Vector3(rng.randf_range(-0.4, 0.4), 0.58 * s, rng.randf_range(-0.4, 0.4)),
		Vector3(1.10 * s2, 0.80 * s2, 1.10 * s2),
		VISIBILIDADE_OBJETO_PERTO, false
	)
	if tema == "selva" or rng.randf() < 0.5:
		var flores: Array[StandardMaterial3D] = [
			_material_flor_rosa, _material_flor_amarela, _material_flor_violeta
		]
		if tema != "selva":
			flores[2] = _material_flor_branca
		var material_flor: StandardMaterial3D = flores[rng.randi_range(0, 2)]
		var quantidade_flores: int = 3 if tema == "selva" else 2
		var posicoes_flores: Array[Vector3] = [
			Vector3(-0.35, 0.72, 0.22),
			Vector3(0.30, 0.80, -0.12),
			Vector3(0.05, 0.92, 0.16),
		]
		for i: int in range(quantidade_flores):
			var tamanho: float = rng.randf_range(0.20, 0.28)
			_adicionar_malha(
				corpo, _mesh_esfera, material_flor,
				posicoes_flores[i] * s,
				Vector3(tamanho, tamanho, tamanho),
				VISIBILIDADE_OBJETO_PERTO, false
			)
	return corpo


## Coloca textura no chao, no acostamento e no asfalto. Sem arquivo, fica a cor lisa.
func _aplicar_texturas() -> void:
	var arquivos: Array[String] = _listar(PASTA_TEXTURAS, ["png", "jpg", "jpeg", "webp", "exr"])
	var nomes: Array[String] = ["grass001", "ground054", "leavesforestground", "snow006"]
	for i: int in range(BIOMES.size()):
		var claridade: float = 0.25 if BIOMES[i] == "neve" else 0.45
		var tom: Color = Color.WHITE.lerp(COR_CHAO[i], claridade)
		if _texturizar(_materiais_chao[i], arquivos, nomes[i], 0.25, tom):
			_texturizar(_materiais_acostamento[i], arquivos, nomes[i], 0.4, Color.WHITE.lerp(COR_ACOSTAMENTO[i], 0.7))
	_texturizar(_material_asfalto, arquivos, "asphalt023", 0.5, Color(0.55, 0.56, 0.6))


func _texturizar(material: StandardMaterial3D, arquivos: Array[String], nome: String, escala: float, tom: Color) -> bool:
	var cor: Texture2D = null
	var relevo: Texture2D = null
	for caminho: String in arquivos:
		var limpo: String = caminho.to_lower().replace("_", "").replace("-", "").replace(" ", "")
		if not limpo.contains(nome):
			continue
		var arquivo: String = caminho.get_file().to_lower().replace("_", "")
		if arquivo.contains("color") or arquivo.contains("diff"):
			cor = load(caminho) as Texture2D
		elif arquivo.contains("normalgl") or arquivo.contains("norgl"):
			relevo = load(caminho) as Texture2D
	if cor == null:
		print("Textura nao encontrada: ", nome)
		return false
	material.albedo_texture = cor
	material.albedo_color = tom
	# projeta a textura pela posicao no mundo: nao estica e emenda entre chunks
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * escala
	if relevo != null:
		material.normal_enabled = true
		material.normal_texture = relevo
		material.normal_scale = 0.6
	return true


func _listar(pasta: String, extensoes: Array) -> Array[String]:
	var achados: Array[String] = []
	for nome: String in ResourceLoader.list_directory(pasta):
		if nome.ends_with("/"):
			achados.append_array(_listar(pasta.path_join(nome.trim_suffix("/")), extensoes))
		elif nome.get_extension().to_lower() in extensoes:
			achados.append(pasta.path_join(nome))
	return achados


func _carregar_natureza() -> void:
	var arquivos: Array[String] = _listar(PASTA_NATUREZA, ["gltf", "glb"])
	arquivos.sort()
	for tipo: String in TIPOS_NATUREZA:
		var lista: Array[Dictionary] = []
		for caminho: String in arquivos:
			if lista.size() >= VARIANTES_POR_TIPO:
				break
			var nome: String = caminho.get_file().to_lower()
			for comeco: String in TIPOS_NATUREZA[tipo]:
				if nome.begins_with(comeco):
					var modelo: Dictionary = _extrair_malha(caminho)
					if not modelo.is_empty():
						lista.append(modelo)
					break
		if not lista.is_empty():
			_modelos[tipo] = lista
		print("Natureza - ", tipo, ": ", lista.size())


## Pega a maior malha de um arquivo e a posicao dela dentro do modelo.
func _extrair_malha(caminho: String) -> Dictionary:
	var cena: PackedScene = load(caminho) as PackedScene
	if cena == null:
		return {}
	var raiz: Node = cena.instantiate()
	var melhor: Dictionary = {}
	var volume: float = -1.0
	for no: Node in raiz.find_children("*", "MeshInstance3D", true, false):
		var peca := no as MeshInstance3D
		if peca.mesh == null:
			continue
		var xform: Transform3D = peca.transform
		var pai: Node = peca.get_parent()
		while pai != null and pai is Node3D:
			xform = (pai as Node3D).transform * xform
			pai = pai.get_parent()
		var caixa: AABB = xform * peca.mesh.get_aabb()
		if caixa.size.y > 0.001 and caixa.get_volume() > volume:
			volume = caixa.get_volume()
			melhor = {"malha": peca.mesh, "xform": xform, "caixa": caixa}
	raiz.free()
	return melhor


## Ajusta o modelo para a altura pedida, com a base no chao.
func _encaixe(modelo: Dictionary, altura: float, giro: float, posicao: Vector3) -> Transform3D:
	var caixa: AABB = modelo.caixa
	var escala: float = altura / caixa.size.y
	var base := Vector3(caixa.get_center().x, caixa.position.y, caixa.get_center().z)
	return (
		Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * escala), posicao)
		* Transform3D(Basis.IDENTITY, -base)
		* (modelo.xform as Transform3D)
	)


func _visual_modelo(corpo: Node3D, tipo: String, altura: float, alcance: float, sombra: bool) -> bool:
	if not _modelos.has(tipo):
		return false
	var lista: Array = _modelos[tipo]
	var semente: int = absi(int(corpo.position.x * 31.0) + int(corpo.position.z * 17.0))
	var modelo: Dictionary = lista[semente % lista.size()]
	var peca := MeshInstance3D.new()
	peca.mesh = modelo.malha
	peca.transform = _encaixe(modelo, altura, float(semente % 628) / 100.0, Vector3.ZERO)
	peca.visibility_range_end = alcance
	if not sombra or not SOMBRA_MODELOS:
		peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpo.add_child(peca)
	return true


func _gerar_mm_modelos(pai: Node3D, rng: RandomNumberGenerator, z_base: float, centro_chunk: Vector3, tipo: String, quantidade: int, perto: float, longe: float, raio: float, altura_min: float, altura_max: float, alcance: float) -> void:
	var lista: Array = _modelos[tipo]
	var grupos: Array = []
	for i: int in range(lista.size()):
		var vazio: Array[Transform3D] = []
		grupos.append(vazio)
	for i: int in range(quantidade):
		var pos: Vector3 = _posicao_decoracao(rng, z_base, perto, longe, raio)
		var v: int = rng.randi_range(0, lista.size() - 1)
		grupos[v].append(_encaixe(lista[v], rng.randf_range(altura_min, altura_max), rng.randf_range(0.0, TAU), pos))
	for v: int in range(lista.size()):
		var transformacoes: Array[Transform3D] = grupos[v]
		_criar_multimesh(pai, "%s%dMM" % [tipo, v], lista[v].malha, null, transformacoes, centro_chunk, alcance)


## Criacao unica de todos os recursos compartilhados.
func _construir_recursos() -> void:
	_materiais_chao.clear()
	for cor: Color in COR_CHAO:
		_materiais_chao.append(_criar_material(cor, 0.95))
	_materiais_acostamento.clear()
	for cor: Color in COR_ACOSTAMENTO:
		_materiais_acostamento.append(_criar_material(cor, 0.95))

	_material_asfalto = _criar_material(COR_ASFALTO, 0.9)
	_material_faixa = _criar_material(COR_FAIXA, 0.7)
	_material_faixa_branca = _criar_material(COR_FAIXA_BRANCA, 0.75)
	_material_pintura_preta = _criar_material(Color(0.04, 0.04, 0.05, 1), 0.85)
	_material_poste = _criar_material(COR_POSTE, 0.8)
	_material_poste_faixa = _criar_material(COR_POSTE_FAIXA, 0.65)

	_material_posto_estrutura = _criar_material(Color(0.20, 0.25, 0.31, 1), 0.75)
	_material_posto_cobertura = _criar_material(Color(0.88, 0.90, 0.92, 1), 0.7)
	_material_posto_loja = _criar_material(Color(0.86, 0.80, 0.68, 1), 0.9)
	_material_posto_telhado = _criar_material(Color(0.12, 0.31, 0.52, 1), 0.8)
	_material_posto_bomba = _criar_material(Color(0.82, 0.16, 0.12, 1), 0.6)
	_material_posto_detalhe = _criar_material(Color(0.80, 0.82, 0.84, 1), 0.7)
	_material_posto_vidro = _criar_material(Color(0.30, 0.58, 0.76, 1), 0.25)
	_material_posto_faixa = _criar_material(Color(0.95, 0.55, 0.10, 1), 0.65)
	_material_placa_iluminada = _criar_material_emissivo(
		Color(1.0, 0.94, 0.72, 1), Color(1.0, 0.82, 0.35, 1), 2.4
	)

	_material_tronco = _criar_material(COR_TRONCO, 0.95)
	_material_tronco_selva = _criar_material(COR_TRONCO_SELVA, 0.95)
	_material_copa = _criar_material(COR_COPA, 0.9)
	_material_copa_clara = _criar_material(COR_COPA_CLARA, 0.9)
	_material_copa_escura = _criar_material(COR_COPA_ESCURA, 0.9)
	_material_copa_selva = _criar_material(COR_COPA_SELVA, 0.9)
	_material_copa_selva_clara = _criar_material(COR_COPA_SELVA_CLARA, 0.9)
	_material_copa_selva_escura = _criar_material(COR_COPA_SELVA_ESCURA, 0.9)
	_material_pinheiro = _criar_material(COR_PINHEIRO, 0.9)
	_material_pinheiro_claro = _criar_material(COR_PINHEIRO_CLARO, 0.9)
	_material_neve = _criar_material(COR_NEVE, 0.85)
	_material_cacto = _criar_material(COR_CACTO, 0.88)
	_material_flor_cacto = _criar_material(COR_FLOR_CACTO, 0.8)
	_material_pedra = _criar_material(COR_PEDRA, 0.95)
	_material_pedra_quente = _criar_material(COR_PEDRA_QUENTE, 0.95)
	_material_pedra_clara = _criar_material(COR_PEDRA_CLARA, 0.95)
	_material_gelo = _criar_material(COR_GELO, 0.35)
	_material_arbusto = _criar_material(COR_ARBUSTO, 0.9)
	_material_arbusto_selva = _criar_material(COR_ARBUSTO_SELVA, 0.9)
	_material_arbusto_seco = _criar_material(COR_ARBUSTO_SECO, 0.95)
	_material_flor_rosa = _criar_material(COR_FLOR_ROSA, 0.8)
	_material_flor_amarela = _criar_material(COR_FLOR_AMARELA, 0.8)
	_material_flor_branca = _criar_material(COR_FLOR_BRANCA, 0.8)
	_material_flor_violeta = _criar_material(COR_FLOR_VIOLETA, 0.8)

	_material_mm_tronco = _criar_material(Color.WHITE, 0.95)
	_material_mm_tronco.vertex_color_use_as_albedo = true
	_material_mm_folhagem = _criar_material(Color.WHITE, 0.9)
	_material_mm_folhagem.vertex_color_use_as_albedo = true
	_material_mm_pedra = _criar_material(Color.WHITE, 0.95)
	_material_mm_pedra.vertex_color_use_as_albedo = true

	_mesh_chao = BoxMesh.new()
	_mesh_chao.size = Vector3(LARGURA_CHAO, 1.0, TAMANHO_CHUNK)
	_mesh_caixa = BoxMesh.new()
	_mesh_caixa.size = Vector3.ONE
	_mesh_tronco = CylinderMesh.new()
	_mesh_tronco.top_radius = 0.16
	_mesh_tronco.bottom_radius = 0.25
	_mesh_tronco.height = 2.2
	_mesh_tronco.radial_segments = 6
	_mesh_tronco.rings = 1
	_mesh_esfera = SphereMesh.new()
	_mesh_esfera.radius = 0.5
	_mesh_esfera.height = 1.0
	_mesh_esfera.radial_segments = 7
	_mesh_esfera.rings = 4
	_mesh_cone = CylinderMesh.new()
	_mesh_cone.top_radius = 0.0
	_mesh_cone.bottom_radius = 1.0
	_mesh_cone.height = 1.0
	_mesh_cone.radial_segments = 7
	_mesh_cone.rings = 1
	_mesh_pedra = SphereMesh.new()
	_mesh_pedra.radius = 0.5
	_mesh_pedra.height = 1.0
	_mesh_pedra.radial_segments = 5
	_mesh_pedra.rings = 3
	_mesh_cacto = CylinderMesh.new()
	_mesh_cacto.top_radius = 0.28
	_mesh_cacto.bottom_radius = 0.28
	_mesh_cacto.height = 2.6
	_mesh_cacto.radial_segments = 7
	_mesh_cacto.rings = 1
	_mesh_cacto_braco = CylinderMesh.new()
	_mesh_cacto_braco.top_radius = 0.16
	_mesh_cacto_braco.bottom_radius = 0.16
	_mesh_cacto_braco.height = 1.0
	_mesh_cacto_braco.radial_segments = 6
	_mesh_cacto_braco.rings = 1

	_forma_chao = BoxShape3D.new()
	_forma_chao.size = Vector3(LARGURA_CHAO, 1.0, TAMANHO_CHUNK)
	_forma_tronco = CylinderShape3D.new()
	_forma_tronco.radius = 0.28
	_forma_tronco.height = 2.2
	_forma_cacto = CylinderShape3D.new()
	_forma_cacto.radius = 0.28
	_forma_cacto.height = 2.6
	_forma_pedra = BoxShape3D.new()
	_forma_pedra.size = Vector3(1.0, 0.7, 1.0)
	_forma_arbusto = CylinderShape3D.new()
	_forma_arbusto.radius = 0.6
	_forma_arbusto.height = 1.0
	_forma_pinheiro = CylinderShape3D.new()
	_forma_pinheiro.radius = 0.32
	_forma_pinheiro.height = 3.2


func _criar_material(cor: Color, rugosidade: float = 0.9) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = rugosidade
	material.metallic = 0.0
	material.metallic_specular = 0.2
	return material


func _criar_material_emissivo(cor: Color, cor_emissao: Color, energia: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = _criar_material(cor, 0.45)
	material.emission_enabled = true
	material.emission = cor_emissao
	material.emission_energy_multiplier = energia
	return material
