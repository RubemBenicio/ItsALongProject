extends Node
## Montanhas em 4 camadas (paralaxe real, sem colisao) e paredes invisiveis
## que acompanham a curva da estrada.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, e anexe este script.

const PERIODO: float = 800.0          # o desenho das serras se repete a cada 800 m
const COMPRIMENTO: float = 1600.0     # alcance para frente e para tras
const PASSO_MALHA: float = 10.0
const LIMITE_PAREDE: float = 60.0     # distancia da parede ate o meio da estrada
const PASSO_PAREDE: float = 8.0
const SEGMENTOS_PAREDE: int = 30      # para cada lado do carro e do jogador
const DIRECAO_DA_LUZ: Vector3 = Vector3(0.26, 0.20, -0.94)

# [inicio em x, profundidade, altura, cor do pe, cor do topo, neve]
const CAMADAS: Array = [
	[150.0, 70.0, 34.0, Color(0.17, 0.08, 0.15), Color(0.34, 0.14, 0.23), false],
	[240.0, 90.0, 68.0, Color(0.42, 0.18, 0.28), Color(0.45, 0.20, 0.37), false],
	[370.0, 120.0, 118.0, Color(0.74, 0.34, 0.36), Color(0.56, 0.30, 0.50), true],
	[540.0, 160.0, 185.0, Color(0.96, 0.52, 0.34), Color(0.68, 0.42, 0.60), true],
]

var _raiz_montanhas: Node3D
var _gerador: Node
var _paredes: Dictionary = {}
var _forma_parede: BoxShape3D
var _relogio: float = 0.0


func _ready() -> void:
	for no: Node in get_parent().get_children():
		if no.has_method("_x_estrada"):
			_gerador = no
	_forma_parede = BoxShape3D.new()
	_forma_parede.size = Vector3(1.5, 14.0, PASSO_PAREDE * 1.5)
	_criar_montanhas()
	_atualizar_paredes()


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		# Salta um periodo inteiro por vez: o salto e invisivel e as
		# montanhas continuam paradas no mundo, gerando paralaxe de verdade.
		_raiz_montanhas.position.z = snappedf(camera.global_position.z, PERIODO)
	_relogio += delta
	if _relogio >= 0.25:
		_relogio = 0.0
		_atualizar_paredes()


# ---------------- Montanhas ----------------

func _criar_montanhas() -> void:
	_raiz_montanhas = Node3D.new()
	add_child(_raiz_montanhas)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_fog = true  # a distancia ja esta pintada nas cores

	for camada: int in range(CAMADAS.size()):
		for lado: float in [-1.0, 1.0]:
			var instancia := MeshInstance3D.new()
			instancia.mesh = _malha_serra(camada, lado)
			instancia.material_override = material
			instancia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_raiz_montanhas.add_child(instancia)


## Altura de 0 a 1 ao longo de z, com picos pontudos e repeticao perfeita.
func _perfil(z: float, fase: float) -> float:
	var u: float = fposmod(z, PERIODO) / PERIODO
	var h: float = 0.0
	h += 0.50 * (1.0 - absf(sin(PI * 3.0 * u + fase)))
	h += 0.27 * (1.0 - absf(sin(PI * 7.0 * u + fase * 2.3)))
	h += 0.15 * (1.0 - absf(sin(PI * 17.0 * u + fase * 3.7)))
	h += 0.08 * (1.0 - absf(sin(PI * 41.0 * u + fase * 5.1)))
	return 0.18 + 0.82 * pow(h, 1.4)


## Secao da serra: pe, encosta baixa, encosta alta e crista.
func _ponto(camada: int, lado: float, fileira: int, z: float) -> Vector3:
	var dados: Array = CAMADAS[camada]
	var inicio: float = dados[0]
	var profundidade: float = dados[1]
	var altura: float = dados[2]
	var fase: float = float(camada) * 1.7 + lado * 0.9
	var avanco: Array[float] = [0.0, 0.34, 0.66, 1.0]
	var subida: Array[float] = [0.0, 0.24, 0.58, 1.0]
	var y: float = altura * subida[fileira] * _perfil(z, fase + float(3 - fileira) * 0.35)
	if fileira == 0:
		y = -1.0
	var recuo: float = 0.0
	if fileira > 0:
		recuo = (_perfil(z, fase + float(fileira) * 2.1) - 0.5) * profundidade * 0.28
	return Vector3(lado * (inicio + profundidade * avanco[fileira] + recuo), y, z)


