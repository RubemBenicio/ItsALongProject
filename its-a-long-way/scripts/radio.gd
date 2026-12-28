extends Node
## Radio do jogo: toca os arquivos .mp3 / .ogg / .wav da pasta res://musicas.
## Teclas: N = proxima, B = anterior, M = liga/desliga, P = abre o Spotify.
## Uso: no mundo.tscn, crie um no filho da raiz, tipo Node, e anexe este script.

const PASTA: String = "res://musicas"
## Cole aqui o link da sua playlist. Ele abre fora do jogo.
const LINK_SPOTIFY: String = "https://open.spotify.com"
const VOLUME_DB: float = -8.0

var _faixas: Array[String] = []
var _atual: int = 0
var _som: AudioStreamPlayer
var _aviso: Label
var _tempo_aviso: float = 0.0
var _botao: Button
var _painel: PanelContainer
var _lista: ItemList
var _coluna: VBoxContainer
var _menu: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_som = AudioStreamPlayer.new()
	_som.volume_db = VOLUME_DB
	_som.finished.connect(func() -> void: _tocar(_atual + 1))
	add_child(_som)

	var camada := CanvasLayer.new()
	camada.layer = 11
	add_child(camada)
	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 18)
	_aviso.add_theme_color_override("font_color", Color(1.0, 0.91, 0.76))
	_aviso.add_theme_color_override("font_outline_color", Color(0.19, 0.08, 0.22))
	_aviso.add_theme_constant_override("outline_size", 6)
	_aviso.position = Vector2(24.0, 100.0)
	camada.add_child(_aviso)

	for arquivo: String in ResourceLoader.list_directory(PASTA):
		if arquivo.get_extension().to_lower() in ["mp3", "ogg", "wav"]:
			_faixas.append(PASTA.path_join(arquivo))
	_faixas.sort()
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

	_lista = ItemList.new()
	_lista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for faixa: String in _faixas:
		_lista.add_item(faixa.get_file().get_basename())
	if _faixas.is_empty():
		_lista.add_item("Pasta musicas vazia", null, false)
	else:
		_lista.item_selected.connect(_tocar)
	coluna.add_child(_lista)

	var controles := HBoxContainer.new()
	controles.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.add_child(controles)
	_adicionar_controle(controles, "Anterior", func() -> void: _tocar(_atual - 1))
	_adicionar_controle(controles, "Tocar/Parar", _alternar)
	_adicionar_controle(controles, "Próxima", func() -> void: _tocar(_atual + 1))

	var rotulo_geral := Label.new()
	rotulo_geral.text = "Volume geral"
	coluna.add_child(rotulo_geral)
	var geral := HSlider.new()
	geral.max_value = 1.0
	geral.step = 0.05
	geral.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	geral.value_changed.connect(func(v: float) -> void:
		AudioServer.set_bus_volume_db(0, linear_to_db(v))
		_salvar_audio())
	coluna.add_child(geral)

	var rotulo := Label.new()
	rotulo.text = "Volume da música"
	coluna.add_child(rotulo)
	var volume := HSlider.new()
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = db_to_linear(_som.volume_db)
	volume.value_changed.connect(func(v: float) -> void:
		_som.volume_db = linear_to_db(v)
		_salvar_audio())
	coluna.add_child(volume)


func _adicionar_controle(pai: Control, texto: String, acao: Callable) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.pressed.connect(acao)
	pai.add_child(botao)


## O menu pega a lista e os volumes para colocar na aba Audio.
func pegar_conteudo() -> Control:
	_painel.remove_child(_coluna)
	return _coluna


func _salvar_audio() -> void:
	var dados := ConfigFile.new()
	dados.set_value("audio", "geral", db_to_linear(AudioServer.get_bus_volume_db(0)))
	dados.set_value("audio", "musica", db_to_linear(_som.volume_db))
	dados.save("user://audio.cfg")


func _alternar() -> void:
	if _faixas.is_empty():
		_avisar("Coloque músicas na pasta musicas")
		return
	_som.stream_paused = not _som.stream_paused
	_avisar("Rádio desligado" if _som.stream_paused else "Rádio ligado")


func _tocar(indice: int) -> void:
	if _faixas.is_empty():
		return
	_atual = posmod(indice, _faixas.size())
	_som.stream = load(_faixas[_atual]) as AudioStream
	_som.stream_paused = false
	_som.play()
	if _lista != null:
		_lista.select(_atual)
	_avisar("Rádio: " + _faixas[_atual].get_file().get_basename())


func _avisar(texto: String) -> void:
	_aviso.text = texto
	_tempo_aviso = 4.0


func _process(delta: float) -> void:
	_tempo_aviso -= delta
	_aviso.visible = _tempo_aviso > 0.0
	_botao.visible = false  # o botao agora fica no menu de pausa
	if _menu == null or _menu.get("_estado") != "pausa":
		_painel.visible = false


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
