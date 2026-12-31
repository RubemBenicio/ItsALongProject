extends Node
## Menu de graficos para reduzir o aquecimento. Botao "Graficos" na capa e na
## pausa, ou tecla O. Uso: no mundo.tscn, crie um no filho da raiz, tipo Node,
## chamado Desempenho, deixe-o por ULTIMO e anexe este script.

const ARQUIVO: String = "user://graficos_v3.cfg"
const Opcoes = preload("res://scripts/opcoes.gd")
## Cenario longe troca antes para a malha simples (1.0 = original). Perto fica igual.
const DETALHE_CENARIO: float = 0.35
const VEGETACAO_MIUDA: Array[String] = ["capim", "grama", "flor", "arbusto"]
# [fps, resolucao 3D, sombra (m), alcance, vegetacao miuda,
#  arvores 3D, chuva/neve, relevo do chao]
const PERFIS: Dictionary = {
	"Frio": [30, 0.65, 0.0, 0.65, 0.35, 0.15, 0.3, 0],
	"Equilibrado": [30, 0.75, 30.0, 0.8, 0.6, 0.2, 0.6, 0],
	"Liso 60": [60, 0.6, 0.0, 0.6, 0.3, 0.1, 0.3, 0],
	"Bonito 30": [30, 0.85, 30.0, 1.0, 1.0, 0.3, 0.6, 0],
	"Bonito": [60, 1.0, 60.0, 1.0, 1.0, 0.35, 1.0, 1],
}
const NOMES: Array[String] = ["FPS máximo", "Resolução 3D", "Sombras (m)", "Alcance", "Capim e flores", "Árvores 3D", "Chuva e neve", "Relevo do chão"]
# [minimo, maximo, passo] de cada opcao
const LIMITES: Array = [[24, 60, 1], [0.5, 1.0, 0.05], [0.0, 60.0, 10.0], [0.4, 1.0, 0.05], [0.0, 1.0, 0.1], [0.05, 0.35, 0.05], [0.2, 1.0, 0.1], [0, 1, 1]]

var _valores: Array = []
var _gerador: Node
var _por_do_sol: Node
var _pendente: bool = false  # junta varias mudancas do menu numa so
var _painel: PanelContainer
var _controles: Array[HSlider] = []
var _textos: Array[Label] = []
var _menu: Node
var _relogio: float = 0.0
var _na_capa: bool = false
var _rolagem: ScrollContainer
var _em_foco: bool = true
var _relogio_sol: float = 0.0
var _luzes: Array[Node] = []  # guardadas para nao varrer o mapa todo segundo
# --- ajustes que antes ficavam no leve.gd ---
const DETALHE_CARRO: float = 0.3
const LOD_PIXELS: float = 3.0
var _materiais_prontos: bool = false
# --- alivio automatico: so simplifica o que esta longe ---
var _nivel: int = 0          # 0 = normal, 2 = maximo alivio
var _quadros: int = 0
var _janela: float = 0.0
var _folga: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_valores = PERFIS["Equilibrado"].duplicate()  # 30 FPS: esquenta bem menos
	var dados := ConfigFile.new()
	if dados.load(ARQUIVO) == OK:
		var salvos: Array = dados.get_value("graficos", "valores", [])
		for i: int in range(mini(salvos.size(), _valores.size())):
			_valores[i] = salvos[i]
	_menu = get_parent().get_node_or_null("Menu")
	_gerador = get_parent().get_node_or_null("GeradorMundo")
	_por_do_sol = get_parent().get_node_or_null("PorDoSol")
	if _por_do_sol != null:
		_por_do_sol.set_process(false)  # quem chama e o _atualizar_sol
	_criar_interface()
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	get_tree().root.mesh_lod_threshold = LOD_PIXELS
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	get_tree().node_added.connect(_ao_adicionar)
	_aplicar_tudo.call_deferred()
	add_child.call_deferred(preload("res://scripts/agrupador.gd").new())


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_em_foco = false
	elif o_que == NOTIFICATION_APPLICATION_FOCUS_IN:
		_em_foco = true


