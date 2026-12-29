extends "res://scripts/aventuras/modulo.gd"
## Ideias de jogos de estrada: radiador que esquenta (My Summer Car, Jalopy),
## comercio entre cidades (Jalopy) e coisas achadas no acostamento (The Long Drive).

const ACHADO_CADA: float = 1300.0
const ACHADO_1: float = 750.0

var calor: float = 0.0       # 1.0 = ferveu
var galoes: int = 0
var comprado_em: int = -1    # cidade onde comprou rapadura
var _achado: Node3D
var _achado_z: float = -1.0
var _pegos: Array = []
var _vapor: CPUParticles3D
var _avisou: bool = false


func exportar() -> Dictionary:
	return {"calor": calor, "galoes": galoes, "rapadura": comprado_em, "achados": _pegos.duplicate()}


func importar(dados: Dictionary) -> void:
	calor = float(dados.get("calor", 0.0))
	galoes = int(dados.get("galoes", 0))
	comprado_em = int(dados.get("rapadura", -1))
	_pegos = Array(dados.get("achados", [])).map(func(v: Variant) -> int: return int(v))
	_achado_z = -1.0
	if is_instance_valid(_achado):
		_achado.queue_free()


func passo(delta: float) -> void:
	_passo_radiador(delta)
	_passo_achado()


func _passo_radiador(delta: float) -> void:
	var v: float = base.kmh()
	if base.dirigindo() and v > 75.0:
		calor += delta / 240.0       # 4 minutos de pe embaixo
	else:
		calor -= delta / (40.0 if base.parado() else 120.0)
	calor = clampf(calor, 0.0, 1.0)
	if _vapor == null:
		_vapor = CPUParticles3D.new()
		_vapor.amount = 16
		_vapor.lifetime = 1.4
		_vapor.direction = Vector3.UP
		_vapor.gravity = Vector3(0, 0.6, 0)
		_vapor.initial_velocity_max = 1.2
		var bola := SphereMesh.new()
		bola.radius = 0.12
		bola.height = 0.24
		bola.radial_segments = 6
		bola.rings = 3
		bola.material = base.tinta(Color(0.85, 0.85, 0.87))
		_vapor.mesh = bola
		add_child(_vapor)
	_vapor.global_position = base.carro.global_transform * Vector3(0, 0.9, -1.7)
	_vapor.emitting = calor > 0.95
	if calor > 0.95:  # fervendo: o carro so anda devagar
		var atual: float = float(base.carro.get("_velocidade_atual"))
		base.carro.set("_velocidade_atual", clampf(atual, -5.0, 9.0))
		if not _avisou:
			_avisou = true
			base.avisar("Radiador fervendo! Pare para esfriar ou ponha água.")
	elif calor < 0.7:
		_avisou = false


func _passo_achado() -> void:
	var z: float = base.carro.global_position.z
	var alvo: float = ACHADO_1 + maxf(ceilf((z - 30.0 - ACHADO_1) / ACHADO_CADA), 0.0) * ACHADO_CADA
	if alvo == _achado_z:
		return
	_achado_z = alvo
	if is_instance_valid(_achado):
		_achado.queue_free()
	_achado = null
	if _pegos.has(int(alvo)) or base.na_cidade(alvo):
		return
	_achado = Node3D.new()
	_achado.position = base.ponto(alvo, -6.0)
	add_child(_achado)
	base.caixa(_achado, Color(0.6, 0.4, 0.18), Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6))
	base.caixa(_achado, Color(0.3, 0.2, 0.08), Vector3(0, 0.3, 0), Vector3(0.63, 0.1, 0.63))


func _abrir_caixa() -> void:
	_pegos.append(int(_achado_z))
	_achado.queue_free()
	_achado = null
	base.som("tabela")
	match int(_achado_z / ACHADO_CADA) % 3:
		0:
			galoes += 1
			base.avisar("Achou um galão de água para o radiador.")
		1:
			base.ganhar(12)
			base.avisar("Achou uma carteira esquecida: R$ 12.")
		2:
			base.modulos[2].fome = 1.0
			base.avisar("Achou um saco de umbu maduro. Barriga cheia!")


func _por_agua() -> void:
	galoes -= 1
	calor = 0.0
	base.som("servir")
	base.avisar("Água no radiador. Esfriou.")


func _cidade() -> int:
	var z: float = base.eu().z
	if not base.na_cidade(z):
		return -1
	var c: RefCounted = base.gerador._cidade
	return int(floor((z / 40.0 - c.PRIMEIRA) / c.PERIODO))


func _comprar() -> void:
	if not base.viagem.entregas.gastar(15):
		base.avisar("A rapadura custa R$ 15.")
		return
	comprado_em = _cidade()
	base.avisar("Comprou uma caixa de rapadura. Venda em OUTRA cidade.")


func _vender() -> void:
	comprado_em = -1
	base.ganhar(35)
	base.som("copo")
	base.avisar("Rapadura vendida por R$ 35!")


func oferta() -> Dictionary:
	if calor > 0.6 and galoes > 0 and base.parado():
		return {"texto": "pôr água no radiador", "acao": _por_agua}
	if is_instance_valid(_achado) and (not base.dirigindo() or base.parado()) \
			and base.eu().distance_to(_achado.position) < 8.0:
		return {"texto": "abrir a caixa achada", "acao": _abrir_caixa}
	var cidade: int = _cidade()
	if cidade >= 0 and not base.dirigindo() and base.viagem.entregas != null:
		if comprado_em < 0:
			return {"texto": "comprar rapadura na feira (R$ 15)", "acao": _comprar}
		if comprado_em != cidade:
			return {"texto": "vender a rapadura (R$ 35)", "acao": _vender}
	return {}


func status() -> String:
	var linhas: PackedStringArray = []
	if calor > 0.6:
		linhas.append("Motor %s" % ("FERVENDO" if calor > 0.95 else "esquentando (%d%%)" % int(calor * 100.0)))
	if galoes > 0:
		linhas.append("Galões de água: %d" % galoes)
	if comprado_em >= 0:
		linhas.append("Levando rapadura")
	return "\n".join(linhas)
