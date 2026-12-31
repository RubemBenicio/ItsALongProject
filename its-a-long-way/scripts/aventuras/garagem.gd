extends "res://scripts/aventuras/modulo.gd"
## Garagem rapida: cada carro guarda a sua cor, os seus enfeites e os seus
## pneus, dentro do jogo salvo (os dois slots). Trocar de carro (tecla C) guarda
## o perfil do carro que sai e devolve o do carro que entra.

const PADRAO: Dictionary = {"cor": 0, "frase": 0, "neon": 0, "calota": 0,
	"bagageiro": false, "furado": false, "estepe": 1}

var perfis: Dictionary = {}     # caminho do modelo ("" = HB20) -> perfil
var _atual: String = ""         # carro a que os valores da tela pertencem
var _sabe: bool = false         # false ate o seletor terminar de carregar
var _salvo: Variant = null      # carro que estava em uso quando o jogo foi salvo


func _ready() -> void:
	add_to_group("garagem")


func importar(dados: Dictionary) -> void:
	perfis = (dados.get("garagem", {}) as Dictionary).duplicate(true)
	_salvo = dados.get("garagem_carro")
	_sabe = false


func exportar() -> Dictionary:
	if _sabe:
		perfis[_atual] = _ler()
	var dados: Dictionary = {"garagem": perfis.duplicate(true)}
	var carro: Variant = _atual if _sabe else _salvo
	if carro != null:
		dados["garagem_carro"] = carro
	return dados


func passo(_delta: float) -> void:
	# comparar um texto por quadro: nao pesa
	var modelo: String = base.carro.get_meta("modelo", "")
	if _sabe and modelo == _atual:
		return
	var seletor: Node = get_tree().get_first_node_in_group("seletor")
	if seletor == null or not seletor.call("pronto"):
		return
	modelo = base.carro.get_meta("modelo", "")
	if not _sabe:
		# Save antigo (sem garagem): o que foi carregado fica no carro atual.
		_sabe = true
		_atual = modelo
		if perfis.has(modelo):
			_aplicar(perfis[modelo])
		elif _salvo != null and _salvo != modelo:
			_aplicar(PADRAO)
		return
	perfis[_atual] = _ler()
	_atual = modelo
	_aplicar(perfis.get(modelo, PADRAO))


## Texto curto para a lista de carros.
func resumo(modelo: String) -> String:
	var p: Dictionary = _ler() if _sabe and modelo == _atual else perfis.get(modelo, {})
	if p.is_empty():
		return ""
	var partes: PackedStringArray = []
	if int(p.cor) > 0:
		partes.append(base.caderno.NOMES_CORES[int(p.cor)])
	if int(p.neon) > 0:
		partes.append("neon")
	if int(p.frase) > 0:
		partes.append("adesivo")
	if int(p.calota) > 0:
		partes.append("calotas")
	if p.bagageiro:
		partes.append("bagageiro")
	if p.furado:
		partes.append("PNEU FURADO")
	return ", ".join(partes)


func _ler() -> Dictionary:
	var c: Node = base.caderno
	var o: Node = base.viagem.oficina
	return {"cor": c._cor, "frase": c._frase, "neon": c._neon, "calota": c._calota,
		"bagageiro": c._bagageiro, "furado": o.furado, "estepe": o.estepe}


func _aplicar(p: Dictionary) -> void:
	var c: Node = base.caderno
	c._cor = int(p.cor)
	c._frase = int(p.frase)
	c._neon = int(p.neon)
	c._calota = int(p.calota)
	c._bagageiro = bool(p.bagageiro)
	c._relogio = 0.0   # repinta ja no proximo quadro
	base.viagem.oficina.por_pneus(bool(p.furado), int(p.estepe))
