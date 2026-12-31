extends Node
## Entregas: pegue no Bar do Celso ou no supermercado (F), a carga vai no banco
## do passageiro e voce entrega na porta da casa (F). O menu.gd cria este no.

const Tema = preload("res://scripts/tema_painel.gd")
const Ruas = preload("res://scripts/ruas.gd")
const Cidade = preload("res://scripts/cidade.gd")
const Saves = preload("res://scripts/saves.gd")
## Onde a carga fica no carro (x = direita, y = altura, z negativo = frente).
## Ajuste aqui se ela ficar atravessando o banco.
const BANCO_PASSAGEIRO := Vector3(0.38, 0.78, 0.15)
const ALCANCE_RETIRADA: float = 2.4
const ALCANCE_PORTA: float = 4.0
## nome, formato
const CARGAS: Dictionary = {
	"bar": [["Marmita do Celso", "marmita"], ["Engradado de cajuína", "engradado"],
		["Garrafa de café", "termica"], ["Caldo de cana", "garrafas"], ["Pastéis quentinhos", "saco"]],
	"mercado": [["Sacola de compras", "sacola"], ["Caixa de remédios", "remedio"],
		["Pacote pequeno", "pacote"], ["Saco de farinha", "farinha"], ["Bolo de aniversário", "bolo"],
		["Pizza", "pizza"], ["Buquê de flores", "flores"]],
}

var dinheiro: int = 20
var carga: Dictionary = {}       # {} = sem entrega
var viagem: Node                 # para o galao de gasolina
var ligado: bool = false         # opcao "Cidade nova"
var _carro: Node3D
var _jogador: Node3D
var _gerador: Node3D
var _objeto: Node3D
var _marca: MeshInstance3D
var _camada: CanvasLayer
var _quadro: PanelContainer
var _texto_quadro: Label
var _seta: Polygon2D
var _painel: PanelContainer
var _ofertas_caixa: VBoxContainer
var _ofertas: Array[Dictionary] = []
var _dica: Label
var _aberto: bool = false
var _recado: String = ""
var _tempo_recado: float = 0.0


func _ready() -> void:
	add_to_group("entregas")
	ligado = Saves.cidade_nova()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = 110  # depois do carro
	_camada = CanvasLayer.new()
	_camada.layer = 19
	_camada.visible = false
	add_child(_camada)
	_quadro = PanelContainer.new()
	_quadro.add_theme_stylebox_override("panel", Tema.caixa(Color(0.12, 0.04, 0.16, 0.82), Tema.LARANJA))
	_quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quadro.position = Vector2(16, 16)
	_camada.add_child(_quadro)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	_quadro.add_child(linha)
	var bussola := Control.new()
	bussola.custom_minimum_size = Vector2(34, 34)
	linha.add_child(bussola)
	_seta = Polygon2D.new()
	_seta.polygon = PackedVector2Array([Vector2(0, -17), Vector2(12, 13), Vector2(0, 7), Vector2(-12, 13)])
	_seta.color = Tema.LARANJA
	_seta.position = Vector2(17, 17)
	bussola.add_child(_seta)
	_texto_quadro = Tema.texto("", 17, Tema.CREME)
	_texto_quadro.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	linha.add_child(_texto_quadro)
	_dica = Tema.dica(_camada)
	_painel = Tema.painel(_camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("ENTREGAS DISPONÍVEIS", 22, Tema.LARANJA))
	_ofertas_caixa = VBoxContainer.new()
	_ofertas_caixa.add_theme_constant_override("separation", 7)
	coluna.add_child(_ofertas_caixa)
	Tema.botao(coluna, "Agora não  (F)").pressed.connect(_fechar)
	_painel.visible = false
	_marca = MeshInstance3D.new()
	var facho := CylinderMesh.new()
	facho.top_radius = 0.6
	facho.bottom_radius = 0.6
	facho.height = 14.0
	facho.cap_top = false
	facho.cap_bottom = false
	_marca.mesh = facho
	var luz := StandardMaterial3D.new()
	luz.albedo_color = Color(0.4, 1.0, 0.5, 0.35)
	luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.cull_mode = BaseMaterial3D.CULL_DISABLED
	luz.disable_fog = true
	_marca.material_override = luz
	_marca.visible = false
	add_child(_marca)


func preparar(carro: Node3D, jogador: Node3D, gerador: Node3D) -> void:
	_carro = carro
	_jogador = jogador
	_gerador = gerador


