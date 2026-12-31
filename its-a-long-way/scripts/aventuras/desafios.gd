extends "res://scripts/aventuras/modulo.gd"
## Desafios de rua, sem tecla nenhuma: e so chegar perto e parar (ou ignorar).
## 1) Passageiro com pressa: entregue antes de o sol se por (cronometro).
## 2) Pneu furou: chegue a borracharia sem bater.
## O combo de direcao limpa multiplica o premio e ainda sobe um degrau (ate x2).

const PRESSA_1: float = 1450.0
const PRESSA_CADA: float = 1700.0
const PREMIO_PNEU: int = 20

var _z_pressa: float = -1.0
var _esperando: Node3D
var _destino: float = -1.0     # > 0 = passageiro a bordo
var _prazo: float = 0.0
var _premio: int = 0
var _feitos: Dictionary = {}
var _marca: MeshInstance3D
var _pneu: bool = false        # desafio do pneu valendo
var _inteiro: bool = true
var _carro_do_pneu: String = ""
var _z_posto: float = -1.0


func _ready() -> void:
	base.viagem.oficina.furou.connect(_furou)
	base.viagem.oficina.consertado.connect(_consertado)


func importar(_dados: Dictionary) -> void:
	_destino = -1.0
	_z_pressa = -1.0
	_pneu = false
	_feitos.clear()
	if is_instance_valid(_esperando):
		_esperando.queue_free()
	if _marca != null:
		_marca.visible = false


func com_passageiro() -> bool:
	return _destino > 0.0


func passo(delta: float) -> void:
	_passo_pressa(delta)
	if _pneu:
		if float(base.carro.get("_espera_batida")) > 0.0:
			_inteiro = false
		# trocou de carro ou pos o estepe: o desafio acaba
		if not base.viagem.oficina.furado or base.carro.get_meta("modelo", "") != _carro_do_pneu:
			_pneu = false


func _passo_pressa(delta: float) -> void:
	var z: float = base.carro.global_position.z
	if _destino > 0.0:
		_prazo -= delta
		if base.dirigindo() and base.parado() and absf(z - _destino) < 18.0:
			_chegar()
		elif _prazo <= -30.0:
			base.avisar("O passageiro desistiu: \"Deixa, vou a pé.\"")
			_encerrar()
		return
	var proximo: float = PRESSA_1 + maxf(ceilf((z - 40.0 - PRESSA_1) / PRESSA_CADA), 0.0) * PRESSA_CADA
	if proximo != _z_pressa:
		_z_pressa = proximo
		if is_instance_valid(_esperando):
			_esperando.queue_free()
		_esperando = null
		# o boneco so e criado uma vez por ponto, e so quando o carro chega la perto
	if _esperando == null and absf(proximo - z) < 200.0 and not _feitos.has(proximo) and not base.na_cidade(proximo):
		_esperando = Node3D.new()
		_esperando.position = base.ponto(proximo, -6.4)
		add_child(_esperando)
		base.npc(_esperando, "Prefeito", "Tô atrasado! Para aí!", Vector3(0, 0.1, 0), PI * 0.5)
		base.placa(_esperando, "COM PRESSA\npare aqui", Vector3(0, 2.8, 0), Color(1.0, 0.45, 0.35), 0.005)
	# parou perto: ele entra sozinho (se o banco estiver livre)
	if _esperando != null and base.dirigindo() and base.parado() and base.modulos[1]._destino <= 0.0 \
			and base.carro.global_position.distance_to(_esperando.position) < 10.0:
		_subir()


func _subir() -> void:
	var distancia: float = randf_range(400.0, 700.0)
	_feitos[_z_pressa] = true
	_destino = base.carro.global_position.z + distancia
	_prazo = distancia / 13.0 + 10.0     # uns 50 km/h de media ja bastam
	_premio = 10 + int(distancia / 40.0)
	_esperando.queue_free()
	_esperando = null
	_mostrar_marca()
	base.som("tabela")
	base.avisar("\"Me leve %d m antes do sol se pôr!\" Pare no facho." % int(distancia))


func _chegar() -> void:
	if _prazo >= 0.0:
		var pago: int = _pagar(_premio)
		base.avisar("\"Na hora!\" + R$ %d e combo de direção limpa." % pago)
	else:
		base.ganhar(_premio / 3)
		base.avisar("\"Atrasou...\" Pagou só uma parte.")
	base.som("copo")
	_encerrar()


func _encerrar() -> void:
	_destino = -1.0
	_marca.visible = false


## Premio com combo: paga multiplicado e sobe um degrau. Devolve o valor pago.
func _pagar(valor: int) -> int:
	var pago: int = roundi(valor * float(base.carro.get_meta("combo", 1.0)))
	base.ganhar(valor)
	if base.viagem.velocimetro != null:
		base.viagem.velocimetro.call("subir_combo", base.carro)
	return pago


func _mostrar_marca() -> void:
	if _marca == null:
		var facho := CylinderMesh.new()
		facho.top_radius = 0.7
		facho.bottom_radius = 0.7
		facho.height = 16.0
		facho.cap_top = false
		facho.cap_bottom = false
		var luz := StandardMaterial3D.new()
		luz.albedo_color = Color(1.0, 0.3, 0.25, 0.35)
		luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		luz.cull_mode = BaseMaterial3D.CULL_DISABLED
		luz.disable_fog = true
		_marca = MeshInstance3D.new()
		_marca.mesh = facho
		_marca.material_override = luz
		add_child(_marca)
	_marca.global_position = base.ponto(_destino, -6.0, 8.0)
	_marca.visible = true


# ---------------- Pneu furado ----------------

func _furou() -> void:
	_pneu = true
	_inteiro = true
	_carro_do_pneu = base.carro.get_meta("modelo", "")
	_z_posto = -1.0
	var indice: int = int(floor(base.carro.global_position.z / 40.0))
	for i: int in range(indice, indice + 200):
		if base.gerador._tem_posto(i):
			_z_posto = i * 40.0 + 20.0
			break
	base.avisar("Pneu furou! Chegue à borracharia sem bater e ganhe R$ %d." % PREMIO_PNEU)


func _consertado() -> void:
	if not _pneu:
		return
	_pneu = false
	if _inteiro:
		var pago: int = _pagar(PREMIO_PNEU)
		base.avisar("Chegou inteiro! + R$ %d e combo de direção limpa." % pago)


func status() -> String:
	var linhas: PackedStringArray = []
	var z: float = base.carro.global_position.z
	if _destino > 0.0:
		linhas.append("Com pressa: %d m — %s" % [maxi(roundi(_destino - z), 0),
			"%d s" % int(_prazo) if _prazo >= 0.0 else "ATRASADO"])
	if _pneu:
		var falta: String = " (posto a %d m)" % roundi(_z_posto - z) if _z_posto > z else ""
		linhas.append("Borracharia%s: %s" % [falta,
			"chegue sem bater, R$ %d" % PREMIO_PNEU if _inteiro else "você bateu, sem prêmio"])
	return "\n".join(linhas)
