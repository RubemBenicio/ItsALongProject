extends Node
## Menu inicial (capa com o cenario do jogo) e menu de pausa translucido.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, chamado Menu,
## deixe-o como ULTIMO da lista e anexe este script.

const ARQUIVO: String = "user://dados.cfg"
const ROXO := Color(0.19, 0.08, 0.22)
const ROSA := Color(0.62, 0.24, 0.42)
const LARANJA := Color(1.0, 0.52, 0.18)
const CREME := Color(1.0, 0.91, 0.76)

var _estado: String = "carregando"
var _interface: Control
var _capa: Control
var _pausa: Control
var _janela: Control          # configuracoes / controles
var _janela_caixa: VBoxContainer
var _texto_distancia: Label
var _texto_distancia_pausa: Label
const Velocimetro = preload("res://scripts/velocimetro.gd")
var _velocimetro: Control
const Viagem = preload("res://scripts/viagem.gd")
var _viagem: Node
var _botao_salvar: Button
var _texto_hora: Label
var _texto_fps: Label
var _camera_capa: Camera3D
var _camera_jogo: Camera3D
var _enfeites: Node3D
var _jogador: Node3D
var _carro: Node3D
var _lugar_jogador: Transform3D
var _ultima_posicao: Vector3
var _metros: float = 0.0
var _sombras: bool = true
var _ver_fps: bool = false
var _ver_hud: bool = true  # velocimetro e avisos
var _abas: TabContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_carregar()
	_criar_interface()
	_interface.visible = false
	var painel := CanvasLayer.new()
	add_child(painel)
	_velocimetro = Velocimetro.new()
	painel.add_child(_velocimetro)
	_velocimetro.visible = false
	_viagem = Viagem.new()
	add_child(_viagem)
	var cortina := CanvasLayer.new()  # esconde a camera do boneco ate o menu abrir
	cortina.layer = 90
	var preto := ColorRect.new()
	preto.color = Color.BLACK
	cortina.add_child(preto)
	add_child(cortina)
	preto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Deixa jogador e carro assentarem no chao antes de congelar.
	for i: int in range(40):
		await get_tree().physics_frame
	_jogador = get_tree().get_first_node_in_group("jogador") as Node3D
	_carro = get_tree().get_first_node_in_group("carro") as Node3D
	_viagem.preparar(_carro, _jogador)
	_aplicar_sombras()
	_abrir_capa()
	await get_tree().process_frame
	await get_tree().process_frame
	var abrir: Tween = cortina.create_tween()
	abrir.tween_property(preto, "modulate:a", 0.0, 0.35)
	abrir.tween_callback(cortina.queue_free)


func _abrir_capa() -> void:
	_estado = "capa"
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera_jogo = get_viewport().get_camera_3d()
	if _carro != null and _jogador != null:
		var c: Vector3 = _carro.global_position
		_ultima_posicao = c
		_lugar_jogador = _jogador.global_transform
		var giro := Basis(Vector3.UP, _carro.global_rotation.y)
		_jogador.global_position = c + giro * Vector3(1.4, 0.0, -1.2)
		_camera_capa = Camera3D.new()
		add_child(_camera_capa)
		_camera_capa.global_position = c + giro * Vector3(6.3, 10.0, 19.5)  # alto e a direita
		_camera_capa.look_at(c + giro * Vector3(6.3, 7.2, -0.5))  # leve para baixo, com horizonte
		_camera_capa.current = true
		_criar_enfeites(c)
		var enfeites: Variant = _enfeites
		if enfeites is Node3D:  # gira os enfeites junto com o carro
			enfeites.global_transform = Transform3D(giro, c - giro * c) * enfeites.global_transform
	_interface.visible = true
	_capa.visible = true
	_atualizar_textos()


func _jogar() -> void:
	if _jogador != null and _camera_capa != null:
		_jogador.global_transform = _lugar_jogador
	if _camera_capa != null:
		_camera_capa.queue_free()
		_camera_capa = null
	if _enfeites != null:
		_enfeites.queue_free()
		_enfeites = null
	if _camera_jogo != null:
		_camera_jogo.current = true
	_capa.visible = false
	_continuar()


