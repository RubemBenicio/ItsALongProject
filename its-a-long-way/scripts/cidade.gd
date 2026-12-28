extends RefCounted
## Cidade brasileira: CHUNKS_CIDADE chunks a cada PERIODO chunks.

const PERIODO: int = 90
const CHUNKS_CIDADE: int = 10
const PRIMEIRA: int = 5  # chunk da primeira cidade (baixo para testar logo)
const LOJAS: Array[String] = [
	"MERCADINHO DO SEU ZÉ", "PADARIA PÃO QUENTE", "BORRACHARIA DO TONHO",
	"BAR DA DONA MARIA", "FARMÁCIA POPULAR", "AÇOUGUE BOI BOM",
	"LANCHONETE DA TIA NEIDE", "SALÃO DA CIDA", "LOTÉRICA SORTE GRANDE",
	"AÇAÍ DO BETO", "OFICINA DO CHICO", "ARMARINHO SÃO JOSÉ",
]
const CORES: Array[Color] = [
	Color(0.95, 0.75, 0.25), Color(0.30, 0.65, 0.80), Color(0.90, 0.45, 0.40),
	Color(0.55, 0.80, 0.50), Color(0.93, 0.90, 0.82), Color(0.75, 0.55, 0.80),
]

var _paredes: Array[StandardMaterial3D] = []
var _telha: StandardMaterial3D
var _calcada: StandardMaterial3D
var _escuro: StandardMaterial3D
## material -> pecas do chunk em construcao (viram 1 desenho por material).
var _lote: Dictionary = {}


func eh_cidade(indice: int) -> bool:
	return indice >= PRIMEIRA and posmod(indice - PRIMEIRA, PERIODO) < CHUNKS_CIDADE


func preparar(g: Node3D) -> void:
	var arquivos: Array[String] = g._listar(g.PASTA_TEXTURAS, ["png", "jpg", "jpeg", "webp"])
	for cor: Color in CORES:
		var m: StandardMaterial3D = g._criar_material(cor)
		g._texturizar(m, arquivos, "paintedplaster", 0.3, cor)
		_paredes.append(m)
	_telha = g._criar_material(Color(0.65, 0.28, 0.18))
	g._texturizar(_telha, arquivos, "roofingtiles", 0.4, Color.WHITE)
	_calcada = g._criar_material(Color(0.60, 0.58, 0.55))
	g._texturizar(_calcada, arquivos, "pavingstones", 0.5, Color.WHITE)
	_escuro = g._criar_material(Color(0.16, 0.12, 0.10))


func etapas(g: Node3D, chunk: Node3D, z_base: float) -> Array[Callable]:
	return [_construir.bind(g, chunk, z_base)]


func _construir(g: Node3D, chunk: Node3D, z_base: float) -> void:
	_lote.clear()
	_calcadas(g, chunk, z_base)
	for i: int in range(4):
		for lado: float in [-1.0, 1.0]:
			_predio(g, chunk, z_base + 5.0 + i * 10.0, lado, i)
	var z_meio: float = z_base + 20.0
	var centro := Vector3(g._x_estrada(z_meio), 0.0, z_meio)
	for mat: Material in _lote:
		g._criar_multimesh(chunk, "CidadeMM", g._mesh_caixa, mat, _lote[mat], centro, 130.0)
	_lote.clear()


func _angulo(g: Node3D, z: float) -> float:
	return atan2(g._x_estrada(z + 0.5) - g._x_estrada(z - 0.5), 1.0)


func _bloco(_g: Node3D, pai: Node3D, mat: Material, pos: Vector3, tam: Vector3) -> void:
	if not _lote.has(mat):
		var vazio: Array[Transform3D] = []
		_lote[mat] = vazio
	_lote[mat].append(pai.transform * Transform3D(Basis.from_scale(tam), pos))


func _calcadas(g: Node3D, chunk: Node3D, z_base: float) -> void:
	for i: int in range(4):
		var z: float = z_base + 5.0 + i * 10.0
		var a: float = _angulo(g, z)
		for lado: float in [-1.0, 1.0]:
			var no := Node3D.new()
			no.position = Vector3(g._x_estrada(z), 0.0, z) + Vector3(cos(a), 0.0, -sin(a)) * lado * 6.9
			no.rotation.y = a
			chunk.add_child(no)
			_bloco(g, no, _calcada, Vector3(0, 0.05, 0), Vector3(3.0, 0.1, 10.0 / cos(a)))
			if i == 1 and lado > 0.0:  # poste de luz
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
	_bloco(g, corpo, _escuro, Vector3(frente, 1.1, -1.5), Vector3(0.1, 2.2, 1.4))  # porta
	_bloco(g, corpo, _escuro, Vector3(frente, 1.5, 1.8), Vector3(0.1, 1.2, 2.2))  # janela
	if sorte % 3 == 0:
		return  # casa sem comercio
	_bloco(g, corpo, _telha, Vector3(frente - lado * 0.5, 2.45, 0), Vector3(1.0, 0.1, 7.6))  # toldo
	var placa := Label3D.new()
	placa.text = LOJAS[sorte % LOJAS.size()]
	placa.font_size = 96
	placa.pixel_size = 0.005
	placa.outline_size = 24
	placa.position = Vector3(frente - lado * 0.08, 2.9, 0)
	placa.rotation.y = -lado * PI * 0.5
	placa.visibility_range_end = 80.0
	corpo.add_child(placa)
