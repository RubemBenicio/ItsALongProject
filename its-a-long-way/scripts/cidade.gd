extends RefCounted
## Cidade brasileira: CHUNKS_CIDADE chunks a cada PERIODO chunks.

const Bar = preload("res://scripts/bar.gd")
const Ruas = preload("res://scripts/ruas.gd")
const Mercado = preload("res://scripts/mercado.gd")
const Saves = preload("res://scripts/saves.gd")
const CHUNK_MERCADO: int = 2  # supermercado no 3o quarteirao, lado direito
const PERIODO: int = 90
const CHUNKS_CIDADE: int = 10
const PRIMEIRA: int = 5  # chunk da primeira cidade (baixo para testar logo)
const LOJAS: Array[String] = [
	"MERCADINHO DO SEU ZÉ", "PADARIA PÃO QUENTE", "BORRACHARIA DO TONHO",
	"BAR DA DONA MARIA", "FARMÁCIA POPULAR", "AÇOUGUE BOI BOM",
	"LANCHONETE DA TIA NEIDE", "SALÃO DA CIDA", "LOTÉRICA SORTE GRANDE",
	"AÇAÍ DO BETO", "OFICINA DO CHICO", "ARMARINHO SÃO JOSÉ",
	"MOTEL LUAR DO SERTÃO", "SORVETERIA GELA GUELA", "MERCEARIA DA ZEFA",
	"CASA DE RAÇÃO O VAQUEIRO", "PIZZARIA FORNO DE BARRO", "FRIGORÍFICO DO VALDIR",
	"MOTEL ESTRELA DA NOITE", "ÓTICA BOA VISTA", "PAPELARIA ABC",
	"CHURRASCARIA O GAÚCHO", "DEPÓSITO SÃO FRANCISCO", "MODAS DA LUCINHA",
	"TAPIOCARIA DA VÓ", "MOTOPEÇAS VENTANIA", "MOTEL PARADA CERTA",
	"BARBEARIA DO NEGUINHO", "CALDO DE CANA DO ZUZA", "SUPERMERCADO BOM PREÇO",
]
const CORES_PLACA: Array[Color] = [
	Color(0.10, 0.22, 0.55), Color(0.62, 0.08, 0.08), Color(0.05, 0.36, 0.20),
	Color(0.12, 0.10, 0.10), Color(0.45, 0.10, 0.45),
]
const CORES: Array[Color] = [
	Color(0.95, 0.75, 0.25), Color(0.30, 0.65, 0.80), Color(0.90, 0.45, 0.40),
	Color(0.55, 0.80, 0.50), Color(0.93, 0.90, 0.82), Color(0.75, 0.55, 0.80),
]

var _paredes: Array[StandardMaterial3D] = []
var _telha: StandardMaterial3D
var _calcada: StandardMaterial3D
var _escuro: StandardMaterial3D
var _placas: Array[StandardMaterial3D] = []
var _branco: StandardMaterial3D
var _madeira: StandardMaterial3D
var _feltro: StandardMaterial3D
var _azul: StandardMaterial3D
var _marrom: StandardMaterial3D
var _ferro: StandardMaterial3D
var _piso: StandardMaterial3D
var _luz: StandardMaterial3D
var _asfalto: StandardMaterial3D
var _amarelo: StandardMaterial3D
var _laranja: StandardMaterial3D
var _folha: StandardMaterial3D
var nova: bool = false  # travessas, mercado e entregas (Configuracoes)
## material -> pecas do chunk em construcao (viram 1 desenho por material).
var _lote: Dictionary = {}


func eh_cidade(indice: int) -> bool:
	return indice >= PRIMEIRA and posmod(indice - PRIMEIRA, PERIODO) < CHUNKS_CIDADE


