extends RefCounted
## Os dois jogos salvos. Cada um fica num arquivo proprio.

const TOTAL: int = 2
const GERAL: String = "user://dados.cfg"        # opcoes + ultimo jogo usado
const ANTIGO: String = "user://viagem.cfg"      # save unico da versao anterior


static func arquivo(slot: int) -> String:
	return "user://jogo_%d.cfg" % slot


## Devolve {} quando o slot esta vazio.
static func ler(slot: int) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(arquivo(slot)) != OK or not cfg.has_section("jogo"):
		return {}
	var dados: Dictionary = {}
	for chave: String in cfg.get_section_keys("jogo"):
		dados[chave] = cfg.get_value("jogo", chave)
	return dados


static func gravar(slot: int, dados: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	for chave: String in dados:
		cfg.set_value("jogo", chave, dados[chave])
	return cfg.save(arquivo(slot)) == OK


## Ultimo jogo usado (o do botao JOGAR). 0 = nenhum jogo salvo.
static func ultimo() -> int:
	var cfg := ConfigFile.new()
	cfg.load(GERAL)
	var slot: int = cfg.get_value("jogo", "slot", 0)
	if slot >= 1 and slot <= TOTAL and not ler(slot).is_empty():
		return slot
	for i: int in range(1, TOTAL + 1):
		if not ler(i).is_empty():
			return i
	return 0


static func marcar_ultimo(slot: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(GERAL)
	cfg.set_value("jogo", "slot", slot)
	cfg.save(GERAL)


## Opcao "Cidade nova" das Configuracoes (travessas, mercado e entregas).
static func cidade_nova() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(GERAL)
	return cfg.get_value("jogo", "cidade_nova", false)


static func mudar_cidade_nova(ligada: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(GERAL)
	cfg.set_value("jogo", "cidade_nova", ligada)
	cfg.save(GERAL)


static func agora() -> String:
	var d: Dictionary = Time.get_datetime_dict_from_system()
	return "%02d/%02d/%d às %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]


## Leva o save da versao anterior para o Jogo 1 (so se nao houver nenhum jogo).
static func importar_antigo() -> void:
	for i: int in range(1, TOTAL + 1):
		if FileAccess.file_exists(arquivo(i)):
			return
	var velho := ConfigFile.new()
	if velho.load(ANTIGO) != OK:
		return
	var geral := ConfigFile.new()
	geral.load(GERAL)
	var dados: Dictionary = {
		"tanque": velho.get_value("viagem", "tanque", 1.0),
		"metros": geral.get_value("jogo", "metros", 0.0),
		"lugar": "Na estrada",
		"quando": "",
	}
	if velho.has_section_key("viagem", "carro"):
		dados["carro"] = velho.get_value("viagem", "carro")
	if gravar(1, dados):
		marcar_ultimo(1)
