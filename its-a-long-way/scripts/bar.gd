extends Node3D
## Interacao do bar do Celso: sentar no balcao para beber e jogar sinuca.
## O cidade.gd cria este no sozinho dentro de cada bar.

const Sons = preload("res://scripts/sons.gd")
const FALAS: Array[String] = [
	"Oxe, e essa estrada, como tá?", "Fiado só amanhã, viu?",
	"Em Tarrafas todo mundo se conhece.", "A mesa de sinuca tá te esperando.",
	"No meu tempo não tinha essa pressa.", "Vai devagar no quebra-molas!",
]
const RAIO: float = 0.045
const METADE := Vector2(0.63, 1.23)  # area de jogo da mesa (x, z)
const BEBIDAS: Array = [
	# nome, cor, copo (0 = xicara, 1 = copo, 2 = taca)
	["Café", Color(0.16, 0.07, 0.02), 0],
	["Vinho", Color(0.40, 0.01, 0.07), 2],
	["Cerveja", Color(0.95, 0.62, 0.05), 1],
	["Refrigerante", Color(0.20, 0.06, 0.03), 1],
	["Suco de caju", Color(0.98, 0.78, 0.22), 1],
	["Caldo de cana", Color(0.62, 0.68, 0.14), 1],
	["Água", Color(0.65, 0.85, 1.0, 0.6), 1],
	["Cajuína", Color(0.93, 0.62, 0.16), 1],
	["Água de coco", Color(0.86, 0.93, 0.82, 0.7), 1],
	["Guaraná", Color(0.72, 0.30, 0.04), 1],
	["Suco de acerola", Color(0.90, 0.14, 0.08), 1],
	["Suco de manga", Color(1.0, 0.56, 0.03), 1],
	["Limonada", Color(0.82, 0.90, 0.42), 1],
	["Chá mate", Color(0.45, 0.20, 0.03), 0],
]

var f: float = 1.0       # sentido da rua dentro do bar
var mesa := Vector3.ZERO

var _modo: String = ""   # "", "balcao" ou "sinuca"
var _jogador: Node3D
var _camera: Camera3D
var _camera_antes: Camera3D
var _texto: Label
var _banco: int = 0
var _copo: Node3D
var _liquido: MeshInstance3D
var _cheio: float = 0.0     # quanto resta no copo (0 a 1)
var _levanta: float = 0.0   # 0 = copo no balcao, 1 = na boca
var _segurando: bool = false
var _altura_liquido: float = 0.0
var _base_liquido: float = 0.0
var _escolhida: int = -1
var _mira_camera: Basis
var _painel: PanelContainer
var _nivel: ProgressBar
var _dica: Label
var _botoes: Array[Button] = []
var _bolas: Array[Dictionary] = []
var _taco: Node3D
var _mira: MeshInstance3D
var _angulo: float = 0.0
var _forca: float = 0.0
var _carregando: bool = false
var _tacadas: int = 0
var _esfera := SphereMesh.new()
var _audio: Dictionary = {}
var _celso: Node3D
var _fala: Label3D
var _fala_painel: Label
var _tempo_fala: float = 0.0
var _perto_antes: bool = false
var _gole: float = 0.0


func _ready() -> void:
	_camera = Camera3D.new()
	add_child(_camera)
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)
	_texto = Label.new()
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.add_theme_font_size_override("font_size", 22)
	_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	_texto.add_theme_constant_override("outline_size", 8)
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_texto.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_texto.offset_top = -36.0
	_texto.offset_bottom = -36.0
	_criar_painel(camada)
	_esfera.radius = RAIO
	_esfera.height = RAIO * 2.0
	_esfera.radial_segments = 10
	_esfera.rings = 5
	_montar_bolas()
	_taco = Node3D.new()
	add_child(_taco)
	_peca(_taco, _cilindro(0.008, 0.016, 1.3), Color(0.75, 0.55, 0.3), Vector3(0, 0, 0.65)).rotation.x = PI * 0.5
	var linha := BoxMesh.new()
	linha.size = Vector3(0.006, 0.002, 0.45)
	_mira = _peca(self, linha, Color(1, 1, 1), Vector3.ZERO)
	_taco.visible = false
	_mira.visible = false
	for nome: String in ["bola", "tabela", "cacapa", "servir", "gole", "copo"]:
		var toca := AudioStreamPlayer.new()
		toca.stream = Sons.criar(nome)
		toca.max_polyphony = 4
		toca.volume_db = -8.0
		add_child(toca)
		_audio[nome] = toca
	_criar_celso()


