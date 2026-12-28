extends RefCounted
## Sons simples criados por codigo (nao precisa baixar nada).

const TAXA: int = 22050


static func criar(tipo: String) -> AudioStreamWAV:
	var duracao: float = {"buzina": 0.5, "bola": 0.07, "tabela": 0.12, "cacapa": 0.35,
		"servir": 0.8, "gole": 0.22, "copo": 0.3}[tipo]
	var total: int = int(duracao * TAXA)
	var dados := PackedByteArray()
	dados.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var liso: float = 0.0
	for i: int in range(total):
		var t: float = float(i) / TAXA
		var r: float = t / duracao
		liso = lerpf(liso, rng.randf_range(-1.0, 1.0), 0.25)
		var v: float = 0.0
		match tipo:
			"buzina":  # duas notas; 400 e 500 Hz fecham o ciclo e repetem sem estalo
				v = (signf(sin(TAU * 400.0 * t)) + signf(sin(TAU * 500.0 * t))) * 0.18
			"bola":
				v = (sin(TAU * 2100.0 * t) * 0.6 + liso) * exp(-t * 80.0)
			"tabela":
				v = (sin(TAU * 180.0 * t) * 0.7 + liso * 0.5) * exp(-t * 35.0)
			"cacapa":
				v = (sin(TAU * 110.0 * t) * 0.6 + liso) * exp(-t * 11.0)
			"servir":  # liquido caindo, ficando mais agudo
				v = (liso * 0.7 + sin(TAU * (300.0 + 500.0 * r) * t) * 0.25) * sin(PI * r) * 0.6
			"gole":
				v = sin(TAU * (260.0 - 140.0 * r) * t) * sin(PI * r) * 0.6
			"copo":
				v = (sin(TAU * 1760.0 * t) + sin(TAU * 2637.0 * t)) * 0.3 * exp(-t * 14.0)
		dados.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_16_BITS
	som.mix_rate = TAXA
	som.data = dados
	if tipo == "buzina":
		som.loop_mode = AudioStreamWAV.LOOP_FORWARD
		som.loop_end = int(0.4 * TAXA)
	return som
