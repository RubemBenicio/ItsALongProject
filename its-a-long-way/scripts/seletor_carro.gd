extends Node
# Menu de escolha de carro. Tecla C abre e fecha.
# Coloque este script em um no do tipo Node dentro de mundo.tscn.

const Otimizar = preload("res://scripts/otimizar.gd")
const Rodas = preload("res://scripts/rodas.gd")
const Volante = preload("res://scripts/volante.gd")
const PASTA := "res://carros"
const TECLA := KEY_C
const SALVO := "user://carro.cfg"
const EXTENSOES := ["glb", "gltf", "fbx", "tscn", "blend", "obj"]

var hb20: Node3D
var atual: Node3D
var escolhido := ""          # "" = HB20 original
var config := ConfigFile.new()
var tela: CanvasLayer
var lista: VBoxContainer
var mouse_antes := Input.MOUSE_MODE_VISIBLE
var animadores: Array[AnimationPlayer] = []
var rodas: Array[Dictionary] = []
var _guardados: Dictionary = {}  # caminho -> carro ja preparado (nao carrega de novo)
var _carregando := ""            # caminho que vai para a tela assim que carregar
var _pedidos: Dictionary = {}    # caminho -> pedido em segundo plano ainda nao recolhido
var _pre_caminho := ""           # proximo carro da lista, carregado adiantado
var _pre_recurso: Resource       # so um por vez; trocar de caminho solta o anterior
var _usou_garagem := false       # nada e adiantado antes de abrir a garagem
var _aviso: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("seletor")
	# espera pintura.gd e lanterna.gd terminarem antes de esconder o HB20
	for i in 8:
		await get_tree().process_frame
	hb20 = get_tree().current_scene.find_child("ModeloHB20", true, false) as Node3D
	if hb20 == null:
		push_warning("Seletor: nao achei o no ModeloHB20.")
		return
	config.load(SALVO)
	_otimizar_hb20()
	_criar_tela()
	_trocar(config.get_value("carro", "escolhido", ""))


func _unhandled_key_input(event: InputEvent) -> void:
	if tela == null or not event.pressed or event.echo:
		return
	if tela.visible and (event.keycode == TECLA or event.keycode == KEY_ESCAPE):
		_fechar()
		get_viewport().set_input_as_handled()
	elif event.keycode == TECLA and not get_tree().paused:
		_abrir()
		get_viewport().set_input_as_handled()


# ---------- rodas e animacao ----------

# Gira as rodas (achadas pelo nome) conforme a velocidade do carro.
# Se o modelo nao tiver rodas separadas, usa a animacao dele.
func _physics_process(delta: float) -> void:
	if hb20 == null or atual == null or get_tree().paused:
		return
	var carro := hb20.get_parent().get_parent() as Node3D
	var velocidade: float = carro.get("_velocidade_atual")
	if absf(velocidade) < 0.2:
		velocidade = 0.0
	for anim in animadores:
		anim.speed_scale = velocidade / 8.0
	# parado tambem vira as rodas
	Rodas.mover(rodas, carro, velocidade, float(carro.get("_direcao_atual")), delta)


func _preparar_rodas(modelo: Node3D) -> void:
	rodas.clear()
	animadores.clear()
	_achar_rodas(modelo)
	var carro := hb20.get_parent().get_parent() as Node3D
	rodas = Rodas.separar(rodas, carro)
	Rodas.preparar(rodas, carro)
	print("Rodas encontradas em ", modelo.name, ": ", rodas.size())
	if rodas.is_empty():
		_tocar_animacoes(modelo)
	else:
		for anim: AnimationPlayer in modelo.find_children("*", "AnimationPlayer", true, false):
			anim.stop()


func _achar_rodas(no: Node) -> void:
	for filho in no.get_children():
		if filho is Node3D and filho.visible and _nome_de_roda(filho.name):
			var local := _caixa_no_carro(filho)
			# ignora pecas grandes demais para serem uma roda (ou um eixo)
			if local.size.y > 0.2 and local.size.y < 1.4 and local.size.z < 1.4:
				rodas.append({
					"no": filho,
					"centro": filho.global_transform.affine_inverse() * ((hb20.get_parent() as Node3D).global_transform * local.get_center()),
					"raio": local.size.y / 2.0,
				})
				continue
		_achar_rodas(filho)


func _nome_de_roda(nome: String) -> bool:
	var n := nome.to_lower()
	for fora in ["steer", "volante", "taker", "mech", "caliper", "brake", "arch", "well", "spare", "estepe"]:
		if fora in n:
			return false
	for dentro in ["wheel", "whell", "weals", "roda", "tire", "tyre", "pneu"]:
		if dentro in n:
			return true
	return n.begins_with("rim")


