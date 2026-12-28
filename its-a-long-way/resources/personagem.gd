extends CharacterBody3D

## Coloque este script num CharacterBody3D que tenha como filhos:
##   - CollisionShape3D (cápsula: altura 1.8, raio 0.3, posição Y 0.9)
##   - a cena personagem_animado.glb, renomeada para "Modelo"

const VELOCIDADE := 1.2    # m/s em que os pés não deslizam
const GIRO := 10.0
const TRANSICAO := 0.25    # mistura entre idle e walk, em segundos

@onready var modelo: Node3D = $Modelo
@onready var anim: AnimationPlayer = $Modelo.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	for nome in ["idle", "walk"]:
		anim.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	anim.play("idle")


func _physics_process(delta: float) -> void:
	var entrada := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var direcao := Vector3(entrada.x, 0, entrada.y).limit_length(1.0)

	velocity.x = direcao.x * VELOCIDADE
	velocity.z = direcao.z * VELOCIDADE
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

	var andando := direcao.length() > 0.1
	if andando:
		# o modelo glTF olha para +Z
		var alvo := atan2(direcao.x, direcao.z)
		modelo.rotation.y = lerp_angle(modelo.rotation.y, alvo, GIRO * delta)

	var proxima := "walk" if andando else "idle"
	if anim.current_animation != proxima:
		anim.play(proxima, TRANSICAO)
	anim.speed_scale = direcao.length() if andando else 1.0