func preparar(g: Node3D) -> void:
	nova = Saves.cidade_nova()
	var arquivos: Array[String] = g._listar(g.PASTA_TEXTURAS, ["png", "jpg", "jpeg", "webp"])
	# Sem as texturas baixadas, o proprio jogo desenha reboco, telha e calcada.
	var reboco := _desenhar("reboco")
	for cor: Color in CORES:
		var m: StandardMaterial3D = g._criar_material(cor)
		if not g._texturizar(m, arquivos, "paintedplaster", 0.3, cor):
			_aplicar(m, reboco, 0.35)
		_paredes.append(m)
	_telha = g._criar_material(Color(0.70, 0.30, 0.18))
	if not g._texturizar(_telha, arquivos, "roofingtiles", 0.4, Color.WHITE):
		_aplicar(_telha, _desenhar("telha"), 0.8)
	_calcada = g._criar_material(Color(0.68, 0.65, 0.60))
	if not g._texturizar(_calcada, arquivos, "pavingstones", 0.5, Color.WHITE):
		_aplicar(_calcada, _desenhar("ladrilho"), 0.9)
	_piso = g._criar_material(Color(0.62, 0.36, 0.24))
	_aplicar(_piso, _desenhar("ladrilho"), 1.0)
	_escuro = g._criar_material(Color(0.16, 0.12, 0.10))
	_branco = g._criar_material(Color(0.93, 0.91, 0.86))
	_madeira = g._criar_material(Color(0.36, 0.20, 0.09), 0.6)
	_feltro = g._criar_material(Color(0.02, 0.42, 0.18))
	_azul = g._criar_material(Color(0.06, 0.20, 0.62))
	_marrom = g._criar_material(Color(0.42, 0.16, 0.09))
	_ferro = g._criar_material(Color(0.62, 0.66, 0.72), 0.4)
	_luz = g._criar_material_emissivo(Color(1.0, 0.95, 0.75), Color(1.0, 0.85, 0.45), 2.0)
	_asfalto = g._criar_material(Color(0.14, 0.13, 0.14))
	_amarelo = g._criar_material(Color(1.0, 0.78, 0.08))
	_laranja = g._criar_material(Color(1.0, 0.45, 0.04))
	_folha = g._criar_material(Color(0.12, 0.45, 0.14))
	_placas.clear()
	for cor: Color in CORES_PLACA:
		_placas.append(g._criar_material(cor, 0.7))


## Textura pequena em tons de cinza, criada por codigo (nao precisa baixar nada).
func _desenhar(tipo: String) -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y: int in range(128):
		for x: int in range(128):
			var v: float = rng.randf_range(0.90, 1.0)
			if tipo == "telha":
				v *= 0.55 + 0.45 * absf(sin(x * PI / 16.0))
				if y % 32 < 3:
					v *= 0.55
			elif tipo == "ladrilho":
				if x % 32 < 2 or y % 32 < 2:
					v *= 0.65
				elif (x / 32 + y / 32) % 2 == 0:
					v *= 0.90
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _aplicar(m: StandardMaterial3D, textura: Texture2D, escala: float) -> void:
	m.albedo_texture = textura
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * escala


func etapas(g: Node3D, chunk: Node3D, z_base: float) -> Array[Callable]:
	return [_construir.bind(g, chunk, z_base)]


func _construir(g: Node3D, chunk: Node3D, z_base: float) -> void:
	_lote.clear()
	var n: int = posmod(roundi(z_base / g.TAMANHO_CHUNK) - PRIMEIRA, PERIODO)
	var tem_bar: bool = n == 1 or n == CHUNKS_CIDADE - 2
	_calcadas(g, chunk, z_base)
	for i: int in range(4):
		for lado: float in [-1.0, 1.0]:
			if tem_bar and lado < 0.0 and (i == 1 or i == 2):
				continue  # espaco do bar do Celso
			if nova and n == CHUNK_MERCADO and lado > 0.0 and (i == 1 or i == 2):
				continue  # espaco do supermercado
			if nova and Ruas.tem_cruzamento(n) and (i == 1 or i == 2):
				continue  # travessa
			_predio(g, chunk, z_base + 5.0 + i * 10.0, lado, i)
	if tem_bar:
		_bar_do_celso(g, chunk, z_base + 20.0, -1.0)
	if nova:
		if n == CHUNK_MERCADO:
			_supermercado(g, chunk, z_base + 20.0, 1.0)
		Ruas.construir(self, g, chunk, z_base, n)
	# Arcos nas duas pontas: quem chega le as boas-vindas, quem sai le "volte sempre".
	if n == 0:
		_arco(g, chunk, z_base + 2.0, 1.0)
	elif n == CHUNKS_CIDADE - 1:
		_arco(g, chunk, z_base + 38.0, -1.0)
	var z_meio: float = z_base + 20.0
	var centro := Vector3(g._x_estrada(z_meio), 0.0, z_meio)
	for mat: Material in _lote:
		g._criar_multimesh(chunk, "CidadeMM", g._mesh_caixa, mat, _lote[mat], centro, 130.0)
	_lote.clear()