func exportar() -> Dictionary:
	return {"dinheiro": dinheiro, "carga": carga.duplicate()}


func importar(dados: Dictionary) -> void:
	dinheiro = int(dados.get("dinheiro", 20))
	carga = (dados.get("carga", {}) as Dictionary).duplicate()
	if not carga.has("lat"):
		carga = {}  # entrega para um endereco que nao existe mais
	_criar_objeto()


# ---------------- Usado pelo supermercado ----------------

func gastar(valor: int) -> bool:
	if dinheiro < valor:
		return false
	dinheiro -= valor
	return true


func ganhar(valor: int) -> void:
	dinheiro += valor


func tanque_cheio() -> bool:
	return viagem != null and viagem.tanque > 0.99


func abastecer(quanto: float) -> void:
	if viagem != null:
		viagem.tanque = minf(viagem.tanque + quanto, 1.0)


# ---------------- Entregas ----------------

func _dirigindo() -> bool:
	return _carro != null and _carro.get("_dirigindo") == true


func _a_pe() -> bool:
	return _jogador != null and _jogador.is_visible_in_tree() and not _dirigindo()


func _distancia(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Ponto de retirada perto do jogador (ou null).
func _retirada() -> Node3D:
	if not _a_pe():
		return null
	for no: Node in get_tree().get_nodes_in_group("retirada"):
		if _distancia((no as Node3D).global_position, _jogador.global_position) < ALCANCE_RETIRADA:
			return no
	return null


func porta() -> Vector3:
	return Ruas.ponto(_gerador, carga.z, carga.lado, carga.lat, carga.face * Ruas.PORTA)


## Tres pedidos para casas da mesma cidade do ponto de retirada.
func criar_ofertas(origem: String, z: float) -> Array[Dictionary]:
	var periodo: float = Cidade.PERIODO * 40.0
	var inicio: float = Cidade.PRIMEIRA * 40.0
	var base: float = inicio + floorf((z - inicio) / periodo) * periodo
	var casas: Array[Dictionary] = []
	for n: int in Ruas.CRUZAMENTOS:
		for lado: int in [-1, 1]:
			for face: int in [-1, 1]:
				for k: int in range(Ruas.LOTES.size()):
					if Ruas.tem_praca(n, lado, face, Ruas.LOTES[k]):
						continue
					casas.append({"z": base + n * 40.0 + 20.0, "lado": lado, "face": face,
						"lat": Ruas.LOTES[k], "rua": Ruas.CRUZAMENTOS.find(n), "numero": Ruas.numero(lado, face, k)})
	casas.shuffle()
	var itens: Array = CARGAS[origem].duplicate()
	itens.shuffle()
	var lista: Array[Dictionary] = []
	for i: int in range(3):
		var casa: Dictionary = casas[i]
		var longe: float = absf(casa.z - z) + casa.lat
		casa.item = itens[i][0]
		casa.formato = itens[i][1]
		casa.endereco = "%s, %d" % [Ruas.NOMES[casa.rua], casa.numero]
		casa.valor = 8 + int(longe / 12.0) + randi_range(0, 4)
		casa.longe = longe
		lista.append(casa)
	return lista


func _abrir(origem: Node3D) -> void:
	_ofertas = criar_ofertas(origem.get_meta("origem"), origem.global_position.z)
	for filho: Node in _ofertas_caixa.get_children():
		_ofertas_caixa.remove_child(filho)
		filho.queue_free()
	for i: int in range(_ofertas.size()):
		var o: Dictionary = _ofertas[i]
		var b: Button = Tema.botao(_ofertas_caixa, "%d)  %s   —   R$ %d\n%s  •  %d m" % [i + 1, o.item, o.valor, o.endereco, roundi(o.longe)])
		b.pressed.connect(aceitar.bind(i))
	_aberto = true
	_painel.visible = true
	_jogador.process_mode = Node.PROCESS_MODE_DISABLED


func aceitar(i: int) -> void:
	carga = _ofertas[i].duplicate()
	_criar_objeto()
	_fechar()
	_avisar("Pegou: %s. Leve para o carro!" % carga.item)


func _fechar() -> void:
	if not _aberto:
		return
	_aberto = false
	_painel.visible = false
	if _jogador != null:
		_jogador.process_mode = Node.PROCESS_MODE_INHERIT
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func entregar() -> void:
	# bonus de direcao limpa (velocimetro)
	var carro: Node = get_tree().get_first_node_in_group("carro")
	var combo: float = float(carro.get_meta("combo", 1.0)) if carro != null else 1.0
	var premio: int = roundi(float(carga.valor) * combo)
	dinheiro += premio
	_avisar("Entregue! Você ganhou R$ %d" % premio)
	carga = {}
	_criar_objeto()


func _avisar(texto: String) -> void:
	_recado = texto
	_tempo_recado = 4.0


func _input(event: InputEvent) -> void:
	var tecla := event as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo or get_tree().paused or not _camada.visible:
		return
	if _aberto:
		if tecla.keycode >= KEY_1 and tecla.keycode <= KEY_3:
			aceitar(tecla.keycode - KEY_1)
		elif tecla.keycode == KEY_F or tecla.keycode == KEY_E:
			_fechar()
		get_viewport().set_input_as_handled()
		return
	if tecla.keycode != KEY_F or not _a_pe():
		return
	if not carga.is_empty() and _distancia(porta(), _jogador.global_position) < ALCANCE_PORTA:
		entregar()
	elif _retirada() != null:
		if carga.is_empty():
			_abrir(_retirada())
		else:
			_avisar("Entrega devolvida: %s" % carga.item)
			carga = {}
			_criar_objeto()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not ligado or _carro == null or _gerador == null or viagem == null or viagem.slot == 0:
		return
	_camada.visible = true
	if _aberto and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_tempo_recado -= delta
	var texto: String = "R$ %d" % dinheiro
	_seta.get_parent().visible = not carga.is_empty()
	_marca.visible = not carga.is_empty()
	var dica: String = ""
	if not carga.is_empty():
		var alvo: Vector3 = porta()
		var daqui: Node3D = _carro if _dirigindo() else _jogador
		texto += "   •   %s (R$ %d)\n%s  —  %d m" % [carga.item, carga.valor, carga.endereco, roundi(_distancia(alvo, daqui.global_position))]
		_marca.global_position = alvo + Vector3(0, 7.0, 0)
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			var local: Vector3 = camera.global_transform.affine_inverse() * alvo
			_seta.rotation = atan2(local.x, -local.z)
		if _distancia(alvo, daqui.global_position) < ALCANCE_PORTA:
			dica = "Desça do carro para entregar" if _dirigindo() else "F  -  entregar"
		elif _retirada() != null:
			dica = "F  -  devolver a entrega"
	elif _retirada() != null:
		dica = "F  -  pegar uma entrega"
	_texto_quadro.text = texto
	_dica.text = _recado if _tempo_recado > 0.0 else ("" if _aberto else dica)


## A carga anda com o jogador (na mao) ou no banco do passageiro.
func _physics_process(_delta: float) -> void:
	if _objeto == null or _carro == null or _jogador == null:
		return
	if not ligado:
		_objeto.visible = false
		return
	if _dirigindo():
		var base: Transform3D = _carro.global_transform
		var visual := _carro.get_node_or_null("VisualCarro") as Node3D
		if visual != null and _carro.get("_transform_visual") is Transform3D:  # balanca com a suspensao
			base = base * visual.transform * (_carro.get("_transform_visual") as Transform3D).affine_inverse()
		_objeto.global_transform = base * Transform3D(Basis.IDENTITY, BANCO_PASSAGEIRO)
		_objeto.visible = true
	else:
		var giro: Basis = _jogador.global_basis.orthonormalized()
		_objeto.global_transform = Transform3D(giro, _jogador.global_position + giro * Vector3(0.0, 1.0, -0.42))
		_objeto.visible = _jogador.is_visible_in_tree()


func _notification(o_que: int) -> void:
	if _camada != null and o_que == NOTIFICATION_PAUSED:
		_camada.visible = false
	elif _camada != null and o_que == NOTIFICATION_UNPAUSED:
		_camada.visible = ligado and viagem != null and viagem.slot > 0


# ---------------- Desenho das cargas ----------------

func _criar_objeto() -> void:
	if _objeto != null:
		_objeto.queue_free()
		_objeto = null
	if carga.is_empty():
		return
	_objeto = Node3D.new()
	add_child(_objeto)
	var papelao := Color(0.68, 0.47, 0.25)
	var branco := Color(0.95, 0.94, 0.9)
	var vermelho := Color(0.8, 0.08, 0.08)
	var verde := Color(0.1, 0.55, 0.2)
	match carga.formato:
		"pacote":
			_peca(Vector3(0, 0, 0), Vector3(0.28, 0.18, 0.24), papelao)
			_peca(Vector3(0, 0.092, 0), Vector3(0.05, 0.01, 0.25), Color(0.85, 0.75, 0.5))
		"pizza":
			_peca(Vector3(0, -0.05, 0), Vector3(0.4, 0.06, 0.4), papelao)
			_peca(Vector3(0, -0.015, 0), Vector3(0.22, 0.01, 0.22), vermelho)
		"marmita":
			_peca(Vector3(0, -0.04, 0), Vector3(0.24, 0.1, 0.18), Color(0.78, 0.8, 0.84))
			_peca(Vector3(0, 0.03, 0), Vector3(0.26, 0.03, 0.2), branco)
		"engradado":
			_peca(Vector3(0, -0.06, 0), Vector3(0.38, 0.12, 0.28), vermelho)
			for i: int in range(6):
				_peca(Vector3(-0.12 + (i % 3) * 0.12, 0.08, -0.06 + (i / 3) * 0.12), Vector3(0.06, 0.18, 0.06), Color(0.93, 0.62, 0.16))
		"termica":
			_peca(Vector3(0, 0.05, 0), Vector3(0.14, 0.32, 0.14), vermelho)
			_peca(Vector3(0, 0.24, 0), Vector3(0.1, 0.06, 0.1), Color(0.1, 0.1, 0.1))
		"garrafas":
			for x: float in [-0.08, 0.08]:
				_peca(Vector3(x, 0.02, 0), Vector3(0.11, 0.24, 0.11), Color(0.62, 0.68, 0.14))
				_peca(Vector3(x, 0.17, 0), Vector3(0.05, 0.06, 0.05), branco)
		"saco":
			_peca(Vector3(0, -0.01, 0), Vector3(0.22, 0.2, 0.16), Color(0.82, 0.68, 0.45))
			_peca(Vector3(0, 0.11, 0), Vector3(0.18, 0.05, 0.04), Color(0.72, 0.56, 0.34))
		"sacola":
			_peca(Vector3(0, -0.01, 0), Vector3(0.3, 0.24, 0.18), branco)
			_peca(Vector3(-0.06, 0.16, 0), Vector3(0.07, 0.14, 0.07), verde)
			_peca(Vector3(0.08, 0.13, 0.02), Vector3(0.1, 0.08, 0.1), Color(1.0, 0.55, 0.05))
		"remedio":
			_peca(Vector3(0, -0.03, 0), Vector3(0.22, 0.14, 0.16), branco)
			_peca(Vector3(0, 0.042, 0), Vector3(0.1, 0.008, 0.03), vermelho)
			_peca(Vector3(0, 0.042, 0), Vector3(0.03, 0.009, 0.1), vermelho)
		"farinha":
			_peca(Vector3(0, 0.01, 0), Vector3(0.28, 0.3, 0.2), Color(0.9, 0.86, 0.72))
			_peca(Vector3(0, 0.02, -0.102), Vector3(0.18, 0.12, 0.005), Color(0.1, 0.3, 0.7))
		"bolo":
			_peca(Vector3(0, -0.08, 0), Vector3(0.36, 0.02, 0.36), branco)
			_peca(Vector3(0, -0.01, 0), Vector3(0.28, 0.12, 0.28), Color(0.98, 0.65, 0.72))
			_peca(Vector3(0, 0.1, 0), Vector3(0.025, 0.1, 0.025), Color(1.0, 0.85, 0.2))
		"flores":
			_peca(Vector3(0, -0.03, 0), Vector3(0.14, 0.2, 0.14), Color(0.55, 0.75, 0.9))
			for i: int in range(5):
				var cor: Color = [vermelho, Color(1.0, 0.85, 0.2), Color(0.9, 0.3, 0.7)][i % 3]
				_peca(Vector3(-0.1 + i * 0.05, 0.14 + (i % 2) * 0.05, (i % 3 - 1) * 0.04), Vector3(0.08, 0.08, 0.08), cor)


func _peca(pos: Vector3, tam: Vector3, cor: Color) -> void:
	var malha := BoxMesh.new()
	malha.size = tam
	var tinta := StandardMaterial3D.new()
	tinta.albedo_color = cor
	var peca := MeshInstance3D.new()
	peca.mesh = malha
	peca.material_override = tinta
	peca.position = pos
	_objeto.add_child(peca)
