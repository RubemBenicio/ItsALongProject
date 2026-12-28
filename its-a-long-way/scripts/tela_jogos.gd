extends Control
## Tela com os dois jogos salvos: carregar, novo jogo ou salvar.
## O menu.gd cria este no sozinho.

signal escolhido(slot: int)

const Saves = preload("res://scripts/saves.gd")
const ROXO := Color(0.19, 0.08, 0.22)
const ROSA := Color(0.62, 0.24, 0.42)
const LARANJA := Color(1.0, 0.52, 0.18)
const CREME := Color(1.0, 0.91, 0.76)
const TITULOS: Dictionary = {
	"carregar": ["CARREGAR JOGO", "Escolha de qual viagem continuar"],
	"novo": ["NOVO JOGO", "Escolha onde guardar a nova viagem"],
	"salvar": ["SALVAR JOGO", "Em qual slot você quer salvar?"],
}
const ACOES: Dictionary = {"carregar": "CARREGAR", "novo": "COMEÇAR AQUI", "salvar": "SALVAR AQUI"}

var _modo: String = "carregar"
var _atual: int = 0
var _titulo: Label
var _subtitulo: Label
var _cartoes: HBoxContainer
var _confirma: Control
var _pergunta: Label
var _aviso_confirma: Label
var _pendente: int = 0


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0.07, 0.02, 0.11, 0.78)
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	centro.add_child(coluna)
	_titulo = _texto("", 40, Color(1.0, 0.80, 0.42))
	coluna.add_child(_titulo)
	_subtitulo = _texto("", 18, CREME)
	coluna.add_child(_subtitulo)
	coluna.add_child(_espaco(12.0))
	_cartoes = HBoxContainer.new()
	_cartoes.alignment = BoxContainer.ALIGNMENT_CENTER
	_cartoes.add_theme_constant_override("separation", 28)
	coluna.add_child(_cartoes)
	coluna.add_child(_espaco(12.0))
	var voltar: Button = _botao("Voltar", fechar)
	voltar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	coluna.add_child(voltar)
	_criar_confirmacao()


## modo: "carregar", "novo" ou "salvar". atual = jogo aberto ou ultimo usado.
func abrir(modo: String, atual: int) -> void:
	_modo = modo
	_atual = atual
	_titulo.text = TITULOS[modo][0]
	_subtitulo.text = TITULOS[modo][1]
	_confirma.visible = false
	for filho: Node in _cartoes.get_children():
		_cartoes.remove_child(filho)
		filho.queue_free()
	for slot: int in range(1, Saves.TOTAL + 1):
		_cartoes.add_child(_cartao(slot))
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func fechar() -> void:
	visible = false


## Esc: fecha primeiro a pergunta, depois a tela.
func voltar_um_passo() -> void:
	if _confirma.visible:
		_confirma.visible = false
	else:
		fechar()


func _clicou(slot: int) -> void:
	var ocupado: bool = not Saves.ler(slot).is_empty()
	# apagar um jogo sempre pede confirmacao; salvar no proprio jogo, nao
	if ocupado and (_modo == "novo" or (_modo == "salvar" and slot != _atual)):
		_pendente = slot
		_pergunta.text = "Substituir o Jogo %d?" % slot
		_aviso_confirma.text = "O que está salvo nele será apagado."
		_confirma.visible = true
		return
	_escolher(slot)


func _escolher(slot: int) -> void:
	fechar()
	escolhido.emit(slot)


# ---------------- Cartoes ----------------