func _pausar() -> void:
	_estado = "pausa"
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pausa.visible = true
	_atualizar_textos()
	_salvar()


func _continuar() -> void:
	_estado = "jogo"
	_pausa.visible = false
	_janela.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _voltar_ao_inicio() -> void:
	_salvar()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _salvar_agora() -> void:
	_salvar()
	_botao_salvar.text = "Salvo!" if _viagem.salvar() else "Falhou"
	# o tempo conta mesmo com o jogo pausado
	await get_tree().create_timer(1.5).timeout
	_botao_salvar.text = "Salvar"


func _sair() -> void:
	_salvar()
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if (event as InputEventKey).keycode != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if _janela.visible:
		_janela.visible = false
	elif _estado == "jogo":
		_pausar()
	elif _estado == "pausa":
		_continuar()


func _process(_delta: float) -> void:
	_velocimetro.mostrar(_carro, _estado == "jogo" and _ver_hud)
	_viagem.set("hud", _ver_hud)
	_viagem.atualizar(_velocimetro, _estado == "jogo", _delta)
	_texto_fps.visible = _ver_fps
	if _ver_fps:
		_texto_fps.text = "%d FPS" % Engine.get_frames_per_second()
	if _estado != "jogo" or _carro == null:
		return
	var passo: Vector3 = _carro.global_position - _ultima_posicao
	passo.y = 0.0
	if passo.length() < 5.0:
		_metros += passo.length()
	_ultima_posicao = _carro.global_position


# ---------------- Interface ----------------

func _caixa(cor: Color, borda: Color, raio: int = 12) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.border_color = borda
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(raio)
	estilo.set_content_margin_all(12)
	estilo.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	estilo.shadow_size = 6
	return estilo


func _tema() -> Theme:
	var tema := Theme.new()
	tema.default_font_size = 18
	tema.set_stylebox("normal", "Button", _caixa(ROXO, ROSA))
	tema.set_stylebox("hover", "Button", _caixa(ROSA, LARANJA))
	tema.set_stylebox("pressed", "Button", _caixa(LARANJA, CREME))
	tema.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	tema.set_stylebox("panel", "PanelContainer", _caixa(ROXO, LARANJA, 16))
	for cor: String in ["font_color", "font_hover_color", "font_focus_color"]:
		tema.set_color(cor, "Button", CREME)
		tema.set_color(cor, "CheckButton", CREME)
	tema.set_color("font_color", "Label", CREME)
	tema.set_stylebox("tab_selected", "TabContainer", _caixa(LARANJA, CREME, 8))
	tema.set_stylebox("tab_unselected", "TabContainer", _caixa(ROXO, ROSA, 8))
	tema.set_stylebox("tab_hovered", "TabContainer", _caixa(ROSA, LARANJA, 8))
	tema.set_stylebox("panel", "TabContainer", _caixa(ROXO, ROSA, 8))
	tema.set_color("font_selected_color", "TabContainer", CREME)
	tema.set_color("font_unselected_color", "TabContainer", CREME)
	return tema


func _criar_interface() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 10
	add_child(camada)
	_interface = Control.new()
	_interface.theme = _tema()
	_interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camada.add_child(_interface)
	_criar_capa()
	_criar_pausa()
	_criar_janela()
	_texto_fps = _texto("", 16, Color(0.6, 1.0, 0.5))
	_interface.add_child(_texto_fps)
	_texto_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_texto_fps.offset_left = -90.0
	_texto_fps.offset_top = 8.0


func _texto(conteudo: String, tamanho: int, cor: Color = CREME) -> Label:
	var rotulo := Label.new()
	rotulo.text = conteudo
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_outline_color", ROXO)
	rotulo.add_theme_constant_override("outline_size", maxi(4, tamanho / 5))
	return rotulo


