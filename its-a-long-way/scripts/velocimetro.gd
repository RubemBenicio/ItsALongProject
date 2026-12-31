extends Control
## Velocimetro no canto de baixo: arco que acende, numero grande, marcha e
## combustivel. So redesenha quando algum valor muda.

const MAXIMO: float = 180.0
const INICIO: float = PI * 0.75
const VOLTA: float = PI * 1.5
const CREME := Color(1.0, 0.93, 0.8)
const LARANJA := Color(1.0, 0.55, 0.18)
const ROSA := Color(1.0, 0.25, 0.35)

var _mostrado: float = 0.0   # velocidade suavizada, em km/h
var _marcha: String = "N"
# Direcao limpa: rapido e sem bater aumenta o multiplicador dos pagamentos.
const COMBO: Array[float] = [1.0, 1.25, 1.5, 2.0]
var _nivel: int = 0
var _limpo: float = 0.0
var tanque: float = 1.0:
	set(valor):
		if roundi(valor * 100.0) != roundi(tanque * 100.0):
			queue_redraw()
		tanque = valor


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -220.0
	offset_top = -230.0
	offset_right = -20.0
	offset_bottom = -20.0


func mostrar(carro: Node, ativo: bool) -> void:
	visible = ativo and carro != null and carro.get("_dirigindo") == true
	if not visible:
		return
	var velocidade: float = float(carro.get("_velocidade_atual"))
	var alvo: float = absf(velocidade) * 3.6
	var novo: float = lerpf(_mostrado, alvo, 0.25)
	if absf(novo - alvo) < 0.3:
		novo = alvo
	_contar_combo(carro, velocidade)
	var marcha: String = "R" if velocidade < -0.3 else ("D" if velocidade > 0.3 else "N")
	if not is_equal_approx(novo, _mostrado) or marcha != _marcha:
		_mostrado = novo
		_marcha = marcha
		queue_redraw()


## Premio de desafio: sobe um degrau do combo (no maximo x2).
func subir_combo(carro: Node) -> void:
	_nivel = mini(_nivel + 1, COMBO.size() - 1)
	_limpo = 0.0
	carro.set_meta("combo", COMBO[_nivel])
	queue_redraw()


func _contar_combo(carro: Node, velocidade: float) -> void:
	var delta: float = get_process_delta_time()
	var antes: int = _nivel
	if float(carro.get("_espera_batida")) > 0.0:   # bateu: zera
		_nivel = 0
		_limpo = 0.0
	elif velocidade > 12.0:
		# derrapando com controle conta em dobro
		_limpo += delta * (2.0 if float(carro.get("_solto")) > 0.35 else 1.0)
		if _limpo >= 8.0 and _nivel < COMBO.size() - 1:
			_nivel += 1
			_limpo = 0.0
	if _nivel != antes:
		carro.set_meta("combo", COMBO[_nivel])
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var fonte := ThemeDB.fallback_font
	draw_circle(c, 98.0, Color(0.10, 0.03, 0.14, 0.82), true, -1.0, true)
	draw_arc(c, 98.0, 0.0, TAU, 64, Color(1.0, 0.55, 0.18, 0.55), 2.0, true)
	# trilho e arco aceso, do amarelo ao rosa
	draw_arc(c, 84.0, INICIO, INICIO + VOLTA, 64, Color(1, 1, 1, 0.10), 11.0, true)
	var fracao: float = clampf(_mostrado / MAXIMO, 0.0, 1.0)
	var pedacos: int = ceili(fracao * 36.0)
	for i: int in range(pedacos):
		var a: float = fracao * i / pedacos
		var b: float = fracao * (i + 1) / pedacos
		var cor: Color = Color(1.0, 0.85, 0.3).lerp(LARANJA, minf(a * 2.0, 1.0)).lerp(ROSA, clampf(a * 2.0 - 1.0, 0.0, 1.0))
		draw_arc(c, 84.0, INICIO + VOLTA * a, INICIO + VOLTA * b + 0.01, 4, cor, 11.0, true)
	# riscos e numeros
	for i: int in range(19):
		var d := Vector2.from_angle(INICIO + VOLTA * i / 18.0)
		var grande: bool = i % 3 == 0
		draw_line(c + d * (68.0 if grande else 72.0), c + d * 76.0, Color(CREME, 0.9 if grande else 0.45), 2.0 if grande else 1.0, true)
		if grande:
			draw_string(fonte, c + d * 57.0 + Vector2(-15, 4), str(i * 10), HORIZONTAL_ALIGNMENT_CENTER, 30.0, 11, Color(CREME, 0.75))
	# ponteiro curto, so na borda, para nao cobrir os numeros do meio
	var ponta := Vector2.from_angle(INICIO + VOLTA * fracao)
	draw_line(c + ponta * 66.0, c + ponta * 94.0, Color.WHITE, 3.0, true)
	draw_string(fonte, c + Vector2(-50, 10), str(roundi(_mostrado)), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 38, Color.WHITE)
	draw_string(fonte, c + Vector2(-50, 27), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 100.0, 12, Color(CREME, 0.8))
	draw_string(fonte, c + Vector2(-20, -24), _marcha, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 17, ROSA if _marcha == "R" else LARANJA)
	_desenhar_tanque(c, fonte)
	if _nivel > 0:
		draw_circle(c + Vector2(0, -104), 17.0, Color(0.10, 0.03, 0.14, 0.9), true, -1.0, true)
		draw_string(fonte, c + Vector2(-25, -99), "x%s" % str(COMBO[_nivel]), HORIZONTAL_ALIGNMENT_CENTER, 50.0, 15, ROSA if _nivel == 3 else LARANJA)


## Combustivel embaixo, no vao do arco: 10 gomos ao lado de uma bombinha.
func _desenhar_tanque(c: Vector2, fonte: Font) -> void:
	var cor := Color(1.0, 0.3, 0.2) if tanque < 0.2 else Color(0.45, 0.9, 0.4)
	var base := c + Vector2(-33, 58)
	draw_rect(Rect2(base + Vector2(0, -2), Vector2(9, 14)), cor)
	draw_rect(Rect2(base + Vector2(2, 0), Vector2(5, 4)), Color(0.10, 0.03, 0.14))
	draw_polyline(PackedVector2Array([base + Vector2(9, 8), base + Vector2(12, 8),
		base + Vector2(12, 1), base + Vector2(10, -1)]), cor, 1.5, true)
	var cheios: int = ceili(tanque * 10.0 - 0.001)
	for i: int in range(10):
		draw_rect(Rect2(base + Vector2(18 + i * 5.0, 1), Vector2(3.5, 9)), cor if i < cheios else Color(1, 1, 1, 0.15))
	draw_string(fonte, c + Vector2(-30, 86), "%d%%" % roundi(tanque * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 11, Color(CREME, 0.8))