func _cartao(slot: int) -> Button:
	var dados: Dictionary = Saves.ler(slot)
	var vazio: bool = dados.is_empty()
	var cartao := Button.new()
	cartao.custom_minimum_size = Vector2(320.0, 390.0)
	cartao.disabled = vazio and _modo == "carregar"
	var borda: Color = LARANJA if slot == _atual and not vazio else ROSA
	cartao.add_theme_stylebox_override("normal", _caixa(Color(ROXO, 0.96), borda, 3))
	cartao.add_theme_stylebox_override("hover", _caixa(Color(0.30, 0.11, 0.30), CREME, 4))
	cartao.add_theme_stylebox_override("pressed", _caixa(Color(0.42, 0.16, 0.28), CREME, 4))
	cartao.add_theme_stylebox_override("disabled", _caixa(Color(ROXO, 0.75), Color(ROSA, 0.4), 2))
	cartao.pressed.connect(_clicou.bind(slot))
	if not cartao.disabled:
		cartao.mouse_entered.connect(_animar.bind(cartao, 1.045))
		cartao.mouse_exited.connect(_animar.bind(cartao, 1.0))

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	cartao.add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)

	var desenho := Control.new()
	desenho.custom_minimum_size = Vector2(0.0, 140.0)
	desenho.clip_contents = true
	desenho.draw.connect(_desenhar.bind(desenho, vazio, str(dados.get("lugar", ""))))
	coluna.add_child(desenho)

	coluna.add_child(_texto("JOGO %d" % slot, 28, LARANJA))
	if vazio:
		coluna.add_child(_texto("Slot vazio", 20, Color(CREME, 0.75)))
		coluna.add_child(_texto("Nenhuma viagem guardada", 15, Color(CREME, 0.5)))
	else:
		var km: String = ("%.2f km" % (float(dados.get("metros", 0.0)) / 1000.0)).replace(".", ",")
		if Saves.cidade_nova():
			km += "  •  R$ %d" % int(dados.get("dinheiro", 20))
		coluna.add_child(_texto(km, 20, CREME))
		coluna.add_child(_texto(str(dados.get("lugar", "Na estrada")), 15, Color(CREME, 0.75)))
		coluna.add_child(_barra_tanque(float(dados.get("tanque", 1.0))))
		var quando: String = str(dados.get("quando", ""))
		coluna.add_child(_texto("Salvo em " + quando if quando != "" else "Save anterior", 14, Color(CREME, 0.55)))

	var sobra := Control.new()
	sobra.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(sobra)
	var acao: String = ACOES[_modo]
	if cartao.disabled:
		acao = "—"
	coluna.add_child(_texto(acao, 20, Color(1.0, 0.80, 0.42)))
	_ignorar_mouse(coluna)
	return cartao


func _barra_tanque(tanque: float) -> Control:
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 8)
	linha.add_child(_texto("Tanque", 14, Color(CREME, 0.75)))
	var barra := ProgressBar.new()
	barra.max_value = 1.0
	barra.step = 0.001
	barra.value = tanque
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(140.0, 10.0)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(0, 0, 0, 0.55)
	trilho.set_corner_radius_all(5)
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = Color(1.0, 0.3, 0.2) if tanque < 0.2 else Color(0.45, 0.9, 0.4)
	cheio.set_corner_radius_all(5)
	barra.add_theme_stylebox_override("background", trilho)
	barra.add_theme_stylebox_override("fill", cheio)
	linha.add_child(barra)
	linha.add_child(_texto("%d%%" % roundi(tanque * 100.0), 14, Color(CREME, 0.75)))
	return linha


