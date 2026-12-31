extends Node
## Combustivel, abastecimento no posto, buzina (F), salvar nos 2 jogos e as
## placas verdes de Tarrafas. O menu.gd cria este no sozinho.

const Colisao = preload("res://scripts/colisao.gd")
const Sons = preload("res://scripts/sons.gd")
const Aviso = preload("res://scripts/aviso_combustivel.gd")
const Saves = preload("res://scripts/saves.gd")
const Oficina = preload("res://scripts/oficina.gd")
var oficina: Node
const Aventuras = preload("res://scripts/aventuras/aventuras.gd")
var aventuras: Node
## true = o jogo atual tambem salva sozinho (ao pausar, sair e a cada 10 s).
## false = so salva quando voce clicar em Salvar.
const AUTOSALVAR: bool = true
const AUTONOMIA: float = 4000.0    # metros com o tanque cheio
const VEL_RESERVA: float = 2.5     # m/s sem combustivel (da para chegar no posto)
const ALCANCE_BOMBA: float = 3.2   # distancia do centro do carro ate a bomba
const PLACA_ANTES: float = 150.0   # a placa fica a tantos metros da cidade

var tanque: float = 1.0
var metros: float = 0.0
var entregas: Node
var velocimetro: Control
var slot: int = 0  # jogo aberto (0 = ainda no menu inicial)
var hud: bool = true  # o menu muda nas Configuracoes
var _carro: CharacterBody3D
var _jogador: Node3D
var _gerador: Node3D
var _ativo: bool = false
var _pronto: bool = false
var _ultima := Vector3.ZERO
var _tempo: float = 0.0
var _aviso: PanelContainer
var _buzina := AudioStreamPlayer.new()
var _placas: Dictionary = {}       # z -> placa
var _verde: StandardMaterial3D
var _branco: StandardMaterial3D
var _cinza: StandardMaterial3D


func _ready() -> void:
	process_physics_priority = 100  # roda depois do carro
	_buzina.stream = Sons.criar("buzina")
	_buzina.volume_db = -6.0
	add_child(_buzina)
	var camada := CanvasLayer.new()
	add_child(camada)
	_aviso = Aviso.new()
	camada.add_child(_aviso)
	_verde = _tinta(Color(0.0, 0.40, 0.23))
	_branco = _tinta(Color(0.93, 0.95, 0.93))
	for m: StandardMaterial3D in [_verde, _branco]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
	_cinza = _tinta(Color(0.45, 0.47, 0.5))
	oficina = Oficina.new()
	oficina.viagem = self
	add_child(oficina)
	var radar: Node = preload("res://scripts/radar.gd").new()
	radar.viagem = self
	add_child(radar)
	aventuras = Aventuras.new()
	aventuras.name = "Aventuras"
	aventuras.viagem = self
	add_child(aventuras)


## Chamado pelo menu antes da capa. Nao move nada: a capa fica sempre no posto.
func preparar(carro: Node3D, jogador: Node3D) -> void:
	_carro = carro as CharacterBody3D
	_jogador = jogador
	for no: Node in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if no.has_method("_x_estrada"):
			_gerador = no
			break
	if entregas != null:
		entregas.preparar(_carro, _jogador, _gerador)


## Abre um dos jogos. "novo" = comeca do posto com o tanque cheio.
func abrir(numero: int, novo: bool) -> void:
	if _carro == null:
		return
	slot = numero
	var dados: Dictionary = {} if novo else Saves.ler(numero)
	tanque = clampf(float(dados.get("tanque", 1.0)), 0.0, 1.0)
	metros = float(dados.get("metros", 0.0))
	oficina.importar(dados)
	aventuras.importar(dados)
	var lugar: Variant = dados.get("carro")
	if lugar is Transform3D and _gerador != null:
		_ir_para(lugar)
	if entregas != null:
		entregas.importar(dados)
	_ultima = _carro.global_position
	_pronto = true
	Saves.marcar_ultimo(numero)
	if novo:
		salvar()


## Multiplayer: comeca na vaga, tanque cheio, sem mexer nos jogos salvos (slot -1).
func abrir_multi(lugar: Transform3D) -> void:
	if _carro == null:
		return
	slot = -1
	tanque = 1.0
	metros = 0.0
	oficina.importar({})
	aventuras.importar({})
	_ir_para(lugar)
	if entregas != null:
		entregas.importar({})
	_ultima = _carro.global_position
	_pronto = true


