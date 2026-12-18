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
