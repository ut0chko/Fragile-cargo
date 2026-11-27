extends Node3D

const Catalog = preload("res://catalog.gd")
const ASSETS = {
	"cup": preload("res://models/Mug.glb"),
	"jar": preload("res://models/Jam.glb"),
	"vase": preload("res://models/Vase.glb"),
	"bauble": preload("res://models/01_Bauble.glb"),
	"teapot": preload("res://models/02_Teapot.glb"),
	"mirror": preload("res://models/03_Mirror.glb"),
	"camera": preload("res://models/04_Camera.glb"),
	"music_box": preload("res://models/06_MusicBox.glb"),
	"whale": preload("res://models/07_CeramicWhale.glb"),
	"oil": preload("res://models/08_OliveOil.glb"),
	"bubble": preload("res://models/10_BubbleWrap.glb"),
	"divider": preload("res://models/12_CardboardDividers.glb"),
	"tape": preload("res://models/14_TapeDispenser.glb"),
	"lamp": preload("res://models/18_DeskLamp.glb"),
}
const BOX_SCENE = preload("res://models/17_LargeBox.glb")
const BELT_COLOR = Color("7e7366")
var camera: Camera3D
var parcel: Node3D
var inner_size := Vector2.ZERO
var item_nodes: Array[Node3D] = []
var item_kinds: Array[String] = []
var packed_box: Node3D
var materials: Dictionary = {}
var kraft_mesh: ArrayMesh
var kraft_finish: StandardMaterial3D

func _ready() -> void:
	var world := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("ddba98")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("f1e9df")
	sky.ambient_light_energy = 0.36
	world.environment = sky
	add_child(world)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	add_child(camera)
	camera.position = Vector3(6.4, 13, 8.4)
	camera.look_at(Vector3(6.4, 0, 4))
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-53, -31, 0)
	sun.light_color = Color("fff0df")
	sun.light_energy = 0.40
	sun.shadow_enabled = true
	sun.shadow_bias = 0.18
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 28
	add_child(sun)
	panel(self, Rect2(-150, -200, 1690, 1230), -0.24, 0.38, Color("b88b66"))
	for row in range(-1, 11):
		var wood := Color("d2a37c").lightened(0.024 * (row % 3))
		panel(self, Rect2(-100, 80 * row, 1480, 79), -0.09, 0.08, wood)
	panel(self, Rect2(945, 93, 226, 606), 0.07, 0.32, BELT_COLOR)
	for y in range(110, 690, 27):
		var roller := object(self, cylinder(0.091, 1.94), Color("b4a895"), point(Vector2(1059, y), 0.27))
		roller.rotation_degrees.z = 90
	for x in [952, 1165]:
		panel(self, Rect2(x - 6, 98, 12, 596), 0.28, 0.3, Color("796357"))
	parcel = Node3D.new()
	add_child(parcel)
	packed_box = Node3D.new()
	packed_box.visible = false
	add_child(packed_box)
	block(packed_box, Vector3(1.76, 0.56, 1.33), Color("be8b62"))
	for side in [-1, 1]:
		block(packed_box, Vector3(0.872, 0.035, 1.33), Color("c59b74"), Vector3(side * 0.444, 0.291, 0))
	block(packed_box, Vector3(0.19, 0.009, 1.35), Color("a98160"), Vector3(0, 0.314, 0))

func folded_paper(parent: Node3D) -> void:
	if kraft_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shades := [Color("ad8057"), Color("d0a67b"), Color("bf936b")]
		var creases: Array[Vector3] = [
			Vector3(-0.48, 0.018, 0.04), Vector3(-0.31, 0.14, -0.04),
			Vector3(-0.13, 0.034, 0.016), Vector3(0.04, 0.16, 0.045),
			Vector3(0.21, 0.042, -0.045), Vector3(0.36, 0.115, 0.02),
			Vector3(0.48, 0.024, -0.016),
		]
		for i in range(creases.size() - 1):
			var left := creases[i]
			var right := creases[i + 1]
			var a := left - Vector3(0, 0, 0.43)
			var b := right - Vector3(0, 0, 0.43)
			var c := right + Vector3(0, 0, 0.43)
			var d := left + Vector3(0, 0, 0.43)
			for point_value in [a, b, c, a, c, d]:
				surface.set_color(shades[i % shades.size()])
				surface.add_vertex(point_value)
		surface.generate_normals()
		kraft_mesh = surface.commit()
		kraft_finish = StandardMaterial3D.new()
		kraft_finish.vertex_color_use_as_albedo = true
		kraft_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		kraft_finish.roughness = 1.0
	var paper := MeshInstance3D.new()
	paper.mesh = kraft_mesh
	paper.material_override = kraft_finish
	parent.add_child(paper)