## Portal de Tarrafas. "dentro" aponta (em Z) para o lado de dentro da cidade.
func _arco(g: Node3D, chunk: Node3D, z: float, dentro: float) -> void:
	var no := Node3D.new()
	no.position = Vector3(g._x_estrada(z), 0.0, z)
	no.rotation.y = _angulo(g, z)
	chunk.add_child(no)
	# Dois aros de ferro ligados por travessas.
	var passos: int = 18
	for raio: Vector2 in [Vector2(7.6, 9.4), Vector2(6.8, 8.5)]:
		for i: int in range(passos):
			var t0: float = PI * i / passos
			var t1: float = PI * (i + 1) / passos
			_barra(no, _ferro, Vector2(cos(t0), sin(t0)) * raio, Vector2(cos(t1), sin(t1)) * raio, 0.18)
	for i: int in range(passos + 1):
		var t: float = PI * i / passos
		var dir := Vector2(cos(t), sin(t))
		_barra(no, _ferro, dir * Vector2(7.6, 9.4), dir * Vector2(6.8, 8.5), 0.10)
		if i < passos:
			var t2: float = PI * (i + 1) / passos
			_barra(no, _ferro, dir * Vector2(7.6, 9.4), Vector2(cos(t2), sin(t2)) * Vector2(6.8, 8.5), 0.07)
	# Faixa azul e torre de tijolo no meio.
	_bloco(g, no, _azul, Vector3(0, 6.6, 0), Vector3(11.8, 1.3, 0.35))
	_bloco(g, no, _marrom, Vector3(0, 9.3, 0), Vector3(1.3, 4.0, 0.6))
	_bloco(g, no, _branco, Vector3(0, 11.45, 0), Vector3(1.6, 0.3, 0.8))
	_bloco(g, no, _branco, Vector3(0, 8.4, -0.32), Vector3(0.8, 0.8, 0.05))
	_bloco(g, no, _branco, Vector3(0, 8.4, 0.32), Vector3(0.8, 0.8, 0.05))
	for lado: float in [-1.0, 1.0]:
		_solido(g, no, _marrom, Vector3(lado * 7.2, 0.8, 0), Vector3(1.2, 1.6, 0.9))
	for face: float in [-1.0, 1.0]:
		var chegando: bool = face != dentro  # face virada para fora da cidade
		var texto: String = "BEM-VINDOS A TARRAFAS" if chegando else "VOLTE SEMPRE - TARRAFAS"
		var placa := _letreiro(no, texto, Vector3(0, 6.6, face * 0.2), 11.0, 0.009, 140.0)
		placa.rotation.y = 0.0 if face > 0.0 else PI


## Barra entre dois pontos (x, y) do arco.
func _barra(no: Node3D, mat: Material, a: Vector2, b: Vector2, grossura: float) -> void:
	if not _lote.has(mat):
		var vazio: Array[Transform3D] = []
		_lote[mat] = vazio
	var d: Vector2 = b - a
	var base := Basis(Vector3(0, 0, 1), d.angle()) * Basis.from_scale(Vector3(d.length() + 0.05, grossura, grossura))
	var meio: Vector2 = (a + b) * 0.5
	_lote[mat].append(no.transform * Transform3D(base, Vector3(meio.x, meio.y, 0)))


## Texto que encolhe sozinho para caber na largura da placa.
func _letreiro(pai: Node3D, texto: String, pos: Vector3, largura: float, tamanho: float, alcance: float) -> Label3D:
	var placa := Label3D.new()
	placa.text = texto
	placa.font_size = 96
	placa.outline_size = 8
	var medida: float = ThemeDB.fallback_font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	placa.pixel_size = minf(tamanho, largura / maxf(medida, 1.0))
	placa.modulate = Color(1.0, 0.97, 0.88)
	placa.outline_modulate = Color(0.05, 0.03, 0.02)
	placa.double_sided = false
	placa.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	placa.position = pos
	placa.visibility_range_end = alcance
	pai.add_child(placa)
	return placa


