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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
			var caixa := _caixa(filho, filho.global_transform)
			var carro := hb20.get_parent() as Node3D
			var local := carro.global_transform.affine_inverse() * caixa
			# ignora pecas grandes demais para serem uma roda (ou um eixo)
			if local.size.y > 0.2 and local.size.y < 1.4 and local.size.z < 1.4:
				rodas.append({
					"no": filho,
					"centro": filho.global_transform.affine_inverse() * caixa.get_center(),
					"raio": caixa.size.y / 2.0,
				})
				continue
		_achar_rodas(filho)


func _nome_de_roda(nome: String) -> bool:
	var n := nome.to_lower()
	for fora in ["steer", "volante", "caliper", "brake", "arch", "well", "spare", "estepe"]:
		if fora in n:
			return false
	for dentro in ["wheel", "whell", "roda", "tire", "tyre", "pneu"]:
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

	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(320, 300)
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
	b.pressed.connect(acao)
	pai.add_child(b)
	return b


func _abrir() -> void:
	for filho in lista.get_children():
		filho.queue_free()
	var primeiro := _botao(lista, "HB20 (original)", _trocar.bind(""))
	var arquivos := _procurar(PASTA)
	for caminho in arquivos:
		_botao(lista, caminho.trim_prefix(PASTA + "/").get_basename(), _trocar.bind(caminho))
	if arquivos.is_empty():
		var aviso := Label.new()
		aviso.text = "Nenhum modelo em " + PASTA
		lista.add_child(aviso)
	mouse_antes = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	tela.visible = true
	primeiro.grab_focus()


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

func _trocar(caminho: String) -> void:
	var novo: Node3D = null
	if caminho != "" and ResourceLoader.exists(caminho):
		var recurso := load(caminho)
		if recurso is PackedScene:
			var cena: Node = recurso.instantiate()
			if cena is Node3D:
				novo = cena
			else:
				cena.free()
		elif recurso is Mesh:
			novo = MeshInstance3D.new()
			novo.mesh = recurso

	if atual != null:
		atual.queue_free()
		atual = null
	animadores.clear()
	rodas.clear()

	var corpo: Node = hb20.get_parent().get_parent()
	if corpo.has_meta("volante"):
		corpo.remove_meta("volante")

	if novo == null:
		escolhido = ""
		hb20.visible = true   # as rodas dele sao giradas pelo carro.gd
		hb20.get_parent().get_parent().call("usar_rodas_hb20")
	else:
		escolhido = caminho
		_encaixar(novo)
		hb20.visible = false

	config.set_value("carro", "escolhido", escolhido)
	config.save(SALVO)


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


# Ajusta tamanho, altura e centro do modelo novo usando o HB20 como medida.
func _encaixar(modelo: Node3D) -> void:
	var molde := Node3D.new()
	molde.add_child(modelo)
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
	molde.transform = Transform3D(base * escala, pe_ref - pe_novo * escala)
	hb20.get_parent().add_child(molde)
	atual = molde
	_assentar(molde, modelo)
	_preparar_rodas(modelo)
	hb20.get_parent().get_parent().call("registrar_rodas", rodas)
	var soltas: Array = rodas.map(func(r: Dictionary) -> Node3D: return r.no)
	# o volante do modelo fica solto para poder girar
	var pecas: Array[Node3D] = []
	Volante.achar(modelo, pecas)
	if not pecas.is_empty():
		var corpo := hb20.get_parent().get_parent() as Node3D
		var dados: Dictionary = Volante.capturar(pecas, corpo.global_basis)
		if not dados.is_empty():
			corpo.set_meta("volante", dados)
			soltas.append_array(pecas)
	Otimizar.juntar(modelo, soltas)


# Encosta os pneus do modelo na mesma altura dos pneus do HB20.
func _assentar(molde: Node3D, modelo: Node3D) -> void:
	rodas.clear()
	_achar_rodas(hb20)
	var chao := _fundo_das_rodas()
	rodas.clear()
	_achar_rodas(modelo)
	var fundo := _fundo_das_rodas()
	rodas.clear()
	if chao != INF and fundo != INF:
		molde.position.y += chao - fundo
	molde.position.y += float(config.get_value("altura", escolhido, 0.0))


func _fundo_das_rodas() -> float:
	var carro := hb20.get_parent() as Node3D
	var para_local := carro.global_transform.affine_inverse()
	var fundo := INF
	for roda in rodas:
		var no: Node3D = roda.no
		var caixa := para_local * _caixa(no, no.global_transform)
		fundo = minf(fundo, caixa.position.y)
	return fundo


func _altura(passo: float) -> void:
	if escolhido == "":
		return
	config.set_value("altura", escolhido, float(config.get_value("altura", escolhido, 0.0)) + passo)
	_trocar(escolhido)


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
	if escolhido == "":
		return
	var giro: float = config.get_value("giro", escolhido, 0.0)
	config.set_value("giro", escolhido, fmod(giro + 90.0, 360.0))
	_trocar(escolhido)