func _process(delta: float) -> void:
	var estado: Variant = _menu.get("_estado") if _menu != null else "jogo"
	# Parado no menu ou em outra janela, a placa descansa.
	var limite: int = int(_valores[0])
	if not _em_foco:
		limite = 10
	elif get_tree().paused or estado != "jogo":
		limite = mini(limite, 30)
	if Engine.max_fps != limite:
		Engine.max_fps = limite

	if (estado == "capa") != _na_capa:
		_na_capa = estado == "capa"
		_aplicar_tudo()  # na capa o alcance e maior
	if estado == "jogo":
		_painel.visible = false

	_atualizar_sol(delta)
	_vigiar_calor(delta, estado)

	# O clima e o menu podem religar as sombras: reaplica de tempos em tempos.
	_relogio += delta
	if _relogio >= 1.0:
		_relogio = 0.0
		_aplicar_sombras()
		_aplicar_clima()
		_sombra_do_carro()


## Se o PC comeca a perder FPS (tipico de aquecimento), o que esta longe
## usa malhas mais simples. Perto da camera nada muda.
func _vigiar_calor(delta: float, estado: Variant) -> void:
	if get_tree().paused or not _em_foco or estado != "jogo":
		_janela = 0.0
		_quadros = 0
		return
	_janela += delta
	_quadros += 1
	if _janela < 4.0:
		return
	var fps: float = _quadros / _janela
	_janela = 0.0
	_quadros = 0
	var meta: float = float(_valores[0])
	if fps < meta * 0.82 and _nivel < 2:
		_nivel += 1
		_folga = 0
	elif fps > meta * 0.95:
		_folga += 1
		if _folga >= 8 and _nivel > 0:   # ~30 s estavel para voltar
			_nivel -= 1
			_folga = 0
	else:
		_folga = 0
	get_tree().root.mesh_lod_threshold = LOD_PIXELS + 1.5 * _nivel


## Carro: menos triangulos e sombra feita por duas caixas invisiveis.
func _aliviar_carro(id: int) -> void:
	var peca := instance_from_id(id) as MeshInstance3D
	if peca == null or peca.has_meta("sombra") or not peca.is_inside_tree():
		return
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if carro == null or not carro.is_ancestor_of(peca):
		return
	peca.lod_bias = DETALHE_CARRO
	peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _sombra_do_carro() -> void:
	var carro := get_tree().get_first_node_in_group("carro") as Node3D
	if carro == null or carro.has_meta("sombra"):
		return
	for no: Node in carro.find_children("*", "MeshInstance3D", true, false):
		_aliviar_carro(no.get_instance_id())
	carro.set_meta("sombra", true)
	for d: Array in [[Vector3(0.0, 0.65, 0.0), Vector3(1.7, 0.6, 3.8)], [Vector3(0.0, 1.2, 0.0), Vector3(1.5, 0.5, 2.0)]]:
		var malha := BoxMesh.new()
		malha.size = d[1]
		var caixa := MeshInstance3D.new()
		caixa.mesh = malha
		caixa.position = d[0]
		caixa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caixa.set_meta("sombra", true)
		carro.add_child(caixa)


## Chao e plantas sem brilho especular; folhas recortadas (menos overdraw).
func _aliviar_materiais(gerador: Node) -> void:
	var materiais: Array = []
	materiais.append_array(gerador.get("_materiais_chao"))
	materiais.append_array(gerador.get("_materiais_acostamento"))
	for material: BaseMaterial3D in materiais:
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var modelos: Dictionary = gerador.get("_modelos")
	for tipo: String in modelos:
		for modelo: Dictionary in modelos[tipo]:
			var malha: Mesh = modelo["malha"]
			for i: int in range(malha.get_surface_count()):
				var m := malha.surface_get_material(i) as BaseMaterial3D
				if m == null:
					continue
				m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR


## O sol que desce recalculava o ceu em todo quadro. Agora so a cada 2 segundos.
func _atualizar_sol(delta: float) -> void:
	if _por_do_sol == null or get_tree().paused or _por_do_sol.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_relogio_sol += delta
	if _relogio_sol >= 2.0:  # o ceu recalcula menos; o sol anda bem devagar
		_por_do_sol.call("_process", _relogio_sol)
		_relogio_sol = 0.0


## Menos gotas e flocos, e um farol so nos perfis leves.
func _aplicar_clima() -> void:
	var clima: Node = get_parent().get_node_or_null("Clima")
	if clima == null:
		return
	var particulas := clima.get("particulas") as CPUParticles3D
	if particulas != null:
		if particulas.amount != int(particulas.get_meta("aplicado", -1)):
			particulas.set_meta("original", particulas.amount)
		var quantidade: int = maxi(1, int(int(particulas.get_meta("original")) * float(_valores[6])))
		if particulas.amount != quantidade:
			particulas.amount = quantidade
		particulas.set_meta("aplicado", quantidade)
	var farois: Variant = clima.get("farois")
	if farois is Array and farois.size() == 2 and float(_valores[6]) < 0.5:
		var primeiro := farois[0] as SpotLight3D
		primeiro.position.x = 0.0
		(farois[1] as SpotLight3D).visible = false