## Bloco desenhado no lote e com colisao.
func _solido(g: Node3D, pai: Node3D, mat: Material, pos: Vector3, tam: Vector3) -> void:
	_bloco(g, pai, mat, pos, tam)
	var corpo := StaticBody3D.new()
	corpo.position = pos
	var forma := BoxShape3D.new()
	forma.size = tam
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	corpo.add_child(colisao)
	pai.add_child(corpo)


## Bar com porta aberta, sinuca, balcao e mesas. Da para entrar a pe.
func _bar_do_celso(g: Node3D, chunk: Node3D, z: float, lado: float) -> void:
	var a: float = _angulo(g, z)
	var bar := Node3D.new()
	bar.position = Vector3(g._x_estrada(z), 0.0, z) + Vector3(cos(a), 0.0, -sin(a)) * lado * 13.6
	bar.rotation.y = a
	chunk.add_child(bar)
	var f: float = -lado  # +x local * f = direcao da rua
	var parede: StandardMaterial3D = _paredes[0]
	# Piso sem colisao (para nao virar degrau), paredes e teto com colisao.
	_bloco(g, bar, _piso, Vector3(0, 0.04, 0), Vector3(9.0, 0.08, 14.0))
	_solido(g, bar, parede, Vector3(-f * 4.4, 1.8, 0), Vector3(0.25, 3.6, 14.0))  # fundo
	for s: float in [-1.0, 1.0]:
		_solido(g, bar, parede, Vector3(0, 1.8, s * 6.9), Vector3(9.0, 3.6, 0.25))  # laterais
		# frente: pilar da porta, peitoril, verga da janela e canto
		_solido(g, bar, parede, Vector3(f * 4.4, 1.8, s * 1.55), Vector3(0.25, 3.6, 1.3))
		_solido(g, bar, _marrom, Vector3(f * 4.4, 0.5, s * 4.0), Vector3(0.25, 1.0, 3.6))
		_solido(g, bar, parede, Vector3(f * 4.4, 3.05, s * 4.0), Vector3(0.25, 1.1, 3.6))
		_solido(g, bar, parede, Vector3(f * 4.4, 1.8, s * 6.3), Vector3(0.25, 3.6, 1.0))
		_bloco(g, bar, _madeira, Vector3(f * 4.45, 1.05, s * 4.0), Vector3(0.35, 0.1, 3.7))
		_bloco(g, bar, _madeira, Vector3(f * 4.45, 1.3, s * 0.93), Vector3(0.32, 2.6, 0.1))  # batente
	_solido(g, bar, parede, Vector3(f * 4.4, 3.1, 0), Vector3(0.25, 1.0, 1.8))  # em cima da porta
	_solido(g, bar, _branco, Vector3(0, 3.7, 0), Vector3(9.0, 0.2, 14.0))
	_bloco(g, bar, _telha, Vector3(0, 3.95, 0), Vector3(9.8, 0.3, 14.6))
	_bloco(g, bar, _telha, Vector3(f * 5.0, 2.75, 0), Vector3(1.4, 0.12, 12.0))  # toldo
	# Letreiro.
	_bloco(g, bar, _placas[1], Vector3(f * 4.62, 4.6, 0), Vector3(0.2, 1.2, 8.0))
	var placa := _letreiro(bar, "BAR DO CELSO", Vector3(f * 4.78, 4.6, 0), 7.4, 0.012, 120.0)
	placa.rotation.y = f * PI * 0.5
	var dentro := _letreiro(bar, "FIADO SÓ AMANHÃ", Vector3(-f * 4.18, 2.95, 3.6), 3.4, 0.005, 25.0)
	dentro.rotation.y = f * PI * 0.5
	# Sinuca.
	var mesa := Vector3(f * 0.9, 0, -3.4)
	_solido(g, bar, _madeira, mesa + Vector3(0, 0.66, 0), Vector3(1.5, 0.28, 2.7))
	_bloco(g, bar, _feltro, mesa + Vector3(0, 0.815, 0), Vector3(1.26, 0.03, 2.46))
	for sx: float in [-1.0, 1.0]:
		_bloco(g, bar, _madeira, mesa + Vector3(sx * 0.69, 0.86, 0), Vector3(0.12, 0.1, 2.7))
		_bloco(g, bar, _madeira, mesa + Vector3(0, 0.86, sx * 1.29), Vector3(1.5, 0.1, 0.12))
		for sz: float in [-1.0, 0.0, 1.0]:  # cacapas
			_bloco(g, bar, _escuro, mesa + Vector3(sx * 0.6, 0.834, sz * 1.19), Vector3(0.14, 0.012, 0.14))
		for sz: float in [-1.0, 1.0]:  # pes
			_bloco(g, bar, _madeira, mesa + Vector3(sx * 0.6, 0.27, sz * 1.15), Vector3(0.16, 0.54, 0.16))
	var jogo: Node3D = Bar.new()  # beber no balcao e jogar sinuca
	jogo.f = f
	jogo.mesa = mesa
	bar.add_child(jogo)
	_bloco(g, bar, _madeira, Vector3(-f * 4.2, 1.5, -4.6), Vector3(0.1, 0.1, 1.2))  # porta-tacos
	for t: int in range(4):
		_bloco(g, bar, _madeira, Vector3(-f * 4.18, 0.85, -5.05 + t * 0.3), Vector3(0.05, 1.45, 0.05))
	# Balcao, banquetas, prateleiras com garrafas e geladeira.
	_solido(g, bar, _madeira, Vector3(-f * 2.6, 0.55, 3.2), Vector3(0.8, 1.1, 4.4))
	_bloco(g, bar, _branco, Vector3(-f * 2.6, 1.14, 3.2), Vector3(0.95, 0.08, 4.55))
	for i: int in range(4):
		var zb: float = 1.6 + i * 1.05
		_bloco(g, bar, _escuro, Vector3(-f * 1.65, 0.35, zb), Vector3(0.1, 0.7, 0.1))
		_bloco(g, bar, _placas[1], Vector3(-f * 1.65, 0.74, zb), Vector3(0.45, 0.1, 0.45))
	for andar: int in range(3):
		var y: float = 1.2 + andar * 0.55
		_bloco(g, bar, _madeira, Vector3(-f * 4.15, y, 3.6), Vector3(0.3, 0.06, 4.0))
		for i: int in range(14):
			_bloco(g, bar, _placas[(i + andar) % _placas.size()], Vector3(-f * 4.15, y + 0.2, 1.8 + i * 0.28), Vector3(0.1, 0.34, 0.1))
	_solido(g, bar, _branco, Vector3(-f * 3.9, 1.0, 6.2), Vector3(0.8, 2.0, 0.9))
	# Mesas de plastico com cadeiras.
	for pos: Vector3 in [Vector3(f * 2.4, 0, 2.4), Vector3(f * 2.4, 0, 4.9)]:
		_solido(g, bar, _placas[1], pos + Vector3(0, 0.75, 0), Vector3(0.8, 0.07, 0.8))
		_bloco(g, bar, _placas[1], pos + Vector3(0, 0.37, 0), Vector3(0.1, 0.72, 0.1))
		for s: float in [-1.0, 1.0]:
			_bloco(g, bar, _branco, pos + Vector3(0, 0.45, s * 0.75), Vector3(0.45, 0.06, 0.45))
			_bloco(g, bar, _branco, pos + Vector3(0, 0.75, s * 0.96), Vector3(0.45, 0.55, 0.05))
			_bloco(g, bar, _branco, pos + Vector3(0, 0.22, s * 0.75), Vector3(0.36, 0.42, 0.36))
	# Lampada sobre a sinuca e uma luz sem sombra para o interior.
	_bloco(g, bar, _luz, mesa + Vector3(0, 2.5, 0), Vector3(0.35, 0.18, 1.3))
	_bloco(g, bar, _escuro, mesa + Vector3(0, 3.1, 0), Vector3(0.04, 1.0, 0.04))
	var lampada := OmniLight3D.new()
	lampada.position = Vector3(0, 2.9, 0)
	lampada.omni_range = 9.0
	lampada.light_energy = 1.3
	lampada.light_color = Color(1.0, 0.86, 0.62)
	lampada.distance_fade_enabled = true
	lampada.distance_fade_begin = 35.0
	bar.add_child(lampada)
	if nova:
		_retirada(g, bar, Vector3(f * 3.4, 0, -1.9), f, "bar")
	_area_interna(bar, Vector3(8.5, 3.0, 13.5))


