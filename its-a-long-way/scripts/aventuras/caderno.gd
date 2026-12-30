extends "res://scripts/aventuras/modulo.gd"
## Tecla I: album de placas e cidades, tuning e racha. F10: modo foto.

const Colisao = preload("res://scripts/colisao.gd")
const Tema = preload("res://scripts/tema_painel.gd")
const PLACA_CADA: float = 800.0
const NOMES: Array[String] = ["Várzea Alegre", "Farias Brito", "Assaré", "Antonina do Norte", "Cariús",
	"Jucás", "Saboeiro", "Aiuaba", "Campos Sales", "Araripe", "Potengi", "Altaneira"]
## Preco de cada mudanca (0 = de graca). Tirar o enfeite tambem e de graca.
const PRECOS: Dictionary = {"cor": 0, "frase": 5, "calota": 5, "bagageiro": 8, "neon": 10}
const FRASES: Array[String] = ["", "Deus é fiel", "Não me siga, também tô perdido", "Devagar e sempre",
	"Foi Deus que me deu", "Corro porque a sogra vem atrás", "Saudade é o que não buzina"]
const NEONS: Array[Color] = [Color.BLACK, Color(1.0, 0.1, 0.6), Color(0.1, 0.8, 1.0), Color(0.2, 1.0, 0.3), Color(1.0, 0.5, 0.0)]
const NOMES_NEON: Array[String] = ["sem", "rosa", "azul", "verde", "laranja"]
const FILTROS: Array[String] = ["Sem filtro", "Pôr do sol", "Antigo (sépia)", "Preto e branco"]
const CODIGO_FILTRO := """shader_type canvas_item;
uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform int modo = 0;
void fragment() {
	vec3 c = texture(tela, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	if (modo == 1) c = mix(c, c * vec3(1.35, 0.85, 0.65) + vec3(0.06, 0.0, 0.04), 0.8);
	else if (modo == 2) c = vec3(l) * vec3(1.12, 0.96, 0.74);
	else if (modo == 3) c = vec3(smoothstep(0.02, 0.95, l));
	COLOR = vec4(c, 1.0);
}"""