func _botao(conteudo: String, acao: Callable, largura: float = 170.0) -> Button:
	var botao := Button.new()
	botao.text = conteudo
	botao.custom_minimum_size = Vector2(largura, 50.0)
	botao.pressed.connect(acao)
	botao.mouse_entered.connect(_animar.bind(botao, true))
	botao.mouse_exited.connect(_animar.bind(botao, false))
	return botao


func _criar_capa() -> void:
	_capa = Control.new()
	_capa.visible = false
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interface.add_child(_capa)
	_capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var titulo: Label = _texto("IT'S A LONG WAY", 60, Color(1.0, 0.80, 0.42))
	_capa.add_child(titulo)
	titulo.position = Vector2(48.0, 28.0)
	var frase: Label = _texto("A estrada não acaba. O pôr do sol espera.", 18)
	_capa.add_child(frase)
	frase.position = Vector2(52.0, 112.0)
	_texto_hora = _texto("17:00", 30, LARANJA)
	_capa.add_child(_texto_hora)
	_texto_hora.position = Vector2(52.0, 144.0)

	# Coluna a esquerda, embaixo.
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	_capa.add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	coluna.grow_vertical = Control.GROW_DIRECTION_BEGIN
	coluna.offset_left = 48.0
	coluna.offset_right = 308.0
	coluna.offset_top = -32.0
	coluna.offset_bottom = -32.0
	var jogar: Button = _botao("▶  JOGAR", _jogar, 260.0)
	jogar.custom_minimum_size.y = 62.0
	jogar.add_theme_font_size_override("font_size", 28)
	coluna.add_child(jogar)
	coluna.add_child(_botao("Configurações", _abrir_config, 260.0))
	coluna.add_child(_botao("Sair", _sair, 260.0))
	for botao: Button in coluna.get_children():
		_estilo_coluna(botao)

	# Quilometragem no canto de baixo, a direita.
	var canto := VBoxContainer.new()
	_capa.add_child(canto)
	canto.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	canto.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	canto.grow_vertical = Control.GROW_DIRECTION_BEGIN
	canto.offset_left = -32.0
	canto.offset_right = -32.0
	canto.offset_top = -32.0
	canto.offset_bottom = -32.0
	_texto_distancia = _texto("", 20, LARANJA)
	canto.add_child(_texto_distancia)
	canto.add_child(_botao("Zerar distância", _zerar, 0.0))


## Botao sem caixa pesada: so acende em laranja quando o mouse esta em cima.
func _estilo_coluna(botao: Button) -> void:
	botao.alignment = HORIZONTAL_ALIGNMENT_LEFT
	botao.add_theme_stylebox_override("normal", _caixa(Color(ROXO, 0.35), Color(ROXO, 0.0)))
	botao.add_theme_stylebox_override("hover", _caixa(Color(LARANJA, 0.92), CREME))
	botao.set_meta("esquerda", true)  # cresce para a direita


## Cresce suavemente com o mouse em cima.
func _animar(botao: Button, ligado: bool) -> void:
	botao.pivot_offset = Vector2(0.0 if botao.has_meta("esquerda") else botao.size.x * 0.5, botao.size.y * 0.5)
	if botao.has_meta("animacao"):
		(botao.get_meta("animacao") as Tween).kill()
	var animacao: Tween = botao.create_tween()
	botao.set_meta("animacao", animacao)
	animacao.tween_property(botao, "scale", Vector2.ONE * (1.12 if ligado else 1.0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _criar_pausa() -> void:
	_pausa = ColorRect.new()
	(_pausa as ColorRect).color = Color(0.12, 0.04, 0.16, 0.35)
	_pausa.visible = false
	_interface.add_child(_pausa)
	_pausa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	_pausa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", _caixa(Color(ROXO, 0.62), Color(LARANJA, 0.8), 20))
	centro.add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 12)
	painel.add_child(coluna)
	var titulo: Label = _texto("PAUSADO", 34, LARANJA)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)
	coluna.add_child(_botao("Continuar", _continuar, 260.0))
	coluna.add_child(_botao("Configurações", _abrir_config, 260.0))
	coluna.add_child(_botao("Menu principal", _voltar_ao_inicio, 260.0))
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	coluna.add_child(linha)
	_botao_salvar = _botao("Salvar", _salvar_agora, 125.0)
	linha.add_child(_botao_salvar)
	linha.add_child(_botao("Sair do jogo", _sair, 125.0))

	# Quilometragem no canto de baixo, a esquerda.
	_texto_distancia_pausa = _texto("", 22, LARANJA)
	_pausa.add_child(_texto_distancia_pausa)
	_texto_distancia_pausa.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_texto_distancia_pausa.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_texto_distancia_pausa.offset_left = 32.0
	_texto_distancia_pausa.offset_right = 32.0
	_texto_distancia_pausa.offset_top = -32.0
	_texto_distancia_pausa.offset_bottom = -32.0