func point(screen: Vector2, elevation: float) -> Vector3:
	var hit: Variant = Plane(Vector3.UP, elevation).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return hit if hit != null else Vector3.ZERO

func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = color
		finish.roughness = 0.86
		materials[color] = finish
	return materials[color]

func object(parent: Node3D, mesh: Mesh, color: Color, offset := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material(color)
	parent.add_child(instance)
	instance.position = offset
	return instance

func block(parent: Node3D, dimensions: Vector3, color: Color, offset := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return object(parent, mesh, color, offset)

func cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	return mesh

func panel(parent: Node3D, rect: Rect2, y: float, height: float, color: Color) -> MeshInstance3D:
	var depth := (point(rect.end, y) - point(rect.position, y)).z
	return block(parent, Vector3(rect.size.x * 0.01, height, depth), color, point(rect.get_center(), y))

func rebuild_box(area: Rect2) -> void:
	for child in parcel.get_children():
		parcel.remove_child(child)
		child.queue_free()
	inner_size = area.size
	var box_scene := BOX_SCENE
	if box_scene != null:
		var model := box_scene.instantiate() as Node3D
		parcel.add_child(model)
		model.scale = Vector3(area.size.x * 0.01 / 0.47, 3.8, area.size.y * 0.01 / 0.345 / 0.95)
		model.position = point(area.get_center(), 0.12)
		for flap in model.find_children("*Short*flap*", "MeshInstance3D", true, false):
			flap.position.x = signf(flap.position.x) * 0.255
			flap.scale.x *= 0.63
		return
	panel(parcel, area.grow(8), 0.04, 0.19, Color("b98b61"))
	panel(parcel, area, 0.145, 0.026, Color("d9b38a"))
	var top := Rect2(area.position - Vector2(5, 10), Vector2(area.size.x + 10, 10))
	var bottom := Rect2(Vector2(top.position.x, area.end.y), top.size)
	panel(parcel, top, 0.38, 0.57, Color("c49971"))
	panel(parcel, bottom, 0.36, 0.54, Color("b88c64"))
	for x in [area.position.x - 11, area.end.x]:
		panel(parcel, Rect2(x, area.position.y, 11, area.size.y), 0.37, 0.56, Color("ca9b71"))
	var rear := panel(parcel, Rect2(top.position - Vector2(0, 49), Vector2(top.size.x, 48)), 0.78, 0.07, Color("d4aa82"))
	rear.rotation_degrees.x = 31
	var front := panel(parcel, Rect2(bottom.position + Vector2(0, 8), Vector2(bottom.size.x, 38)), 0.55, 0.07, Color("cc9c75"))
	front.rotation_degrees.x = -12
	for side in [-1, 1]:
		var x := area.position.x - 43 if side == -1 else area.end.x + 11
		var flap := panel(parcel, Rect2(x, area.position.y + 2, 32, area.size.y - 4), 0.73, 0.065, Color("cfa279"))
		flap.rotation_degrees.z = -side * 34

func item_model(kind: String) -> Node3D:
	var pivot := Node3D.new()
	add_child(pivot)
	if ASSETS.has(kind):
		var source: PackedScene = ASSETS[kind]
		if source != null:
			var model := source.instantiate() as Node3D
			pivot.add_child(model)
			model.rotation_degrees.x = -90 if kind == "mirror" else 0
			model.rotation_degrees.y = -18 if kind == "jar" else 0
			var bounds := mesh_bounds(model, pivot)
			var size: Vector3 = bounds.size.max(Vector3.ONE * 0.001)
			var stretch: Vector3
			if Catalog.GOODS.has(kind):
				var data: Array = Catalog.GOODS[kind]
				var factor := minf(minf(float(data[2]) * 0.009 / size.x, float(data[3]) * 0.0085 / size.z), 1.38 / size.y)
				stretch = Vector3.ONE * factor
			else:
				stretch = Vector3(0.98 / size.x, minf(1.0, 0.16 / size.y), 0.98 / size.z)
			var basis := Basis.from_scale(stretch) * model.basis
			model.transform = Transform3D(basis, -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * stretch)
			pivot.set_meta("height", size.y * stretch.y)
			return pivot
	var shades := Color("e5cfa2")
	var height := 0.18
	match kind:
		"paper", "extra":
			folded_paper(pivot)
			height = 0.16
		"saucer":
			object(pivot, cylinder(0.44, 0.095), Color("eac9ae"), Vector3.UP * 0.06)
			object(pivot, cylinder(0.32, 0.03), Color("f5e1ce"), Vector3.UP * 0.117)
		"glass":
			var glass := cylinder(0.28, 0.76)
			glass.bottom_radius = 0.20
			object(pivot, glass, Color("87b6ba"), Vector3.UP * 0.40)
			object(pivot, cylinder(0.218, 0.015), Color("669496"), Vector3.UP * 0.786)
			height = 0.8
		"lamp":
			object(pivot, cylinder(0.37, 0.09), Color("b57f63"), Vector3.UP * 0.06)
			object(pivot, cylinder(0.065, 0.80), Color("ad8261"), Vector3.UP * 0.46)
			var shade := cylinder(0.30, 0.38)
			shade.bottom_radius = 0.47
			object(pivot, shade, Color("e9bf79"), Vector3.UP * 0.87)
			height = 1.06
		"frame":
			block(pivot, Vector3(1.07, 0.10, 0.79), Color("a97463"), Vector3.UP * 0.055)
			block(pivot, Vector3(0.86, 0.105, 0.59), Color("dfc3a0"), Vector3.UP * 0.065)
			block(pivot, Vector3(0.57, 0.11, 0.30), Color("73978a"), Vector3.UP * 0.073)
		"scissors":
			for sign_value in [-1, 1]:
				var blade := block(pivot, Vector3(0.065, 0.055, 0.43), Color("c8c5bd"), Vector3(sign_value * 0.09, 0.075, -0.08))
				blade.rotation_degrees.y = sign_value * 18
				var grip := TorusMesh.new()
				grip.inner_radius = 0.064
				grip.outer_radius = 0.119
				object(pivot, grip, Color("a26562"), Vector3(sign_value * 0.12, 0.087, 0.18))
		_:
			if kind in ["bubble", "mat"]:
				shades = Color("9ac3b2")
			block(pivot, Vector3(1, 0.09, 1), shades, Vector3.UP * 0.05)
			for index in [-1, 0, 1]:
				block(pivot, Vector3(0.045, 0.035, 0.86), shades.lightened(0.13), Vector3(index * 0.24, 0.10, 0))
	pivot.set_meta("height", height)
	return pivot

func mesh_bounds(root: Node3D, pivot: Node3D) -> AABB:
	var bounds := AABB()
	var has_bounds := false
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		var relative: Transform3D = pivot.global_transform.affine_inverse() * mesh.global_transform
		var local: AABB = relative * mesh.get_aabb()
		bounds = bounds.merge(local) if has_bounds else local
		has_bounds = true
	return bounds

func sync(area: Rect2, pieces: Array[Dictionary], held: Dictionary, shipment: Rect2, packing: bool) -> void:
	if inner_size != area.size:
		rebuild_box(area)
	parcel.visible = not shipment.has_area()
	while item_nodes.size() > pieces.size():
		item_nodes.pop_back().queue_free()
		item_kinds.pop_back()
	for index in range(pieces.size()):
		var piece := pieces[index]
		var kind: String = piece.kind
		if index >= item_nodes.size():
			item_nodes.append(item_model(kind))
			item_kinds.append(kind)
		elif item_kinds[index] != kind:
			item_nodes[index].queue_free()
			item_nodes[index] = item_model(kind)
			item_kinds[index] = kind
		var model := item_nodes[index]
		var rect: Rect2 = piece.rect
		var height: float = model.get_meta("height")
		model.visible = packing and (parcel.visible or not piece.inside)
		var floor_height := 0.158 if piece.inside else 0.0
		if is_same(piece, held):
			floor_height = 0.67
		var flat := kind not in Catalog.GOODS and kind != "scissors"
		if flat:
			var size := rect.size if not piece.turned else Vector2(rect.size.y, rect.size.x)
			model.scale = Vector3(size.x * 0.01, 1, size.y * 0.01)
			if piece.inside and kind in ["mat", "bubble", "tape"]:
				floor_height = 0.85 if kind != "mat" else 0.17
		var visual_pos := point(rect.get_center(), floor_height + height * 0.48)
		model.position = Vector3(visual_pos.x, floor_height, visual_pos.z)
		model.rotation.y = PI / 2 if piece.turned else 0.0
	packed_box.visible = shipment.has_area()
	if packed_box.visible:
		packed_box.position = point(shipment.get_center(), 0.56)
		packed_box.scale = Vector3(shipment.size.x / 176.0, 1, shipment.size.y / 133.0)