## Dentro do bar e do mercado a camera do personagem chega mais perto.
func _area_interna(predio: Node3D, tam: Vector3) -> void:
	var area := Area3D.new()
	area.position = Vector3(0, 1.5, 0)
	var forma := BoxShape3D.new()
	forma.size = tam
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	area.add_child(colisao)
	area.body_entered.connect(_camera_no_bar.bind(true))
	area.body_exited.connect(_camera_no_bar.bind(false))
	predio.add_child(area)


## Mesinha de pacotes onde se pega entrega (tecla F).
func _retirada(g: Node3D, pai: Node3D, pos: Vector3, f: float, origem: String) -> void:
	_solido(g, pai, _madeira, pos + Vector3(0, 0.4, 0), Vector3(0.7, 0.8, 1.1))
	_bloco(g, pai, _marrom, pos + Vector3(0, 0.95, -0.25), Vector3(0.35, 0.3, 0.35))
	_bloco(g, pai, _laranja, pos + Vector3(0, 0.89, 0.25), Vector3(0.3, 0.18, 0.4))
	var placa := _letreiro(pai, "ENTREGAS", pos + Vector3(0, 1.55, 0), 1.3, 0.005, 25.0)
	placa.rotation.y = f * PI * 0.5
	placa.double_sided = true
	var marca := Marker3D.new()
	marca.position = pos
	marca.set_meta("origem", origem)
	marca.add_to_group("retirada")
	pai.add_child(marca)


