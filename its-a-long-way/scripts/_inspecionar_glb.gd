extends SceneTree
## Script temporario (headless): instancia o GLB e lista nos, malhas e materiais.


func _init() -> void:
	call_deferred("_executar")


func _executar() -> void:
	var cena: PackedScene = load("res://cenas/hyundai_hb20.glb") as PackedScene
	if cena == null:
		print("ERRO: nao foi possivel carregar cenas/hyundai_hb20.glb")
		quit(1)
		return
	var raiz: Node = cena.instantiate()
	root.add_child(raiz)
	await process_frame
	print("=== ARVORE DE NOS: hyundai_hb20.glb ===")
	_listar(raiz, 0)
	var total_malhas: int = 0
	var total_nos: int = 0
	var pilha: Array[Node] = [raiz]
	while not pilha.is_empty():
		var no: Node = pilha.pop_back()
		total_nos += 1
		if no is MeshInstance3D:
			total_malhas += 1
		for filho: Node in no.get_children():
			pilha.append(filho)
	print("=== RESUMO: %d nos, %d MeshInstance3D ===" % [total_nos, total_malhas])
	quit()


func _listar(no: Node, profundidade: int) -> void:
	var recuo: String = "  ".repeat(profundidade)
	var caminho: String = str(no.get_path())
	var linha: String = "%s%s [%s] path=%s" % [recuo, no.name, no.get_class(), caminho]
	if no is Node3D:
		var no3d: Node3D = no as Node3D
		linha += " pos=%s rot_deg=%s scale=%s" % [
			str(no3d.position), str(no3d.rotation_degrees), str(no3d.scale)
		]
	print(linha)
	if no is MeshInstance3D:
		var mi: MeshInstance3D = no as MeshInstance3D
		if mi.mesh == null:
			print("%s  mesh=null" % recuo)
		else:
			var caixa: AABB = mi.get_aabb()
			print("%s  mesh=%s superficies=%d aabb_size=%s aabb_pos=%s" % [
				recuo, mi.mesh.get_class(), mi.mesh.get_surface_count(),
				str(caixa.size), str(caixa.position)
			])
			for s: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				var nome_mat: String = mat.resource_name if mat != null else "<sem material>"
				print("%s    superficie[%d] material='%s'" % [recuo, s, nome_mat])
	for filho: Node in no.get_children():
		_listar(filho, profundidade + 1)