func _aplicar_gerador() -> void:
	for no: Node in get_parent().get_children():
		if not no.has_method("_x_estrada"):
			continue
		if not _materiais_prontos:
			_materiais_prontos = true
			_aliviar_materiais(no)
		# Vale para os trechos criados dali para a frente.
		no.set("DENSIDADE_MODELOS", float(_valores[5]))
		no.set("DENSIDADE_DETALHE", float(_valores[4]) * 0.5)
		var materiais: Array = []
		for lista: String in ["_materiais_chao", "_materiais_acostamento", "_trans_chao", "_trans_acostamento"]:
			materiais.append_array(no.get(lista))
		materiais.append(no.get("_material_asfalto"))
		for material: StandardMaterial3D in materiais:
			material.normal_enabled = int(_valores[7]) == 1 and material.normal_texture != null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_O:
		if _menu != null:
			_menu.call("abrir_graficos")


## O menu pega o conteudo para colocar na aba Graficos.
func pegar_conteudo() -> Control:
	_rolagem.get_parent().remove_child(_rolagem)
	return _rolagem


# ---------------- Aplicar ----------------

func _aplicar_tudo() -> void:
	get_viewport().scaling_3d_scale = float(_valores[1])
	_aplicar_sombras()
	_aplicar_gerador()
	for no: Node in get_parent().find_children("*", "GeometryInstance3D", true, false):
		_aplicar_objeto(no.get_instance_id())


func _aplicar_sombras() -> void:
	var metros: float = float(_valores[2])
	if _luzes.is_empty():
		_luzes = get_parent().find_children("*", "DirectionalLight3D", true, false)
	for no: Variant in _luzes:
		if not is_instance_valid(no):
			continue
		var luz := no as DirectionalLight3D
		luz.shadow_enabled = metros > 0.0
		luz.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		if metros > 0.0:
			luz.directional_shadow_max_distance = metros


func _ao_adicionar(no: Node) -> void:
	if no is DirectionalLight3D:
		_luzes.clear()
	if no is GeometryInstance3D:
		_aplicar_objeto.call_deferred(no.get_instance_id())
	if no is MeshInstance3D:
		_aliviar_carro.call_deferred(no.get_instance_id())


func _aplicar_objeto(id: int) -> void:
	var objeto := instance_from_id(id) as GeometryInstance3D
	if objeto == null:
		return
	if objeto is Label3D:  # sombra de letra nao se ve, mas custa um desenho
		objeto.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _gerador != null and _gerador.is_ancestor_of(objeto):
		objeto.lod_bias = DETALHE_CENARIO
		_tirar_sombra_miuda(objeto as MeshInstance3D)
	# Alcance: guarda o valor original para poder voltar ao "Bonito".
	if not objeto.has_meta("alcance"):
		objeto.set_meta("alcance", objeto.visibility_range_end)
	var alcance: float = objeto.get_meta("alcance")
	if alcance > 0.0:
		objeto.visibility_range_end = alcance * (3.0 if _na_capa else float(_valores[3]))

	var varios := objeto as MultiMeshInstance3D
	if varios == null or varios.multimesh == null:
		return
	var nome: String = String(varios.name).to_lower()
	for palavra: String in VEGETACAO_MIUDA:
		if nome.contains(palavra):
			varios.multimesh.visible_instance_count = int(
				varios.multimesh.instance_count * float(_valores[4]))
			return


## Pecas do cenario com menos de 20 cm nao fazem sombra que se perceba.
func _tirar_sombra_miuda(peca: MeshInstance3D) -> void:
	if peca == null or peca.mesh == null or not peca.is_inside_tree():
		return
	if peca.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return
	var tamanho: Vector3 = peca.mesh.get_aabb().size * peca.global_basis.get_scale()
	if maxf(tamanho.x, maxf(tamanho.y, tamanho.z)) < 0.2:
		peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------- Interface ----------------

