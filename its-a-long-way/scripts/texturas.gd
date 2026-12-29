extends RefCounted
## Texturas pequenas (128 px) criadas por codigo: reboco, telha e tijolo.
## Claras, para a cor do material continuar mandando.

static var _prontas: Dictionary = {}
static var _materiais: Dictionary = {}


static func textura(tipo: String) -> ImageTexture:
	if _prontas.has(tipo):
		return _prontas[tipo]
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tipo)
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.06
	for y: int in range(128):
		for x: int in range(128):
			var v: float = 0.93 + ruido.get_noise_2d(x, y) * 0.09 + rng.randf_range(-0.04, 0.04)
			if tipo == "telha":
				v *= 0.65 + 0.35 * sin(PI * float(x % 16) / 16.0)
				if y % 32 < 3:
					v *= 0.6
			elif tipo == "tijolo":
				var desloca: int = 16 if (y / 16) % 2 == 1 else 0
				if y % 16 < 2 or (x + desloca) % 32 < 2:
					v = 0.65
			img.set_pixel(x, y, Color(v, v, v).clamp())
	img.generate_mipmaps()
	_prontas[tipo] = ImageTexture.create_from_image(img)
	return _prontas[tipo]


## Material com textura; "escala" = repeticoes por metro. Um por combinacao.
static func material(cor: Color, tipo: String = "", escala: float = 0.5) -> StandardMaterial3D:
	var chave: String = "%s %s %s" % [cor.to_html(), tipo, escala]
	if not _materiais.has(chave):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.95
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if tipo != "":
			m.albedo_texture = textura(tipo)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * escala
		_materiais[chave] = m
	return _materiais[chave]
