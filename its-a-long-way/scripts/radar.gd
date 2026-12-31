extends Node
## Radar de velocidade: um a cada INTERVALO metros. Acima do limite, multa.

const INTERVALO: float = 1500.0
const LIMITE_KMH: float = 80.0
const MULTA: int = 20

var viagem: Node
var _poste := Node3D.new()
var _texto := Label.new()
var _proximo: float = INTERVALO
var _tempo_texto: float = 0.0
var _poste_em: float = -INF


func _ready() -> void:
	var camada := CanvasLayer.new()
	add_child(camada)
	_texto.add_theme_font_size_override("font_size", 28)
	_texto.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	_texto.add_theme_constant_override("outline_size", 8)
	_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	camada.add_child(_texto)
	_texto.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_texto.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_texto.offset_top = 90.0
	add_child(_poste)
	var placa := Label3D.new()
	placa.text = "RADAR\n%d km/h" % int(LIMITE_KMH)
	placa.font_size = 96
	placa.pixel_size = 0.006
	placa.outline_size = 32
	placa.modulate = Color(1.0, 0.85, 0.2)
	placa.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	placa.position.y = 3.0
	_poste.add_child(placa)
	_poste.visible = false


func _avisar(texto: String) -> void:
	_texto.text = texto
	_tempo_texto = 4.0


func _physics_process(delta: float) -> void:
	_tempo_texto -= delta
	_texto.visible = _tempo_texto > 0.0
	if viagem == null or not viagem._ativo or viagem._carro == null or viagem._gerador == null:
		_poste.visible = false
		return
	var carro: CharacterBody3D = viagem._carro
	var z: float = carro.global_position.z
	# longe demais (novo jogo ou voltou de re): escolhe o proximo radar a frente
	if absf(_proximo - z) > INTERVALO * 1.5:
		_proximo = (floorf(z / INTERVALO) + 1.0) * INTERVALO
	_poste.visible = true
	if not is_equal_approx(_poste_em, _proximo):  # so move quando muda de radar
		_poste_em = _proximo
		_poste.global_position = Vector3(float(viagem._gerador.call("_x_estrada", _proximo)) - 6.0, 0.0, _proximo)
	if z < _proximo:
		return
	var kmh: float = Vector2(carro.velocity.x, carro.velocity.z).length() * 3.6
	_proximo += INTERVALO
	if kmh > LIMITE_KMH and z - (_proximo - INTERVALO) < 10.0:
		var pagou: bool = viagem.entregas != null and viagem.entregas.gastar(MULTA)
		var fim: String = "Multa de R$ %d" % MULTA if pagou else "Sem dinheiro: so um aviso"
		_avisar("Radar! %d km/h. %s" % [int(kmh), fim])
