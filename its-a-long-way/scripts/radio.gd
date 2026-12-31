extends Node
## Radio do jogo: toca os arquivos .mp3 / .ogg / .wav da pasta res://musicas.
## Cada subpasta (funk, pagode, mpb...) e uma estacao. A tecla ponto troca de estacao.
## Teclas: N = proxima, B = anterior, M = liga/desliga, P = abre o Spotify.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, e anexe este script.

const PASTA: String = "res://musicas"
const Cartao = preload("res://scripts/cartao_radio.gd")
const GENEROS: Array[String] = ["mpb", "forro", "funk", "brega", "pagode", "samba", "sertanejo", "rock"]
const NOMES: Dictionary = {"mpb": "MPB", "forro": "Forró", "funk": "Funk", "brega": "Brega funk",
	"pagode": "Pagode", "samba": "Samba", "sertanejo": "Sertanejo", "rock": "Rock"}
## Cole aqui o link da sua playlist. Ele abre fora do jogo.
const VOLUME_DB: float = -8.0
## Batidas por minuto de cada estacao (os farois da balada piscam neste ritmo).
const BPM: Dictionary = {"mpb": 96.0, "forro": 128.0, "funk": 130.0, "brega": 160.0,
	"pagode": 100.0, "samba": 104.0, "sertanejo": 92.0, "rock": 120.0}

var desligado: bool = false   # o jogador desligou
var abafado: bool = false     # a balada tapou o som do radio com o do DJ

var _faixas: Array[String] = []
var _atual: int = 0
var _som: AudioStreamPlayer
var _cartao: PanelContainer
var _estacoes: Array[String] = []   # "" = todas
var _musicas: Dictionary = {}       # estacao -> arquivos
var _estacao: int = 0
var _escolha: OptionButton
var _botao: Button
var _painel: PanelContainer
var _lista: ItemList
var _coluna: VBoxContainer
var _titulo_faixa: Label
var _botao_tocar: Button
var _menu: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_som = AudioStreamPlayer.new()
	_som.volume_db = VOLUME_DB
	_som.finished.connect(_noticia)
	add_child(_som)

	var camada := CanvasLayer.new()
	camada.layer = 11
	add_child(camada)
	_cartao = Cartao.new()
	camada.add_child(_cartao)

	_ler_pastas()
	_criar_lista(camada)
	if not _faixas.is_empty():
		_tocar(randi() % _faixas.size())


