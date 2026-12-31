extends "res://scripts/aventuras/modulo.gd"
## Caronas, frete com prazo e carga, e o carro de som.

const CARONA_CADA: float = 900.0
const CARONA_1: float = 100.0
## personagem | nome | historias contadas durante a viagem
const PASSAGEIROS: Array = [
	["Romeiro", "Seu Raimundo", ["Vou pagar uma promessa que fiz em 1987.", "Nessa curva eu já vi um disco voador, juro.", "Minha mulher diz que eu falo demais. Exagero dela."]],
	["Vaqueiro", "Zé do Gado", ["Perdi um jumento chamado Doutor. Se vir, me avise.", "Chuva vem quando a formiga sobe a parede.", "Vaqueiro bom não grita com o boi. Conversa."]],
	["Forrozeiro", "Tonho Sanfoneiro", ["Toquei três noites sem parar numa festa em Tarrafas.", "Minha sanfona é mais velha que você.", "Se tocar no rádio um xote, aumente."]],
	["Pescador", "Dona Zefa", ["Peguei uma traíra do tamanho desse carro.", "Vou visitar minha neta. Levo doce de caju.", "Devagar, meu filho, que a tapioca está no colo."]],
]
const ANUNCIOS: Array[String] = [
	"Atenção, freguesia! Feira de sábado na praça!", "É hoje! Forró na entrada da cidade!",
	"Mercadinho do Seu Zé: tudo pela metade do dobro!", "Vacinação de cães e gatos na terça!",
]

var _z_carona: float = -1.0
var _quem: int = 0
var _esperando: Node3D
var _destino: float = -1.0      # > 0 = passageiro a bordo
var _valor: int = 0
var _fala: float = 0.0
var _n_fala: int = 0
var _usados: Dictionary = {}    # z de caronas ja feitas
# frete
var _frete: float = -1.0        # z de entrega (> 0 = carregando)
var _prazo: float = 0.0
var _carga: float = 100.0
var _paga: int = 0
var _caixas := Node3D.new()
var _vel_antes := Vector3.ZERO
# carro de som
var _som_metros: float = -1.0
var _som_fala: float = 0.0
var _som_cidade_feita: int = -1
# marca do destino
var _marca := Node3D.new()


func _ready() -> void:
	add_to_group("carga")
	add_child(_caixas)
	add_child(_marca)


func _montar_marcas() -> void:
	if _caixas.get_child_count() > 0:
		return
	for x: float in [-0.45, 0.0, 0.45]:
		base.caixa(_caixas, Color(0.62, 0.43, 0.2), Vector3(x, 0, 0.2), Vector3(0.4, 0.32, 0.6))
	var facho := MeshInstance3D.new()
	var malha := CylinderMesh.new()
	malha.top_radius = 0.7
	malha.bottom_radius = 0.7
	malha.height = 16.0
	malha.cap_top = false
	malha.cap_bottom = false
	facho.mesh = malha
	var luz := StandardMaterial3D.new()
	luz.albedo_color = Color(1.0, 0.75, 0.2, 0.35)
	luz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.cull_mode = BaseMaterial3D.CULL_DISABLED
	luz.disable_fog = true
	facho.material_override = luz
	facho.position.y = 8.0
	_marca.add_child(facho)


func importar(_dados: Dictionary) -> void:
	_destino = -1.0
	_frete = -1.0
	_som_metros = -1.0
	_z_carona = -1.0
	_usados.clear()
	if is_instance_valid(_esperando):
		_esperando.queue_free()


func passo(delta: float) -> void:
	_montar_marcas()
	_passo_carona(delta)
	_passo_frete(delta)
	_passo_anuncio(delta)
	var alvo: float = _destino if _destino > 0.0 else _frete
	_marca.visible = alvo > 0.0
	if alvo > 0.0:
		_marca.global_position = base.ponto(alvo, -6.0)