## Leva carro e personagem para o ponto salvo.
func _ir_para(lugar: Transform3D) -> void:
	_carro.global_transform = lugar
	_carro.velocity = Vector3.ZERO
	if _carro.global_basis.z.z > 0.0:  # a frente do carro e -Z
		_carro.rotate_y(PI)
	if _jogador != null:
		var giro := Basis(Vector3.UP, _carro.global_rotation.y)
		_jogador.global_position = _carro.global_position + giro * Vector3(2.2, 0.2, 0.0)
		_jogador.rotation.y = _carro.global_rotation.y
		_jogador.set("_alvo_yaw", _carro.global_rotation.y)
	# cria o mundo em volta do carro antes de mostrar
	_gerador._atualizar_chunks()
	while not _gerador._fila_decoracoes.is_empty():
		_gerador._decorar_proximo()


## Salva no jogo "destino" (0 = o que esta aberto) e passa a continuar nele.
func salvar(destino: int = 0) -> bool:
	var numero: int = destino if destino > 0 else slot
	if numero <= 0 or not _pronto or not is_instance_valid(_carro) or _carro.global_position.y < -2.0:
		return false
	var dados: Dictionary = {
		"carro": _carro.global_transform,
		"tanque": tanque,
		"metros": metros,
		"lugar": _nome_do_lugar(),
		"quando": Saves.agora(),
	}
	dados.merge(oficina.exportar())
	dados.merge(aventuras.exportar())
	if entregas != null:
		dados.merge(entregas.exportar())
	if not Saves.gravar(numero, dados):
		return false
	slot = numero
	Saves.marcar_ultimo(numero)
	return true


func autosalvar() -> void:
	if AUTOSALVAR:
		salvar()


func _nome_do_lugar() -> String:
	if _gerador == null:
		return "Na estrada"
	var indice: int = int(floor(_carro.global_position.z / 40.0))
	if _gerador._cidade.eh_cidade(indice):
		return "Em Tarrafas"
	return "No posto" if _gerador._tem_posto(indice) else "Na estrada"


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_CLOSE_REQUEST:
		autosalvar()


## Chamado pelo menu a cada quadro. "ativo" = jogando (sem capa nem pausa).
func atualizar(painel: Control, ativo: bool, delta: float) -> void:
	velocimetro = painel
	_ativo = ativo and _pronto
	var dirigindo: bool = _ativo and _carro.get("_dirigindo") == true
	var buzinar: bool = dirigindo and Input.is_physical_key_pressed(KEY_F)
	if buzinar != _buzina.playing:
		if buzinar:
			_buzina.play()
		else:
			_buzina.stop()
	if not dirigindo:
		_aviso.mostrar("", tanque)
	if _carro != null:
		_atualizar_placas()  # tambem aparecem na capa
	if not _ativo:
		return
	var passo: Vector3 = _carro.global_position - _ultima
	passo.y = 0.0
	_ultima = _carro.global_position
	if passo.length() < 5.0:
		metros += passo.length()
	if dirigindo and passo.length() < 5.0:
		tanque = maxf(tanque - passo.length() / AUTONOMIA, 0.0)
	var estado: String = ""
	var bomba: float = _distancia_bomba() if dirigindo else INF
	if bomba <= ALCANCE_BOMBA:
		if absf(float(_carro.get("_velocidade_atual"))) > 0.5:
			estado = "pare" if tanque < 0.95 else ""
		elif tanque < 1.0:
			tanque = minf(tanque + delta * 0.25, 1.0)
			estado = "abastecendo"
		else:
			estado = "cheio"
	elif bomba < 14.0 and tanque < 0.95:  # no patio, mas longe da bomba
		estado = "bomba"
	elif tanque <= 0.0:
		estado = "vazio"
	elif tanque < 0.2:
		estado = "reserva"
	_aviso.mostrar(estado if hud else "", tanque)
	velocimetro.set("tanque", tanque)
	_tempo += delta
	if _tempo > 10.0:
		_tempo = 0.0
		autosalvar()


func _physics_process(_delta: float) -> void:
	if tanque > 0.0 or not _ativo or get_tree().paused:
		return
	var plano := Vector2(_carro.velocity.x, _carro.velocity.z).limit_length(VEL_RESERVA)
	_carro.velocity.x = plano.x
	_carro.velocity.z = plano.y