var placas: Array[int] = []
var cidades: Array[int] = []
var _frase: int = 0
var _neon: int = 0
var _bagageiro: bool = false
var _cor: int = 0
var _calota: int = 0
var _pintadas: Array = []      # [malha, superficie, material que estava antes]
var _calotas: Array[MeshInstance3D] = []
const CORES: Array[Color] = [Color.WHITE, Color(1.0, 0.2, 0.15), Color(0.2, 0.45, 1.0), Color(0.2, 0.8, 0.35), Color(1.0, 0.85, 0.15), Color(0.6, 0.25, 0.9)]
const NOMES_CORES: Array[String] = ["original", "vermelho", "azul", "verde", "amarelo", "roxo"]
const CALOTAS: Array[Color] = [Color.BLACK, Color(0.85, 0.87, 0.9), Color(1.0, 0.75, 0.2), Color(0.9, 0.1, 0.1)]
const NOMES_CALOTAS: Array[String] = ["sem", "cromada", "dourada", "vermelha"]
var _marco: Node3D
var _marco_n: int = -1
var _painel: PanelContainer
var _camada := CanvasLayer.new()
var _enfeites := Node3D.new()
var _texto_frase: Label3D
var _assinatura: String = ""   # muda quando o carro muda
var _traseira := Vector3.ZERO  # onde a frase encosta na lataria
var _luz := OmniLight3D.new()
var _bagagem := Node3D.new()
var _medida := AABB()
var _relogio: float = 0.0
# foto
var _foto: bool = false
var _camera: Camera3D
var _anterior: Camera3D
var _giro: float = 0.6
var _altura: float = 1.3
var _raio: float = 4.8
var _filtro: int = 0
var _tela_foto := CanvasLayer.new()
var _quadro := ColorRect.new()
var _legenda: Label
var _escondidas: Array[CanvasLayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_camada.layer = 22
	add_child(_camada)
	add_child(_enfeites)


func exportar() -> Dictionary:
	return {"placas": placas.duplicate(), "cidades": cidades.duplicate(),
		"frase": _frase, "neon": _neon, "cor": _cor, "calota": _calota, "bagageiro": _bagageiro}


func importar(dados: Dictionary) -> void:
	placas.assign(dados.get("placas", []))
	cidades.assign(dados.get("cidades", []))
	_frase = int(dados.get("frase", 0))
	_neon = int(dados.get("neon", 0))
	_cor = int(dados.get("cor", 0))
	_calota = int(dados.get("calota", 0))
	_relogio = 0.0
	_bagageiro = bool(dados.get("bagageiro", false))
	_marco_n = -1
	_medida = AABB()
	_fechar()


func passo(delta: float) -> void:
	_passo_album()
	_passo_enfeites(delta)
	_passo_calotas()


func _passo_album() -> void:
	var z: float = base.carro.global_position.z
	var n: int = maxi(floori((z + 20.0) / PLACA_CADA), 1)
	if n != _marco_n:
		_marco_n = n
		if is_instance_valid(_marco):
			_marco.queue_free()
		_marco = Node3D.new()
		_marco.position = base.ponto(n * PLACA_CADA, -7.0)
		add_child(_marco)
		base.caixa(_marco, Color(0.4, 0.42, 0.45), Vector3(0, 1.0, 0), Vector3(0.12, 2.0, 0.12))
		Colisao.coluna(_marco, Vector3.ZERO, 0.14, 2.0)
		base.placa(_marco, "%s\n%d km" % [NOMES[(n - 1) % NOMES.size()], 12 + n * 7 % 40], Vector3(0, 2.5, 0), Color(0.75, 1.0, 0.8), 0.004)
	var nome: int = (n - 1) % NOMES.size()
	if absf(z - n * PLACA_CADA) < 6.0 and not placas.has(nome):
		placas.append(nome)
		base.avisar("Placa nova no álbum: %s (%d/%d)" % [NOMES[nome], placas.size(), NOMES.size()])
	if base.na_cidade(z):
		var c: RefCounted = base.gerador._cidade
		var volta: int = int(floor((z / 40.0 - c.PRIMEIRA) / c.PERIODO))
		if not cidades.has(volta):
			cidades.append(volta)
			base.avisar("Cidade visitada: Tarrafas nº %d" % (volta + 1))


# ---------------- Tuning ----------------

## Tamanho do carro visivel, no espaco do carro.
func _medir() -> AABB:
	var total := AABB()
	var tem: bool = false
	var para_carro: Transform3D = base.carro.global_transform.affine_inverse()
	for no: Node in base.carro.find_children("*", "MeshInstance3D", true, false):
		var m := no as MeshInstance3D
		if not m.is_visible_in_tree() or m.has_meta("sombra"):  # caixas de sombra nao contam
			continue
		var caixa: AABB = (para_carro * m.global_transform) * m.get_aabb()
		if caixa.size.length() > 9.0:
			continue
		total = total.merge(caixa) if tem else caixa
		tem = true
	return total if tem else AABB(Vector3(-0.85, 0, -2.0), Vector3(1.7, 1.45, 4.0))


func _assinar() -> String:
	var texto: String = String(base.carro.get_meta("modelo", ""))
	var visual: Node = base.carro.get_node_or_null("VisualCarro")
	if visual != null:
		for no: Node in visual.get_children():
			var peca := no as Node3D
			if peca != null and peca.visible:
				texto += "|%s %s" % [peca.name, peca.transform]
	return texto


## Ponto mais atras da lataria, no meio e na altura do porta-malas.
func _achar_traseira() -> Vector3:
	var y: float = _medida.position.y + _medida.size.y * 0.44
	var faixa: float = _medida.size.y * 0.09
	var meio: float = _medida.size.x * 0.28
	var fundo: float = -INF
	var para_carro: Transform3D = base.carro.global_transform.affine_inverse()
	for no: Node in base.carro.find_children("*", "MeshInstance3D", true, false):
		var m := no as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or m.has_meta("sombra"):
			continue
		var t: Transform3D = para_carro * m.global_transform
		for s: int in range(m.mesh.get_surface_count()):
			var pontos: PackedVector3Array = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for p: Vector3 in t * pontos:
				if p.z > fundo and absf(p.y - y) < faixa and absf(p.x) < meio:
					fundo = p.z
	if fundo == -INF:
		fundo = _medida.end.z
	return Vector3(0.0, y, fundo + 0.025)


## Letra proporcional ao carro: ocupa no maximo 60% da largura e 13 cm de altura.
func _enquadrar_frase(texto: String) -> void:
	_texto_frase.text = texto
	_texto_frase.position = _traseira
	if texto == "":
		return
	var fonte: Font = ThemeDB.fallback_font
	var largura_px: float = fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, _texto_frase.font_size).x
	var alvo: float = _medida.size.x * 0.6
	_texto_frase.pixel_size = minf(alvo / maxf(largura_px, 1.0), 0.13 / _texto_frase.font_size)
	_texto_frase.autowrap_mode = TextServer.AUTOWRAP_OFF
	if _texto_frase.pixel_size * _texto_frase.font_size < 0.075:  # frase longa: duas linhas
		_texto_frase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_texto_frase.width = largura_px * 0.6
		_texto_frase.pixel_size = minf(alvo / (largura_px * 0.6), 0.09 / _texto_frase.font_size)