func _criar_janela() -> void:
	_janela = CenterContainer.new()
	_janela.visible = false
	_interface.add_child(_janela)
	_janela.visibility_changed.connect(func() -> void:
		_capa.visible = _estado == "capa" and not _janela.visible
		_pausa.visible = _estado == "pausa" and not _janela.visible)
	_janela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painel := PanelContainer.new()
	painel.custom_minimum_size = Vector2(380.0, 0.0)
	_janela.add_child(painel)
	_janela_caixa = VBoxContainer.new()
	_janela_caixa.add_theme_constant_override("separation", 10)
	painel.add_child(_janela_caixa)


func _opcao(nome: String, ligado: bool, acao: Callable) -> CheckButton:
	var chave := CheckButton.new()
	chave.text = nome
	chave.button_pressed = ligado
	chave.toggled.connect(acao)
	return chave


func _limpar_janela(titulo: String) -> void:
	for filho: Node in _janela_caixa.get_children():
		filho.queue_free()
	_janela_caixa.add_child(_texto(titulo, 28, LARANJA))
	_janela.visible = true


## Configuracoes em abas. Montada uma vez, na primeira abertura.
func _abrir_config() -> void:
	if _abas == null:
		_montar_config()
	_janela.visible = true


## Usado pela tecla O: abre direto na aba Graficos.
func abrir_graficos() -> void:
	if _estado == "jogo":
		_pausar()
	_abrir_config()
	_abas.current_tab = 0


func _nova_aba(nome: String) -> VBoxContainer:
	var aba := VBoxContainer.new()
	aba.name = nome
	aba.add_theme_constant_override("separation", 10)
	_abas.add_child(aba)
	return aba


func _montar_config() -> void:
	_janela_caixa.add_child(_texto("Configurações", 28, LARANJA))
	_abas = TabContainer.new()
	_abas.custom_minimum_size = Vector2(540.0, 400.0)
	_janela_caixa.add_child(_abas)

	var graficos: VBoxContainer = _nova_aba("Gráficos")
	var audio: VBoxContainer = _nova_aba("Áudio")
	var tela: VBoxContainer = _nova_aba("Tela")
	var controles: VBoxContainer = _nova_aba("Controles")
	for par: Array in [["Desempenho", graficos], ["Musica", audio]]:
		var no: Node = get_parent().get_node_or_null(par[0])
		if no == null:
			continue
		var conteudo: Control = no.call("pegar_conteudo")
		conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		(par[1] as Control).add_child(conteudo)

	var cheia: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	tela.add_child(_opcao("Tela cheia", cheia, _mudar_tela))
	tela.add_child(_opcao("Mostrar HUD (velocímetro e avisos)", _ver_hud, _mudar_hud))
	controles.add_child(_texto(
		"W A S D: andar e dirigir\nMouse: olhar\nE: entrar e sair do carro\n" +
		"Espaço: pular / frear\nV: primeira pessoa    H: pet\nC: carros    T: clima\n" +
		"N / B / M: rádio\nO: gráficos    Esc: pausar", 18))
	_janela_caixa.add_child(_botao("Voltar", func() -> void: _janela.visible = false))


# ---------------- Opcoes e dados ----------------

func _mudar_sombras(ligado: bool) -> void:
	_sombras = ligado
	_aplicar_sombras()
	_salvar()


