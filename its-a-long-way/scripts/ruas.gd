extends RefCounted
## Cidade em "++": a avenida principal cruzada por duas travessas compridas.
## lado -1/1 = braco da travessa; face -1/1 = calcada antes/depois. "c" e o cidade.gd.

const CRUZAMENTOS: Array[int] = [3, 6]   # chunks (0 a 9) que tem travessa
const COMPRIMENTO: float = 66.0          # cada braco, a partir do meio da avenida
const LOTES: Array[float] = [23.0, 32.0, 41.0, 50.0, 59.0]
const PORTA: float = 5.0                 # calcada onde se entrega
const NOMES: Array[String] = ["Rua das Mangueiras", "Rua do Cajueiro"]


static func tem_cruzamento(n: int) -> bool:
	return n in CRUZAMENTOS


## Os lotes ocupados pela praca (igreja num cruzamento, coreto no outro).
static func tem_praca(n: int, lado: int, face: int, lat: float) -> bool:
	var lado_praca: int = -1 if n == CRUZAMENTOS[0] else 1
	return lado == lado_praca and face > 0 and lat < 34.0


## Ponto a "lat" metros para o lado da avenida e "dz" metros ao longo dela.
static func ponto(g: Node3D, z: float, lado: int, lat: float, dz: float = 0.0) -> Vector3:
	var a: float = atan2(g._x_estrada(z + 0.5) - g._x_estrada(z - 0.5), 1.0)
	return Vector3(g._x_estrada(z), 0.0, z) + Vector3(cos(a), 0.0, -sin(a)) * lado * lat + Vector3(sin(a), 0.0, cos(a)) * dz


static func _no(c: RefCounted, g: Node3D, chunk: Node3D, z: float, lado: int, lat: float, dz: float, giro: float = 0.0) -> Node3D:
	var no := Node3D.new()
	no.position = ponto(g, z, lado, lat, dz)
	no.rotation.y = c._angulo(g, z) + giro
	chunk.add_child(no)
	return no


## Peca inclinada (o _bloco da cidade so faz pecas retas).
static func _girado(c: RefCounted, pai: Node3D, mat: Material, pos: Vector3, tam: Vector3, giro: Basis) -> void:
	if not c._lote.has(mat):
		var vazio: Array[Transform3D] = []
		c._lote[mat] = vazio
	c._lote[mat].append(pai.transform * Transform3D(giro * Basis.from_scale(tam), pos))


static func construir(c: RefCounted, g: Node3D, chunk: Node3D, z_base: float, n: int) -> void:
	if not tem_cruzamento(n):
		return
	var z: float = z_base + 20.0
	var rua: int = CRUZAMENTOS.find(n)
	for lado: int in [-1, 1]:
		_braco(c, g, chunk, z, lado)
		for face: int in [-1, 1]:
			for k: int in range(LOTES.size()):
				if not tem_praca(n, lado, face, LOTES[k]):
					_casa(c, g, chunk, z, lado, face, LOTES[k], numero(lado, face, k))
		for lat: float in [27.5, 45.5]:
			_bandeirinhas(c, _no(c, g, chunk, z, lado, lat, 0.0, PI * 0.5), 5.6, 4.8)
	_praca(c, g, chunk, z, -1 if rua == 0 else 1)


static func numero(lado: int, face: int, k: int) -> int:
	return (10 if lado > 0 else 0) + k * 2 + (2 if face > 0 else 1)


