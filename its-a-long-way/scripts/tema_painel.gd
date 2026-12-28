extends RefCounted
## Visual dos paineis do mercado e das entregas.

const ROXO := Color(0.19, 0.08, 0.23)
const ROSA := Color(0.62, 0.24, 0.42)
const LARANJA := Color(1.0, 0.52, 0.18)
const CREME := Color(1.0, 0.93, 0.8)
const VERDE := Color(0.6, 1.0, 0.65)


static func caixa(cor: Color, borda: Color) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = cor
	e.border_color = borda
	e.set_border_width_all(2)
	e.set_corner_radius_all(12)
	e.set_content_margin_all(10)
	return e


static func texto(conteudo: String, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = conteudo
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.14))
	l.add_theme_constant_override("outline_size", 5)
	return l


static func botao(pai: Node, conteudo: String) -> Button:
	var b := Button.new()
	b.text = conteudo
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_color_override("font_color", CREME)
	b.add_theme_stylebox_override("normal", caixa(Color(ROXO, 0.95), ROSA))
	b.add_theme_stylebox_override("hover", caixa(Color(LARANJA, 0.95), CREME))
	b.add_theme_stylebox_override("pressed", caixa(Color(0.85, 0.35, 0.12), CREME))
	pai.add_child(b)
	return b


## Painel no meio da tela, com uma coluna dentro (filho 0).
static func painel(camada: CanvasLayer) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", caixa(Color(0.12, 0.04, 0.16, 0.92), LARANJA))
	camada.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size.x = 440.0
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 7)
	p.add_child(coluna)
	return p


## Frase de ajuda no pe da tela.
static func dica(camada: CanvasLayer) -> Label:
	var l: Label = texto("", 22, Color.WHITE)
	camada.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.offset_top = -72.0
	l.offset_bottom = -72.0
	return l