## Altura do teto do carro atual.
func teto() -> float:
	return _medida.end.y if _medida.size.y > 0.5 else 1.5


func _passo_enfeites(delta: float) -> void:
	_enfeites.global_transform = base.carro.global_transform
	_relogio -= delta
	if _relogio > 0.0:
		return
	_relogio = 2.0
	if _texto_frase == null:
		_texto_frase = Label3D.new()
		_texto_frase.font_size = 64
		_texto_frase.pixel_size = 0.0018
		_texto_frase.outline_size = 20
		_enfeites.add_child(_texto_frase)
		_luz.omni_range = 3.2
		_luz.light_energy = 3.0
		_luz.position.y = 0.15
		_enfeites.add_child(_luz)
		_enfeites.add_child(_bagagem)
		base.caixa(_bagagem, Color(0.15, 0.15, 0.17), Vector3(0, 0.02, 0), Vector3(1.2, 0.05, 1.3))
		base.caixa(_bagagem, Color(0.55, 0.12, 0.1), Vector3(-0.25, 0.2, -0.2), Vector3(0.55, 0.3, 0.7))
		base.caixa(_bagagem, Color(0.1, 0.3, 0.5), Vector3(0.3, 0.16, 0.25), Vector3(0.45, 0.22, 0.6))
	var assinatura: String = _assinar()
	if assinatura != _assinatura:  # medir a malha e caro: so quando troca o carro
		_assinatura = assinatura
		_medida = _medir()
		_traseira = _achar_traseira()
	_pintar()
	_enquadrar_frase(FRASES[_frase])
	_luz.visible = _neon > 0
	_luz.light_color = NEONS[_neon]
	_bagagem.visible = _bagageiro
	_bagagem.position = Vector3(0, _medida.end.y + 0.02, 0.2)
	_bagagem.visible = _bagagem.visible and base.modulos[1]._frete <= 0.0  # a carga usa o teto