## Supermercado aberto: corredores com produtos, caixa e balcao de entregas.
func _supermercado(g: Node3D, chunk: Node3D, z: float, lado: float) -> void:
	var a: float = _angulo(g, z)
	var loja := Node3D.new()
	loja.name = "Supermercado"
	loja.position = Vector3(g._x_estrada(z), 0.0, z) + Vector3(cos(a), 0.0, -sin(a)) * lado * 14.5
	loja.rotation.y = a
	chunk.add_child(loja)
	var f: float = -lado
	var parede: StandardMaterial3D = _paredes[4]
	_bloco(g, loja, _calcada, Vector3(0, 0.04, 0), Vector3(11.0, 0.08, 18.0))
	_solido(g, loja, parede, Vector3(-f * 5.4, 2.0, 0), Vector3(0.25, 4.0, 18.0))
	for s: float in [-1.0, 1.0]:
		_solido(g, loja, parede, Vector3(0, 2.0, s * 8.9), Vector3(11.0, 4.0, 0.25))
		_solido(g, loja, parede, Vector3(f * 5.4, 2.0, s * 5.8), Vector3(0.25, 4.0, 6.2))  # frente
		_bloco(g, loja, _escuro, Vector3(f * 5.55, 1.7, s * 5.8), Vector3(0.06, 1.8, 4.4))  # vitrine
		_bloco(g, loja, _ferro, Vector3(f * 5.45, 1.6, s * 2.7), Vector3(0.3, 3.2, 0.14))
	_solido(g, loja, parede, Vector3(f * 5.4, 3.6, 0), Vector3(0.25, 0.8, 5.4))  # porta larga
	_solido(g, loja, _branco, Vector3(0, 4.1, 0), Vector3(11.0, 0.2, 18.0))
	_bloco(g, loja, _placas[1], Vector3(f * 5.6, 4.7, 0), Vector3(0.3, 1.4, 14.0))
	_bloco(g, loja, _amarelo, Vector3(f * 5.62, 3.95, 0), Vector3(0.3, 0.14, 14.0))
	var nome := _letreiro(loja, "SUPERMERCADO BOM PREÇO", Vector3(f * 5.8, 4.7, 0), 13.0, 0.012, 130.0)
	nome.rotation.y = f * PI * 0.5
	# Gondolas com produtos coloridos.
	var cores: Array = [_placas[0], _placas[1], _placas[2], _amarelo, _laranja, _placas[4]]
	for x: float in [-f * 3.9, -f * 1.4]:
		for zg: float in [-5.0, 4.0]:
			_solido(g, loja, _ferro, Vector3(x, 0.9, zg), Vector3(0.5, 1.8, 4.2))
			for andar: int in range(3):
				for i: int in range(9):
					for s: float in [-1.0, 1.0]:
						_bloco(g, loja, cores[(i + andar * 2) % cores.size()], Vector3(x + s * 0.34, 0.45 + andar * 0.55, zg - 1.84 + i * 0.46), Vector3(0.2, 0.34, 0.32))
	# Caixa com esteira e atendente.
	var caixa := Vector3(f * 2.6, 0, 4.6)
	_solido(g, loja, _azul, caixa + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 2.4))
	_bloco(g, loja, _escuro, caixa + Vector3(0, 1.02, 0), Vector3(0.6, 0.04, 2.2))
	_bloco(g, loja, _ferro, caixa + Vector3(-f * 0.1, 1.25, 0.8), Vector3(0.35, 0.4, 0.4))
	_bloco(g, loja, _placas[2], caixa + Vector3(-f * 0.95, 1.05, 0), Vector3(0.3, 0.7, 0.55))  # atendente
	_bloco(g, loja, _marrom, caixa + Vector3(-f * 0.95, 1.6, 0), Vector3(0.28, 0.3, 0.28))
	_bloco(g, loja, _escuro, caixa + Vector3(-f * 0.95, 0.4, 0), Vector3(0.26, 0.8, 0.45))
	var aviso := _letreiro(loja, "CAIXA", caixa + Vector3(0, 2.4, 0), 1.2, 0.006, 25.0)
	aviso.rotation.y = f * PI * 0.5
	var loja_viva: Node3D = Mercado.new()
	loja_viva.f = f
	loja_viva.caixa = caixa + Vector3(f * 1.0, 0, 0)
	loja.add_child(loja_viva)
	_retirada(g, loja, Vector3(f * 4.4, 0, -4.0), f, "mercado")
	var lampada := OmniLight3D.new()
	lampada.position = Vector3(0, 3.4, 0)
	lampada.omni_range = 11.0
	lampada.light_energy = 1.1
	lampada.distance_fade_enabled = true
	lampada.distance_fade_begin = 35.0
	loja.add_child(lampada)
	_area_interna(loja, Vector3(10.5, 3.6, 17.5))


