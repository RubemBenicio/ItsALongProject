extends RefCounted
## Toca uma animacao real (res://dancas/<id>.fbx ou .glb) no personagem do jogo,
## adaptando os ossos. Aceita esqueleto Mixamo/Rokoko ou o proprio UAL.

## osso do jogo -> nomes possiveis no arquivo (sem "mixamorig", "_" e maiusculas)
const OSSOS: Dictionary = {
	"pelvis": ["hips", "pelvis"], "spine_01": ["spine", "spine01"],
	"spine_02": ["spine1", "spine02"], "spine_03": ["spine2", "spine03"],
	"neck_01": ["neck", "neck01"], "Head": ["head"],
	"clavicle_l": ["leftshoulder", "claviclel"], "upperarm_l": ["leftarm", "upperarml"],
	"lowerarm_l": ["leftforearm", "lowerarml"], "hand_l": ["lefthand", "handl"],
	"clavicle_r": ["rightshoulder", "clavicler"], "upperarm_r": ["rightarm", "upperarmr"],
	"lowerarm_r": ["rightforearm", "lowerarmr"], "hand_r": ["righthand", "handr"],
	"thigh_l": ["leftupleg", "thighl"], "calf_l": ["leftleg", "calfl"],
	"foot_l": ["leftfoot", "footl"], "ball_l": ["lefttoebase", "balll"],
	"thigh_r": ["rightupleg", "thighr"], "calf_r": ["rightleg", "calfr"],
	"foot_r": ["rightfoot", "footr"], "ball_r": ["righttoebase", "ballr"],
}
## osso -> o filho que mostra para onde ele aponta (corrige pose T x pose A)
const PONTA: Dictionary = {
	"clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l",
	"clavicle_r": "upperarm_r", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r",
	"thigh_l": "calf_l", "calf_l": "foot_l", "foot_l": "ball_l",
	"thigh_r": "calf_r", "calf_r": "foot_r", "foot_r": "ball_r",
}


static func _limpo(nome: String) -> String:
	return nome.to_lower().replace("mixamorig", "").replace("_", "").replace(":", "")


## Transformacao de um no em relacao a raiz do modelo.
static func _ate(no: Node3D, raiz: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var atual: Node = no
	while atual != null and atual != raiz:
		if atual is Node3D:
			t = (atual as Node3D).transform * t
		atual = atual.get_parent()
	return t


## Vazio se nao houver arquivo para esta danca.
static func abrir(id: String, pai: Node) -> Dictionary:
	for ext: String in ["fbx", "glb"]:
		var caminho: String = "res://dancas/%s.%s" % [id, ext]
		if not ResourceLoader.exists(caminho):
			continue
		var cena := load(caminho) as PackedScene
		if cena == null:
			continue
		var no: Node = cena.instantiate()
		var esqueletos: Array[Node] = no.find_children("*", "Skeleton3D", true, false)
		var players: Array[Node] = no.find_children("*", "AnimationPlayer", true, false)
		if esqueletos.is_empty() or players.is_empty():
			no.free()
			continue
		if no is Node3D:
			(no as Node3D).visible = false
		pai.add_child(no)
		var player := players[0] as AnimationPlayer
		var escolhida: StringName = &""
		var maior: float = 0.0
		for nome: StringName in player.get_animation_list():
			var dura: float = player.get_animation(nome).length
			if nome != &"RESET" and dura > maior:
				maior = dura
				escolhida = nome
		if escolhida == &"":
			no.queue_free()
			continue
		player.play(escolhida)
		player.pause()
		var ossos: Dictionary = {}
		var esq := esqueletos[0] as Skeleton3D
		for i: int in range(esq.get_bone_count()):
			ossos[_limpo(esq.get_bone_name(i))] = i
		return {"no": no, "esq": esq, "player": player, "duracao": maior, "ossos": ossos}
	return {}


static func fechar(real: Dictionary) -> void:
	if not real.is_empty() and is_instance_valid(real.no):
		real.no.queue_free()


static func aplicar(real: Dictionary, esq: Skeleton3D, modelo: Node3D, tempo: float) -> void:
	var player: AnimationPlayer = real.player
	player.seek(fmod(tempo, float(real.duracao)), true)
	var origem: Skeleton3D = real.esq
	var so: Transform3D = _ate(origem, real.no)   # pode ter escala (FBX em cm)
	var de: Transform3D = _ate(esq, modelo)
	var s: Basis = so.basis.orthonormalized()
	var d: Basis = de.basis.orthonormalized()
	var pares: Dictionary = {}  # osso do jogo -> osso do arquivo
	for nome: String in OSSOS:
		var i: int = esq.find_bone(nome)
		if i < 0:
			continue
		for opcao: String in OSSOS[nome]:
			if real.ossos.has(opcao):
				pares[i] = real.ossos[opcao]
				break
	var globais: Array[Transform3D] = []
	globais.resize(esq.get_bone_count())
	for i: int in range(esq.get_bone_count()):  # pais vem antes dos filhos
		var pai: int = esq.get_bone_parent(i)
		var base_pai: Transform3D = globais[pai] if pai >= 0 else Transform3D.IDENTITY
		var local: Transform3D = esq.get_bone_rest(i)
		if pares.has(i):
			var j: int = pares[i]
			var repouso_o: Basis = s * origem.get_bone_global_rest(j).basis.orthonormalized()
			var agora: Basis = s * origem.get_bone_global_pose(j).basis.orthonormalized()
			var repouso_d: Basis = d * esq.get_bone_global_rest(i).basis.orthonormalized()
			var acerto := Basis.IDENTITY
			var nome: String = esq.get_bone_name(i)
			if PONTA.has(nome):
				var k: int = esq.find_bone(PONTA[nome])
				if k >= 0 and pares.has(k):
					var dir_d: Vector3 = d * (esq.get_bone_global_rest(k).origin - esq.get_bone_global_rest(i).origin)
					var dir_o: Vector3 = so.basis * (origem.get_bone_global_rest(pares[k]).origin - origem.get_bone_global_rest(j).origin)
					acerto = Basis(Quaternion(dir_d.normalized(), dir_o.normalized()))
			var alvo: Basis = d.inverse() * (agora * repouso_o.inverse() * acerto * repouso_d)
			var giro: Basis = (base_pai.basis.orthonormalized().inverse() * alvo).orthonormalized()
			esq.set_bone_pose_rotation(i, giro.get_rotation_quaternion())
			local.basis = giro
			if esq.get_bone_name(i) == "pelvis":
				# o quadril tambem anda, na proporcao da altura do personagem
				var alto_o: float = (so * origem.get_bone_global_rest(j).origin).y
				var alto_d: float = (de * esq.get_bone_global_rest(i).origin).y
				var anda: Vector3 = so.basis * (origem.get_bone_global_pose(j).origin - origem.get_bone_global_rest(j).origin)
				anda *= alto_d / maxf(absf(alto_o), 0.001)
				var ponto: Vector3 = esq.get_bone_global_rest(i).origin + de.basis.inverse() * anda
				local.origin = base_pai.affine_inverse() * ponto
				esq.set_bone_pose_position(i, local.origin)
		else:
			esq.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())
		globais[i] = base_pai * local
