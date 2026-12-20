## 小工具：程式產生的 Q 版圓角形狀（沒有尖角）。
class_name FarmMesh
extends RefCounted

## 圓角盒子：把膠囊轉橫、壓扁成 size 的大小
static func rounded_box(s: Vector3) -> Mesh:
	var c := CapsuleMesh.new()
	c.radius = s.z / 2
	c.height = s.x
	c.radial_segments = 24
	c.rings = 6
	var arr := c.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		verts[i] = Vector3(v.y, v.x * s.y / s.z, v.z)
	arr[Mesh.ARRAY_VERTEX] = verts
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in normals.size():
		var n := normals[i]
		normals[i] = Vector3(n.y, n.x * s.z / s.y, n.z).normalized()
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

## 圓角方塊（四邊都圓）：用壓扁的球
static func soft_tile(w: float, h: float, d: float) -> Mesh:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 32
	sm.rings = 12
	var arr := sm.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		var v := verts[i]
		# 把球「方」一點：水平方向往外推成圓角方形
		var hx := v.x * 2.0
		var hz := v.z * 2.0
		var r := sqrt(hx * hx + hz * hz)
		if r > 0.001:
			var m := maxf(absf(hx), absf(hz))
			var k := lerpf(1.0, r / m, 0.75) if m > 0.001 else 1.0
			hx *= k
			hz *= k
		verts[i] = Vector3(hx * w / 2, maxf(v.y, -0.1) * h, hz * d / 2)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

## 算出 node 底下所有模型在 node 本地座標的外框（node 要已經在場景樹裡）
static func local_aabb(node: Node3D) -> AABB:
	var inv := node.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var b := (inv * m.global_transform) * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## 讓模型變成「實體」：加一個碰撞盒（主角走不過去）。
## shrink 讓碰撞比外觀小一點，走起來比較不會卡。
## trunk > 0 時只做一根柱子（樹幹），樹冠不擋人。
static func add_solid(node: Node3D, shrink := 0.85, trunk := 0.0) -> StaticBody3D:
	var box := local_aabb(node)
	var body := StaticBody3D.new()
	body.name = "Solid"
	var col := CollisionShape3D.new()
	if trunk > 0.0:
		var cyl := CylinderShape3D.new()
		cyl.radius = trunk / maxf(node.scale.x, 0.01)   # trunk 是世界單位的半徑
		cyl.height = maxf(box.size.y, 1.0)
		col.shape = cyl
		col.position = Vector3(box.get_center().x, box.position.y + cyl.height / 2, box.get_center().z)
	else:
		var bs := BoxShape3D.new()
		bs.size = Vector3(box.size.x * shrink, maxf(box.size.y, 0.5), box.size.z * shrink)
		col.shape = bs
		col.position = box.get_center()
	body.add_child(col)
	node.add_child(body)
	return body