func _tunar(tipo: String) -> void:
	var tirando: bool = false   # a proxima opcao e "sem"
	match tipo:
		"frase": tirando = (_frase + 1) % FRASES.size() == 0
		"neon": tirando = (_neon + 1) % NEONS.size() == 0
		"calota": tirando = (_calota + 1) % CALOTAS.size() == 0
		"bagageiro": tirando = _bagageiro
	var preco: int = 0 if tirando else int(PRECOS[tipo])
	if preco > 0 and not base.viagem.entregas.gastar(preco):
		base.avisar("Essa mudança custa R$ %d." % preco)
		return
	match tipo:
		"frase": _frase = (_frase + 1) % FRASES.size()
		"neon": _neon = (_neon + 1) % NEONS.size()
		"bagageiro": _bagageiro = not _bagageiro
		"cor": _cor = (_cor + 1) % CORES.size()
		"calota": _calota = (_calota + 1) % CALOTAS.size()
	base.som("tabela")
	_relogio = 0.0
	_abrir()


func _preco(tipo: String) -> String:
	return "grátis" if int(PRECOS[tipo]) == 0 else "R$ %d" % PRECOS[tipo]


## Pinta a lataria: os materiais com nome de pintura ou, se nao houver,
## o que cobre mais triangulos no carro.
func _pintar() -> void:
	for p: Array in _pintadas:
		if is_instance_valid(p[0]):
			(p[0] as MeshInstance3D).set_surface_override_material(p[1], p[2])
	_pintadas.clear()
	if _cor == 0:
		return
	var por_material: Dictionary = {}   # material -> [triangulos, [[malha, s], ...]]
	for no: Node in base.carro.find_children("*", "MeshInstance3D", true, false):
		var m := no as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null:
			continue
		for s: int in range(m.mesh.get_surface_count()):
			var mat := m.get_active_material(s) as BaseMaterial3D
			if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var nome: String = (mat.resource_name + " " + String(m.name)).to_lower()
			if ["glass", "vidro", "window", "tire", "tyre", "pneu", "wheel", "roda", "interior"].any(
					func(t: String) -> bool: return t in nome):
				continue
			if not por_material.has(mat):
				por_material[mat] = [0, []]
			por_material[mat][0] += m.mesh.surface_get_array_len(s)
			por_material[mat][1].append([m, s])
	var escolhidos: Array = por_material.keys().filter(func(k: BaseMaterial3D) -> bool:
		var n: String = k.resource_name.to_lower()
		return "paint" in n or "body" in n or "lataria" in n or "pintura" in n)
	if escolhidos.is_empty() and not por_material.is_empty():
		var maior: Variant = por_material.keys()[0]
		for k: Variant in por_material:
			if por_material[k][0] > por_material[maior][0]:
				maior = k
		escolhidos = [maior]
	for mat: BaseMaterial3D in escolhidos:
		var copia := mat.duplicate() as BaseMaterial3D
		copia.albedo_color = CORES[_cor]
		var nome_mat: String = mat.resource_name.to_lower()
		if "paint" in nome_mat or "pintura" in nome_mat or "lataria" in nome_mat or "body" in nome_mat:
			copia.albedo_texture = null    # tinta lisa: a cor nao mistura com a antiga
			copia.vertex_color_use_as_albedo = false
		elif copia.albedo_texture != null:  # textura unica do carro: mantem os detalhes
			copia.albedo_texture = _cinza(copia.albedo_texture)
		for par: Array in por_material[mat][1]:
			var malha: MeshInstance3D = par[0]
			_pintadas.append([malha, par[1], malha.get_surface_override_material(par[1])])
			malha.set_surface_override_material(par[1], copia)


var _cinzas: Dictionary = {}