func _passo_carona(delta: float) -> void:
	if _destino > 0.0:
		_fala -= delta
		if _fala <= 0.0 and base.dirigindo():
			_fala = 16.0
			var historias: Array = PASSAGEIROS[_quem][2]
			base.avisar("%s: \"%s\"" % [PASSAGEIROS[_quem][1], historias[_n_fala % historias.size()]])
			_n_fala += 1
		return
	var z: float = base.carro.global_position.z
	var proximo: float = CARONA_1 + maxf(ceilf((z - 40.0 - CARONA_1) / CARONA_CADA), 0.0) * CARONA_CADA
	if proximo == _z_carona:
		return
	_z_carona = proximo
	if is_instance_valid(_esperando):
		_esperando.queue_free()
	_esperando = null
	if _usados.has(proximo) or base.na_cidade(proximo):
		return
	_quem = int(proximo / CARONA_CADA) % PASSAGEIROS.size()
	_esperando = Node3D.new()
	_esperando.position = base.ponto(proximo, -6.4)
	add_child(_esperando)
	_esperando.set_meta("essencial", true)
	base.npc(_esperando, PASSAGEIROS[_quem][0], "Me dá uma carona?", Vector3(0, 0.1, 0), PI * 0.5)
	base.placa(_esperando, "CARONA", Vector3(0, 2.6, 0), Color(1.0, 0.8, 0.3), 0.005)


func _subir() -> void:
	var distancia: float = randf_range(500.0, 1100.0)
	_usados[_z_carona] = true
	_destino = base.carro.global_position.z + distancia
	_valor = 8 + int(distancia / 60.0)
	_fala = 4.0
	_n_fala = 0
	_esperando.queue_free()
	_esperando = null
	base.avisar("%s entrou no carro. Paga R$ %d no destino." % [PASSAGEIROS[_quem][1], _valor])


func _descer() -> void:
	base.ganhar(_valor)
	base.som("copo")
	base.avisar("%s desceu e pagou R$ %d. \"Deus lhe pague!\"" % [PASSAGEIROS[_quem][1], _valor])
	_destino = -1.0
	_z_carona = -1.0


# ---------------- Frete com prazo ----------------

func _posto_perto() -> bool:
	var indice: int = int(floor(base.carro.global_position.z / 40.0))
	return base.gerador._tem_posto(indice)


func _pegar_frete() -> void:
	var distancia: float = randf_range(900.0, 1600.0)
	_frete = base.carro.global_position.z + distancia
	_prazo = distancia / 13.0 + 30.0
	_paga = 20 + int(distancia / 40.0)
	_carga = 100.0
	_vel_antes = base.carro.velocity
	base.som("tabela")
	base.avisar("Frete de ovos e louça! Entregue no facho amarelo, sem quebrar. R$ %d" % _paga)


## Chamado quando o carro bate em algo (bicho etc).
func sacudir(dano: float) -> void:
	if _frete > 0.0:
		_carga = maxf(_carga - dano, 0.0)


func _passo_frete(delta: float) -> void:
	_caixas.visible = _frete > 0.0 and _carga > 0.0
	if _frete <= 0.0:
		return
	_prazo -= delta
	# tranco: freada, batida ou curva mais forte do que a carga aguenta
	var mudou: Vector3 = base.carro.velocity - _vel_antes
	_vel_antes = base.carro.velocity
	mudou.y = 0.0
	var tranco: float = mudou.length() / maxf(delta, 0.001)
	if base.dirigindo() and tranco > 7.0 and mudou.length() < 30.0:
		_carga = maxf(_carga - (tranco - 7.0) * delta * 6.0, 0.0)
	for i: int in range(3):
		(_caixas.get_child(i) as Node3D).visible = _carga > i * 33.0
	_caixas.global_transform = base.carro.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, base.caderno.teto() + 0.18, 0))
	if _carga <= 0.0 or _prazo <= -30.0:
		base.avisar("Frete perdido: %s" % ("a carga quebrou toda." if _carga <= 0.0 else "o cliente desistiu."))
		_frete = -1.0