## Um braco da travessa: asfalto ligado na avenida, calcadas e faixas.
static func _braco(c: RefCounted, g: Node3D, chunk: Node3D, z: float, lado: int) -> void:
	var inicio: float = 4.6  # encosta no asfalto da avenida
	var no: Node3D = _no(c, g, chunk, z, lado, (inicio + COMPRIMENTO) * 0.5, 0.0)
	var comp: float = COMPRIMENTO - inicio
	c._bloco(g, no, c._asfalto, Vector3(0, 0.02, 0), Vector3(comp, 0.04, 8.0))
	var calcada: Node3D = _no(c, g, chunk, z, lado, (8.4 + COMPRIMENTO) * 0.5, 0.0)
	for s: float in [-1.0, 1.0]:
		c._bloco(g, calcada, c._calcada, Vector3(0, 0.05, s * 5.0), Vector3(COMPRIMENTO - 8.4, 0.1, 2.0))
		c._bloco(g, calcada, c._branco, Vector3(0, 0.08, s * 4.07), Vector3(COMPRIMENTO - 8.4, 0.14, 0.14))  # meio-fio
	for k: int in range(9):  # faixa amarela
		c._bloco(g, _no(c, g, chunk, z, lado, 14.0 + k * 6.0, 0.0), c._amarelo, Vector3(0, 0.045, 0), Vector3(2.6, 0.012, 0.14))
	var faixa: Node3D = _no(c, g, chunk, z, lado, 7.0, 0.0)
	for k: int in range(7):  # faixa de pedestre na boca da rua
		c._bloco(g, faixa, c._branco, Vector3(0, 0.05, -3.3 + k * 1.1), Vector3(2.0, 0.012, 0.55))


static func _casa(c: RefCounted, g: Node3D, chunk: Node3D, z: float, lado: int, face: int, lat: float, num: int) -> void:
	var no: Node3D = _no(c, g, chunk, z, lado, lat, face * 10.0, face * PI * 0.5)  # frente para a rua
	var f: float = 1.0
	var sorte: int = absi(int(z) * 5 + lado * 2 + num)
	var parede: Material = c._paredes[sorte % c._paredes.size()]
	var detalhe: Material = c._placas[(sorte + 2) % c._placas.size()]
	c._solido(g, no, parede, Vector3(0, 1.6, 0), Vector3(6.0, 3.2, 7.4))
	c._bloco(g, no, c._telha, Vector3(0, 3.35, 0), Vector3(6.6, 0.3, 8.0))
	c._bloco(g, no, c._telha, Vector3(0, 3.65, 0), Vector3(4.2, 0.3, 8.0))
	c._bloco(g, no, c._telha, Vector3(0, 3.95, 0), Vector3(1.8, 0.3, 8.0))
	c._bloco(g, no, detalhe, Vector3(f * 3.02, 0.4, 0), Vector3(0.08, 0.8, 7.42))  # barrado
	c._bloco(g, no, c._branco, Vector3(f * 3.04, 1.17, -1.8), Vector3(0.08, 2.34, 1.5))
	c._bloco(g, no, detalhe, Vector3(f * 3.08, 1.1, -1.8), Vector3(0.08, 2.2, 1.26))
	c._janela(g, no, Vector3(f * 3.0, 1.6, 1.5), f, 2.0)
	for s: float in [-1.0, 1.0]:  # folhas da janela abertas
		c._bloco(g, no, detalhe, Vector3(f * 3.1, 1.6, 1.5 + s * 1.3), Vector3(0.08, 1.2, 0.44))
	if sorte % 2 == 0:  # caixa d'agua azul no telhado
		c._bloco(g, no, c._azul, Vector3(0, 4.55, 2.2), Vector3(1.3, 0.9, 1.3))
		c._bloco(g, no, c._azul, Vector3(0, 5.05, 2.2), Vector3(1.5, 0.12, 1.5))
	for k: int in range(2):  # vasos de planta
		c._bloco(g, no, c._marrom, Vector3(f * 3.4, 0.25, 2.9 - k * 3.6), Vector3(0.4, 0.4, 0.4))
		c._bloco(g, no, c._folha, Vector3(f * 3.4, 0.7, 2.9 - k * 3.6), Vector3(0.55, 0.55, 0.55))
	var placa: Label3D = c._letreiro(no, str(num), Vector3(f * 3.12, 2.75, -1.8), 1.0, 0.006, 45.0)
	placa.rotation.y = f * PI * 0.5
	if num % 5 == 0:
		_orelhao(c, g, _no(c, g, chunk, z, lado, lat + 3.0, face * 5.4))
	elif num % 5 == 2:
		_barraca(c, g, _no(c, g, chunk, z, lado, lat + 3.0, face * 5.6, PI * 0.5), sorte)


