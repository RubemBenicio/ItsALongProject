extends RefCounted
## Dancas feitas por codigo. Cada danca devolve uma pose para o instante
## "b" (em batidas). Serve para qualquer esqueleto, porque os bracos e as
## pernas sao descritos por DIRECAO, nao por angulos do modelo.
## Direcoes: x = para fora do corpo, y = para cima, z = para a frente.

const LISTA: Array[Dictionary] = [
	{"id": "jamal", "nome": "Passinho do Jamal", "bpm": 150.0},
	{"id": "bh", "nome": "Passinho de BH", "bpm": 130.0},
	{"id": "coxa", "nome": "No bailão batendo coxa", "bpm": 128.0},
	{"id": "samba", "nome": "Samba no pé", "bpm": 100.0},
	{"id": "frevo", "nome": "Frevo", "bpm": 140.0},
	{"id": "forro", "nome": "Forró dois pra lá", "bpm": 118.0},
]

const UAL: Dictionary = {"quadril": "pelvis", "peito": "spine_02", "cabeca": "Head",
	"braco_e": "upperarm_l", "antebraco_e": "lowerarm_l", "mao_e": "hand_l",
	"braco_d": "upperarm_r", "antebraco_d": "lowerarm_r", "mao_d": "hand_r",
	"coxa_e": "thigh_l", "perna_e": "calf_l", "pe_e": "foot_l",
	"coxa_d": "thigh_r", "perna_d": "calf_r", "pe_d": "foot_r"}
const GATO: Dictionary = {"quadril": "Root_hip", "peito": "spline_2", "cabeca": "Head",
	"braco_e": "Arm_L", "antebraco_e": "Hand_L", "mao_e": "Hand_L_end",
	"braco_d": "Arm_R", "antebraco_d": "Hand_R", "mao_d": "Hand_R_end",
	"coxa_e": "Thigh_stretch_L", "perna_e": "Leg_L", "pe_e": "Foot_L",
	"coxa_d": "Thigh_stretch_R", "perna_d": "Leg_R", "pe_d": "Foot_R"}


