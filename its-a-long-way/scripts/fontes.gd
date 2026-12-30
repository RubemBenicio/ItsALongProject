extends RefCounted
## Fontes do jogo (licenca OFL, em res://fontes).

const TEXTO: Font = preload("res://fontes/Fredoka.ttf")
const TITULO: Font = preload("res://fontes/Bungee.ttf")


## Vale para todos os textos: menus, baloes, placas e frases sobre os carros.
static func aplicar() -> void:
	var macia := FontVariation.new()
	macia.base_font = TEXTO
	macia.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500}
	macia.fallbacks = [ThemeDB.fallback_font]
	ThemeDB.get_default_theme().default_font = macia
	ThemeDB.fallback_font = macia
