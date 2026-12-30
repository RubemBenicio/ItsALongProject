extends "res://scripts/aventuras/modulo.gd"
## Transito leve: um carro vindo na contramao e um lerdo para ultrapassar.
## So existem dois veiculos, reaproveitados, para nao pesar.

const MODELOS: Array[String] = ["res://carros/chevrolet_celta.glb", "res://carros/ford_escort.glb",
	"res://carros/ford_corcel.glb"]
const COMPRIMENTO: float = 4.2
const Opcoes = preload("res://scripts/opcoes.gd")
const GIRO_MODELO: float = 0.0  # frente do modelo para +Z

var _carros: Array[Dictionary] = []   # {no, z, vel, lado, espera}
var _bateu: float = 0.0


func importar(_dados: Dictionary) -> void:
	for c: Dictionary in _carros:
		c.espera = 8.0
		c.no.visible = false
		c.no.position.y = -50.0


func _criar() -> void:
	for i: int in range(2):
		var no := Node3D.new()
		no.visible = false
		add_child(no)
		var caminho: String = MODELOS[i]
		if ResourceLoader.exists(caminho):
			var modelo := (load(caminho) as PackedScene).instantiate() as Node3D
			no.add_child(modelo)
			_ajustar(no, modelo)
		else:
			base.caixa(no, Color(0.2, 0.4, 0.7), Vector3(0, 0.8, 0), Vector3(1.7, 1.0, COMPRIMENTO))
		# o primeiro vem de frente (lado esquerdo), o segundo vai no nosso sentido
		no.position.y = -50.0
		base.corpo_movel(no, Vector3(1.7, 1.4, COMPRIMENTO - 0.4))
		_carros.append({"no": no, "z": 0.0, "vel": -14.0 if i == 0 else 9.0,
			"lado": 2.5 if i == 0 else -2.5, "espera": 6.0 + i * 25.0,
			"ritmo": 0.0, "desvio": 0.0, "giro": 0.0})


func _ajustar(pai: Node3D, modelo: Node3D) -> void:
	var total := AABB()
	var tem: bool = false
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var m := no as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var caixa: AABB = (pai.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		total = total.merge(caixa) if tem else caixa
		tem = true
	if not tem:
		return
	var comprido_em_x: bool = total.size.x > total.size.z
	var giro := Basis(Vector3.UP, (PI * 0.5 if comprido_em_x else 0.0) + GIRO_MODELO)
	var escala: float = COMPRIMENTO / maxf(total.size.x, total.size.z)
	var pe: Vector3 = total.get_center() - Vector3(0, total.size.y * 0.5, 0)
	modelo.transform = Transform3D(giro * escala, giro * (-pe * escala)) * modelo.transform


func passo(delta: float) -> void:
	if not Opcoes.trafego():
		for c: Dictionary in _carros:
			if (c.no as Node3D).visible:
				c.no.visible = false
				c.no.position.y = -50.0  # escondido nao pode travar ninguem
				c.espera = 8.0
		return
	if _carros.is_empty():
		_criar()
	_bateu -= delta
	var z: float = base.carro.global_position.z
	for c: Dictionary in _carros:
		var no: Node3D = c.no
		if not no.visible:
			c.espera -= delta
			if c.espera <= 0.0 and base.dirigindo():
				c.z = z + (170.0 if c.vel < 0.0 else 90.0)
				no.visible = true
				c.ritmo = c.vel
				c.desvio = 0.0
				c.giro = 0.0
			continue
		# depois de uma batida o outro carro e jogado para o lado e vai voltando
		c.desvio = lerpf(c.desvio, 0.0, minf(0.8 * delta, 1.0))
		c.giro = lerpf(c.giro, 0.0, minf(1.5 * delta, 1.0))
		c.ritmo = move_toward(c.ritmo, c.vel, 4.0 * delta)
		c.z += c.ritmo * delta
		no.position = base.ponto(c.z, c.lado + c.desvio)
		var rumo: float = base.giro_estrada(c.z) + (PI if c.vel < 0.0 else 0.0)
		no.rotation.y = rumo + c.giro
		var ate: Vector3 = no.position - base.carro.global_position
		if base.dirigindo() and absf(ate.x) < 1.8 and absf(ate.z) < 3.8 and _bateu <= 0.0:
			_bateu = 1.0
			_bater(c, ate)
		elif c.z < z - 40.0 or c.z > z + 260.0:
			no.visible = false
			no.position.y = -50.0   # escondido nao pode travar ninguem
			c.espera = randf_range(10.0, 30.0)


## Troca de impulso entre dois carros de peso parecido.
func _bater(c: Dictionary, ate: Vector3) -> void:
	var meu: Vector3 = base.carro.velocity
	var dele := Vector3(0.0, 0.0, c.ritmo)
	var normal: Vector3 = Vector3(-ate.x * 2.0, 0.0, -ate.z).normalized()   # dele para mim
	var fechando: float = maxf((dele - meu).dot(normal), 2.0)
	var impulso: Vector3 = normal * fechando * 0.7
	base.carro.call("empurrar", impulso, ate * 0.5)
	c.ritmo -= impulso.z
	c.desvio += clampf(-impulso.x * 0.35 + signf(ate.x + 0.01) * 0.5, -2.0, 2.0)
	c.giro = clampf(impulso.x * 0.08 + randf_range(-0.15, 0.15), -0.5, 0.5)
	base.som("cacapa")
	if fechando > 8.0:
		base.avisar("Que pancada! Ultrapasse com cuidado.")
	get_tree().call_group("carga", "sacudir", minf(fechando * 3.0, 40.0))
