extends PanelContainer
## Cartao da Radio Comunitaria: entra deslizando pela direita e sai sozinho.

const Fontes = preload("res://scripts/fontes.gd")
const ROXO := Color(0.19, 0.08, 0.22, 0.95)
const ROSA := Color(0.62, 0.24, 0.42)
const LARANJA := Color(1.0, 0.52, 0.18)
const CREME := Color(1.0, 0.91, 0.76)
const LARGURA: float = 400.0

var _titulo := Label.new()
var _texto := Label.new()
var _icone := Control.new()
var _barra := ColorRect.new()
var _anima: Tween
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = ROXO
	fundo.border_color = ROSA
	fundo.set_border_width_all(2)
	fundo.border_width_left = 7
	fundo.set_corner_radius_all(18)
	fundo.set_content_margin_all(14)
	fundo.shadow_color = Color(0, 0, 0, 0.45)
	fundo.shadow_size = 10
	add_theme_stylebox_override("panel", fundo)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	add_child(linha)
	_icone.custom_minimum_size = Vector2(52, 52)
	_icone.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icone.draw.connect(_desenhar)
	linha.add_child(_icone)
	var coluna := VBoxContainer.new()
	coluna.custom_minimum_size.x = LARGURA - 100.0
	coluna.add_theme_constant_override("separation", 4)
	linha.add_child(coluna)
	_titulo.add_theme_font_override("font", Fontes.TITULO)
	_titulo.add_theme_font_size_override("font_size", 15)
	_titulo.add_theme_color_override("font_color", LARANJA)
	coluna.add_child(_titulo)
	_texto.add_theme_font_size_override("font_size", 19)
	_texto.add_theme_color_override("font_color", CREME)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.custom_minimum_size.x = LARGURA - 100.0
	coluna.add_child(_texto)
	_barra.color = LARANJA
	_barra.custom_minimum_size = Vector2(0, 3)
	_barra.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	coluna.add_child(_barra)
	visible = false


func mostrar(titulo: String, texto: String, segundos: float) -> void:
	_titulo.text = titulo
	_texto.text = texto
	var fora: float = get_viewport_rect().size.x + 20.0
	var dentro: float = get_viewport_rect().size.x - LARGURA - 20.0
	if _anima != null:
		_anima.kill()
	if not visible:
		position = Vector2(fora, 56.0)
		modulate.a = 0.0
	visible = true
	size = Vector2(LARGURA, 0)
	_barra.custom_minimum_size.x = LARGURA - 110.0
	_anima = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anima.tween_property(self, "position:x", dentro, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anima.parallel().tween_property(self, "modulate:a", 1.0, 0.25)
	_anima.tween_property(_barra, "custom_minimum_size:x", 0.0, segundos)
	_anima.tween_property(self, "position:x", fora, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anima.parallel().tween_property(self, "modulate:a", 0.0, 0.35)
	_anima.tween_callback(hide)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_icone.queue_redraw()


func _desenhar() -> void:
	var c := Vector2(26, 30)
	_icone.draw_line(c, c + Vector2(-12, 20), CREME, 3.0, true)
	_icone.draw_line(c, c + Vector2(12, 20), CREME, 3.0, true)
	_icone.draw_line(c + Vector2(-7, 12), c + Vector2(7, 12), CREME, 2.0, true)
	_icone.draw_circle(c, 5.0, LARANJA, true, -1.0, true)
	for i: int in range(3):  # ondas saindo da antena
		var fase: float = fposmod(_t * 1.2 - i * 0.33, 1.0)
		var cor := Color(ROSA.lightened(0.35), 1.0 - fase)
		var raio: float = 7.0 + fase * 18.0
		_icone.draw_arc(c, raio, -0.7, 0.7, 10, cor, 2.5, true)
		_icone.draw_arc(c, raio, PI - 0.7, PI + 0.7, 10, cor, 2.5, true)