# ---------------- Seu Celso ----------------

## Idoso grisalho de camisa social verde, calca azul e sapato marrom.
func _criar_celso() -> void:
	_celso = Node3D.new()
	_celso.position = Vector3(-f * 3.45, -0.09, 3.2)
	_celso.rotation.y = f * PI * 0.5  # a frente dele (+Z) olha para o balcao
	add_child(_celso)
	var pele := Color(0.72, 0.50, 0.36)
	var camisa := Color(0.05, 0.40, 0.18)
	var calca := Color(0.09, 0.18, 0.45)
	var sapato := Color(0.30, 0.15, 0.06)
	var cabelo := Color(0.82, 0.82, 0.84)
	for x: float in [-1.0, 1.0]:
		_bloco_celso(Vector3(0.12 * x, 0.05, 0.05), Vector3(0.17, 0.1, 0.30), sapato)
		_bloco_celso(Vector3(0.12 * x, 0.52, 0), Vector3(0.18, 0.85, 0.2), calca)
		_bloco_celso(Vector3(0.33 * x, 1.33, 0), Vector3(0.12, 0.42, 0.16), camisa)
		_bloco_celso(Vector3(0.33 * x, 0.99, 0), Vector3(0.09, 0.28, 0.11), pele)
		_bloco_celso(Vector3(0.07 * x, 1.56, 0.12), Vector3(0.11, 0.05, 0.04), Color(0.95, 0.95, 0.92))  # gola
		_bloco_celso(Vector3(0.065 * x, 1.77, 0.14), Vector3(0.04, 0.04, 0.02), Color(0.08, 0.05, 0.04))  # olhos
		_bloco_celso(Vector3(0.145 * x, 1.75, -0.02), Vector3(0.03, 0.13, 0.24), cabelo)
	_bloco_celso(Vector3(0, 0.98, 0), Vector3(0.46, 0.07, 0.27), sapato)  # cinto
	_bloco_celso(Vector3(0, 1.29, 0), Vector3(0.52, 0.56, 0.26), camisa)
	for i: int in range(4):
		_bloco_celso(Vector3(0, 1.12 + i * 0.12, 0.135), Vector3(0.025, 0.025, 0.01), Color.WHITE)
	_bloco_celso(Vector3(0, 1.73, 0), Vector3(0.27, 0.31, 0.27), pele)
	_bloco_celso(Vector3(0, 1.90, -0.015), Vector3(0.30, 0.07, 0.29), cabelo)
	_bloco_celso(Vector3(0, 1.75, -0.14), Vector3(0.30, 0.24, 0.05), cabelo)
	_bloco_celso(Vector3(0, 1.66, 0.145), Vector3(0.13, 0.035, 0.03), cabelo)  # bigode
	_fala = Label3D.new()
	_fala.position = Vector3(0, 2.2, 0)
	_fala.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_fala.font_size = 48
	_fala.pixel_size = 0.004
	_fala.outline_size = 14
	_fala.width = 500.0
	_fala.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala.visibility_range_end = 25.0
	_celso.add_child(_fala)


func _bloco_celso(pos: Vector3, tam: Vector3, cor: Color) -> void:
	var caixa := BoxMesh.new()
	caixa.size = tam
	_peca(_celso, caixa, cor, pos)


func _falar(texto: String) -> void:
	_fala.text = texto
	_fala_painel.text = "Celso: " + texto
	_tempo_fala = 0.0


func _atualizar_celso(delta: float) -> void:
	_tempo_fala += delta
	var perto: bool = _livre() and to_local(_jogador.global_position).distance_to(_celso.position) < 5.0
	if perto and not _perto_antes:
		_falar("Opa! Chega mais, pode entrar.")
	_perto_antes = perto
	if _modo == "balcao" and _tempo_fala > 9.0:
		_falar(FALAS.pick_random())
	_fala.visible = _modo == "" and _tempo_fala < 5.0


func _caixa_estilo(cor: Color, borda: Color) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.border_color = borda
	e.set_border_width_all(2)
	e.set_corner_radius_all(10)
	e.set_content_margin_all(8)
	return e


