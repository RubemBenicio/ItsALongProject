extends Node3D
## Um gato que danca. Usa o modelo NUB de res://balada/nub/ (licenca de uso
## pessoal: o arquivo nao vai para o GitHub). Sem ele, desenha um gato simples.

const Dancas = preload("res://scripts/dancas.gd")
const PASTA: String = "res://balada/nub"

var cor := Color(1.0, 0.75, 0.85)
var danca: String = "coxa"
var bpm: float = 128.0
var atraso: float = 0.0
var dj: bool = false
var _esq: Skeleton3D
var _modelo: Node3D
var _espera: float = 0.0
var _b: float = 0.0

static var _cena: PackedScene
static var _procurou: bool = false
static var _arquivo: String = ""


static func cena_do_gato() -> PackedScene:
	if _procurou:
		return _cena
	_procurou = true
	var achados: Array[String] = []
	_procurar("res://", false, achados)
	# o gato sem lacos ("naked") vem primeiro
	achados.sort_custom(func(a: String, b: String) -> bool: return a.to_lower().contains("naked") and not b.to_lower().contains("naked"))
	for caminho: String in achados:
		_cena = load(caminho) as PackedScene
		if _cena != null:
			_arquivo = caminho
			print("Gato NUB: usando ", caminho)
			break
	if _cena == null:
		print("Gato NUB: nao achei .fbx/.glb em ", PASTA, ". La tem: ",
			DirAccess.get_files_at(PASTA) if DirAccess.dir_exists_absolute(PASTA) else "a pasta nao existe")
	return _cena


## Serve: qualquer modelo dentro de balada/ (menos carros) ou com "nub" no nome.
static func _procurar(pasta: String, na_balada: bool, achados: Array[String]) -> void:
	for nome: String in ResourceLoader.list_directory(pasta):
		if nome.ends_with("/"):
			var sub: String = nome.trim_suffix("/")
			if not sub.begins_with(".") and sub not in ["carros", "natureza", "personagens", "texturas", "musicas"]:
				_procurar(pasta.path_join(sub), na_balada or sub.to_lower() in ["balada", "nub"], achados)
		elif nome.get_extension().to_lower() in ["fbx", "glb", "gltf"] and (na_balada or nome.to_lower().contains("nub")):
			achados.append(pasta.path_join(nome))


func _ready() -> void:
	_b = atraso
	var cena: PackedScene = cena_do_gato()
	_modelo = cena.instantiate() as Node3D if cena != null else _gato_simples()
	add_child(_modelo)
	if cena != null:
		_ajustar_tamanho()
	for a: AnimationPlayer in _modelo.find_children("*", "AnimationPlayer", true, false):
		a.active = false
	var achados: Array[Node] = _modelo.find_children("*", "Skeleton3D", true, false)
	if achados.is_empty():
		return
	_esq = achados[0]
	var pelo := StandardMaterial3D.new()
	pelo.albedo_color = cor
	pelo.roughness = 0.85
	for m: MeshInstance3D in _modelo.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).begins_with("Nub_body") or String(m.name).begins_with("Nub_eyes"):
			m.set_surface_override_material(0, pelo)
		m.visibility_range_end = 70.0
	_rosto()


## So para arquivo de outro nome: mede pelos ossos e deixa com 1,5 m.
## Os arquivos oficiais do NUB ja vem no tamanho certo.
func _ajustar_tamanho() -> void:
	if _arquivo.get_file().to_lower() in ["naked_nub.fbx", "pink_nub.fbx"]:
		return
	var esqueletos: Array[Node] = _modelo.find_children("*", "Skeleton3D", true, false)
	if esqueletos.is_empty():
		return
	var esqueleto := esqueletos[0] as Skeleton3D
	var t: Transform3D = global_transform.affine_inverse() * esqueleto.global_transform
	var baixo: float = INF
	var alto: float = -INF
	for osso: int in range(esqueleto.get_bone_count()):
		var y: float = (t * esqueleto.get_bone_global_rest(osso).origin).y
		baixo = minf(baixo, y)
		alto = maxf(alto, y)
	var altura: float = alto - baixo
	if altura > 0.001 and (altura < 0.8 or altura > 2.6):
		_modelo.scale *= 1.4 / altura
		print("Gato NUB: tamanho corrigido (os ossos tinham %.2f m)" % altura)


