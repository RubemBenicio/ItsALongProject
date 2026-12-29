extends Control
## Tela de escolha do personagem, com previa 3D girando.

signal escolhido(id: int)

const Personagens = preload("res://scripts/personagens.gd")

var _id: int = 0
var _nome: Label
var _palco: SubViewport
var _modelo: Node3D


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painel := PanelContainer.new()
	centro.add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 10)
	painel.add_child(coluna)
	var titulo := Label.new()
	titulo.text = "Personagem"
	titulo.add_theme_font_size_override("font_size", 28)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)

	var quadro := SubViewportContainer.new()
	coluna.add_child(quadro)
	_palco = SubViewport.new()
	_palco.size = Vector2i(360, 320)
	_palco.own_world_3d = true
	_palco.transparent_bg = true
	_palco.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	quadro.add_child(_palco)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.0, 3.4)
	camera.fov = 34.0
	_palco.add_child(camera)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
	_palco.add_child(sol)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	ambiente.environment.ambient_light_energy = 0.7
	_palco.add_child(ambiente)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	coluna.add_child(linha)
	linha.add_child(_botao("◀", _passar.bind(-1), 60.0))
	_nome = Label.new()
	_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(_nome)
	linha.add_child(_botao("▶", _passar.bind(1), 60.0))
	coluna.add_child(_botao("Escolher", _confirmar, 360.0))
	coluna.add_child(_botao("Voltar", fechar, 360.0))


func abrir() -> void:
	_id = Personagens.escolhido()
	_mostrar()
	visible = true


func fechar() -> void:
	visible = false
	if _modelo != null:  # libera a previa
		_modelo.queue_free()
		_modelo = null


func _botao(texto: String, acao: Callable, largura: float) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(largura, 46.0)
	botao.pressed.connect(acao)
	return botao


func _passar(passo: int) -> void:
	_id = posmod(_id + passo, Personagens.LISTA.size())
	_mostrar()


func _mostrar() -> void:
	if _modelo != null:
		_modelo.queue_free()
	_modelo = Personagens.criar(_id)
	_palco.add_child(_modelo)
	var anim := _modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	anim.get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
	anim.play(&"Idle")
	anim.advance(0.0)
	_nome.text = "%s  (%d/%d)" % [Personagens.LISTA[_id].nome, _id + 1, Personagens.LISTA.size()]


func _process(delta: float) -> void:
	if visible and _modelo != null:
		_modelo.rotate_y(delta * 0.7)


func _confirmar() -> void:
	Personagens.escolher(_id)
	escolhido.emit(_id)
	fechar()