static func pose(id: String, b: float) -> Dictionary:
	var s: float = sin(b * PI)          # vai e volta a cada 2 batidas
	var q: float = absf(sin(b * PI))    # um "quique" por batida
	var m: float = sin(b * TAU)         # o dobro da velocidade
	var p: Dictionary = {"quadril": Vector3.ZERO, "peito": Vector3.ZERO, "cabeca": Vector3.ZERO,
		"lado": 0.0, "pulo": 0.0,
		"braco_e": Vector3(0.25, -1, 0), "antebraco_e": Vector3(0.1, -1, 0.15),
		"braco_d": Vector3(0.25, -1, 0), "antebraco_d": Vector3(0.1, -1, 0.15),
		"coxa_e": Vector3(0.08, -1, 0), "perna_e": Vector3(0.05, -1, -0.05),
		"coxa_d": Vector3(0.08, -1, 0), "perna_d": Vector3(0.05, -1, -0.05)}
	match id:
		"jamal":  # tres batidas com um pe, passo para o lado; quadril ao contrario
			var vez: String = "e" if fmod(b, 8.0) < 4.0 else "d"
			var sinal: float = 1.0 if vez == "e" else -1.0
			var passo: bool = fmod(b, 4.0) >= 3.0
			var bate: float = maxf(0.0, sin(fmod(b, 1.0) * PI))
			p["coxa_" + vez] = Vector3(0.55 * bate if passo else 0.12, -1, 0.1 if passo else 0.45 * bate)
			p["perna_" + vez] = Vector3(0.1, -1, -0.65 * bate)
			p.lado = 0.12 * sin(b * PI * 0.5)
			p.quadril = Vector3(0.0, 0.16 * s - sinal * 0.05, 0.18 * s)
			p.peito = Vector3(0.05, -0.08 * s, -0.12 * s)
			p.cabeca = Vector3(0.0, 0.08 * s, 0.05 * s)
			p.braco_e = Vector3(0.3, -0.9, 0.45 * s)
			p.braco_d = Vector3(0.3, -0.9, -0.45 * s)
			p.antebraco_e = Vector3(0.1, -0.45 + 0.2 * q, 0.85)
			p.antebraco_d = Vector3(0.1, -0.45 + 0.2 * q, 0.85)
		"bh":  # pes rapidos cruzando na frente, corpo inclinado
			var meia: int = int(floor(b * 2.0)) % 4
			var vez: String = "e" if meia < 2 else "d"
			var cruza: float = -0.35 if meia % 2 == 0 else 0.4
			var sobe: float = absf(sin(b * TAU))
			p["coxa_" + vez] = Vector3(cruza, -1, 0.5 * sobe)
			p["perna_" + vez] = Vector3(cruza * 0.6, -1, -0.45 * sobe)
			p.pulo = 0.04 * sobe
			p.peito = Vector3(0.22, 0.12 * s, 0.0)
			p.quadril = Vector3(0.0, 0.18 * s, -0.05 * m)
			p.braco_e = Vector3(0.55, -0.8, 0.2 * m)
			p.braco_d = Vector3(0.55, -0.8, -0.2 * m)
			p.antebraco_e = Vector3(-0.1, -0.2, 1.0)
			p.antebraco_d = Vector3(-0.1, -0.2, 1.0)
		"coxa":  # agachado, abre e fecha os joelhos, maos na cintura
			var abre: float = 0.5 + 0.5 * cos(b * TAU)
			var fora: float = lerpf(-0.04, 0.62, abre)
			for lado: String in ["e", "d"]:
				p["coxa_" + lado] = Vector3(fora, -1, 0.45)
				p["perna_" + lado] = Vector3(-fora * 0.35, -1, -0.45)
				p["braco_" + lado] = Vector3(0.75, -0.7, -0.05)
				p["antebraco_" + lado] = Vector3(-0.75, -0.55, 0.25)
			p.quadril = Vector3(0.0, 0.0, 0.1 * s)
			p.peito = Vector3(0.14, 0.12 * s, -0.06 * s)
			p.cabeca = Vector3(-0.08, -0.1 * s, 0.0)
		"samba":  # ponta dos pes ligeira, quadril solto, bracos abertos
			var rapido: float = sin(b * PI * 3.0)
			p.coxa_e = Vector3(0.05, -1, 0.4 * maxf(rapido, 0.0))
			p.perna_e = Vector3(0.05, -1, -0.45 * maxf(rapido, 0.0))
			p.coxa_d = Vector3(0.05, -1, 0.4 * maxf(-rapido, 0.0))
			p.perna_d = Vector3(0.05, -1, -0.45 * maxf(-rapido, 0.0))
			p.quadril = Vector3(0.0, 0.22 * rapido, 0.15 * rapido)
			p.peito = Vector3(0.0, -0.1 * rapido, -0.08 * rapido)
			p.braco_e = Vector3(1.0, -0.15 + 0.2 * s, 0.1)
			p.braco_d = Vector3(1.0, -0.15 - 0.2 * s, 0.1)
			p.antebraco_e = Vector3(0.5, 0.35 + 0.3 * s, 0.6)
			p.antebraco_d = Vector3(0.5, 0.35 - 0.3 * s, 0.6)
		"frevo":  # agacha e chuta para o lado, um braco segura a sombrinha
			var vez: String = "e" if fmod(b, 2.0) < 1.0 else "d"
			var outra: String = "d" if vez == "e" else "e"
			var chute: float = sin(fmod(b, 1.0) * PI)
			p["coxa_" + vez] = Vector3(0.9 * chute + 0.1, -0.8, 0.2)
			p["perna_" + vez] = Vector3(1.0 * chute, -0.7, 0.0)
			p["coxa_" + outra] = Vector3(0.3, -0.6, 0.8 * chute + 0.1)
			p["perna_" + outra] = Vector3(0.05, -0.8, -0.7 * chute)
			p.pulo = 0.06 * chute
			p.braco_d = Vector3(0.35, 0.9, 0.15)
			p.antebraco_d = Vector3(-0.1, 1.0, 0.1 + 0.2 * s)
			p.braco_e = Vector3(1.0, 0.1 * s, 0.2)
			p.antebraco_e = Vector3(0.8, 0.5 * m, 0.3)
			p.peito = Vector3(0.05, 0.14 * s, 0.0)
		"forro":  # dois pra la, dois pra ca, bracos de quem danca agarradinho
			var t: float = fmod(b, 4.0)
			var rumo: float = 1.0 if t < 2.0 else -1.0
			var vez: String = "e" if int(floor(b)) % 2 == 0 else "d"
			p["coxa_" + vez] = Vector3(0.25 * q, -1, 0.15 * q)
			p["perna_" + vez] = Vector3(0.05, -1, -0.3 * q)
			p.lado = 0.2 * sin(b * PI * 0.5) * rumo * rumo
			p.quadril = Vector3(0.0, 0.14 * s, 0.1 * s)
			p.braco_e = Vector3(0.7, -0.25, 0.55)
			p.antebraco_e = Vector3(-0.2, 0.55, 0.7)
			p.braco_d = Vector3(0.35, -0.7, 0.55)
			p.antebraco_d = Vector3(-0.6, -0.05, 0.8)
			p.peito = Vector3(0.05, 0.0, 0.12 * sin(b * PI * 0.5))
	return p