func _entregar_frete() -> void:
	var valor: int = int(_paga * _carga / 100.0)
	if _prazo < 0.0:
		valor = int(valor * 0.5)
	base.ganhar(valor)
	base.som("copo")
	base.avisar("Frete entregue com %d%% inteiro%s. Você ganhou R$ %d" % [int(_carga), ", mas atrasado" if _prazo < 0.0 else "", valor])
	_frete = -1.0


# ---------------- Carro de som ----------------

func _cidade_atual() -> int:
	var z: float = base.carro.global_position.z
	if not base.na_cidade(z):
		return -1
	var c: RefCounted = base.gerador._cidade
	return int(floor((z / 40.0 - c.PRIMEIRA) / c.PERIODO))


func _ligar_som() -> void:
	_som_metros = 0.0
	_som_fala = 0.0
	base.avisar("Carro de som ligado! Ande devagar (8 a 35 km/h) pela cidade.")


func _passo_anuncio(delta: float) -> void:
	if _som_metros < 0.0:
		return
	if _cidade_atual() < 0:
		_som_metros = -1.0
		base.avisar("Saiu da cidade antes de terminar o anúncio.")
		return
	var v: float = base.kmh()
	if base.dirigindo() and v >= 8.0 and v <= 35.0:
		_som_metros += v / 3.6 * delta
		_som_fala -= delta
		if _som_fala <= 0.0:
			_som_fala = 6.0
			base.avisar("📢 " + ANUNCIOS[randi() % ANUNCIOS.size()], 4.0)
	if _som_metros >= 180.0:
		_som_metros = -1.0
		_som_cidade_feita = _cidade_atual()
		base.ganhar(30)
		base.avisar("Anúncio feito! O comerciante pagou R$ 30.")


func oferta() -> Dictionary:
	if not base.dirigindo():
		return {}
	var z: float = base.carro.global_position.z
	if _destino > 0.0 and base.parado() and absf(z - _destino) < 18.0:
		return {"texto": "deixar o passageiro", "acao": _descer}
	if _frete > 0.0 and base.parado() and absf(z - _frete) < 18.0:
		return {"texto": "entregar o frete", "acao": _entregar_frete}
	if _destino <= 0.0 and not base.desafios.com_passageiro() and is_instance_valid(_esperando) and base.parado() \
			and base.carro.global_position.distance_to(_esperando.position) < 11.0:
		return {"texto": "dar carona para %s" % PASSAGEIROS[_quem][1], "acao": _subir}
	if _frete <= 0.0 and base.parado() and _posto_perto():
		return {"texto": "pegar um frete com prazo", "acao": _pegar_frete}
	var cidade: int = _cidade_atual()
	if _som_metros < 0.0 and cidade >= 0 and cidade != _som_cidade_feita and base.parado():
		return {"texto": "fazer anúncio de carro de som (R$ 30)", "acao": _ligar_som}
	return {}


func _falta(m: float) -> String:
	if m < -18.0:
		return "passou %d m, volte" % roundi(-m)
	return "faltam %d m" % maxi(roundi(m), 0)


func status() -> String:
	var linhas: PackedStringArray = []
	var z: float = base.carro.global_position.z
	if _destino > 0.0:
		linhas.append("Carona: %s — %s" % [PASSAGEIROS[_quem][1], _falta(_destino - z)])
	if _frete > 0.0:
		linhas.append("Frete: %s, carga %d%%, %s" % [_falta(_frete - z), int(_carga),
			"%d s" % int(_prazo) if _prazo >= 0.0 else "ATRASADO"])
	if _som_metros >= 0.0:
		linhas.append("Carro de som: %d / 180 m" % int(_som_metros))
	return "\n".join(linhas)