## Distancia no chao ate a bomba mais proxima (INF se nao ha posto perto).
func _distancia_bomba() -> float:
	var menor: float = INF
	if _gerador == null:
		return menor
	var indice: int = int(floor(_carro.global_position.z / 40.0))
	for i: int in [indice - 1, indice, indice + 1]:
		var chunk: Node = _gerador._chunks.get(i)
		if chunk == null:
			continue
		var posto: Node = chunk.get_node_or_null("PostoCombustivel")
		if posto == null:
			continue
		for no: Node in posto.get_children():
			if no is StaticBody3D and no.position.x < 0.0:  # as bombas ficam deste lado
				var d: Vector3 = (no as Node3D).global_position - _carro.global_position
				menor = minf(menor, Vector2(d.x, d.z).length())
	return menor


# ---------------- Placas verdes ----------------

func _atualizar_placas() -> void:
	if _gerador == null:
		return
	var cidade: RefCounted = _gerador._cidade
	var periodo: float = cidade.PERIODO * 40.0
	var z: float = _carro.global_position.z
	var volta: int = int(floor((z - cidade.PRIMEIRA * 40.0) / periodo))
	var perto: Dictionary = {}
	for k: int in [volta - 1, volta, volta + 1]:
		var inicio: float = cidade.PRIMEIRA * 40.0 + k * periodo
		if k < 0:
			continue  # antes da primeira nao ha cidade
		var onde: float = inicio - PLACA_ANTES
		if absf(onde - z) < 260.0:
			perto[onde] = inicio
	for chave: float in _placas.keys():
		if not perto.has(chave):
			_placas[chave].queue_free()
			_placas.erase(chave)
	for chave: float in perto:
		if not _placas.has(chave):
			_placas[chave] = _criar_placa(chave)


func _criar_placa(z: float) -> Node3D:
	var no := Node3D.new()
	var angulo: float = atan2(_gerador._x_estrada(z + 0.5) - _gerador._x_estrada(z - 0.5), 1.0)
	no.position = Vector3(_gerador._x_estrada(z), 0.0, z)
	no.rotation.y = angulo + PI  # de frente para quem vai rumo ao por do sol
	add_child(no)
	for x: float in [-6.6, 6.6]:
		_caixa(no, _cinza, Vector3(x, 3.4, 0), Vector3(0.28, 6.8, 0.28))
		Colisao.coluna(no, Vector3(x, 0.0, 0), 0.3, 6.8)
	_caixa(no, _cinza, Vector3(0, 6.75, -0.1), Vector3(13.5, 0.2, 0.2))
	_caixa(no, _branco, Vector3(0, 5.55, 0.02), Vector3(8.4, 2.7, 0.08))
	_caixa(no, _verde, Vector3(0, 5.55, 0.04), Vector3(8.2, 2.5, 0.08))
	# o bar fica no segundo quarteirao de cada ponta
	var linhas: Array = [["TARRAFAS", PLACA_ANTES], ["BAR DO CELSO", PLACA_ANTES + 60.0]]
	var posto: float = _proximo_posto(z)
	if posto > 0.0:
		linhas.append(["POSTO", posto])
	linhas.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for i: int in range(linhas.size()):
		var y: float = 6.3 - i * 0.75
		var metros: int = roundi(linhas[i][1] / 10.0) * 10
		var distancia: String = "%d m" % metros if metros < 1000 else ("%.1f km" % (metros / 1000.0)).replace(".", ",")
		_letra(no, linhas[i][0], Vector3(-3.8, y, 0.11), HORIZONTAL_ALIGNMENT_LEFT)
		_letra(no, distancia, Vector3(3.8, y, 0.11), HORIZONTAL_ALIGNMENT_RIGHT)
	return no


func _proximo_posto(z: float) -> float:
	var indice: int = int(floor(z / 40.0))
	for passo: int in range(1, 40):
		var i: int = indice + passo
		if _gerador._tem_posto(i):
			return absf(i * 40.0 + 20.0 - z)
	return 0.0


func _letra(pai: Node3D, texto: String, pos: Vector3, lado: HorizontalAlignment) -> void:
	var l := Label3D.new()
	l.text = texto
	l.font_size = 96
	l.pixel_size = 0.0068
	l.outline_size = 0
	l.double_sided = false
	l.horizontal_alignment = lado
	l.position = pos
	pai.add_child(l)


func _caixa(pai: Node3D, material: Material, pos: Vector3, tam: Vector3) -> void:
	var malha := BoxMesh.new()
	malha.size = tam
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.material_override = material
	peca.position = pos
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(peca)


func _tinta(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.9
	return m
