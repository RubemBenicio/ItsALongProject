extends RefCounted
## Onde fica a festa de interior: o quarteirao logo antes de cada cidade.


static func no_chunk(cidade: RefCounted, i: int) -> bool:
	var falta: int = posmod(cidade.PRIMEIRA - i, cidade.PERIODO)
	return falta >= 1 and falta <= 2
