extends SceneTree
## Script temporario de medicao de AABB (headless).

func _init() -> void:
	call_deferred("_executar")


func _executar() -> void:
	await _medir_carro()
	_medir_jogador()
	_medir_arvores_mundo()
	_medir_arvores_geradas()
	quit()


func _medir_carro() -> void:
	print("=== CARRO ===")
	var carro: Node3D = (load("res://cenas/carro.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(carro)
	await process_frame
	await process_frame
	var modelo: Node3D = carro.find_child("ModeloHB20", true, false) as Node3D
	_imprimir_aabb("ModeloHB20 completo (no Carro)", carro, modelo, "")
	_imprimir_aabb("ModeloHB20 somente HB20 (no Carro)", carro, modelo, "somente_hb20")
	_imprimir_aabb("ModeloHB20 completo (local)", modelo, modelo, "")
	_imprimir_aabb("Pneus HB20 (no Carro)", carro, modelo, "Pneu;__exigir_hb20__")
	var qtd_malhas: int = 0
	for no: Node in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = no as MeshInstance3D
		if mi != null and not mi.is_queued_for_deletion():
			qtd_malhas += 1
	print("Malhas restantes no ModeloHB20: %d | script do modelo: %s" % [qtd_malhas, str(modelo.get_script())])
	for no: Node in carro.find_children("*", "CharacterBody3D", true, false):
		var corpo: Node3D = no as Node3D
		print("CharacterBody3D '%s': scale_local=%s" % [corpo.name, str(corpo.scale)])
	var col_carro: CollisionShape3D = carro.get_node("CollisionShape3D") as CollisionShape3D
	var box_carro: BoxShape3D = col_carro.shape as BoxShape3D
	print("Colisao carro: size=%s pos=%s base=%.3f topo=%.3f" % [
		str(box_carro.size), str(col_carro.position),
		col_carro.position.y - box_carro.size.y * 0.5,
		col_carro.position.y + box_carro.size.y * 0.5,
	])
	var area: CollisionShape3D = carro.get_node("AreaDeteccao/CollisionShape3D") as CollisionShape3D
	var area_pai: Node3D = carro.get_node("AreaDeteccao") as Node3D
	print("Deteccao carro: size=%s pos=%s" % [str((area.shape as BoxShape3D).size), str(area_pai.position)])
	root.remove_child(carro)
	carro.free()


func _medir_jogador() -> void:
	print("=== JOGADOR ===")
	var jogador: Node3D = (load("res://cenas/jogador.tscn") as PackedScene).instantiate() as Node3D
	var corpo: Node3D = jogador.get_node("CorpoHumano") as Node3D
	print("Jogador scale_local=%s | CorpoHumano scale_local=%s" % [str(jogador.scale), str(corpo.scale)])
	_imprimir_aabb("CorpoHumano (local)", corpo, corpo, "")
	_imprimir_aabb("CorpoHumano (no Jogador)", jogador, corpo, "")
	var col: CollisionShape3D = jogador.get_node("CollisionShape3D") as CollisionShape3D
	var cap: CapsuleShape3D = col.shape as CapsuleShape3D
	print("Colisao jogador: radius=%.3f height=%.3f pos=%s base=%.3f topo=%.3f" % [
		cap.radius, cap.height, str(col.position),
		col.position.y - cap.height * 0.5,
		col.position.y + cap.height * 0.5,
	])
	jogador.free()


func _medir_arvores_mundo() -> void:
	print("=== ARVORES (mundo.tscn) ===")
	var mundo: Node3D = (load("res://cenas/mundo.tscn") as PackedScene).instantiate() as Node3D
	for i: int in range(1, 9):
		var nome: String = "Arvore%02d" % i
		var arvore: Node3D = mundo.get_node_or_null(nome) as Node3D
		if arvore == null:
			continue
		_imprimir_aabb(nome, arvore, arvore, "")
		var col: CollisionShape3D = _primeira_colisao(arvore)
		var cil: CylinderShape3D = col.shape as CylinderShape3D
		var h: float = cil.height * col.scale.y
		var r: float = cil.radius * col.scale.x
		print("  colisao: radius=%.3f height=%.3f pos=%s base=%.3f topo=%.3f (scale=%s)" % [
			r, h, str(col.position),
			col.position.y - h * 0.5, col.position.y + h * 0.5, str(col.scale),
		])
	mundo.free()


func _medir_arvores_geradas() -> void:
	print("=== ARVORES GERADAS (gerador_mundo.gd) ===")
	var gerador: Node3D = (load("res://scripts/gerador_mundo.gd") as Script).new() as Node3D
	gerador.call("_construir_recursos")
	var mat_copa: StandardMaterial3D = gerador.get("_material_copa") as StandardMaterial3D
	for escala: float in [1.0, 1.3, 1.4, 1.6]:
		var arvore: Node3D = gerador.call("_criar_arvore", Vector3.ZERO, escala, mat_copa) as Node3D
		var holder := Node3D.new()
		holder.add_child(arvore)
		_imprimir_aabb("Arvore gerada escala %.2f (mundo)" % escala, holder, arvore, "")
		var col: CollisionShape3D = _primeira_colisao(arvore)
		var cil: CylinderShape3D = col.shape as CylinderShape3D
		var h: float = cil.height * col.scale.y
		var r: float = cil.radius * col.scale.x
		print("  colisao: radius=%.3f height=%.3f pos=%s base=%.3f topo=%.3f | corpo.scale=%s" % [
			r, h, str(col.position),
			col.position.y - h * 0.5, col.position.y + h * 0.5, str(arvore.scale),
		])
		holder.free()
	var pinheiro: Node3D = gerador.call("_criar_pinheiro", Vector3.ZERO) as Node3D
	_imprimir_aabb("Pinheiro gerado", pinheiro, pinheiro, "")
	var col_pin: CollisionShape3D = _primeira_colisao(pinheiro)
	var cil_pin: CylinderShape3D = col_pin.shape as CylinderShape3D
	var h_pin: float = cil_pin.height * col_pin.scale.y
	var r_pin: float = cil_pin.radius * col_pin.scale.x
	print("  colisao pinheiro: radius=%.3f height=%.3f pos=%s base=%.3f topo=%.3f (scale=%s)" % [
		r_pin, h_pin, str(col_pin.position),
		col_pin.position.y - h_pin * 0.5, col_pin.position.y + h_pin * 0.5, str(col_pin.scale),
	])
	pinheiro.free()
	gerador.free()


func _primeira_colisao(no: Node) -> CollisionShape3D:
	for filho: Node in no.get_children():
		if filho is CollisionShape3D:
			return filho as CollisionShape3D
	return null


func _imprimir_aabb(rotulo: String, raiz: Node3D, alvo: Node3D, filtro: String) -> void:
	var caixa: AABB = _aabb_visual(raiz, alvo, filtro)
	print("%s: size=(%.3f, %.3f, %.3f) min=(%.3f, %.3f, %.3f) max=(%.3f, %.3f, %.3f)" % [
		rotulo,
		caixa.size.x, caixa.size.y, caixa.size.z,
		caixa.position.x, caixa.position.y, caixa.position.z,
		caixa.end.x, caixa.end.y, caixa.end.z,
	])


## AABB unida dos MeshInstance3D sob `alvo`, no espaco local de `raiz`.
## `filtro`: vazio = todas; "somente_hb20" = apenas malhas com material HB20;
## "Pneu;__exigir_hb20__" = apenas malhas HB20 com material Pneu.
func _aabb_visual(raiz: Node3D, alvo: Node3D, filtro: String) -> AABB:
	var acumulado: AABB = AABB()
	var primeiro: bool = true
	var pilha: Array[Dictionary] = [{"no": raiz, "xform": Transform3D.IDENTITY}]
	while not pilha.is_empty():
		var item: Dictionary = pilha.pop_back()
		var no: Node = item["no"] as Node
		var xform: Transform3D = item["xform"] as Transform3D
		if no is Node3D:
			var no3d: Node3D = no as Node3D
			if no3d != raiz:
				xform = xform * no3d.transform
			if no3d is MeshInstance3D:
				var mi: MeshInstance3D = no3d as MeshInstance3D
				if mi.mesh != null and _mesh_aceita(mi, filtro):
					var caixa: AABB = _transformar_aabb(mi.get_aabb(), xform)
					if primeiro:
						acumulado = caixa
						primeiro = false
					else:
						acumulado = acumulado.merge(caixa)
		for filho: Node in no.get_children():
			pilha.append({"no": filho, "xform": xform})
	return acumulado


func _mesh_aceita(mi: MeshInstance3D, filtro: String) -> bool:
	if filtro == "":
		return true
	var nomes: Array[String] = []
	for s: int in range(mi.mesh.get_surface_count()):
		var mat: Material = mi.get_active_material(s)
		if mat != null:
			nomes.append(mat.resource_name)
	var tem_pneu: bool = false
	var tem_hb20: bool = false
	for n: String in nomes:
		if n.contains("Pneu"):
			tem_pneu = true
		if n.contains("HB20"):
			tem_hb20 = true
	if filtro == "somente_hb20":
		return tem_hb20
	if filtro.begins_with("Pneu"):
		return tem_pneu and tem_hb20
	return true


func _transformar_aabb(caixa: AABB, xform: Transform3D) -> AABB:
	var pontos: Array[Vector3] = [
		caixa.position,
		caixa.position + Vector3(caixa.size.x, 0, 0),
		caixa.position + Vector3(0, caixa.size.y, 0),
		caixa.position + Vector3(0, 0, caixa.size.z),
		caixa.position + Vector3(caixa.size.x, caixa.size.y, 0),
		caixa.position + Vector3(caixa.size.x, 0, caixa.size.z),
		caixa.position + Vector3(0, caixa.size.y, caixa.size.z),
		caixa.end,
	]
	var resultado: AABB = AABB(xform * pontos[0], Vector3.ZERO)
	for p: Vector3 in pontos:
		resultado = resultado.expand(xform * p)
	return resultado
