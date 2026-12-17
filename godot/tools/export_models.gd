# 把程式產生的模型存成 res://models/*.tscn
# 用法（在 godot 資料夾執行）：godot --headless --path . res://tools/export_models.tscn
# 已經存在的檔案不會被覆蓋（避免蓋掉你改過的模型）；加上 -- --force 才會全部重新產生。
extends Node

const PART_NAMES := {
	"SphereMesh": "球", "BoxMesh": "方塊", "CylinderMesh": "圓柱", "TorusMesh": "圓環",
	"PlaneMesh": "網面", "ArrayMesh": "零件",
}

func _ready() -> void:
	Models.init()
	var force = "--force" in OS.get_cmdline_user_args()
	var ids = Models.IGUANA_IDS + ["iguana_gold", "hunter_vol", "hunter_pro", "hunter_dog", "hunter_night",
		"hunter_drone", "hunter_fence", "hunter_lab", "hunter_agency", "net_viewmodel"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Models.SCENE_DIR))
	var nm_path = Models.SCENE_DIR + "net_mat.tres"
	if force or not FileAccess.file_exists(nm_path):
		var nm = Models.net_mat()
		ResourceSaver.save(nm, nm_path)
		nm.take_over_path(nm_path)
	for id in ids:
		var path = Models.SCENE_DIR + id + ".tscn"
		if FileAccess.file_exists(path) and not force:
			print("skip ", path)
			continue
		var root = Models.build(id)
		root.name = id
		_tidy(root, root)
		var ps = PackedScene.new()
		var err = ps.pack(root)
		if err == OK:
			err = ResourceSaver.save(ps, path)
		print("saved " if err == OK else "FAILED ", path, " ", err)
		root.free()
	get_tree().quit()

# 給沒有名字的零件取中文名字，並設定 owner 讓它們存進場景檔
func _tidy(n: Node, root: Node) -> void:
	var count := {}
	for c in n.get_children():
		if str(c.name).begins_with("@") or str(c.name).begins_with("MeshInstance3D") or str(c.name).begins_with("Node3D"):
			var base = "樞紐"
			if c is MeshInstance3D and c.mesh:
				base = PART_NAMES.get(c.mesh.get_class(), "零件")
				if c.mesh is CylinderMesh and c.mesh.top_radius < 0.001:
					base = "圓錐"
			elif c is SpotLight3D:
				base = "頭燈"
			count[base] = count.get(base, 0) + 1
			c.name = "%s%d" % [base, count[base]]
		c.owner = root
		_tidy(c, root)