static func _orelhao(c: RefCounted, g: Node3D, no: Node3D) -> void:
	c._bloco(g, no, c._ferro, Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12))
	c._bloco(g, no, c._laranja, Vector3(0, 2.1, 0), Vector3(0.95, 0.6, 0.95))
	c._bloco(g, no, c._laranja, Vector3(0, 2.5, 0), Vector3(0.65, 0.22, 0.65))
	c._bloco(g, no, c._escuro, Vector3(0, 1.85, 0), Vector3(0.6, 0.12, 0.98))


static func _barraca(c: RefCounted, g: Node3D, no: Node3D, sorte: int) -> void:
	c._solido(g, no, c._madeira, Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 1.8))
	for s: float in [-1.0, 1.0]:
		c._bloco(g, no, c._ferro, Vector3(0, 1.5, s * 0.85), Vector3(0.07, 1.1, 0.07))
	for k: int in range(6):  # toldo listrado
		var mat: Material = c._branco if k % 2 == 0 else c._placas[1]
		c._bloco(g, no, mat, Vector3(0, 2.1, -0.85 + k * 0.34), Vector3(1.5, 0.08, 0.34))
	for k: int in range(8):  # frutas
		var fruta: Material = [c._laranja, c._amarelo, c._folha][(k + sorte) % 3]
		c._bloco(g, no, fruta, Vector3((k % 2) * 0.35 - 0.18, 1.1, -0.6 + (k / 2) * 0.4), Vector3(0.22, 0.2, 0.22))


## Cordao de bandeirinhas de Sao Joao atravessando a rua.
static func _bandeirinhas(c: RefCounted, no: Node3D, meia: float, altura: float) -> void:
	for s: float in [-1.0, 1.0]:
		_girado(c, no, c._escuro, Vector3(s * meia, altura * 0.5, 0), Vector3(0.12, altura, 0.12), Basis.IDENTITY)
	_girado(c, no, c._escuro, Vector3(0, altura - 0.05, 0), Vector3(meia * 2.0, 0.03, 0.03), Basis.IDENTITY)
	var total: int = int(meia * 2.0 / 0.55)
	var cores: Array = [c._placas[1], c._amarelo, c._azul, c._folha, c._laranja, c._placas[4]]
	for i: int in range(total):
		var x: float = -meia + (i + 0.5) * (meia * 2.0 / total)
		_girado(c, no, cores[i % cores.size()], Vector3(x, altura - 0.25, 0), Vector3(0.26, 0.26, 0.02), Basis(Vector3.BACK, PI * 0.25))


static func _coqueiro(c: RefCounted, g: Node3D, no: Node3D, pos: Vector3) -> void:
	for i: int in range(6):
		c._bloco(g, no, c._madeira, pos + Vector3(i * 0.05, 0.45 + i * 0.85, 0), Vector3(0.34 - i * 0.02, 0.9, 0.34 - i * 0.02))
	var topo: Vector3 = pos + Vector3(0.3, 5.4, 0)
	for i: int in range(7):
		var giro := Basis(Vector3.UP, TAU * i / 7.0) * Basis(Vector3.BACK, -0.35)
		_girado(c, no, c._folha, topo + giro * Vector3(1.1, 0, 0), Vector3(2.3, 0.08, 0.5), giro)
	c._bloco(g, no, c._marrom, topo + Vector3(0, -0.3, 0), Vector3(0.5, 0.4, 0.5))


