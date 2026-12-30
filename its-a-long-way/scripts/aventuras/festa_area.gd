extends RefCounted
## Reserva o chunk da festa de Sao Joao, logo antes de cada cidade.


static func no_chunk(cidade: RefCounted, i: int) -> bool:
	var primeiro: int = cidade.PRIMEIRA - 1
	return i >= primeiro and posmod(i - primeiro, cidade.PERIODO) == 0
