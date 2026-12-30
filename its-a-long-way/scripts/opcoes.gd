extends RefCounted
## Opcoes de quem joga: ter ou nao pessoas (NPCs) e transito. Ficam salvas.

const ARQUIVO: String = "user://opcoes.cfg"

static var _lido: bool = false
static var _npcs: bool = true
static var _trafego: bool = true


static func _ler() -> void:
	if _lido:
		return
	_lido = true
	var c := ConfigFile.new()
	if c.load(ARQUIVO) == OK:
		_npcs = bool(c.get_value("mundo", "npcs", true))
		_trafego = bool(c.get_value("mundo", "trafego", true))


static func npcs() -> bool:
	_ler()
	return _npcs


static func trafego() -> bool:
	_ler()
	return _trafego


static func _salvar() -> void:
	var c := ConfigFile.new()
	c.set_value("mundo", "npcs", _npcs)
	c.set_value("mundo", "trafego", _trafego)
	c.save(ARQUIVO)


static func mudar_npcs(ligado: bool, arvore: SceneTree) -> void:
	_ler()
	_npcs = ligado
	_salvar()
	arvore.call_group("npc", "ligar", ligado)


static func mudar_trafego(ligado: bool) -> void:
	_ler()
	_trafego = ligado
	_salvar()