func _tocar_animacoes(modelo: Node) -> void:
	for anim: AnimationPlayer in modelo.find_children("*", "AnimationPlayer", true, false):
		for nome in anim.get_animation_list():
			if nome != "RESET":
				anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
				anim.play(nome)
				anim.speed_scale = 0.0
				animadores.append(anim)
				break


# ---------- tela ----------

func _criar_tela() -> void:
	tela = CanvasLayer.new()
	tela.layer = 100
	tela.visible = false
	add_child(tela)

	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.45)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.add_child(fundo)

	var painel := PanelContainer.new()
	painel.position = Vector2(30, 30)
	tela.add_child(painel)

	var coluna := VBoxContainer.new()
	coluna.custom_minimum_size = Vector2(320, 0)
	painel.add_child(coluna)

	var titulo := Label.new()
	titulo.text = "ESCOLHA O CARRO"
	coluna.add_child(titulo)
	_aviso = Label.new()
	coluna.add_child(_aviso)

	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(320, 300)
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)

	lista = VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(lista)

	_botao(coluna, "Girar modelo (se estiver virado)", _girar)
	_botao(coluna, "Subir carro", _altura.bind(0.03))
	_botao(coluna, "Abaixar carro", _altura.bind(-0.03))
	_botao(coluna, "Fechar (C)", _fechar)


