extends "res://scripts/aventuras/modulo.gd"
## Transito leve: um carro vindo na contramao e um lerdo para ultrapassar.
## So existem dois veiculos, reaproveitados, para nao pesar.

const MODELOS: Array[String] = ["res://carros/chevrolet_celta.glb", "res://carros/ford_escort.glb",
	"res://carros/ford_corcel.glb"]
const COMPRIMENTO: float = 4.2
const GIRO_MODELO: float = 0.0  # frente do modelo para +Z

var _carros: Array[Dictionary] = []   # {no, z, vel, lado, espera}
var _bateu: float = 0.0


func importar(_dados: Dictionary) -> void:
	for c: Dictionary in _carros:
		c.espera = 8.0
		c.no.visible = false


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
		_carros.append({"no": no, "z": 0.0, "vel": -14.0 if i == 0 else 9.0,
			"lado": 2.5 if i == 0 else -2.5, "espera": 6.0 + i * 25.0})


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
			continue
		c.z += c.vel * delta
		no.position = base.ponto(c.z, c.lado)
		no.rotation.y = base.giro_estrada(c.z) + (PI if c.vel < 0.0 else 0.0)
		var ate: Vector3 = no.position - base.carro.global_position
		if base.dirigindo() and absf(ate.x) < 1.8 and absf(ate.z) < 3.8 and _bateu <= 0.0:
			_bateu = 3.0
			base.carro.velocity *= 0.1
			base.carro.set("_velocidade_atual", 0.0)
			base.som("cacapa")
			base.avisar("Bateu! Ultrapasse com cuidado.")
			get_tree().call_group("carga", "sacudir", 40.0)
			no.visible = false
			c.espera = 20.0
		elif c.z < z - 40.0 or c.z > z + 260.0:
			no.visible = false
			c.espera = randf_range(10.0, 30.0)