func _camera_no_bar(corpo: Node3D, entrou: bool) -> void:
	if not corpo.is_in_group("jogador"):
		return
	var braco := corpo.get_node_or_null("SpringArm3D") as SpringArm3D
	if braco == null:
		return
	if entrou:
		if not braco.has_meta("comprimento"):
			braco.set_meta("comprimento", braco.spring_length)
		braco.spring_length = 1.6
	elif braco.has_meta("comprimento"):
		braco.spring_length = braco.get_meta("comprimento")


func _angulo(g: Node3D, z: float) -> float:
	return atan2(g._x_estrada(z + 0.5) - g._x_estrada(z - 0.5), 1.0)


func _bloco(_g: Node3D, pai: Node3D, mat: Material, pos: Vector3, tam: Vector3) -> void:
	if not _lote.has(mat):
		var vazio: Array[Transform3D] = []
		_lote[mat] = vazio
	_lote[mat].append(pai.transform * Transform3D(Basis.from_scale(tam), pos))


func _calcadas(g: Node3D, chunk: Node3D, z_base: float) -> void:
	var n: int = posmod(roundi(z_base / g.TAMANHO_CHUNK) - PRIMEIRA, PERIODO)
	var cruza: bool = nova and Ruas.tem_cruzamento(n)
	for i: int in range(4):
		var z: float = z_base + 5.0 + i * 10.0
		var comp: float = 10.0
		if cruza and (i == 1 or i == 2):  # abre a calcada na boca da travessa
			comp = 6.0
			z += -2.0 if i == 1 else 2.0
		var a: float = _angulo(g, z)
		for lado: float in [-1.0, 1.0]:
			var no := Node3D.new()
			no.position = Vector3(g._x_estrada(z), 0.0, z) + Vector3(cos(a), 0.0, -sin(a)) * lado * 6.9
			no.rotation.y = a
			chunk.add_child(no)
			_bloco(g, no, _calcada, Vector3(0, 0.05, 0), Vector3(3.0, 0.1, comp / cos(a)))
			# poste de luz (sai da frente da porta do mercado e das travessas)
			if i == 1 and lado > 0.0 and not cruza and not (nova and n == CHUNK_MERCADO):
				_bloco(g, no, _escuro, Vector3(1.2, 3.0, 0), Vector3(0.2, 6.0, 0.2))


