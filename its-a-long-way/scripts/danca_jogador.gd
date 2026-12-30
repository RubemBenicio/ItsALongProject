extends Node
## Tecla virgula abre a lista de dancas. O menu.gd cria este no.

const Dancas = preload("res://scripts/dancas.gd")
const Batidas = preload("res://scripts/batidas.gd")
const Reais = preload("res://scripts/dancas_reais.gd")

var dancando: int = -1
var _real: Dictionary = {}  # animacao baixada, se houver
var _painel: PanelContainer
var _botao_abrir: Button
var _b: float = 0.0
var _yaw: float = 0.0
var _jogador: CharacterBody3D
var _esq: Skeleton3D
var _anim: AnimationPlayer
var _som := AudioStreamPlayer.new()
var _radio_parado: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = 50  # depois das animacoes do jogador
	_som.volume_db = -6.0
	add_child(_som)
	var camada := CanvasLayer.new()
	camada.layer = 9
	add_child(camada)
	var raiz := Control.new()
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var menu: Node = get_parent()
	if menu.has_method("_tema"):
		raiz.theme = menu.call("_tema")
	camada.add_child(raiz)
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_botao_abrir = Button.new()
	_botao_abrir.text = "♫  Dançar ( , )"
	_botao_abrir.focus_mode = Control.FOCUS_NONE
	_botao_abrir.pressed.connect(abrir)
	raiz.add_child(_botao_abrir)
	_botao_abrir.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_botao_abrir.offset_left = 20.0
	_botao_abrir.offset_right = 200.0
	_botao_abrir.offset_top = -66.0
	_botao_abrir.offset_bottom = -20.0
	_painel = PanelContainer.new()
	_painel.visible = false
	raiz.add_child(_painel)
	_painel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_painel.offset_left = 20.0
	_painel.offset_bottom = -76.0
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	_painel.add_child(coluna)
	for i: int in range(Dancas.LISTA.size()):
		var b := Button.new()
		b.text = "%d   %s" % [i + 1, Dancas.LISTA[i].nome]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.x = 270.0
		b.pressed.connect(dancar.bind(i))
		coluna.add_child(b)
	var parar_botao := Button.new()
	parar_botao.text = "Parar de dançar"
	parar_botao.pressed.connect(func() -> void:
		parar()
		fechar())
	coluna.add_child(parar_botao)


func _pode() -> bool:
	var j := get_tree().get_first_node_in_group("jogador") as CharacterBody3D
	return j != null and j.is_visible_in_tree() and get_parent().get("_estado") == "jogo"


func abrir() -> void:
	if _painel.visible:
		fechar()
	elif _pode():
		_painel.visible = true
		_painel.modulate.a = 0.0
		create_tween().tween_property(_painel, "modulate:a", 1.0, 0.18)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func fechar() -> void:
	if _painel.visible:
		_painel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func dancar(i: int) -> void:
	fechar()
	if not _pode():
		return
	var j := get_tree().get_first_node_in_group("jogador") as CharacterBody3D
	var corpo := j.get_node_or_null("CorpoHumano") as Node3D
	if corpo == null:
		return
	var esqueletos: Array[Node] = corpo.find_children("*", "Skeleton3D", true, false)
	if esqueletos.is_empty():
		return
	parar()
	_jogador = j
	_esq = esqueletos[0]
	_anim = corpo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null:
		_anim.active = false
	dancando = i
	_b = 0.0
	_yaw = j.rotation.y  # vira de frente para a camera
	var d: Dictionary = Dancas.LISTA[i]
	_real = Reais.abrir(d.id, self)
	_som.stream = Batidas.som(d.id, d.bpm)
	_som.play()
	_pausar_radio(true)


func parar() -> void:
	if dancando < 0:
		return
	dancando = -1
	Reais.fechar(_real)
	_real = {}
	_som.stop()
	_pausar_radio(false)
	if is_instance_valid(_esq):
		_esq.reset_bone_poses()
	if is_instance_valid(_anim):
		_anim.active = true
	if is_instance_valid(_jogador):
		_jogador.set("_anim_atual", &"")


func _pausar_radio(sim: bool) -> void:
	var radio: Node = get_parent().get_parent().get_node_or_null("Musica")
	if radio == null:
		return
	var toca: AudioStreamPlayer = radio.get("_som")
	if sim and toca.playing and not toca.stream_paused:
		toca.stream_paused = true
		_radio_parado = true
	elif not sim and _radio_parado:
		toca.stream_paused = false
		_radio_parado = false


func _process(delta: float) -> void:
	var pode: bool = _pode()
	_botao_abrir.visible = pode and bool(get_parent().get("_ver_hud"))
	if not pode:
		_painel.visible = false
		parar()
		return
	if dancando < 0:
		return
	if not is_instance_valid(_esq) or Vector2(_jogador.velocity.x, _jogador.velocity.z).length() > 0.6 \
			or absf(_jogador.velocity.y) > 1.0:
		parar()
		return
	var d: Dictionary = Dancas.LISTA[dancando]
	_b += delta * float(d.bpm) / 60.0
	var corpo := _jogador.get_node_or_null("CorpoHumano") as Node3D
	if corpo == null:
		parar()
		return
	corpo.rotation.y = wrapf(_yaw - _jogador.rotation.y, -PI, PI)
	if _real.is_empty():
		Dancas.aplicar(_esq, Dancas.UAL, Dancas.pose(d.id, _b), corpo)
	else:
		Reais.aplicar(_real, _esq, corpo, _b * 60.0 / float(d.bpm))


func _unhandled_key_input(event: InputEvent) -> void:
	var t := event as InputEventKey
	if not t.pressed or t.echo:
		return
	if t.keycode == KEY_COMMA and (_painel.visible or _pode()):
		abrir()
		get_viewport().set_input_as_handled()
	elif _painel.visible and t.keycode >= KEY_1 and t.keycode < KEY_1 + Dancas.LISTA.size():
		dancar(t.keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif _painel.visible and t.keycode == KEY_ESCAPE:
		fechar()
		get_viewport().set_input_as_handled()