## Versao clara em preto e branco da textura: mantem os detalhes e aceita cor.
func _cinza(textura: Texture2D) -> Texture2D:
	if not _cinzas.has(textura):
		var img: Image = textura.get_image()
		if img == null or (img.is_compressed() and img.decompress() != OK):
			return textura
		img.clear_mipmaps()
		if maxi(img.get_width(), img.get_height()) > 512:
			img.resize(512, 512)
		img.convert(Image.FORMAT_L8)
		var pontos: PackedByteArray = img.get_data()
		var soma: int = 0
		for p: int in pontos:
			soma += p
		var ganho: float = clampf(200.0 * pontos.size() / maxf(soma, 1.0), 1.0, 6.0)
		for i: int in range(pontos.size()):
			pontos[i] = mini(int(pontos[i] * ganho), 255)
		var nova := Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_L8, pontos)
		nova.generate_mipmaps()
		_cinzas[textura] = ImageTexture.create_from_image(nova)
	return _cinzas[textura]


## Disco colorido por fora de cada roda (so em carros com rodas separadas).
func _passo_calotas() -> void:
	var rodas: Array = base.carro.get("_rodas_suspensao")
	var quantas: int = rodas.size() if _calota > 0 else 0
	while _calotas.size() < quantas:
		var disco := MeshInstance3D.new()
		var malha := CylinderMesh.new()
		malha.top_radius = 0.17
		malha.bottom_radius = 0.17
		malha.height = 0.03
		disco.mesh = malha
		disco.top_level = true
		add_child(disco)
		_calotas.append(disco)
	for i: int in range(_calotas.size()):
		var disco: MeshInstance3D = _calotas[i]
		disco.visible = i < quantas and is_instance_valid(rodas[i].no)
		if not disco.visible:
			continue
		var no: Node3D = rodas[i].no
		var local: Vector3 = base.carro.global_transform.affine_inverse() * (no.global_transform * (rodas[i].centro as Vector3))
		local.x += signf(local.x) * 0.13
		disco.material_override = base.tinta(CALOTAS[_calota])
		disco.global_transform = base.carro.global_transform * Transform3D(Basis(Vector3.BACK, PI * 0.5), local)


# ---------------- Painel (I) ----------------

func _abrir() -> void:
	_fechar()
	_painel = Tema.painel(_camada)
	var coluna: VBoxContainer = _painel.get_child(0)
	coluna.add_child(Tema.texto("CADERNO DE VIAGEM  (I fecha)", 22, Tema.LARANJA))
	var vistas: PackedStringArray = []
	for i: int in placas:
		vistas.append(NOMES[i])
	coluna.add_child(Tema.texto("Placas %d/%d    Cidades %d" % [placas.size(), NOMES.size(), cidades.size()], 18, Tema.CREME))
	var lista: Label = Tema.texto(", ".join(vistas) if not vistas.is_empty() else "Nenhuma placa ainda.", 15, Tema.CREME)
	lista.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(lista)
	coluna.add_child(Tema.texto("TUNING", 18, Tema.LARANJA))
	Tema.botao(coluna, "Adesivo: %s   (%s)" % [FRASES[_frase] if _frase > 0 else "sem", _preco("frase")]).pressed.connect(_tunar.bind("frase"))
	Tema.botao(coluna, "Neon: %s   (%s)" % [NOMES_NEON[_neon], _preco("neon")]).pressed.connect(_tunar.bind("neon"))
	Tema.botao(coluna, "Bagageiro: %s   (%s)" % ["sim" if _bagageiro else "não", _preco("bagageiro")]).pressed.connect(_tunar.bind("bagageiro"))
	Tema.botao(coluna, "Cor: %s   (%s)" % [NOMES_CORES[_cor], _preco("cor")]).pressed.connect(_tunar.bind("cor"))
	Tema.botao(coluna, "Calotas: %s   (%s)" % [NOMES_CALOTAS[_calota], _preco("calota")]).pressed.connect(_tunar.bind("calota"))
	Tema.botao(coluna, "Começar racha de 1 km").pressed.connect(func() -> void:
		_fechar()
		get_tree().call_group("racha", "comecar"))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _fechar() -> void:
	if is_instance_valid(_painel):
		_painel.queue_free()
		_painel = null
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(evento: InputEvent) -> void:
	var t := evento as InputEventKey
	if t == null or not t.pressed or t.echo:
		return
	if _foto:
		match t.keycode:
			KEY_F10, KEY_ESCAPE: _sair_foto()
			KEY_1, KEY_2, KEY_3, KEY_4: _por_filtro(t.keycode - KEY_1)
			KEY_ENTER, KEY_KP_ENTER: _fotografar()
		get_viewport().set_input_as_handled()
		return
	if base.viagem == null or not base.viagem._ativo:
		return
	var aberto: bool = is_instance_valid(_painel)
	if t.keycode == KEY_I:
		if aberto:
			_fechar()
		else:
			_abrir()
	elif t.keycode == KEY_ESCAPE and aberto:
		_fechar()
	elif t.keycode == KEY_F10:
		_fechar()
		_entrar_foto()
	else:
		return
	get_viewport().set_input_as_handled()