## Botao "Musicas" e lista, visiveis so no menu de pausa.
func _criar_lista(camada: CanvasLayer) -> void:
	_menu = get_parent().get_node_or_null("Menu")
	var raiz := Control.new()
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _menu != null and _menu.has_method("_tema"):
		raiz.theme = _menu.call("_tema")
	camada.add_child(raiz)
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_botao = Button.new()
	_botao.text = "Músicas"
	_botao.visible = false
	_botao.pressed.connect(func() -> void: _painel.visible = not _painel.visible)
	raiz.add_child(_botao)
	_botao.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_botao.offset_left = -184.0
	_botao.offset_right = -24.0
	_botao.offset_top = 40.0
	_botao.offset_bottom = 90.0

	_painel = PanelContainer.new()
	_painel.visible = false
	raiz.add_child(_painel)
	_painel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_painel.offset_left = -344.0
	_painel.offset_right = -24.0
	_painel.offset_top = 104.0
	_painel.offset_bottom = -32.0
	var coluna := VBoxContainer.new()
	_coluna = coluna
	var dados := ConfigFile.new()
	dados.load("user://audio.cfg")  # se nao existir, usa o padrao
	AudioServer.set_bus_volume_db(0, linear_to_db(float(dados.get_value("audio", "geral", 1.0))))
	_som.volume_db = linear_to_db(float(dados.get_value("audio", "musica", db_to_linear(VOLUME_DB))))
	coluna.add_theme_constant_override("separation", 8)
	_painel.add_child(coluna)

	coluna.add_theme_constant_override("separation", 10)

	# Faixa atual em destaque.
	var rotulo := Label.new()
	rotulo.text = "TOCANDO AGORA"
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", 13)
	rotulo.add_theme_color_override("font_color", Color(1.0, 0.62, 0.25))
	coluna.add_child(rotulo)
	_titulo_faixa = Label.new()
	_titulo_faixa.text = "Nenhuma música"
	_titulo_faixa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo_faixa.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_titulo_faixa.add_theme_font_size_override("font_size", 22)
	coluna.add_child(_titulo_faixa)

	_escolha = OptionButton.new()
	_escolha.focus_mode = Control.FOCUS_NONE
	for e: String in _estacoes:
		_escolha.add_item("Estação: %s  (%d)" % [_nome_estacao(e), (_musicas[e] as Array).size()])
	_escolha.select(_estacao)
	_escolha.item_selected.connect(_mudar_estacao)
	coluna.add_child(_escolha)

	var controles := HBoxContainer.new()
	controles.alignment = BoxContainer.ALIGNMENT_CENTER
	controles.add_theme_constant_override("separation", 14)
	coluna.add_child(controles)
	_adicionar_controle(controles, "◀◀", func() -> void: _tocar(_atual - 1))
	_botao_tocar = _adicionar_controle(controles, "Pausar", _alternar)
	_botao_tocar.custom_minimum_size.x = 130.0
	_adicionar_controle(controles, "▶▶", func() -> void: _tocar(_atual + 1))

	_lista = ItemList.new()
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.custom_minimum_size.y = 110.0
	_lista.add_theme_constant_override("v_separation", 8)
	var marcado := StyleBoxFlat.new()
	marcado.bg_color = Color(1.0, 0.52, 0.18, 0.85)
	marcado.set_corner_radius_all(6)
	for nome: String in ["selected", "selected_focus"]:
		_lista.add_theme_stylebox_override(nome, marcado)
	_lista.add_theme_color_override("font_selected_color", Color.WHITE)
	_lista.item_selected.connect(_tocar)
	_encher_lista()
	coluna.add_child(_lista)

	# Volumes: nome, barra e porcentagem na mesma linha.
	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 12)
	coluna.add_child(grade)
	_barra_volume(grade, "Geral", db_to_linear(AudioServer.get_bus_volume_db(0)),
		func(v: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(v)))
	_barra_volume(grade, "Música", db_to_linear(_som.volume_db),
		func(v: float) -> void: _som.volume_db = linear_to_db(v))


func _barra_volume(grade: GridContainer, nome: String, valor: float, aplicar: Callable) -> void:
	var texto := Label.new()
	texto.text = nome
	grade.add_child(texto)
	var barra := HSlider.new()
	barra.max_value = 1.0
	barra.step = 0.05
	barra.value = valor
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grade.add_child(barra)
	var porcento := Label.new()
	porcento.text = "%d%%" % roundi(barra.value * 100.0)
	porcento.custom_minimum_size.x = 48.0
	porcento.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grade.add_child(porcento)
	barra.value_changed.connect(func(v: float) -> void:
		aplicar.call(v)
		porcento.text = "%d%%" % roundi(v * 100.0)
		_salvar_audio())


