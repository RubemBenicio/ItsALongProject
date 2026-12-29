extends RefCounted
## Acha o volante do proprio modelo do carro e gira em volta do eixo dele.

const NOMES: Array[String] = ["steer_hr", "steering_wheel", "steering wheel", "volante",
	"weel_hand", "weel_part_circle", "wheel_detail_mod"]


static func achar(no: Node, achados: Array[Node3D]) -> void:
	for filho: Node in no.get_children():
		if filho is Node3D and _e_volante(String(filho.name).to_lower()):
			achados.append(filho as Node3D)
		else:
			achar(filho, achados)


static func _e_volante(nome: String) -> bool:
	for parte: String in NOMES:
		if nome.contains(parte):
			return true
	return false


## base: orientacao do carro (frente = -Z). Devolve {} se nao houver malha.
static func capturar(nos: Array[Node3D], base: Basis) -> Dictionary:
	var b: Basis = base.orthonormalized()
	var pontos: Array[Vector3] = []   # (lado, cima, tras)
	for no: Node3D in nos:
		var malhas: Array[Node] = no.find_children("*", "MeshInstance3D", true, false)
		if no is MeshInstance3D:
			malhas.append(no)
		for item: Node in malhas:
			var peca := item as MeshInstance3D
			if peca.mesh == null:
				continue
			var faces: PackedVector3Array = peca.mesh.get_faces()
			var passo: int = maxi(1, faces.size() / 1500)
			for i: int in range(0, faces.size(), passo):
				var v: Vector3 = peca.global_transform * faces[i]
				pontos.append(Vector3(v.dot(b.x), v.dot(b.y), v.dot(b.z)))
	if pontos.size() < 12:
		return {}
	# inclinacao da coluna: o angulo em que o volante fica mais "fino"
	var melhor: float = 0.0
	var menor: float = INF
	for grau: int in range(-10, 51, 2):
		var t: float = deg_to_rad(float(grau))
		var soma: float = 0.0
		var soma2: float = 0.0
		for p: Vector3 in pontos:
			var n: float = p.y * sin(t) + p.z * cos(t)
			soma += n
			soma2 += n * n
		var variancia: float = soma2 / pontos.size() - pow(soma / pontos.size(), 2.0)
		if variancia < menor:
			menor = variancia
			melhor = t
	var minimo := Vector3.ONE * INF
	var maximo := -Vector3.ONE * INF
	for p: Vector3 in pontos:
		var q := Vector3(p.x, p.y * cos(melhor) - p.z * sin(melhor), p.y * sin(melhor) + p.z * cos(melhor))
		minimo = minimo.min(q)
		maximo = maximo.max(q)
	var m: Vector3 = (minimo + maximo) * 0.5
	var centro: Vector3 = b.x * m.x + b.y * (m.y * cos(melhor) + m.z * sin(melhor)) \
		+ b.z * (-m.y * sin(melhor) + m.z * cos(melhor))
	var eixo: Vector3 = (b.y * sin(melhor) + b.z * cos(melhor)).normalized()
	var pecas: Array = []
	for no: Node3D in nos:
		var pai := no.get_parent() as Node3D
		pecas.append({"no": no, "repouso": no.transform,
			"centro": pai.global_transform.affine_inverse() * centro,
			"eixo": (pai.global_basis.inverse() * eixo).normalized()})
	var ref := nos[0].get_parent() as Node3D
	return {"pecas": pecas, "ref": ref,
		"centro": ref.global_transform.affine_inverse() * centro,
		"eixo": (ref.global_basis.inverse() * eixo).normalized(),
		"raio": (maximo.x - minimo.x) * 0.5}


static func girar(dados: Dictionary, angulo: float) -> void:
	for peca: Dictionary in dados.pecas:
		if not is_instance_valid(peca.no):
			continue
		var rot := Basis(peca.eixo as Vector3, angulo)
		var centro: Vector3 = peca.centro
		(peca.no as Node3D).transform = Transform3D(rot, centro - rot * centro) * (peca.repouso as Transform3D)