## Praca na esquina, de frente para a travessa.
static func _praca(c: RefCounted, g: Node3D, chunk: Node3D, z: float, lado: int) -> void:
	var no: Node3D = _no(c, g, chunk, z, lado, 27.0, 16.0, PI * 0.5)  # +x local aponta para a rua
	var f: float = 1.0
	c._bloco(g, no, c._calcada, Vector3(0, 0.04, 0), Vector3(20.0, 0.08, 17.0))
	for s: float in [-1.0, 1.0]:
		_coqueiro(c, g, no, Vector3(8.0, 0, s * 7.0))
		_coqueiro(c, g, no, Vector3(-8.0, 0, s * 7.0))
		c._solido(g, no, c._placas[2], Vector3(8.5, 0.45, s * 4.0), Vector3(0.6, 0.12, 2.2))  # banco
		c._bloco(g, no, c._placas[2], Vector3(8.15, 0.85, s * 4.0), Vector3(0.1, 0.5, 2.2))
	if lado < 0:
		_igreja(c, g, no, f)
	else:
		_coreto(c, g, no)


static func _igreja(c: RefCounted, g: Node3D, no: Node3D, f: float) -> void:
	var x: float = -f * 2.0
	c._solido(g, no, c._branco, Vector3(x, 2.8, 0), Vector3(8.0, 5.6, 9.0))
	c._bloco(g, no, c._telha, Vector3(x, 5.8, 0), Vector3(8.6, 0.4, 9.4))
	c._bloco(g, no, c._telha, Vector3(x, 6.2, 0), Vector3(8.6, 0.4, 5.6))
	c._bloco(g, no, c._telha, Vector3(x, 6.6, 0), Vector3(8.6, 0.4, 2.0))
	var frente: float = x + f * 4.0
	c._solido(g, no, c._branco, Vector3(frente, 4.2, 0), Vector3(1.6, 8.4, 3.2))  # torre
	c._bloco(g, no, c._azul, Vector3(frente, 8.6, 0), Vector3(1.9, 0.4, 3.5))
	c._bloco(g, no, c._azul, Vector3(frente, 9.1, 0), Vector3(1.0, 0.6, 1.8))
	c._bloco(g, no, c._escuro, Vector3(frente, 10.2, 0), Vector3(0.14, 1.6, 0.14))  # cruz
	c._bloco(g, no, c._escuro, Vector3(frente, 10.4, 0), Vector3(0.14, 0.14, 0.8))
	c._bloco(g, no, c._madeira, Vector3(frente + f * 0.82, 1.4, 0), Vector3(0.08, 2.8, 1.7))
	c._bloco(g, no, c._azul, Vector3(frente + f * 0.82, 6.4, 0), Vector3(0.08, 1.2, 0.9))
	for s: float in [-1.0, 1.0]:
		c._bloco(g, no, c._azul, Vector3(x + f * 4.02, 2.4, s * 3.0), Vector3(0.08, 1.8, 0.9))
	var nome: Label3D = c._letreiro(no, "MATRIZ DE SÃO JOSÉ", Vector3(frente + f * 0.86, 4.0, 0), 3.0, 0.006, 70.0)
	nome.rotation.y = f * PI * 0.5
	nome.modulate = Color(0.1, 0.15, 0.4)
	nome.outline_modulate = Color(1, 1, 1)


static func _coreto(c: RefCounted, g: Node3D, no: Node3D) -> void:
	c._solido(g, no, c._marrom, Vector3(0, 0.25, 0), Vector3(5.0, 0.5, 5.0))
	for x: float in [-2.2, 2.2]:
		for z: float in [-2.2, 2.2]:
			c._bloco(g, no, c._branco, Vector3(x, 2.0, z), Vector3(0.22, 3.0, 0.22))
	for i: int in range(3):
		var lado: float = 6.0 - i * 1.8
		c._bloco(g, no, c._placas[1], Vector3(0, 3.65 + i * 0.35, 0), Vector3(lado, 0.35, lado))