func _adicionar_controle(pai: Control, texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


## Le a pasta musicas e as subpastas de genero (a de dancas fica de fora).
func _ler_pastas() -> void:
	var soltas: Array[String] = _arquivos(PASTA)
	_musicas[""] = soltas.duplicate()
	_estacoes = [""]
	for genero: String in GENEROS:
		var lista: Array[String] = _arquivos(PASTA.path_join(genero))
		# as musicas soltas na pasta principal tambem contam como MPB
		if genero == "mpb":
			lista = soltas + lista
		(_musicas[""] as Array).append_array(lista.filter(func(f: String) -> bool: return not (_musicas[""] as Array).has(f)))
		_musicas[genero] = lista
		_estacoes.append(genero)
	var dados := ConfigFile.new()
	dados.load("user://audio.cfg")
	_estacao = maxi(0, _estacoes.find(str(dados.get_value("audio", "estacao", ""))))
	_faixas.assign(_musicas[_estacoes[_estacao]])
	if _faixas.is_empty():
		_estacao = 0
		_faixas.assign(_musicas[""])


func _arquivos(pasta: String) -> Array[String]:
	var lista: Array[String] = []
	for arquivo: String in ResourceLoader.list_directory(pasta):
		if arquivo.get_extension().to_lower() in ["mp3", "ogg", "wav"]:
			lista.append(pasta.path_join(arquivo))
	lista.sort()
	return lista


func _nome_estacao(e: String) -> String:
	return NOMES.get(e, "Todas")


func _encher_lista() -> void:
	_lista.clear()
	for faixa: String in _faixas:
		_lista.add_item("   " + faixa.get_file().get_basename())
	if _faixas.is_empty():
		_lista.add_item("Coloque músicas em musicas/%s" % _estacoes[_estacao], null, false)


func _mudar_estacao(i: int) -> void:
	_estacao = posmod(i, _estacoes.size())
	_faixas.assign(_musicas[_estacoes[_estacao]])
	_escolha.select(_estacao)
	_encher_lista()
	_salvar_audio()
	if _faixas.is_empty():
		_som.stop()
		_titulo_faixa.text = "Nenhuma música"
		_avisar("Estação %s vazia: coloque músicas em musicas/%s" % [_nome_estacao(_estacoes[_estacao]), _estacoes[_estacao]])
	else:
		_tocar(randi() % _faixas.size())


## O menu pega a lista e os volumes para colocar na aba Audio.
func pegar_conteudo() -> Control:
	_painel.remove_child(_coluna)
	return _coluna


func _salvar_audio() -> void:
	var dados := ConfigFile.new()
	dados.set_value("audio", "geral", db_to_linear(AudioServer.get_bus_volume_db(0)))
	dados.set_value("audio", "musica", db_to_linear(_som.volume_db))
	dados.set_value("audio", "estacao", _estacoes[_estacao])
	dados.save("user://audio.cfg")


func _alternar() -> void:
	if _faixas.is_empty():
		_avisar("Coloque músicas na pasta musicas")
		return
	desligado = not desligado
	_som.stream_paused = desligado or abafado
	_botao_tocar.text = "Tocar" if desligado else "Pausar"
	_avisar("Rádio desligado" if desligado else "Rádio ligado")


func ligado() -> bool:
	return not desligado and not _faixas.is_empty()


func bpm() -> float:
	return BPM.get(_estacoes[_estacao], 118.0)


func abafar(sim: bool) -> void:
	abafado = sim
	_som.stream_paused = desligado or abafado


func _tocar(indice: int) -> void:
	if _faixas.is_empty():
		return
	_atual = posmod(indice, _faixas.size())
	_som.stream = load(_faixas[_atual]) as AudioStream
	desligado = false
	_som.play()
	_som.stream_paused = abafado
	if _lista != null:
		_lista.select(_atual)
		_lista.ensure_current_is_visible()
	_titulo_faixa.text = _faixas[_atual].get_file().get_basename()
	_botao_tocar.text = "Pausar"
	_cartao.mostrar("NO AR · " + _nome_estacao(_estacoes[_estacao]).to_upper(), _faixas[_atual].get_file().get_basename(), 4.0)


## Radio comunitaria: uma noticia entre uma musica e outra.
const Sons = preload("res://scripts/sons.gd")
const NOTICIAS: Array[String] = [
	"o jegue do Seu Raimundo foi visto atravessando a pista. Buzinem!",
	"tem São João na entrada de cada cidade. Levem a fome.",
	"a blitz hoje está educada, mas está lá. Parem e mostrem o documento.",
	"romeiro pede carona na beira da estrada e paga em dia.",
	"posto com lava-jato, lanchonete e rede. É só chegar.",
	"quem leva ovo no frete não freia de supetão.",
]
var _n_noticia: int = 0


func _noticia() -> void:
	var vinheta := AudioStreamPlayer.new()
	vinheta.stream = Sons.criar("copo")
	add_child(vinheta)
	vinheta.play()
	_cartao.mostrar("RÁDIO COMUNITÁRIA", "Atenção: " + NOTICIAS[_n_noticia % NOTICIAS.size()], 6.5)
	_n_noticia += 1
	await get_tree().create_timer(7.0).timeout
	vinheta.queue_free()
	if not desligado and not _som.playing:
		_tocar(_atual + 1)


func _avisar(texto: String) -> void:
	_cartao.mostrar("RÁDIO", texto, 3.0)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_N:
			_tocar(_atual + 1)
		KEY_B:
			_tocar(_atual - 1)
		KEY_M:
			_alternar()
		KEY_PERIOD:
			_mudar_estacao(_estacao + 1)