func _cor(camada: int, ponto: Vector3) -> Color:
	var dados: Array = CAMADAS[camada]
	var altura: float = dados[2]
	var cor_pe: Color = dados[3]
	var cor_topo: Color = dados[4]
	var tem_neve: bool = dados[5]
	var t: float = clampf(ponto.y / altura, 0.0, 1.0)
	var cor: Color = cor_pe.lerp(cor_topo, smoothstep(0.0, 0.7, t))
	if tem_neve:
		cor = cor.lerp(Color(1.0, 0.76, 0.66), smoothstep(0.55, 0.74, t))
	return cor


## Triangulo com sombreamento falso: faces voltadas para o sol ficam laranja.
func _triangulo(ferramenta: SurfaceTool, camada: int, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal: Vector3 = (b - a).cross(c - a).normalized()
	if normal.y < 0.0:
		normal = -normal
	var luz: float = normal.dot(DIRECAO_DA_LUZ.normalized())
	var forca: float = 1.0 - float(camada) * 0.18
	for p: Vector3 in [a, b, c]:
		var cor: Color = _cor(camada, p)
		if luz > 0.0:
			cor = cor.lerp(Color(1.0, 0.50, 0.20), luz * 0.55 * forca)
		else:
			cor = cor.darkened(-luz * 0.30 * forca)
		ferramenta.set_color(cor)
		ferramenta.add_vertex(p)


func _quadrado(ferramenta: SurfaceTool, camada: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangulo(ferramenta, camada, a, b, c)
	_triangulo(ferramenta, camada, b, d, c)


func _malha_serra(camada: int, lado: float) -> ArrayMesh:
	var ferramenta := SurfaceTool.new()
	ferramenta.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quantidade: int = int(COMPRIMENTO * 2.0 / PASSO_MALHA)
	for i: int in range(quantidade):
		var z0: float = -COMPRIMENTO + float(i) * PASSO_MALHA
		var z1: float = z0 + PASSO_MALHA
		for fileira: int in range(3):
			_quadrado(ferramenta, camada,
				_ponto(camada, lado, fileira, z0), _ponto(camada, lado, fileira, z1),
				_ponto(camada, lado, fileira + 1, z0), _ponto(camada, lado, fileira + 1, z1))
	if camada == 0:
		# Planicie escura que cobre o vao depois do fim do chao.
		_quadrado(ferramenta, camada,
			Vector3(lado * 148.0, -1.2, -COMPRIMENTO), Vector3(lado * 148.0, -1.2, COMPRIMENTO),
			Vector3(lado * 750.0, -1.2, -COMPRIMENTO), Vector3(lado * 750.0, -1.2, COMPRIMENTO))
	return ferramenta.commit()


# ---------------- Paredes invisiveis ----------------

func _x_da_estrada(z: float) -> float:
	if _gerador == null:
		return 0.0
	var x: float = _gerador.call("_x_estrada", z)
	return x


func _atualizar_paredes() -> void:
	var desejadas: Dictionary = {}
	for grupo: String in ["carro", "jogador"]:
		var alvo: Node3D = get_tree().get_first_node_in_group(grupo) as Node3D
		if alvo == null:
			continue
		var centro: int = floori(alvo.global_position.z / PASSO_PAREDE)
		for i: int in range(centro - SEGMENTOS_PAREDE, centro + SEGMENTOS_PAREDE + 1):
			desejadas[i] = true
	for i: int in desejadas:
		if not _paredes.has(i):
			_paredes[i] = _criar_parede(i)
	for i: int in _paredes.keys():
		if not desejadas.has(i):
			var velha: Node = _paredes[i]
			velha.queue_free()
			_paredes.erase(i)


func _criar_parede(indice: int) -> StaticBody3D:
	var z0: float = float(indice) * PASSO_PAREDE
	var x0: float = _x_da_estrada(z0)
	var x1: float = _x_da_estrada(z0 + PASSO_PAREDE)
	var corpo := StaticBody3D.new()
	for lado: float in [-1.0, 1.0]:
		var colisao := CollisionShape3D.new()
		colisao.shape = _forma_parede
		colisao.position = Vector3((x0 + x1) * 0.5 + lado * LIMITE_PAREDE, 6.0, z0 + PASSO_PAREDE * 0.5)
		colisao.rotation.y = atan2(x1 - x0, PASSO_PAREDE)
		corpo.add_child(colisao)
	add_child(corpo)
	return corpo