# ---------------- Modo foto (F10) ----------------

func _entrar_foto() -> void:
	_foto = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_escondidas.clear()
	for no: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var c := no as CanvasLayer
		if c.visible and c != _tela_foto:
			c.visible = false
			_escondidas.append(c)
	if _camera == null:
		_camera = Camera3D.new()
		_camera.fov = 60.0
		add_child(_camera)
		_tela_foto.layer = 30
		add_child(_tela_foto)
		var efeito := ShaderMaterial.new()
		efeito.shader = Shader.new()
		efeito.shader.code = CODIGO_FILTRO
		_quadro.material = efeito
		_tela_foto.add_child(_quadro)
		_quadro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_legenda = Tema.texto("", 18, Color.WHITE)
		_tela_foto.add_child(_legenda)
		_legenda.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_legenda.offset_top = -44.0
	_anterior = get_viewport().get_camera_3d()
	_camera.make_current()
	_tela_foto.visible = true
	_por_filtro(_filtro)
	_mover_camera(0.0)


func _sair_foto() -> void:
	_foto = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().paused = false
	_tela_foto.visible = false
	for c: CanvasLayer in _escondidas:
		if is_instance_valid(c):
			c.visible = true
	if is_instance_valid(_anterior):
		_anterior.make_current()


func _por_filtro(n: int) -> void:
	_filtro = n
	(_quadro.material as ShaderMaterial).set_shader_parameter("modo", n)
	_legenda.text = "%s   |   setas: girar e subir    +/-: zoom    1-4: filtro    Enter: salvar    F10: sair" % FILTROS[n]


func _fotografar() -> void:
	_legenda.visible = false
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://fotos")
	var nome: String = "user://fotos/%d.png" % int(Time.get_unix_time_from_system() * 10.0)
	var erro: Error = get_viewport().get_texture().get_image().save_png(nome)
	_legenda.visible = true
	_legenda.text = "Foto salva em " + ProjectSettings.globalize_path(nome) if erro == OK else "Não deu para salvar a foto."


func _mover_camera(delta: float) -> void:
	_giro += Input.get_axis(&"ui_left", &"ui_right") * delta * 1.6
	_altura = clampf(_altura + Input.get_axis(&"ui_down", &"ui_up") * delta * 3.0, 0.3, 9.0)
	var zoom: float = float(Input.is_physical_key_pressed(KEY_MINUS)) - float(Input.is_physical_key_pressed(KEY_EQUAL))
	_raio = clampf(_raio + zoom * delta * 6.0, 2.5, 20.0)
	var alvo: Vector3 = base.eu() + Vector3.UP * 0.8
	_camera.global_position = alvo + Vector3(sin(_giro) * _raio, _altura, cos(_giro) * _raio)
	_camera.look_at(alvo)


func _process(delta: float) -> void:
	if _foto:
		_mover_camera(delta)
	elif is_instance_valid(_painel) and (base.viagem == null or not base.viagem._ativo):
		_fechar()