func _botao(pai: Node, texto: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	var creme := Color(1.0, 0.93, 0.8)
	b.add_theme_color_override("font_color", creme)
	b.add_theme_stylebox_override("normal", _caixa_estilo(Color(0.19, 0.08, 0.23, 0.9), Color(0.6, 0.23, 0.4)))
	b.add_theme_stylebox_override("hover", _caixa_estilo(Color(1.0, 0.5, 0.2, 0.9), creme))
	b.add_theme_stylebox_override("pressed", _caixa_estilo(Color(0.85, 0.35, 0.12, 0.95), creme))
	pai.add_child(b)
	return b


## Cardapio na lateral esquerda, para nao tampar o balcao.
func _criar_painel(camada: CanvasLayer) -> void:
	_painel = PanelContainer.new()
	_painel.add_theme_stylebox_override("panel", _caixa_estilo(Color(0.12, 0.04, 0.16, 0.82), Color(1.0, 0.5, 0.2)))
	camada.add_child(_painel)
	_painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_painel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_painel.offset_left = 24.0
	_painel.offset_right = 370.0
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	_painel.add_child(coluna)
	var titulo := Label.new()
	titulo.text = "BAR DO CELSO"
	titulo.add_theme_font_size_override("font_size", 22)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.5, 0.2))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	var grade := GridContainer.new()
	grade.columns = 2
	coluna.add_child(grade)
	for i: int in range(BEBIDAS.size()):
		# teclas 1 a 9 e 0; as outras sao pelo mouse
		var numero: String = str((i + 1) % 10) + "  " if i < 10 else "     "
		var b: Button = _botao(grade, numero + BEBIDAS[i][0])
		b.custom_minimum_size.x = 160.0
		b.pressed.connect(_servir.bind(i))
		_botoes.append(b)
	_nivel = ProgressBar.new()
	_nivel.max_value = 1.0
	_nivel.step = 0.01
	_nivel.show_percentage = false
	_nivel.custom_minimum_size.y = 10.0
	coluna.add_child(_nivel)
	_fala_painel = Label.new()
	_fala_painel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fala_painel.custom_minimum_size = Vector2(210, 48)
	_fala_painel.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65))
	coluna.add_child(_fala_painel)
	_dica = Label.new()
	_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_dica)
	var beber: Button = _botao(coluna, "Beber  (segure ESPAÇO)")
	beber.button_down.connect(func() -> void: _segurando = true)
	beber.button_up.connect(func() -> void: _segurando = false)
	var sair: Button = _botao(coluna, "Levantar  (E)")
	sair.pressed.connect(_levantar)
	_painel.visible = false


## Na pausa o cardapio some para nao ficar por cima do menu.
func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_PAUSED and _painel != null:
		_painel.visible = false
		_segurando = false
	elif o_que == NOTIFICATION_UNPAUSED and _painel != null:
		_painel.visible = _modo == "balcao"


