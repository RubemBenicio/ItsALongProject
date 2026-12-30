extends RefCounted
## Batidas originais (criadas por codigo) para as dancas e para a balada.
## Se existir musicas/dancas/<id>.mp3 (ou .ogg/.wav), toca o seu arquivo.

const TAXA: int = 22050
## 16 passos por compasso: B bumbo, C caixa, T chimbal, G agogo, N baixo
const PADROES: Dictionary = {
	"jamal": ["B..B..B.B..B..B.", "....C.......C...", "..T...T...T.T.TT", "G..G..G.....G...", "N.....N...N....."],
	"bh": ["B.....B...B.....", "....C.......C..C", "T.T.T.T.T.T.T.T.", "...G......G..G..", "N...............",],
	"coxa": ["B...B...B...B...", "..C...C...C...C.", "TTTTTTTTTTTTTTTT", "G..G....G..G....", "N.N...N.N.N...N."],
	"samba": ["B...B...B...B...", "..C..C..C.C..C..", "TTTTTTTTTTTTTTTT", "G.G..G.G.G..G.G.", "....N.......N..."],
	"frevo": ["B...B...B...B...", "..C.CC..C.C.CCCC", "T.T.T.T.T.T.T.T.", "G...........G...", "N...N...N...N..."],
	"forro": ["B..B....B..B....", "......C.......C.", "T.TTT.TTT.TTT.TT", "................", "N..N....N..N...."],
}

static var _prontas: Dictionary = {}


static func som(id: String, bpm: float) -> AudioStream:
	for ext: String in ["mp3", "ogg", "wav"]:
		var caminho: String = "res://musicas/dancas/%s.%s" % [id, ext]
		if ResourceLoader.exists(caminho):
			var meu: AudioStream = (load(caminho) as AudioStream).duplicate()
			if meu is AudioStreamMP3 or meu is AudioStreamOggVorbis:
				meu.set("loop", true)
			return meu
	if not _prontas.has(id):
		_prontas[id] = _criar(id, bpm)
	return _prontas[id]


static func _criar(id: String, bpm: float) -> AudioStreamWAV:
	var passo: float = 60.0 / bpm / 4.0
	var total: int = int(passo * 32.0 * TAXA)
	var mistura := PackedFloat32Array()
	mistura.resize(total)
	var padrao: Array = PADROES.get(id, PADROES.coxa)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for faixa: int in range(padrao.size()):
		for n: int in range(32):
			if (padrao[faixa] as String)[n % 16] == ".":
				continue
			var inicio: int = int(n * passo * TAXA)
			var dura: float = [0.22, 0.14, 0.04, 0.16, 0.3][faixa]
			var nota: float = [55.0, 55.0, 65.4, 49.0][(n / 8) % 4]
			for i: int in range(int(dura * TAXA)):
				var t: float = float(i) / TAXA
				var v: float = 0.0
				match faixa:
					0: v = sin(TAU * (48.0 * t + 6.0 * (1.0 - exp(-t * 30.0)))) * exp(-t * 14.0) * 0.9
					1: v = (rng.randf_range(-1.0, 1.0) * 0.6 + sin(TAU * 190.0 * t) * 0.4) * exp(-t * 28.0) * 0.55
					2: v = rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.22
					3: v = sin(TAU * (880.0 if n % 3 == 0 else 660.0) * t) * exp(-t * 22.0) * 0.22
					4: v = sin(TAU * nota * t) * minf(1.0, t * 200.0) * exp(-t * 7.0) * 0.45
				mistura[(inicio + i) % total] += v
	var dados := PackedByteArray()
	dados.resize(total * 2)
	for i: int in range(total):
		dados.encode_s16(i * 2, int(clampf(mistura[i] * 0.7, -1.0, 1.0) * 30000.0))
	var onda := AudioStreamWAV.new()
	onda.format = AudioStreamWAV.FORMAT_16_BITS
	onda.mix_rate = TAXA
	onda.data = dados
	onda.loop_mode = AudioStreamWAV.LOOP_FORWARD
	onda.loop_end = total
	return onda