## O arquivo vem sem a textura do rosto: olhos, nariz e boca presos a cabeca.
func _rosto() -> void:
	if _esq.find_bone("Head") < 0:
		return
	var cabeca := BoneAttachment3D.new()
	_esq.add_child(cabeca)
	cabeca.bone_name = "Head"
	var rel := Transform3D.IDENTITY
	var no: Node = _esq
	while no != _modelo and no is Node3D:
		rel = (no as Node3D).transform * rel
		no = no.get_parent()
	var repouso: Transform3D = rel * _esq.get_bone_global_rest(_esq.find_bone("Head"))
	var preto := _liso(Color(0.04, 0.03, 0.05))
	var brilho := _liso(Color.WHITE)
	var rosa := _liso(Color(0.95, 0.45, 0.55))
	var pecas: Array = []
	for x: float in [-0.19, 0.19]:
		pecas.append([preto, Vector3(x, 1.085, 0.585), Vector3(0.12, 0.15, 0.04)])
		pecas.append([brilho, Vector3(x + 0.025, 1.12, 0.607), Vector3(0.035, 0.04, 0.012)])
		pecas.append([rosa, Vector3(x * 1.55, 0.985, 0.565), Vector3(0.1, 0.05, 0.02)])
	pecas.append([preto, Vector3(-0.033, 0.985, 0.60), Vector3(0.075, 0.022, 0.015)])
	pecas.append([preto, Vector3(0.033, 0.985, 0.60), Vector3(0.075, 0.022, 0.015)])
	pecas.append([rosa, Vector3(0, 1.02, 0.60), Vector3(0.04, 0.028, 0.02)])
	if dj:  # fone de ouvido
		for x: float in [-0.5, 0.5]:
			pecas.append([_liso(Color(0.1, 0.1, 0.12)), Vector3(x, 1.13, 0.1), Vector3(0.16, 0.3, 0.3)])
		pecas.append([_liso(Color(1.0, 0.52, 0.18)), Vector3(0, 1.5, 0.1), Vector3(0.95, 0.07, 0.1)])
	for d: Array in pecas:
		var bola := SphereMesh.new()
		bola.radius = 0.5
		bola.height = 1.0
		bola.radial_segments = 12
		bola.rings = 6
		var peca := MeshInstance3D.new()
		peca.mesh = bola
		peca.material_override = d[0]
		peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		peca.visibility_range_end = 40.0
		cabeca.add_child(peca)
		peca.transform = repouso.affine_inverse() * Transform3D(Basis.from_scale(d[2]), d[1])


func _liso(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.4
	return m


func _gato_simples() -> Node3D:
	var raiz := Node3D.new()
	var pelo := _liso(cor)
	var preto := _liso(Color(0.05, 0.04, 0.05))
	for d: Array in [[pelo, Vector3(0, 0.62, 0), Vector3(0.95, 1.0, 0.8)], [pelo, Vector3(-0.3, 1.18, 0), Vector3(0.22, 0.35, 0.18)],
			[pelo, Vector3(0.3, 1.18, 0), Vector3(0.22, 0.35, 0.18)], [preto, Vector3(-0.17, 0.8, 0.4), Vector3(0.11, 0.14, 0.05)],
			[preto, Vector3(0.17, 0.8, 0.4), Vector3(0.11, 0.14, 0.05)], [pelo, Vector3(-0.25, 0.1, 0.05), Vector3(0.3, 0.22, 0.4)],
			[pelo, Vector3(0.25, 0.1, 0.05), Vector3(0.3, 0.22, 0.4)]]:
		var bola := SphereMesh.new()
		bola.radius = 0.5
		bola.height = 1.0
		bola.radial_segments = 20   # o padrao (64) dava 4 mil triangulos por bola
		bola.rings = 10
		var peca := MeshInstance3D.new()
		peca.mesh = bola
		peca.visibility_range_end = 70.0
		peca.material_override = d[0]
		peca.transform = Transform3D(Basis.from_scale(d[2]), d[1])
		raiz.add_child(peca)
	return raiz


## Chamado pela balada so quando o jogador esta perto.
func dancar(delta: float) -> void:
	_b += delta * bpm / 60.0
	# longe: 15 poses por segundo; atras da camera: so conta o tempo
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var distancia: float = camera.global_position.distance_to(global_position)
		if distancia > 18.0:
			_espera -= delta
			if _espera > 0.0 or camera.is_position_behind(global_position + Vector3.UP):
				return
			_espera = randf_range(0.06, 0.075)
	if _esq == null:
		_modelo.position.y = absf(sin(_b * PI)) * 0.14
		_modelo.rotation.z = sin(_b * PI) * 0.14
		return
	var p: Dictionary = Dancas.pose(danca, _b)
	if dj:  # mexe nos toca-discos balancando a cabeca
		p = Dancas.pose("", _b)
		p.braco_e = Vector3(0.3, -0.45, 1.0)
		p.braco_d = Vector3(0.3, -0.45, 1.0)
		p.antebraco_e = Vector3(-0.1, -0.15 + 0.2 * sin(_b * TAU), 1.0)
		p.antebraco_d = Vector3(-0.1, -0.15 - 0.2 * sin(_b * TAU), 1.0)
		p.cabeca = Vector3(0.18 * absf(sin(_b * PI)), 0.0, 0.1 * sin(_b * PI * 0.5))
	Dancas.aplicar(_esq, Dancas.GATO, p, _modelo)
