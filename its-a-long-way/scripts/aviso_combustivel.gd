extends PanelContainer
## Cartao de aviso do combustivel no alto da tela.

const CREME := Color(1.0, 0.93, 0.8)
const CORES: Dictionary = {
	"vazio": Color(1.0, 0.28, 0.2), "reserva": Color(1.0, 0.62, 0.15),
	"pare": Color(1.0, 0.62, 0.15), "abastecendo": Color(0.45, 0.9, 0.4),
	"cheio": Color(0.45, 0.9, 0.4), "bomba": Color(1.0, 0.62, 0.15),
}
const TEXTOS: Dictionary = {
	"bomba": ["CHEGUE MAIS PERTO", "Encoste ao lado de uma bomba"],
	"vazio": ["SEM COMBUSTÍVEL", "Siga devagar até um posto"],
	"reserva": ["NA RESERVA", "Abasteça no próximo posto"],
	"pare": ["POSTO", "Pare o carro para abastecer"],
	"abastecendo": ["ABASTECENDO", "Aguarde com o carro parado"],
	"cheio": ["TANQUE CHEIO", "Pode seguir viagem!"],
}

var _estado: String = ""
var _tanque: float = 1.0
var _icone := Control.new()
var _titulo := Label.new()
var _detalhe := Label.new()
var _barra := ProgressBar.new()
var _fundo := StyleBoxFlat.new()
var _cheio := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.bg_color = Color(0.13, 0.05, 0.17, 0.92)
	_fundo.set_border_width_all(3)
	_fundo.set_corner_radius_all(16)
	_fundo.set_content_margin_all(14)
	_fundo.shadow_color = Color(0, 0, 0, 0.4)
	_fundo.shadow_size = 8
	add_theme_stylebox_override("panel", _fundo)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 28.0

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 16)
	add_child(linha)
	_icone.custom_minimum_size = Vector2(56, 60)
	_icone.draw.connect(_desenhar_bomba)
	linha.add_child(_icone)
	var coluna := VBoxContainer.new()
	coluna.custom_minimum_size.x = 290.0
	coluna.add_theme_constant_override("separation", 3)
	linha.add_child(coluna)
	_titulo.add_theme_font_size_override("font_size", 24)
	coluna.add_child(_titulo)
	_detalhe.add_theme_font_size_override("font_size", 16)
	_detalhe.add_theme_color_override("font_color", CREME)
	coluna.add_child(_detalhe)
	_barra.max_value = 1.0
	_barra.step = 0.001
	_barra.show_percentage = false
	_barra.custom_minimum_size.y = 10.0
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(0, 0, 0, 0.55)
	trilho.set_corner_radius_all(5)
	_cheio.set_corner_radius_all(5)
	_barra.add_theme_stylebox_override("background", trilho)
	_barra.add_theme_stylebox_override("fill", _cheio)
	coluna.add_child(_barra)
	visible = false


## estado: "" esconde; senao uma das chaves de TEXTOS.
func mostrar(estado: String, tanque: float) -> void:
	visible = estado != ""
	if not visible:
		_estado = ""
		return
	_tanque = tanque
	_barra.value = tanque
	if estado != _estado:
		_estado = estado
		var cor: Color = CORES[estado]
		_fundo.border_color = cor
		_cheio.bg_color = cor
		_titulo.add_theme_color_override("font_color", cor)
		_titulo.text = TEXTOS[estado][0]
		_detalhe.text = TEXTOS[estado][1]
		_icone.queue_redraw()
	if estado == "abastecendo":
		_titulo.text = "ABASTECENDO  %d%%" % roundi(tanque * 100.0)
	# sem combustivel, o icone pisca devagar
	_icone.modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006) if estado == "vazio" else 1.0


func _desenhar_bomba() -> void:
	if _estado == "":
		return
	var cor: Color = CORES[_estado]
	var escuro := Color(0.13, 0.05, 0.17)
	_icone.draw_rect(Rect2(6, 6, 32, 48), cor)          # corpo
	_icone.draw_rect(Rect2(11, 12, 22, 14), escuro)     # visor
	_icone.draw_rect(Rect2(2, 54, 40, 5), cor)          # base
	_icone.draw_polyline(PackedVector2Array([Vector2(38, 34), Vector2(45, 34), Vector2(45, 46),
		Vector2(52, 46), Vector2(52, 18), Vector2(44, 9)]), cor, 4.0, true)  # mangueira