func _aplicar_sombras() -> void:
	for luz: Node in get_parent().find_children("*", "DirectionalLight3D", true, false):
		(luz as DirectionalLight3D).shadow_enabled = _sombras


func _mudar_fps(ligado: bool) -> void:
	_ver_fps = ligado
	_salvar()


func _mudar_hud(ligado: bool) -> void:
	_ver_hud = ligado
	_salvar()


func _mudar_tela(ligado: bool) -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if ligado else DisplayServer.WINDOW_MODE_WINDOWED)


func _zerar() -> void:
	_metros = 0.0
	_salvar()
	_atualizar_textos()


func _atualizar_textos() -> void:
	_texto_distancia.text = "Distância rodada: %.2f km" % (_metros / 1000.0)
	if _texto_distancia_pausa != null:
		_texto_distancia_pausa.text = _texto_distancia.text
	_texto_hora.text = "17:%02d" % (Time.get_ticks_msec() / 60000 % 60)


func _carregar() -> void:
	var dados := ConfigFile.new()
	if dados.load(ARQUIVO) != OK:
		return
	_metros = dados.get_value("jogo", "metros", 0.0)
	_sombras = dados.get_value("jogo", "sombras", true)
	_ver_fps = dados.get_value("jogo", "fps", false)
	_ver_hud = dados.get_value("jogo", "hud", true)


func _salvar() -> void:
	if _viagem != null:
		_viagem.salvar()
	var dados := ConfigFile.new()
	dados.set_value("jogo", "metros", _metros)
	dados.set_value("jogo", "sombras", _sombras)
	dados.set_value("jogo", "fps", _ver_fps)
	dados.set_value("jogo", "hud", _ver_hud)
	dados.save(ARQUIVO)


# ---------------- Enfeites da capa ----------------

func _peca(malha: PrimitiveMesh, cor: Color, posicao: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	var instancia := MeshInstance3D.new()
	instancia.mesh = malha
	instancia.material_override = material
	_enfeites.add_child(instancia)
	instancia.global_position = posicao


func _criar_enfeites(c: Vector3) -> void:
	_enfeites = Node3D.new()
	add_child(_enfeites)
	for lugar: Vector3 in [Vector3(1.7, 0.0, 2.6), Vector3(2.3, 0.0, 0.9)]:
		var base := BoxMesh.new()
		base.size = Vector3(0.45, 0.06, 0.45)
		_peca(base, Color(0.9, 0.3, 0.05), c + lugar + Vector3(0.0, 0.08, 0.0))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.03
		cone.bottom_radius = 0.18
		cone.height = 0.6
		_peca(cone, Color(1.0, 0.36, 0.05), c + lugar + Vector3(0.0, 0.4, 0.0))
		var faixa := CylinderMesh.new()
		faixa.top_radius = 0.09
		faixa.bottom_radius = 0.125
		faixa.height = 0.13
		_peca(faixa, Color.WHITE, c + lugar + Vector3(0.0, 0.41, 0.0))
	# Mala de viagem e galao de combustivel ao lado do personagem.
	var mala := BoxMesh.new()
	mala.size = Vector3(0.65, 0.45, 0.22)
	_peca(mala, Color(0.42, 0.22, 0.10), c + Vector3(-3.2, 0.27, 1.3))
	var alca := BoxMesh.new()
	alca.size = Vector3(0.22, 0.08, 0.06)
	_peca(alca, Color(0.12, 0.07, 0.05), c + Vector3(-3.2, 0.54, 1.3))
	var galao := BoxMesh.new()
	galao.size = Vector3(0.32, 0.44, 0.18)
	_peca(galao, Color(0.72, 0.08, 0.08), c + Vector3(-1.5, 0.27, 1.5))
	var tampa := CylinderMesh.new()
	tampa.top_radius = 0.05
	tampa.bottom_radius = 0.05
	tampa.height = 0.1
	_peca(tampa, Color(0.1, 0.1, 0.1), c + Vector3(-1.41, 0.54, 1.5))