func _predio(g: Node3D, chunk: Node3D, z: float, lado: float, i: int) -> void:
	var a: float = _angulo(g, z)
	var sorte: int = absi(int(z) * 7 + int(lado) * 3 + i)
	var corpo := StaticBody3D.new()
	corpo.position = Vector3(g._x_estrada(z), 0.0, z) + Vector3(cos(a), 0.0, -sin(a)) * lado * 12.0
	corpo.rotation.y = a
	chunk.add_child(corpo)
	var altura: float = 3.2 if sorte % 4 != 0 else 6.0  # alguns sobrados
	var forma := BoxShape3D.new()
	forma.size = Vector3(6.0, altura, 8.0)
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.position.y = altura * 0.5
	corpo.add_child(colisao)
	var frente: float = -lado * 3.0
	_bloco(g, corpo, _paredes[sorte % _paredes.size()], Vector3(0, altura * 0.5, 0), Vector3(6.0, altura, 8.0))
	_bloco(g, corpo, _telha, Vector3(0, altura + 0.2, 0), Vector3(6.6, 0.4, 8.6))
	var fora: float = -lado  # sentido da rua
	# rodape, porta com batente e janelas com moldura
	_bloco(g, corpo, _marrom, Vector3(frente + fora * 0.02, 0.35, 0), Vector3(0.08, 0.7, 8.02))
	_bloco(g, corpo, _branco, Vector3(frente + fora * 0.05, 1.17, -1.5), Vector3(0.08, 2.34, 1.64))
	_bloco(g, corpo, _madeira, Vector3(frente + fora * 0.08, 1.1, -1.5), Vector3(0.08, 2.2, 1.4))
	_janela(g, corpo, Vector3(frente, 1.5, 1.8), fora, 2.2)
	if altura > 4.0:  # sobrado: janelas em cima e sacada
		for zj: float in [-2.0, 2.0]:
			_janela(g, corpo, Vector3(frente, 4.6, zj), fora, 1.5)
		_bloco(g, corpo, _branco, Vector3(frente + fora * 0.4, 3.75, 0), Vector3(0.8, 0.12, 6.0))
	if sorte % 3 == 0:
		return  # casa sem comercio
	_bloco(g, corpo, _telha, Vector3(frente + fora * 0.5, 2.45, 0), Vector3(1.0, 0.1, 7.6))  # toldo
	var k: int = roundi(z / 10.0) * 2 + (1 if lado > 0.0 else 0)
	_bloco(g, corpo, _branco, Vector3(frente + fora * 0.06, 3.05, 0), Vector3(0.08, 0.95, 6.5))
	_bloco(g, corpo, _placas[posmod(k, _placas.size())], Vector3(frente + fora * 0.09, 3.05, 0), Vector3(0.08, 0.82, 6.35))
	var placa := _letreiro(corpo, LOJAS[posmod(k, LOJAS.size())], Vector3(frente + fora * 0.19, 3.05, 0), 6.0, 0.006, 90.0)
	placa.rotation.y = fora * PI * 0.5


func _janela(g: Node3D, pai: Node3D, pos: Vector3, fora: float, largura: float) -> void:
	_bloco(g, pai, _branco, pos + Vector3(fora * 0.05, 0, 0), Vector3(0.08, 1.34, largura + 0.16))
	_bloco(g, pai, _escuro, pos + Vector3(fora * 0.08, 0, 0), Vector3(0.08, 1.18, largura))
	_bloco(g, pai, _branco, pos + Vector3(fora * 0.12, 0, 0), Vector3(0.04, 1.18, 0.07))
	_bloco(g, pai, _branco, pos + Vector3(fora * 0.12, 0, 0), Vector3(0.04, 0.07, largura))