func _botao(pai: Node, texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # perfil longo nao alarga a lista
	b.pressed.connect(acao)
	pai.add_child(b)
	return b


func _abrir() -> void:
	for filho in lista.get_children():
		filho.queue_free()
	_usou_garagem = true
	var primeiro := _botao(lista, "HB20 (original)" + _perfil(""), _trocar.bind(""))
	var arquivos := _procurar(PASTA)
	for caminho in arquivos:
		_botao(lista, caminho.trim_prefix(PASTA + "/").get_basename() + _perfil(caminho), _trocar.bind(caminho))
	if arquivos.is_empty():
		var aviso := Label.new()
		aviso.text = "Nenhum modelo em " + PASTA
		lista.add_child(aviso)
	mouse_antes = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	tela.visible = true
	primeiro.grab_focus()
	_adiantar_proximo()


func _fechar() -> void:
	tela.visible = false
	get_tree().paused = false
	Input.mouse_mode = mouse_antes


func _procurar(pasta: String) -> Array[String]:
	var achados: Array[String] = []
	for nome in ResourceLoader.list_directory(pasta):
		if nome.ends_with("/"):
			achados.append_array(_procurar(pasta.path_join(nome.trim_suffix("/"))))
		elif nome.get_extension().to_lower() in EXTENSOES:
			achados.append(pasta.path_join(nome))
	return achados


# ---------- troca ----------

## Terminou de carregar e pode mostrar o carro (a garagem espera por isto).
func pronto() -> bool:
	return _carregando == "" and hb20 != null and (hb20.get_parent().get_parent() as Node).has_meta("modelo")


## Texto curto do perfil salvo, ao lado do nome do carro.
func _perfil(caminho: String) -> String:
	var garagem: Node = get_tree().get_first_node_in_group("garagem")
	var texto: String = garagem.call("resumo", caminho) if garagem != null else ""
	return "\n(%s)" % texto if texto != "" else ""


# O modelo e carregado em segundo plano, sem congelar o jogo.
func _trocar(caminho: String) -> void:
	_carregando = ""
	if caminho != "" and not ResourceLoader.exists(caminho):
		caminho = ""
	if caminho == "" or _guardados.has(caminho):
		_mostrar(caminho, null)
		return
	if caminho == _pre_caminho and _pre_recurso != null:  # ja estava adiantado
		var recurso := _pre_recurso
		_pre_recurso = null
		_pre_caminho = ""
		_entregar(caminho, recurso)
		return
	if not _pedir(caminho):
		_mostrar("", null)
		return
	_carregando = caminho
	if _aviso != null:
		_aviso.text = "Carregando..."


func _pedir(caminho: String) -> bool:
	if _pedidos.has(caminho):
		return true
	if ResourceLoader.load_threaded_request(caminho) != OK:
		return false
	_pedidos[caminho] = true
	return true


## Deixa o carro seguinte da lista pronto na memoria.
func _adiantar_proximo() -> void:
	if not _usou_garagem:
		return
	var todos: Array[String] = [""]
	todos.append_array(_procurar(PASTA))
	var proximo: String = todos[(todos.find(escolhido) + 1) % todos.size()]
	if proximo == _pre_caminho:
		return
	_pre_recurso = null   # solta o anterior
	_pre_caminho = ""
	if proximo != "" and not _guardados.has(proximo) and _pedir(proximo):
		_pre_caminho = proximo


# Recolhe todo pedido que terminou (assim nenhum fica preso na memoria).
func _process(_delta: float) -> void:
	if _pedidos.is_empty():
		return
	for caminho: String in _pedidos.keys():
		var andamento: Array = []
		var estado := ResourceLoader.load_threaded_get_status(caminho, andamento)
		if estado == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if caminho == _carregando:
				_aviso.text = "Carregando... %d%%" % int(float(andamento[0]) * 100.0)
			continue
		_pedidos.erase(caminho)
		var recurso: Resource = null
		if estado == ResourceLoader.THREAD_LOAD_LOADED:
			recurso = ResourceLoader.load_threaded_get(caminho)
		if caminho == _carregando:
			_carregando = ""
			_entregar(caminho, recurso)
		elif caminho == _pre_caminho:
			_pre_recurso = recurso


func _entregar(caminho: String, recurso: Resource) -> void:
	_aviso.text = ""
	var novo: Node3D = null
	if recurso is PackedScene:
		var cena: Node = recurso.instantiate()
		if cena is Node3D:
			novo = cena
		else:
			cena.free()
	elif recurso is Mesh:
		novo = MeshInstance3D.new()
		novo.mesh = recurso
	_mostrar(caminho if novo != null else "", novo)
	if novo == null:
		_aviso.text = "Nao consegui carregar esse carro."


# Guarda o carro atual (sem apagar) e poe o escolhido no lugar.
func _mostrar(caminho: String, novo: Node3D) -> void:
	var visual: Node = hb20.get_parent()
	var corpo: Node = visual.get_parent()
	if atual != null:
		visual.remove_child(atual)
		atual = null
	animadores.clear()
	rodas = []
	if corpo.has_meta("volante"):
		corpo.remove_meta("volante")
	if _aviso != null:
		_aviso.text = ""

	escolhido = caminho
	corpo.set_meta("modelo", caminho)  # o carro.gd escolhe a ficha
	if caminho == "":
		hb20.visible = true   # as rodas dele sao giradas pelo carro.gd
		corpo.call("usar_rodas_hb20")
	elif _guardados.has(caminho):
		var g: Dictionary = _guardados[caminho]
		atual = g.molde
		visual.add_child(atual)
		rodas.assign(g.rodas)
		animadores.assign(g.animadores)
		hb20.visible = false
		_ajustar()
	else:
		_encaixar(novo)
		hb20.visible = false

	config.set_value("carro", "escolhido", escolhido)
	config.save(SALVO)
	_adiantar_proximo()


func _exit_tree() -> void:
	for g: Dictionary in _guardados.values():
		if is_instance_valid(g.molde) and not g.molde.is_inside_tree():
			g.molde.free()


func _otimizar_hb20() -> void:
	var carro: Node = hb20.get_parent().get_parent()
	_achar_rodas(hb20)
	var soltas: Array = rodas.map(func(r: Dictionary) -> Node3D: return r.no)
	rodas.clear()
	for lista: String in ["_rodas_dianteiras", "_rodas_giro_manual"]:
		var nos: Variant = carro.get(lista)
		if nos is Array:
			soltas.append_array(nos)
	Otimizar.juntar(hb20, soltas)


# Prepara o modelo uma unica vez: tamanho, rodas, volante e juncao das pecas.
func _encaixar(modelo: Node3D) -> void:
	var molde := Node3D.new()
	molde.add_child(modelo)
	hb20.get_parent().add_child(molde)
	atual = molde
	_posicionar(modelo)
	_preparar_rodas(modelo)
	for roda: Dictionary in rodas:
		roda.repouso = (roda.no as Node3D).transform
	var pecas: Array[Node3D] = []
	Volante.achar(modelo, pecas)
	var repousos: Array = pecas.map(func(n: Node3D) -> Transform3D: return n.transform)
	_guardados[escolhido] = {"molde": molde, "modelo": modelo, "rodas": rodas.duplicate(),
		"animadores": animadores.duplicate(), "volante": pecas, "repousos": repousos, "base": atual.transform}
	_ajustar()
	var soltas: Array = rodas.map(func(r: Dictionary) -> Node3D: return r.no)
	soltas.append_array(pecas)   # o volante do modelo fica solto para poder girar
	Otimizar.juntar(modelo, soltas)


# Gira e escala o modelo usando o HB20 como medida.
func _posicionar(modelo: Node3D) -> void:
	var ref := _caixa(hb20, hb20.transform)
	var caixa := _caixa(modelo, modelo.transform)
	if ref.size == Vector3.ZERO or caixa.size == Vector3.ZERO:
		push_warning("Seletor: nao consegui medir o modelo.")

	var giro: float = config.get_value("giro", escolhido, 0.0)
	# alinha o lado comprido do modelo com o lado comprido do HB20
	if (caixa.size.x > caixa.size.z) != (ref.size.x > ref.size.z):
		giro += 90.0
	giro += 180.0   # os modelos vinham de re

	var base := Basis(Vector3.UP, deg_to_rad(giro))
	var girada := Transform3D(base, Vector3.ZERO) * caixa
	var comprimento := maxf(girada.size.x, girada.size.z)
	var escala := 1.0
	if comprimento > 0.0:
		escala = maxf(ref.size.x, ref.size.z) / comprimento

	var pe_ref := ref.get_center() - Vector3(0, ref.size.y / 2.0, 0)
	var pe_novo := girada.get_center() - Vector3(0, girada.size.y / 2.0, 0)
	atual.transform = Transform3D(base * escala, pe_ref - pe_novo * escala)


# Recalcula rodas, altura e volante do carro que esta na tela (rapido).
func _ajustar() -> void:
	var g: Dictionary = _guardados[escolhido]
	var carro := hb20.get_parent().get_parent() as Node3D
	atual.transform = g.base   # senao a altura se acumulava a cada troca
	for roda: Dictionary in rodas:
		(roda.no as Node3D).transform = roda.repouso
		(roda.no as Node3D).remove_meta("posicao_original")
	for i in g.volante.size():
		g.volante[i].transform = g.repousos[i]

	# encosta os pneus na mesma altura dos pneus do HB20
	var lista := rodas
	rodas = []
	_achar_rodas(hb20)
	var chao := _fundo_das_rodas()
	rodas = lista
	var fundo := _fundo_das_rodas()
	if chao != INF and fundo != INF:
		atual.position.y += chao - fundo
	atual.position.y += float(config.get_value("altura", escolhido, 0.0))

	Rodas.preparar(rodas, carro)
	carro.call("registrar_rodas", rodas)
	var pecas: Array[Node3D] = []
	pecas.assign(g.volante)
	if carro.has_meta("volante"):
		carro.remove_meta("volante")
	if not pecas.is_empty():
		var dados: Dictionary = Volante.capturar(pecas, carro.global_basis)
		if not dados.is_empty():
			carro.set_meta("volante", dados)


func _fundo_das_rodas() -> float:
	var fundo := INF
	for roda in rodas:
		fundo = minf(fundo, _caixa_no_carro(roda.no).position.y)
	return fundo


# Caixa de uma peca medida pelos lados do carro. Medir pelos lados do mundo
# fazia a peca "crescer" com o carro parado em diagonal, e a roda se perdia.
func _caixa_no_carro(no: Node3D) -> AABB:
	var carro := hb20.get_parent() as Node3D
	return _caixa(no, carro.global_transform.affine_inverse() * no.global_transform)


# Subir e descer so mexe na altura: nao recarrega nada.
func _altura(passo: float) -> void:
	if atual == null or _carregando != "":
		return
	config.set_value("altura", escolhido, float(config.get_value("altura", escolhido, 0.0)) + passo)
	atual.position.y += passo
	var carro: Node = hb20.get_parent().get_parent()
	carro.call("registrar_rodas", rodas)
	config.save(SALVO)


func _caixa(no: Node, t: Transform3D) -> AABB:
	var total := AABB()
	if no is MeshInstance3D and no.mesh != null:
		total = t * no.get_aabb()
	for filho in no.get_children():
		var tf := t
		if filho is Node3D:
			if not filho.visible:
				continue
			tf = t * filho.transform
		var c := _caixa(filho, tf)
		if c.size != Vector3.ZERO:
			total = c if total.size == Vector3.ZERO else total.merge(c)
	return total


func _girar() -> void:
	if atual == null or _carregando != "":
		return
	var giro: float = config.get_value("giro", escolhido, 0.0)
	config.set_value("giro", escolhido, fmod(giro + 90.0, 360.0))
	_posicionar(_guardados[escolhido].modelo)
	_guardados[escolhido].base = atual.transform
	_ajustar()
	config.save(SALVO)
