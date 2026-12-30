extends Node3D
## Base das aventuras. O aventuras.gd chama estas funcoes em cada modulo.

var base: Node  # aventuras.gd


## Uma vez por quadro, so enquanto o jogo esta rodando.
func passo(_delta: float) -> void:
	pass


## Frase de ajuda + o que a tecla Q faz agora: {"texto", "acao": Callable}.
func oferta() -> Dictionary:
	return {}


## Linha fixa no canto (entrega em andamento etc).
func status() -> String:
	return ""


func exportar() -> Dictionary:
	return {}


func importar(_dados: Dictionary) -> void:
	pass