## Aplica a pose. "modelo" e o no que olha para +Z; o esqueleto esta dentro.
static func aplicar(esq: Skeleton3D, mapa: Dictionary, p: Dictionary, modelo: Node3D) -> void:
	var rel := Transform3D.IDENTITY
	var no: Node = esq
	while no != modelo and no is Node3D:
		rel = (no as Node3D).transform * rel
		no = no.get_parent()
	var base: Basis = rel.basis.orthonormalized()
	var idx: Dictionary = {}
	for chave: String in mapa:
		idx[chave] = esq.find_bone(mapa[chave])
	for i: int in idx.values():
		if i >= 0:
			esq.reset_bone_pose(i)
	var chao: float = _pe_mais_baixo(esq, idx, rel)
	for parte: String in ["quadril", "peito", "cabeca"]:
		var e: Vector3 = p[parte]  # inclina, gira, tomba
		if idx[parte] >= 0:
			_girar(esq, idx[parte], Quaternion(base.inverse() * Basis.from_euler(e) * base))
	for lado: String in ["e", "d"]:
		var sinal: float = 1.0 if lado == "e" else -1.0
		for par: Array in [["braco_", "antebraco_"], ["antebraco_", "mao_"], ["coxa_", "perna_"], ["perna_", "pe_"]]:
			var a: int = idx[par[0] + lado]
			var f: int = idx[par[1] + lado]
			if a < 0 or f < 0:
				continue
			var d: Vector3 = p[par[0] + lado]
			var alvo: Vector3 = (base.inverse() * Vector3(d.x * sinal, d.y, d.z)).normalized()
			var agora: Vector3 = (esq.get_bone_global_pose(f).origin - esq.get_bone_global_pose(a).origin).normalized()
			if agora.length_squared() > 0.5:
				_girar(esq, a, Quaternion(agora, alvo))
	# mantem o pe de apoio no chao (agachando o quadril sozinho)
	var q: int = idx.quadril
	if q >= 0:
		var altura: float = rel.origin.y + (rel.basis * esq.get_bone_global_rest(q).origin).y
		var move := Vector3(float(p.lado) * altura, chao - _pe_mais_baixo(esq, idx, rel) + float(p.pulo) * altura, 0.0)
		var pai: int = esq.get_bone_parent(q)
		var local: Vector3 = rel.basis.inverse() * move
		if pai >= 0:
			local = esq.get_bone_global_pose(pai).basis.inverse() * local
		esq.set_bone_pose_position(q, esq.get_bone_pose_position(q) + local)


static func _pe_mais_baixo(esq: Skeleton3D, idx: Dictionary, rel: Transform3D) -> float:
	var menor: float = INF
	for chave: String in ["pe_e", "pe_d"]:
		if idx[chave] >= 0:
			menor = minf(menor, (rel * esq.get_bone_global_pose(idx[chave]).origin).y)
	return 0.0 if menor == INF else menor


## Gira um osso em torno da propria junta, no espaco do esqueleto.
static func _girar(esq: Skeleton3D, i: int, giro: Quaternion) -> void:
	var global_agora: Basis = esq.get_bone_global_pose(i).basis.orthonormalized()
	var nova: Basis = Basis(giro) * global_agora
	var pai: int = esq.get_bone_parent(i)
	if pai >= 0:
		nova = esq.get_bone_global_pose(pai).basis.orthonormalized().inverse() * nova
	esq.set_bone_pose_rotation(i, nova.orthonormalized().get_rotation_quaternion())