func _criar_interface() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 12
	add_child(camada)
	var raiz := Control.new()
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _menu != null and _menu.has_method("_tema"):
		raiz.theme = _menu.call("_tema")
	camada.add_child(raiz)
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_painel = PanelContainer.new()
	_painel.visible = false
	var centro := CenterContainer.new()
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.add_child(_painel)
	var coluna := VBoxContainer.new()
	coluna.custom_minimum_size = Vector2(380.0, 0.0)
	_painel.add_child(coluna)

	var rolagem := ScrollContainer.new()
	_rolagem = rolagem
	rolagem.custom_minimum_size = Vector2(440.0, 340.0)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(lista)

	_titulo(lista, "FPS")
	var ver_fps := CheckButton.new()
	ver_fps.text = "Mostrar FPS"
	if _menu != null and _menu.has_method("_mudar_fps"):
		ver_fps.button_pressed = bool(_menu.get("_ver_fps"))
		ver_fps.toggled.connect(Callable(_menu, "_mudar_fps"))
	lista.add_child(ver_fps)

	_controles.resize(NOMES.size())
	_textos.resize(NOMES.size())
	_opcao_barra(lista, 0)

	_titulo(lista, "Perfis prontos")
	var perfis := HFlowContainer.new()
	lista.add_child(perfis)
	for perfil: String in PERFIS:
		var botao := Button.new()
		botao.text = perfil
		botao.pressed.connect(_usar_perfil.bind(perfil))
		perfis.add_child(botao)

	_titulo(lista, "Pessoas e trânsito")
	var com_npcs := CheckButton.new()
	com_npcs.text = "Pessoas (NPCs)"
	com_npcs.button_pressed = Opcoes.npcs()
	com_npcs.toggled.connect(func(sim: bool) -> void: Opcoes.mudar_npcs(sim, get_tree()))
	lista.add_child(com_npcs)
	var com_trafego := CheckButton.new()
	com_trafego.text = "Trânsito (outros carros)"
	com_trafego.button_pressed = Opcoes.trafego()
	com_trafego.toggled.connect(Opcoes.mudar_trafego)
	lista.add_child(com_trafego)
	var fraco := Button.new()
	fraco.text = "PC fraco (tudo no mínimo)"
	fraco.pressed.connect(func() -> void:
		var valores: Array = [30, 0.6, 0.0, 0.55, 0.2, 0.1, 0.2, 0]
		for i: int in range(NOMES.size()):
			_controles[i].value = valores[i]
		com_npcs.button_pressed = false
		com_trafego.button_pressed = false)
	lista.add_child(fraco)

	for secao: Array in [["Resolução", [1]], ["Sombras", [2]], ["Mundo", [3, 4, 5, 7]], ["Clima", [6]]]:
		_titulo(lista, secao[0])
		for i: int in secao[1]:
			_opcao_barra(lista, i)

	var fechar := Button.new()
	fechar.text = "Fechar"
	fechar.pressed.connect(func() -> void: _painel.visible = false)
	coluna.add_child(fechar)


func _titulo(pai: Control, texto: String) -> void:
	pai.add_child(HSeparator.new())
	var rotulo := Label.new()
	rotulo.text = texto.to_upper()
	rotulo.add_theme_color_override("font_color", Color(1.0, 0.62, 0.25))
	rotulo.add_theme_font_size_override("font_size", 20)
	pai.add_child(rotulo)


func _opcao_barra(pai: Control, i: int) -> void:
	var texto := Label.new()
	pai.add_child(texto)
	_textos[i] = texto
	var barra := HSlider.new()
	barra.min_value = LIMITES[i][0]
	barra.max_value = LIMITES[i][1]
	barra.step = LIMITES[i][2]
	barra.value = _valores[i]
	barra.value_changed.connect(_mudar.bind(i))
	pai.add_child(barra)
	_controles[i] = barra
	_escrever(i)


func _escrever(i: int) -> void:
	_textos[i].text = "%s: %s" % [NOMES[i], str(snappedf(float(_valores[i]), 0.05))]


func _usar_perfil(perfil: String) -> void:
	for i: int in range(NOMES.size()):
		_controles[i].value = PERFIS[perfil][i]


func _mudar(valor: float, i: int) -> void:
	_valores[i] = valor
	_escrever(i)
	# um perfil mexe em 8 barras: aplica e grava uma vez so
	if not _pendente:
		_pendente = true
		_aplicar_e_salvar.call_deferred()


func _aplicar_e_salvar() -> void:
	_pendente = false
	_aplicar_tudo()
	var dados := ConfigFile.new()
	dados.set_value("graficos", "valores", _valores)
	dados.save(ARQUIVO)
