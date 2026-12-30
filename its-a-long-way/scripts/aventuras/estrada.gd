extends "res://scripts/aventuras/modulo.gd"
## Pedagio, blitz e bichos na pista.

const Colisao = preload("res://scripts/colisao.gd")
const PEDAGIO_CADA: float = 5000.0
const PEDAGIO_1: float = 1200.0
const PEDAGIO: int = 5
const BLITZ_CADA: float = 3700.0
const BLITZ_1: float = 2300.0
const MULTA: int = 30
const BICHO_CADA: float = 620.0
const BICHO_1: float = 680.0

var _pedagio: Node3D
var _pedagio_z: float = -1.0
var _blitz: Node3D
var _blitz_z: float = -1.0
var _liberado: bool = false
var _bicho: Node3D
var _bicho_z: float = -1.0
var _bicho_lado: float = -9.0
var _bicho_anda: bool = false
var _bicho_bateu: bool = false
var _antes_z: float = 0.0


## Proxima posicao (a partir de um pouco atras do carro) de algo que repete.
func _proximo(z: float, primeiro: float, cada: float) -> float:
	return primeiro + maxf(ceilf((z - 30.0 - primeiro) / cada), 0.0) * cada


func importar(_dados: Dictionary) -> void:
	_pedagio_z = -1.0
	_blitz_z = -1.0
	_bicho_z = -1.0
	for no: Node in [_pedagio, _blitz, _bicho]:
		if is_instance_valid(no):
			no.queue_free()


func passo(delta: float) -> void:
	var z: float = base.carro.global_position.z
	# so conta como "passou" andando (teleporte de save novo nao multa)
	var andou: bool = z - _antes_z > 0.0 and z - _antes_z < 5.0
	_passo_pedagio(z, andou)
	_passo_blitz(z, andou)
	_soltar_cones()
	_passo_bicho(z, delta)
	_antes_z = z


func _passo_pedagio(z: float, andou: bool) -> void:
	var alvo: float = _proximo(z, PEDAGIO_1, PEDAGIO_CADA)
	if alvo != _pedagio_z:
		if is_instance_valid(_pedagio):
			_pedagio.queue_free()
		_pedagio_z = alvo
		_pedagio = _montar_pedagio(alvo) if not base.na_cidade(alvo) else null
	if _pedagio != null and andou and base.dirigindo() and _antes_z < alvo and z >= alvo:
		var rapido: bool = base.kmh() > 40.0
		var valor: int = PEDAGIO * 3 if rapido else PEDAGIO
		var pagou: bool = base.pagar(valor)
		base.som("copo")
		if rapido:
			base.avisar("Passou correndo no pedágio! Cobrança de R$ %d" % valor)
		else:
			base.avisar("Pedágio: R$ %d. Boa viagem!" % valor if pagou else "Sem dinheiro: o moço deixou passar.")


func _montar_pedagio(z: float) -> Node3D:
	var no := Node3D.new()
	no.position = base.ponto(z)
	no.rotation.y = base.giro_estrada(z)
	add_child(no)
	for x: float in [-6.2, 6.2]:
		base.caixa(no, Color(0.9, 0.9, 0.88), Vector3(x, 2.4, 0), Vector3(0.4, 4.8, 0.4))
	base.caixa(no, Color(0.1, 0.3, 0.7), Vector3(0, 5.0, 0), Vector3(13.4, 0.7, 2.6))
	base.caixa(no, Color(0.85, 0.8, 0.7), Vector3(-7.6, 1.2, 0), Vector3(1.8, 2.4, 2.0))
	base.placa(no, "PEDÁGIO  R$ %d\nreduza a 40" % PEDAGIO, Vector3(0, 6.2, 0))
	base.npc(no, "Vendedor", "São cinco reais, amigo.", Vector3(-6.7, 0.1, 0), PI * 0.5)
	base.juntar(no)
	Colisao.solido(no)
	return no


func _passo_blitz(z: float, andou: bool) -> void:
	var alvo: float = _proximo(z, BLITZ_1, BLITZ_CADA)
	if alvo != _blitz_z:
		if is_instance_valid(_blitz):
			_blitz.queue_free()
		_blitz_z = alvo
		_liberado = false
		_blitz = _montar_blitz(alvo) if not base.na_cidade(alvo) else null
	if _blitz != null and andou and base.dirigindo() and not _liberado and _antes_z < alvo + 6.0 and z >= alvo + 6.0:
		_liberado = true
		base.pagar(MULTA)
		base.avisar("Furou a blitz! Multa de R$ %d" % MULTA)


func _montar_blitz(z: float) -> Node3D:
	var no := Node3D.new()
	no.position = base.ponto(z)
	no.rotation.y = base.giro_estrada(z)
	add_child(no)
	for i: int in range(5):
		no.add_child(_cone(Vector3(-5.2 + i * 0.3, 0.4, -8.0 + i * 2.0)))
	base.placa(no, "BLITZ\npare no policial", Vector3(-7.4, 2.8, -10.0), Color(1.0, 0.4, 0.3))
	base.npc(no, "Policial", "Boa tarde. Documento do veículo.", Vector3(-5.9, 0.1, 0), PI * 0.5)
	base.juntar(no)
	return no