func _cilindro(cima: float, baixo: float, altura: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = cima
	m.bottom_radius = baixo
	m.height = altura
	m.radial_segments = 10
	m.rings = 1
	return m


func _peca(pai: Node, malha: Mesh, cor: Color, pos: Vector3) -> MeshInstance3D:
	var peca := MeshInstance3D.new()
	var tinta := StandardMaterial3D.new()
	tinta.albedo_color = cor
	tinta.roughness = 0.25
	if cor.a < 1.0:
		tinta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	peca.mesh = malha
	peca.material_override = tinta
	peca.position = pos
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	peca.visibility_range_end = 40.0
	pai.add_child(peca)
	return peca


func _livre() -> bool:
	_jogador = get_tree().get_first_node_in_group("jogador") as Node3D
	return _jogador != null and _jogador.is_visible_in_tree()


## O que da para fazer onde o jogador esta: "balcao", "sinuca" ou "".
func _perto() -> String:
	if not _livre():
		return ""
	var p: Vector3 = to_local(_jogador.global_position)
	for i: int in range(4):
		if Vector2(p.x + f * 1.65, p.z - (1.6 + i * 1.05)).length() < 1.0:
			_banco = i
			return "balcao"
	if Vector2(p.x - mesa.x, (p.z - mesa.z) * 0.6).length() < 1.6:
		return "sinuca"
	return ""


func _sentar_ou_jogar(qual: String) -> void:
	_modo = qual
	_camera_antes = get_viewport().get_camera_3d()
	_jogador.process_mode = Node.PROCESS_MODE_DISABLED
	_jogador.visible = false
	if qual == "balcao":
		var z: float = 1.6 + _banco * 1.05
		_camera.position = Vector3(-f * 1.75, 1.66, z)
		_camera.look_at(to_global(Vector3(-f * 3.0, 1.18, z)))
		_camera.fov = 62.0
		_mira_camera = _camera.basis
		_painel.visible = true
		_texto.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# o Celso vem ate na frente do banco escolhido
		_celso.create_tween().tween_property(_celso, "position:z", z, 0.8)
		_falar("Boa! Vai querer o quê?")
	else:
		_camera.position = mesa + Vector3(0, 2.36, 0)
		_camera.look_at(to_global(mesa), global_basis.x * -f)
		_camera.fov = 70.0
		# na sinuca os comandos ficam no alto, fora da mesa
		_texto.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_texto.grow_vertical = Control.GROW_DIRECTION_END
		_texto.offset_top = 16.0
		_carregando = false
		_forca = 0.0
		_angulo = 0.0
	_camera.current = true


func _levantar() -> void:
	if _modo == "balcao":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_modo = ""
	_painel.visible = false
	_texto.visible = true
	_texto.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_texto.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_texto.offset_top = -36.0
	_texto.offset_bottom = -36.0
	_taco.visible = false
	_mira.visible = false
	_tirar_copo()
	_texto.text = ""
	if _jogador != null and is_instance_valid(_jogador):
		_jogador.process_mode = Node.PROCESS_MODE_INHERIT
		_jogador.visible = true
	if _camera_antes != null and is_instance_valid(_camera_antes):
		_camera_antes.current = true


func _exit_tree() -> void:
	if _modo != "":
		_levantar()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or event.echo:
		return
	var tecla: int = (event as InputEventKey).keycode
	if _modo == "":
		if event.pressed and tecla == KEY_E:
			var qual: String = _perto()
			if qual != "":
				_sentar_ou_jogar(qual)
				get_viewport().set_input_as_handled()
		return
	if tecla == KEY_ESCAPE or tecla == KEY_O:
		return  # pausa e graficos continuam funcionando
	get_viewport().set_input_as_handled()
	if _modo == "balcao" and tecla == KEY_SPACE:
		_segurando = event.pressed
		return
	if _modo == "sinuca" and tecla == KEY_SPACE:
		if event.pressed and _paradas():
			_carregando = true
			_forca = 0.0
		elif not event.pressed and _carregando:
			_tacar()
		return
	if not event.pressed:
		return
	if tecla == KEY_E:
		_levantar()
	elif _modo == "balcao":
		if tecla >= KEY_1 and tecla <= KEY_9:
			_servir(tecla - KEY_1)
		elif tecla == KEY_0:
			_servir(9)
	elif tecla == KEY_R:
		_montar_bolas()


func _process(delta: float) -> void:
	_atualizar_celso(delta)
	if _modo == "":
		var qual: String = _perto()
		if qual == "balcao":
			_texto.text = "E  -  sentar no balcão"
		elif qual == "sinuca":
			_texto.text = "E  -  jogar sinuca"
		else:
			_texto.text = ""
	elif _modo == "balcao":
		_atualizar_bebida(delta)
	else:
		_jogar_sinuca(delta)


# ---------------- Bebidas ----------------

func _tirar_copo() -> void:
	if _copo != null:
		_copo.queue_free()
		_copo = null
	_cheio = 0.0
	_levanta = 0.0
	_segurando = false
	_escolhida = -1


func _lugar_do_copo() -> Vector3:
	return Vector3(-f * 2.32, 1.19, 1.6 + _banco * 1.05)


func _servir(qual: int) -> void:
	if _levanta > 0.05:
		return  # primeiro abaixe o copo
	_tirar_copo()
	_escolhida = qual
	var dados: Array = BEBIDAS[qual]
	var tipo: int = dados[2]
	var vidro := Color(0.85, 0.92, 1.0, 0.22)
	var louca := Color(0.95, 0.94, 0.9)
	_copo = Node3D.new()
	_copo.scale = Vector3.ONE * 1.35
	add_child(_copo)
	var altura: float = [0.08, 0.17, 0.09][tipo]
	_base_liquido = 0.11 if tipo == 2 else 0.006
	_altura_liquido = altura * 0.85
	if tipo == 2:  # pe da taca
		_peca(_copo, _cilindro(0.045, 0.05, 0.008), Color(vidro, 0.5), Vector3(0, 0.004, 0))
		_peca(_copo, _cilindro(0.008, 0.008, 0.11), Color(vidro, 0.5), Vector3(0, 0.06, 0))
	if tipo == 0:  # xicara aberta, pires e asa
		var parede: CylinderMesh = _cilindro(0.052, 0.04, altura)
		parede.cap_top = false
		var xicara: MeshInstance3D = _peca(_copo, parede, louca, Vector3(0, altura * 0.5, 0))
		(xicara.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		_peca(_copo, _cilindro(0.085, 0.07, 0.008), louca, Vector3(0, 0.0, 0))
		var asa := TorusMesh.new()
		asa.inner_radius = 0.018
		asa.outer_radius = 0.03
		_peca(_copo, asa, louca, Vector3(0.06, 0.042, 0)).rotation.x = PI * 0.5
	else:
		_peca(_copo, _cilindro(0.046, 0.040, altura), vidro, Vector3(0, _base_liquido + altura * 0.5, 0))
	_liquido = _peca(_copo, _cilindro(0.041, 0.035, _altura_liquido), dados[1], Vector3.ZERO)
	if dados[0] == "Cerveja":
		_peca(_liquido, _cilindro(0.042, 0.042, 0.028), Color(1.0, 0.98, 0.9), Vector3(0, _altura_liquido * 0.5, 0))
	_cheio = 1.0
	_nivel_do_liquido()
	_audio.servir.play()
	get_tree().create_timer(0.75, false).timeout.connect(_audio.copo.play)
	_falar({"Café": "Passado agorinha.", "Vinho": "Esse é do bom.",
		"Cerveja": "Gelada! Mas depois não vai dirigir, hein?", "Refrigerante": "Saindo um bem gelado.",
		"Suco de caju": "Caju do meu quintal.", "Caldo de cana": "Moído na hora!",
		"Água": "Água é por conta da casa.", "Cajuína": "Essa é do Cariri!",
		"Água de coco": "Coco gelado, direto do pé."}.get(dados[0], "Saindo no capricho!"))
	# o copo chega deslizando pelo balcao
	var lugar: Vector3 = _lugar_do_copo()
	_copo.position = lugar + Vector3(0, 0, 0.7)
	_copo.create_tween().tween_property(_copo, "position", lugar, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _nivel_do_liquido() -> void:
	_liquido.visible = _cheio > 0.01
	_liquido.scale.y = maxf(_cheio, 0.01)
	_liquido.position.y = _base_liquido + _altura_liquido * _cheio * 0.5


func _atualizar_bebida(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # volta depois da pausa
	var quer: bool = _segurando and _cheio > 0.0
	_levanta = move_toward(_levanta, 1.0 if quer else 0.0, delta * 2.2)
	var p: float = smoothstep(0.0, 1.0, _levanta)
	if _copo != null and (_levanta > 0.0 or quer):
		var boca: Vector3 = _camera.position + Vector3(-f * 0.34, -0.24, 0)
		_copo.position = _lugar_do_copo().lerp(boca, p)
		_copo.rotation.z = f * 0.55 * p  # inclina na direcao do rosto
	if quer and _levanta >= 1.0:
		_cheio = maxf(_cheio - delta / 3.0, 0.0)
		_gole -= delta
		if _gole <= 0.0:
			_gole = 0.6
			_audio.gole.play()
		if _cheio <= 0.0:
			_audio.copo.play()
			_falar("Matou a sede? Peça outra!")
		_nivel_do_liquido()
	# a cabeca vai um pouco para tras enquanto bebe
	_camera.basis = _mira_camera * Basis(Vector3.RIGHT, 0.09 * p)

	for i: int in range(_botoes.size()):
		_botoes[i].modulate = Color(1.3, 1.15, 0.8) if i == _escolhida else Color.WHITE
	_nivel.value = _cheio
	if _escolhida < 0:
		_dica.text = "Escolha uma bebida"
	elif _cheio <= 0.0:
		_dica.text = "Acabou! Peça outra."
	else:
		_dica.text = BEBIDAS[_escolhida][0]


# ---------------- Sinuca ----------------

func _montar_bolas() -> void:
	for bola: Dictionary in _bolas:
		bola.no.queue_free()
	_bolas.clear()
	_tacadas = 0
	_nova_bola(Vector2(0, -0.7), Color.WHITE)
	var cores: Array[Color] = [Color(0.95, 0.78, 0.05), Color(0.05, 0.15, 0.75), Color(0.8, 0.05, 0.05),
		Color(0.4, 0.05, 0.5), Color(0.95, 0.42, 0.02), Color(0.03, 0.03, 0.03)]
	var k: int = 0
	for fila: int in range(5):
		for j: int in range(fila + 1):
			_nova_bola(Vector2((j - fila * 0.5) * 0.093, 0.4 + fila * 0.081), cores[k % cores.size()])
			k += 1


func _nova_bola(pos: Vector2, cor: Color) -> void:
	var no: MeshInstance3D = _peca(self, _esfera, cor, mesa + Vector3(pos.x, 0.875, pos.y))
	_bolas.append({"no": no, "pos": pos, "vel": Vector2.ZERO, "fora": false})


func _paradas() -> bool:
	for bola: Dictionary in _bolas:
		if bola.vel != Vector2.ZERO:
			return false
	return true


func _tacar() -> void:
	_carregando = false
	_bolas[0].vel = Vector2(sin(_angulo), cos(_angulo)) * lerpf(0.4, 5.5, _forca)
	_tacadas += 1
	_audio.bola.play()
	_forca = 0.0


func _jogar_sinuca(delta: float) -> void:
	for passo: int in range(6):
		_fisica(delta / 6.0)
	var paradas: bool = _paradas()
	var restam: int = 0
	for i: int in range(1, _bolas.size()):
		if not _bolas[i].fora:
			restam += 1
	if paradas:
		if _bolas[0].fora:  # a branca volta se cair
			_bolas[0].fora = false
			_bolas[0].pos = Vector2(0, -0.7)
			_bolas[0].no.visible = true
		var giro: float = 0.0  # so A/D: as setas ajustam a primeira pessoa
		if Input.is_key_pressed(KEY_A):
			giro += 1.0
		if Input.is_key_pressed(KEY_D):
			giro -= 1.0
		var fino: float = 0.2 if Input.is_key_pressed(KEY_SHIFT) else 1.2
		# com a camera virada, "A" gira a mira para a esquerda da tela
		_angulo += clampf(giro, -1.0, 1.0) * fino * delta
		if _carregando:
			_forca = minf(_forca + delta * 0.7, 1.0)
	for bola: Dictionary in _bolas:
		bola.no.position = mesa + Vector3(bola.pos.x, 0.875, bola.pos.y)
	_taco.visible = paradas
	_mira.visible = paradas
	if paradas:
		var dir := Vector3(sin(_angulo), 0, cos(_angulo))
		var branca: Vector3 = _bolas[0].no.position
		_taco.position = branca - dir * (0.07 + _forca * 0.3) + Vector3(0, 0.03, 0)
		_taco.rotation.y = atan2(-dir.x, -dir.z)
		_mira.position = branca + dir * 0.3
		_mira.rotation.y = _angulo
	var barra: String = "|".repeat(roundi(_forca * 20.0))
	var fim: String = "Mesa limpa! R joga de novo" if restam == 0 else "Bolas: %d" % restam
	_texto.text = "%s    Tacadas: %d    Força: %s\nA/D mirar (Shift devagar)   Segure ESPAÇO e solte   R reiniciar   E sair" % [fim, _tacadas, barra]


func _fisica(dt: float) -> void:
	for bola: Dictionary in _bolas:
		if bola.fora:
			continue
		var v: Vector2 = bola.vel
		v = v.move_toward(Vector2.ZERO, (0.25 + v.length() * 0.45) * dt)
		var p: Vector2 = bola.pos + v * dt
		# cacapas: cantos e meio das laterais compridas
		var cacapa: bool = false
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			if p.distance_to(c * METADE) < 0.11:
				cacapa = true
		if cacapa:
			_audio.cacapa.play()
			bola.fora = true
			bola.vel = Vector2.ZERO
			bola.no.visible = false
			continue
		for eixo: int in range(2):
			var limite: float = METADE[eixo] - RAIO
			if absf(p[eixo]) > limite:
				if absf(v[eixo]) > 0.25:
					_audio.tabela.play()
				p[eixo] = signf(p[eixo]) * limite
				v[eixo] = -v[eixo] * 0.8
		bola.pos = p
		bola.vel = v
	for i: int in range(_bolas.size()):
		for j: int in range(i + 1, _bolas.size()):
			var a: Dictionary = _bolas[i]
			var b: Dictionary = _bolas[j]
			if a.fora or b.fora:
				continue
			var d: Vector2 = b.pos - a.pos
			var dist: float = d.length()
			if dist >= RAIO * 2.0 or dist < 0.0001:
				continue
			var n: Vector2 = d / dist
			var sobra: float = RAIO * 2.0 - dist
			a.pos -= n * sobra * 0.5
			b.pos += n * sobra * 0.5
			var troca: float = (a.vel - b.vel).dot(n) * 0.97
			if troca > 0.15:
				_audio.bola.play()
			if troca > 0.0:
				a.vel -= n * troca
				b.vel += n * troca
