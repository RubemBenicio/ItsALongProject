extends Node
## Por do sol: ceu em gradiente, disco solar, luz laranja e neblina quente.
## Uso: no mundo.tscn, crie um no filho do tipo Node e anexe este script.

const ALTURA_INICIAL: float = 14.0   # graus acima do horizonte
const ALTURA_FINAL: float = 3.0
const DURACAO_SEGUNDOS: float = 240.0  # tempo para o sol descer
const DIRECAO_SOL: float = 345.0     # sol no lado +Z, para onde o carro comeca virado
const SOMBRAS: bool = true           # mude para false se travar

const CODIGO_CEU: String = """
shader_type sky;

uniform vec3 topo : source_color = vec3(0.10, 0.09, 0.30);
uniform vec3 meio : source_color = vec3(0.72, 0.25, 0.48);
uniform vec3 horizonte : source_color = vec3(1.00, 0.52, 0.18);
uniform vec3 chao : source_color = vec3(0.20, 0.09, 0.10);
uniform vec3 cor_sol : source_color = vec3(1.00, 0.91, 0.62);
uniform vec3 cor_halo : source_color = vec3(1.00, 0.42, 0.10);

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 cor = mix(horizonte, meio, smoothstep(0.0, 0.22, h));
	cor = mix(cor, topo, smoothstep(0.15, 0.70, h));
	cor = mix(cor, chao, smoothstep(0.0, 0.20, -EYEDIR.y));
	if (LIGHT0_ENABLED) {
		float a = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		cor += cor_halo * (pow(a, 6.0) * 0.35 + pow(a, 90.0) * 0.60);
		cor = mix(cor, cor_sol, smoothstep(0.9988, 0.9993, a));
	}
	COLOR = cor;
}
"""

var _sol: DirectionalLight3D
var _ambiente: Environment
var _tempo: float = 0.0


func _ready() -> void:
	var cena: Node = get_parent()

	var luzes: Array[Node] = cena.find_children("*", "DirectionalLight3D", true, false)
	if luzes.is_empty():
		_sol = DirectionalLight3D.new()
		add_child(_sol)
	else:
		_sol = luzes[0] as DirectionalLight3D

	var mundos: Array[Node] = cena.find_children("*", "WorldEnvironment", true, false)
	var mundo_env: WorldEnvironment
	if mundos.is_empty():
		mundo_env = WorldEnvironment.new()
		add_child(mundo_env)
	else:
		mundo_env = mundos[0] as WorldEnvironment

	var shader := Shader.new()
	shader.code = CODIGO_CEU
	var material := ShaderMaterial.new()
	material.shader = shader

	var ceu := Sky.new()
	ceu.sky_material = material
	ceu.radiance_size = Sky.RADIANCE_SIZE_64
	ceu.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	_ambiente = Environment.new()
	_ambiente.background_mode = Environment.BG_SKY
	_ambiente.sky = ceu
	_ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_ambiente.ambient_light_color = Color(0.62, 0.40, 0.52)
	_ambiente.ambient_light_energy = 0.65
	_ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_ambiente.fog_enabled = true
	_ambiente.fog_light_color = Color(0.95, 0.48, 0.28)
	_ambiente.fog_density = 0.004
	_ambiente.fog_sky_affect = 0.0
	mundo_env.environment = _ambiente

	_sol.shadow_enabled = SOMBRAS
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sol.directional_shadow_max_distance = 60.0
	_atualizar_sol(0.0)


func _process(delta: float) -> void:
	if _tempo >= DURACAO_SEGUNDOS:
		return
	var antes: float = _tempo
	_tempo += delta
	# O sol anda 2 vezes por segundo: evita refazer ceu e sombra todo quadro.
	if int(_tempo * 2.0) == int(antes * 2.0):
		return
	_atualizar_sol(clampf(_tempo / DURACAO_SEGUNDOS, 0.0, 1.0))


## progresso: 0 = fim de tarde dourado, 1 = sol quase sumindo.
func _atualizar_sol(progresso: float) -> void:
	var altura: float = lerpf(ALTURA_INICIAL, ALTURA_FINAL, progresso)
	_sol.rotation_degrees = Vector3(-altura, DIRECAO_SOL, 0.0)
	_sol.light_color = Color(1.0, 0.66, 0.34).lerp(Color(1.0, 0.40, 0.22), progresso)
	_sol.light_energy = lerpf(1.6, 1.0, progresso)
