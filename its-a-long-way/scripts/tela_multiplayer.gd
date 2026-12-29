extends CenterContainer
## Janela do multiplayer: perfil (nome, cor, indicador), Host e Entrar.

const Tema = preload("res://scripts/tema_painel.gd")

var rede: Node
var _nome: LineEdit
var _ip: LineEdit
var _aviso: Label
var _lista: Label
var _conexao: VBoxContainer


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var painel := PanelContainer.new()
	painel.custom_minimum_size = Vector2(460, 0)
	add_child(painel)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	painel.add_child(coluna)
	coluna.add_child(Tema.texto("MULTIPLAYER", 28, Tema.LARANJA))
	_nome = LineEdit.new()
	_nome.placeholder_text = "Seu nome"
	_nome.max_length = 16
	_nome.text = rede.eu_nome
	coluna.add_child(_nome)

	var cor := ColorPickerButton.new()
	cor.text = "Minha cor (RGB)"
	cor.custom_minimum_size.y = 40
	cor.color = rede.eu_cor
	cor.edit_alpha = false
	cor.get_picker().color_mode = ColorPicker.MODE_RGB
	cor.color_changed.connect(func(c: Color) -> void: rede.eu_cor = c)
	cor.popup_closed.connect(func() -> void: rede.salvar_perfil())
	coluna.add_child(cor)

	var forma := OptionButton.new()
	forma.add_item("Indicador: triângulo")
	forma.add_item("Indicador: bolinha")
	forma.selected = rede.eu_forma
	forma.item_selected.connect(func(i: int) -> void:
		rede.eu_forma = i
		rede.salvar_perfil())
	coluna.add_child(forma)

	_conexao = VBoxContainer.new()
	_conexao.add_theme_constant_override("separation", 8)
	coluna.add_child(_conexao)
	var simples := CheckButton.new()
	simples.text = "Carros dos amigos simples (PC fraco)"
	simples.button_pressed = rede.carros_simples
	simples.toggled.connect(func(v: bool) -> void: rede.carros_simples = v)
	_conexao.add_child(simples)
	Tema.botao(_conexao, "Host (criar sala)").pressed.connect(_host)
	_ip = LineEdit.new()
	_ip.placeholder_text = "IP do host"
	_ip.text = rede.eu_ip
	_conexao.add_child(_ip)
	Tema.botao(_conexao, "Entrar").pressed.connect(_entrar)

	_lista = Tema.texto("", 16, Tema.CREME)
	coluna.add_child(_lista)
	_aviso = Tema.texto("", 16, Tema.VERDE)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.custom_minimum_size.x = 420
	coluna.add_child(_aviso)
	Tema.botao(coluna, "Voltar").pressed.connect(voltar)
	rede.mensagem.connect(func(t: String) -> void: _aviso.text = t)


func abrir() -> void:
	_conexao.visible = not rede.ativo
	_nome.editable = not rede.ativo
	_aviso.text = ""
	_lista.text = ""
	if rede.ativo:
		var linhas: Array[String] = []
		for j: Dictionary in rede.jogadores.values():
			linhas.append("Vaga %d: %s" % [j.vaga + 1, j.nome])
		if multiplayer.is_server():
			linhas.append("\nSeu IP (mande para os amigos):\n" + _meus_ips())
		linhas.append("J: missões em dupla")
		_lista.text = "\n".join(linhas)
	visible = true


func voltar() -> void:
	_guardar()
	if not rede.ativo:
		rede.desconectar()  # cancela uma tentativa de entrar
	visible = false


func _meus_ips() -> String:
	var lista: Array[String] = []
	for ip: String in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			var rotulo: String = " (Radmin VPN)" if ip.begins_with("26.") else ""
			lista.append(ip + rotulo)
	return "\n".join(lista)


func _guardar() -> void:
	if not rede.ativo:
		rede.eu_nome = _nome.text.strip_edges() if _nome.text.strip_edges() != "" else "Jogador"
		rede.eu_ip = _ip.text.strip_edges()
	rede.salvar_perfil()


func _host() -> void:
	_guardar()
	rede.criar()


func _entrar() -> void:
	_guardar()
	rede.entrar(_ip.text)