func _soltar_cones() -> void:
	if not is_instance_valid(_blitz):
		return
	var eu: Vector3 = base.eu()
	for filho: Node in _blitz.get_children():
		var cone := filho as RigidBody3D
		if cone != null and cone.freeze and cone.global_position.distance_to(eu) < 30.0:
			cone.freeze = false


## Cone solto: o carro e o jogador passam por cima e ele sai voando. Fica na
## camada 2, que ninguem mais enxerga, por isso nao trava o carro.
func _cone(pos: Vector3) -> RigidBody3D:
	var corpo := RigidBody3D.new()
	corpo.position = pos
	corpo.mass = 2.0
	corpo.collision_layer = 2
	corpo.collision_mask = 3
	# parado ate alguem chegar perto: longe o chao ainda nem foi criado
	corpo.freeze = true
	var malha := CylinderMesh.new()
	malha.top_radius = 0.04
	malha.bottom_radius = 0.22
	malha.height = 0.7
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.material_override = base.tinta(Color(1.0, 0.45, 0.05))
	peca.visibility_range_end = 120.0
	corpo.add_child(peca)
	var forma := CylinderShape3D.new()
	forma.radius = 0.18
	forma.height = 0.7
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	corpo.add_child(colisao)
	return corpo


func oferta() -> Dictionary:
	if _blitz != null and is_instance_valid(_blitz) and not _liberado and base.dirigindo() and base.parado() \
			and absf(base.carro.global_position.z - _blitz_z) < 10.0:
		return {"texto": "mostrar o documento", "acao": _mostrar_documento}
	return {}


func _mostrar_documento() -> void:
	_liberado = true
	base.som("copo")
	base.avisar("\"Tudo em ordem. Pode seguir, e vá devagar.\"")


# ---------------- Bichos na pista ----------------

func _passo_bicho(z: float, delta: float) -> void:
	var alvo: float = _proximo(z, BICHO_1, BICHO_CADA)
	if alvo != _bicho_z:
		if is_instance_valid(_bicho):
			_bicho.queue_free()
		_bicho_z = alvo
		_bicho_lado = -9.0
		_bicho_anda = false
		_bicho_bateu = false
		_bicho = _montar_bicho(int(alvo / BICHO_CADA) % 2 == 0) if not base.na_cidade(alvo) else null
	if _bicho == null:
		return
	var distancia: float = alvo - z
	if distancia < 55.0:
		_bicho_anda = true
	var buzina: bool = base.dirigindo() and Input.is_physical_key_pressed(KEY_F) and distancia < 45.0
	if _bicho_anda and _bicho_lado < 9.0:
		_bicho_lado += delta * (5.0 if buzina or _bicho_bateu else 1.4)
	_bicho.position = base.ponto(alvo, _bicho_lado)
	_bicho.rotation.y = PI * 0.5 + base.giro_estrada(alvo)
	var ate: Vector3 = _bicho.position - base.carro.global_position
	ate.y = 0.0
	if not _bicho_bateu and base.dirigindo() and ate.length() < 2.0 and base.kmh() > 8.0:
		_bicho_bateu = true
		var para_tras: Vector3 = -base.carro.velocity * 0.7
		base.carro.call("empurrar", para_tras, ate)
		base.som("cacapa")
		base.avisar("Cuidado com o bicho! Buzine (F) para ele sair.")
		get_tree().call_group("carga", "sacudir", 35.0)


## Jegue ou vaca feitos de caixas. A frente e +Z.
func _montar_bicho(jegue: bool) -> Node3D:
	var no := Node3D.new()
	add_child(no)
	var cor: Color = Color(0.45, 0.43, 0.42) if jegue else Color(0.93, 0.92, 0.88)
	var escuro := Color(0.1, 0.08, 0.07)
	var k: float = 1.0 if jegue else 1.25
	base.caixa(no, cor, Vector3(0, 1.0 * k, 0), Vector3(0.6, 0.6, 1.4) * k)
	base.caixa(no, cor, Vector3(0, 1.45 * k, 0.85 * k), Vector3(0.36, 0.45, 0.6) * k)
	for x: float in [-0.2, 0.2]:
		for pz: float in [-0.55, 0.55]:
			base.caixa(no, cor.darkened(0.25), Vector3(x, 0.35, pz) * k, Vector3(0.15, 0.7, 0.15) * k)
		if jegue:
			base.caixa(no, escuro, Vector3(x * 0.7, 1.9, 0.75), Vector3(0.09, 0.4, 0.06))
		else:
			base.caixa(no, Color(0.9, 0.85, 0.65), Vector3(x * 1.3, 1.75, 0.8) * k, Vector3(0.22, 0.08, 0.08))
	if not jegue:  # manchas
		base.caixa(no, escuro, Vector3(0.0, 1.12, -0.2) * k, Vector3(0.62, 0.3, 0.5) * k)
	base.caixa(no, escuro, Vector3(0, 0.95 * k, -0.74 * k), Vector3(0.08, 0.6, 0.08))
	base.juntar(no)
	base.corpo_movel(no, Vector3(0.7, 1.2, 1.6))
	return no