## Paisagem do cartao: por do sol, serra e estrada (posto ou cidade ao lado).
func _desenhar(tela: Control, vazio: bool, lugar: String) -> void:
	var l: float = tela.size.x
	var a: float = tela.size.y
	var h: float = a * 0.62  # horizonte
	var ceu_alto := Color(0.16, 0.10, 0.20) if vazio else Color(0.28, 0.10, 0.36)
	var ceu_baixo := Color(0.30, 0.18, 0.30) if vazio else Color(1.0, 0.56, 0.20)
	var faixas: int = 14
	for i: int in range(faixas):
		var cor: Color = ceu_alto.lerp(ceu_baixo, float(i) / (faixas - 1))
		tela.draw_rect(Rect2(0, h * i / faixas, l, h / faixas + 1.0), cor)
	if not vazio:
		tela.draw_circle(Vector2(l * 0.5, h - 4.0), 27.0, Color(1.0, 0.86, 0.45))
	var serra := Color(0.22, 0.12, 0.24) if vazio else Color(0.36, 0.13, 0.30)
	tela.draw_colored_polygon(PackedVector2Array([Vector2(0, h - 20), Vector2(l * 0.18, h - 36),
		Vector2(l * 0.38, h - 6), Vector2(l * 0.62, h - 8), Vector2(l * 0.80, h - 32),
		Vector2(l, h - 14), Vector2(l, h + 1), Vector2(0, h + 1)]), serra)
	var chao := Color(0.12, 0.08, 0.14) if vazio else Color(0.30, 0.14, 0.14)
	tela.draw_rect(Rect2(0, h, l, a - h), chao)
	tela.draw_colored_polygon(PackedVector2Array([Vector2(l * 0.485, h), Vector2(l * 0.515, h),
		Vector2(l * 0.78, a), Vector2(l * 0.22, a)]), Color(0.10, 0.08, 0.11))
	for trecho: Vector2 in [Vector2(0.08, 0.18), Vector2(0.34, 0.52), Vector2(0.70, 1.0)]:
		var y0: float = lerpf(h, a, trecho.x)
		var y1: float = lerpf(h, a, trecho.y)
		tela.draw_line(Vector2(l * 0.5, y0), Vector2(l * 0.5, y1), Color(1.0, 0.85, 0.35, 0.35 if vazio else 1.0), 1.0 + trecho.y * 3.0)
	var sombra := Color(0.14, 0.05, 0.14)
	if vazio:
		var c := Vector2(l * 0.5, h * 0.55)
		tela.draw_circle(c, 24.0, Color(ROXO, 0.9))
		tela.draw_arc(c, 24.0, 0.0, TAU, 40, Color(CREME, 0.7), 2.0, true)
		tela.draw_line(c - Vector2(11, 0), c + Vector2(11, 0), CREME, 4.0)
		tela.draw_line(c - Vector2(0, 11), c + Vector2(0, 11), CREME, 4.0)
	elif lugar == "Em Tarrafas":
		for casa: Vector3 in [Vector3(0.05, 30, 34), Vector3(0.18, 46, 26), Vector3(0.69, 38, 30), Vector3(0.83, 26, 36)]:
			tela.draw_rect(Rect2(l * casa.x, h + 8 - casa.y, casa.z, casa.y), sombra)
			tela.draw_rect(Rect2(l * casa.x + 8, h - 8, 7, 9), Color(1.0, 0.85, 0.45))
	elif lugar == "No posto":
		tela.draw_rect(Rect2(l * 0.09, h - 36, l * 0.24, 9), sombra)       # cobertura
		for x: float in [0.11, 0.29]:
			tela.draw_rect(Rect2(l * x, h - 28, 4, 40), sombra)              # colunas
		tela.draw_rect(Rect2(l * 0.19, h - 8, 12, 20), Color(0.72, 0.08, 0.08))  # bomba
	else:
		tela.draw_rect(Rect2(l * 0.14, h - 24, 5, 34), sombra)              # mandacaru
		tela.draw_rect(Rect2(l * 0.14 - 10, h - 14, 10, 5), sombra)
		tela.draw_rect(Rect2(l * 0.14 - 10, h - 24, 5, 14), sombra)
		tela.draw_rect(Rect2(l * 0.14 + 5, h - 6, 10, 5), sombra)
		tela.draw_rect(Rect2(l * 0.14 + 10, h - 18, 5, 16), sombra)


# ---------------- Confirmacao ----------------

func _criar_confirmacao() -> void:
	var escuro := ColorRect.new()
	escuro.color = Color(0.03, 0.01, 0.05, 0.75)
	_confirma = escuro
	add_child(_confirma)
	_confirma.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	_confirma.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", _caixa(ROXO, LARANJA, 3))
	centro.add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 14)
	painel.add_child(coluna)
	_pergunta = _texto("", 30, LARANJA)
	coluna.add_child(_pergunta)
	_aviso_confirma = _texto("", 17, CREME)
	coluna.add_child(_aviso_confirma)
	var linha := HBoxContainer.new()
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.add_theme_constant_override("separation", 14)
	coluna.add_child(linha)
	linha.add_child(_botao("Cancelar", func() -> void: _confirma.visible = false))
	linha.add_child(_botao("Sim, substituir", func() -> void: _escolher(_pendente)))
	_confirma.visible = false


# ---------------- Pecas ----------------

func _texto(conteudo: String, tamanho: int, cor: Color) -> Label:
	var rotulo := Label.new()
	rotulo.text = conteudo
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.14, cor.a))
	rotulo.add_theme_constant_override("outline_size", maxi(3, tamanho / 6))
	return rotulo


func _botao(conteudo: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = conteudo
	botao.custom_minimum_size = Vector2(200.0, 48.0)
	botao.pressed.connect(acao)
	return botao


func _espaco(altura: float) -> Control:
	var espaco := Control.new()
	espaco.custom_minimum_size.y = altura
	return espaco


func _caixa(cor: Color, borda: Color, largura: int) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.border_color = borda
	estilo.set_border_width_all(largura)
	estilo.set_corner_radius_all(18)
	estilo.set_content_margin_all(20)
	estilo.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	estilo.shadow_size = 12
	return estilo


## O conteudo do cartao nao pode roubar o clique.
func _ignorar_mouse(no: Control) -> void:
	no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for filho: Node in no.get_children():
		if filho is Control:
			_ignorar_mouse(filho)


func _animar(cartao: Button, escala: float) -> void:
	cartao.pivot_offset = cartao.size * 0.5
	cartao.create_tween().tween_property(cartao, "scale", Vector2.ONE * escala, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
