extends Node3D

# ==============================================================================
# 《真·末日军团 Real War: Not Fake》— Godot 4 + Blender 完整商业级玩法版
# 新增核心丰富玩法：
#   - 4 大生态关卡循环（晴空跨海大桥 / 赤沙峡谷公路 / 废土都市大街 / 极地冰封海港）
#   - 12 套 Blender 精雕卡通 .glb + 粗黑描边（含重装支援坦克、旋转大锯片、防爆盾兵、独眼 Boss）
#   - 10 套多层真实 DSP 音效 + 多通道 AudioStreamPlayer 池（射门上升音调、防疲劳随机枪声）
#   - 移动数学门 + 金色神秘盲盒门(?) + 爆炸油桶 + 主动必杀「✈️ 呼叫空袭轰炸 (E)」
# ==============================================================================

const ROAD_WIDTH := 11.2
const LANE_LIMIT := 4.4
const SAVE_PATH := "user://realwar_godot_save_v2.json"

const BIOMES := [
	{
		"name": "晴空跨海大桥",
		"style": "bridge",
		"sky_top": Color(0.24, 0.56, 0.90),
		"sky_hor": Color(0.56, 0.79, 0.98),
		"road_base": Color(0.50, 0.54, 0.60),
		"road_dot": Color(0.39, 0.43, 0.49),
		"boss_type": "titan",
		"boss_name": "红帽重装魔王",
	},
	{
		"name": "赤沙峡谷公路",
		"style": "desert",
		"sky_top": Color(0.84, 0.46, 0.24),
		"sky_hor": Color(0.98, 0.74, 0.48),
		"road_base": Color(0.28, 0.26, 0.28),
		"road_dot": Color(0.20, 0.19, 0.21),
		"boss_type": "eye",
		"boss_name": "深渊触手独眼怪",
	},
	{
		"name": "废土都市大街",
		"style": "city",
		"sky_top": Color(0.28, 0.40, 0.58),
		"sky_hor": Color(0.56, 0.68, 0.80),
		"road_base": Color(0.32, 0.34, 0.38),
		"road_dot": Color(0.23, 0.25, 0.29),
		"boss_type": "titan",
		"boss_name": "废都泰坦领主",
	},
	{
		"name": "极地冰封海港",
		"style": "ice",
		"sky_top": Color(0.18, 0.48, 0.78),
		"sky_hor": Color(0.68, 0.89, 1.0),
		"road_base": Color(0.62, 0.72, 0.82),
		"road_dot": Color(0.48, 0.58, 0.70),
		"boss_type": "eye",
		"boss_name": "极寒冰渊魔眼",
	},
]

@onready var world_root: Node3D = $WorldRoot
@onready var squad_root: Node3D = $SquadRoot
@onready var bullets_root: Node3D = $BulletsRoot
@onready var vfx_root: Node3D = $VfxRoot
@onready var cam: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $SunLight
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var ui_layer: CanvasLayer = $UI

var outline_shader: Shader = preload("res://shaders/ink_outline.gdshader")
var bridge_shader: Shader = preload("res://shaders/bridge_deck.gdshader")
var ocean_shader: Shader = preload("res://shaders/ocean_water.gdshader")

var outline_mat: ShaderMaterial
var flash_white_mat: StandardMaterial3D

# 12 套 Blender 精雕模型
var scn_soldier_blue: PackedScene
var scn_soldier_gold: PackedScene
var scn_enemy_red: PackedScene
var scn_enemy_heavy: PackedScene
var scn_tire_stack: PackedScene
var scn_gold_coin: PackedScene
var scn_gatling: PackedScene
var scn_boss_titan: PackedScene
var scn_boss_eye: PackedScene
var scn_tank_ally: PackedScene
var scn_saw_blade: PackedScene
var scn_barrel: PackedScene

# 10 套真实音效资源 + 多通道播放器池
var sfx_streams: Dictionary = {}
var sfx_players: Array = []
var sfx_cursor := 0
var sfx_muted := false
var last_shot_sfx_ms := 0

var save_data := {
	"coins": 200,
	"stage": 1,
	"rate_lv": 0,
	"dmg_lv": 0,
	"rev_lv": 0,
}

var state := "home"
var time_acc := 0.0
var shake := 0.0
var stage_length := 240.0
var cur_biome: Dictionary = BIOMES[0]

var squad_x := 0.0
var target_x := 0.0
var squad_z := 0.0
var dragging := false
var last_mouse_x := 0.0

var squad_count := 1
var weapon_tier := 0
var is_golden := false
var has_tank := false
var tank_node: Node3D = null
var tank_fire_cd := 0.0
var airstrike_charge := 40.0 # 满 100 可按 E 呼叫空袭

var fire_rate_mult := 1.0
var dmg_mult := 1.0
var fire_accum := 0.0
var run_coins := 0
var run_kills := 0
var combo_count := 0
var combo_timer := 0.0
var starter_boost := false
var last_won := false
var last_reward := 0

var soldiers: Array = []
var gates: Array = []
var obstacles: Array = []
var saws: Array = []
var enemies: Array = []
var coins_3d: Array = []
var bullets: Array = []
var particles: Array = []
var float_labels: Array = []
var boss_ref = null

var squad_badge: Label3D

# UI 引用
var ui_home: Control
var ui_inrun: Control
var ui_result: Control
var ui_ad: Control
var lbl_coins: Label
var lbl_stage: Label
var prog_bar: ProgressBar
var lbl_weapon: Label
var lbl_squad: Label
var lbl_combo: Label
var btn_airstrike: Button
var btn_mute: Button
var boss_bar_panel: PanelContainer
var boss_hp_bar: ProgressBar
var boss_hp_lbl: Label
var toast_lbl: Label
var toast_timer := 0.0

var btn_upg_rate: Button
var btn_upg_dmg: Button
var btn_upg_rev: Button

var ad_timer := 0.0
var ad_active := false
var ad_callback: Callable
var lbl_ad_cd: Label
var ad_bar: ProgressBar
var btn_ad_claim: Button

var capture_dir := ""
var capture_step := 0
var capture_frames := 0

var lbl_res_title: Label
var lbl_res_sub: Label
var lbl_res_stats: Label
var btn_res_ad: Button
var btn_res_next: Button

var mesh_dart: PrismMesh
var mesh_plasma: CapsuleMesh
var mesh_shell: SphereMesh
var mesh_spark: BoxMesh
var mat_dart: StandardMaterial3D
var mat_plasma: StandardMaterial3D
var mat_gold_bolt: StandardMaterial3D
var mat_tank_shell: StandardMaterial3D


func _ready() -> void:
	capture_dir = OS.get_environment("REALWAR_CAPTURE_DIR")
	load_save()
	init_shared_materials()
	init_audio_pool()
	load_blender_models()
	build_ui()
	prepare_stage()


func load_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				for k in save_data.keys():
					if parsed.has(k):
						save_data[k] = int(parsed[k])


func persist_save() -> void:
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save_data))


func init_audio_pool() -> void:
	var names = ["gun_shot", "plasma_shot", "gate_tick", "gate_good", "gate_bad", "explosion", "coin", "weapon_unlock", "win", "airstrike"]
	for nm in names:
		var path = "res://assets/audio/%s.wav" % nm
		if ResourceLoader.exists(path):
			sfx_streams[nm] = load(path)
	for i in range(10):
		var p = AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)


func play_sfx(key: String, pitch := 1.0, vol_db := -6.0) -> void:
	if sfx_muted or not sfx_streams.has(key):
		return
	var p: AudioStreamPlayer = sfx_players[sfx_cursor]
	sfx_cursor = (sfx_cursor + 1) % sfx_players.size()
	p.stream = sfx_streams[key]
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.volume_db = vol_db
	p.play()


func init_shared_materials() -> void:
	outline_mat = ShaderMaterial.new()
	outline_mat.shader = outline_shader
	outline_mat.set_shader_parameter("outline_width", 0.032)

	flash_white_mat = StandardMaterial3D.new()
	flash_white_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_white_mat.albedo_color = Color(1, 1, 1)

	mesh_dart = PrismMesh.new()
	mesh_dart.size = Vector3(0.18, 0.85, 0.18)
	mesh_plasma = CapsuleMesh.new()
	mesh_plasma.radius = 0.12
	mesh_plasma.height = 1.25
	mesh_shell = SphereMesh.new()
	mesh_shell.radius = 0.34
	mesh_shell.height = 0.68
	mesh_spark = BoxMesh.new()
	mesh_spark.size = Vector3(0.24, 0.24, 0.24)

	mat_dart = _unshaded_emissive(Color(0.95, 0.98, 1.0), Color(0.8, 0.92, 1.0), 1.4)
	mat_plasma = _unshaded_emissive(Color(0.86, 0.45, 1.0), Color(0.75, 0.25, 1.0), 2.5)
	mat_gold_bolt = _unshaded_emissive(Color(1.0, 0.92, 0.45), Color(1.0, 0.80, 0.18), 2.5)
	mat_tank_shell = _unshaded_emissive(Color(1.0, 0.42, 0.12), Color(1.0, 0.35, 0.08), 3.0)


func _unshaded_emissive(albedo: Color, emit: Color, energy: float) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = energy
	return m


func load_blender_models() -> void:
	scn_soldier_blue = load("res://assets/models/soldier_blue.glb")
	scn_soldier_gold = load("res://assets/models/soldier_gold.glb")
	scn_enemy_red = load("res://assets/models/enemy_red.glb")
	scn_enemy_heavy = load("res://assets/models/enemy_heavy.glb")
	scn_tire_stack = load("res://assets/models/tire_stack.glb")
	scn_gold_coin = load("res://assets/models/gold_coin.glb")
	scn_gatling = load("res://assets/models/weapon_gatling.glb")
	scn_boss_titan = load("res://assets/models/boss_titan.glb")
	scn_boss_eye = load("res://assets/models/boss_eye.glb")
	scn_tank_ally = load("res://assets/models/tank_ally.glb")
	scn_saw_blade = load("res://assets/models/saw_blade.glb")
	scn_barrel = load("res://assets/models/explosive_barrel.glb")


func apply_toon_and_outline(root: Node) -> Array:
	var records: Array = []
	_apply_toon_recursive(root, records)
	return records


func _apply_toon_recursive(node: Node, records: Array) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh: Mesh = mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var src_mat = mi.get_active_material(s)
				var mat: StandardMaterial3D = src_mat.duplicate() if (src_mat is StandardMaterial3D) else StandardMaterial3D.new()
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
				mat.next_pass = outline_mat
				mi.set_surface_override_material(s, mat)
				records.append({"mesh": mi, "surf": s, "orig": mat})
	for child in node.get_children():
		_apply_toon_recursive(child, records)


func _style_box(bg: Color, border: Color, radius := 12, bw := 2) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


func build_ui() -> void:
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# 顶部栏
	var top_bar = HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 16
	top_bar.offset_right = -16
	top_bar.offset_top = 12
	top_bar.offset_bottom = 62
	top_bar.add_theme_constant_override("separation", 12)
	root.add_child(top_bar)

	var stage_pill = PanelContainer.new()
	stage_pill.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.22, 0.45, 0.9), Color(0.45, 0.82, 1.0), 18))
	lbl_stage = Label.new()
	lbl_stage.add_theme_font_size_override("font_size", 17)
	stage_pill.add_child(lbl_stage)
	top_bar.add_child(stage_pill)

	var prog_box = VBoxContainer.new()
	prog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prog_bar = ProgressBar.new()
	prog_bar.custom_minimum_size = Vector2(0, 22)
	prog_bar.add_theme_stylebox_override("background", _style_box(Color(0.06, 0.14, 0.28, 0.85), Color(0.95, 0.98, 1.0), 10, 2))
	prog_bar.add_theme_stylebox_override("fill", _style_box(Color(0.14, 0.68, 1.0), Color(0.6, 0.95, 1.0), 8, 0))
	prog_box.add_child(prog_bar)
	top_bar.add_child(prog_box)

	var coin_pill = PanelContainer.new()
	coin_pill.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.16, 0.34, 0.92), Color(1.0, 0.82, 0.18), 20, 3))
	lbl_coins = Label.new()
	lbl_coins.add_theme_font_size_override("font_size", 21)
	lbl_coins.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
	coin_pill.add_child(lbl_coins)
	top_bar.add_child(coin_pill)

	btn_mute = Button.new()
	btn_mute.text = "🔊"
	btn_mute.custom_minimum_size = Vector2(46, 46)
	btn_mute.add_theme_font_size_override("font_size", 18)
	btn_mute.add_theme_stylebox_override("normal", _style_box(Color(0.08, 0.16, 0.34, 0.88), Color(0.45, 0.82, 1.0), 23, 2))
	btn_mute.pressed.connect(func():
		sfx_muted = not sfx_muted
		btn_mute.text = "🔇" if sfx_muted else "🔊"
	)
	top_bar.add_child(btn_mute)

	# 局内状态栏 + 主动空袭按钮
	ui_inrun = Control.new()
	ui_inrun.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_inrun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_inrun.visible = false
	root.add_child(ui_inrun)

	var chip_row = HBoxContainer.new()
	chip_row.offset_left = 16
	chip_row.offset_top = 72
	chip_row.add_theme_constant_override("separation", 10)
	ui_inrun.add_child(chip_row)

	var wp_p = PanelContainer.new()
	wp_p.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.16, 0.3, 0.84), Color(0.35, 0.85, 1.0), 14))
	lbl_weapon = Label.new()
	lbl_weapon.add_theme_font_size_override("font_size", 15)
	wp_p.add_child(lbl_weapon)
	chip_row.add_child(wp_p)

	var sq_p = PanelContainer.new()
	sq_p.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.28, 0.22, 0.84), Color(0.32, 0.98, 0.65), 14))
	lbl_squad = Label.new()
	lbl_squad.add_theme_font_size_override("font_size", 15)
	sq_p.add_child(lbl_squad)
	chip_row.add_child(sq_p)

	lbl_combo = Label.new()
	lbl_combo.offset_left = 18
	lbl_combo.offset_top = 120
	lbl_combo.add_theme_font_size_override("font_size", 28)
	lbl_combo.add_theme_color_override("font_color", Color(1.0, 0.85, 0.15))
	lbl_combo.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	lbl_combo.add_theme_constant_override("outline_size", 7)
	lbl_combo.visible = false
	ui_inrun.add_child(lbl_combo)

	# 右下角：主动空袭大招按钮（按 E 或点击触发，能量不足看广告秒放！）
	btn_airstrike = Button.new()
	btn_airstrike.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_airstrike.offset_left = -220
	btn_airstrike.offset_right = -20
	btn_airstrike.offset_top = -88
	btn_airstrike.offset_bottom = -20
	btn_airstrike.add_theme_font_size_override("font_size", 17)
	btn_airstrike.add_theme_stylebox_override("normal", _style_box(Color(0.86, 0.22, 0.16, 0.95), Color(1.0, 0.86, 0.35), 16, 3))
	btn_airstrike.pressed.connect(try_airstrike)
	ui_inrun.add_child(btn_airstrike)

	# Boss 血条
	boss_bar_panel = PanelContainer.new()
	boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar_panel.offset_left = -230
	boss_bar_panel.offset_right = 230
	boss_bar_panel.offset_top = 74
	boss_bar_panel.offset_bottom = 140
	boss_bar_panel.add_theme_stylebox_override("panel", _style_box(Color(0.24, 0.05, 0.08, 0.92), Color(1.0, 0.28, 0.32), 12, 3))
	boss_bar_panel.visible = false
	var bv = VBoxContainer.new()
	boss_hp_lbl = Label.new()
	boss_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_hp_lbl.add_theme_font_size_override("font_size", 16)
	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.custom_minimum_size = Vector2(0, 18)
	boss_hp_bar.show_percentage = false
	boss_hp_bar.add_theme_stylebox_override("fill", _style_box(Color(0.95, 0.2, 0.24), Color(1, 0.6, 0.3), 6, 0))
	bv.add_child(boss_hp_lbl)
	bv.add_child(boss_hp_bar)
	boss_bar_panel.add_child(bv)
	root.add_child(boss_bar_panel)

	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.offset_left = -300
	toast_lbl.offset_right = 300
	toast_lbl.offset_top = 150
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 28)
	toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.25))
	toast_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	toast_lbl.add_theme_constant_override("outline_size", 8)
	toast_lbl.visible = false
	root.add_child(toast_lbl)

	# 开局大厅
	ui_home = Control.new()
	ui_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui_home)

	var title_box = VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title_box.offset_left = -300
	title_box.offset_right = 300
	title_box.offset_top = 78
	var title_lbl = Label.new()
	title_lbl.text = "真·末日军团"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 54)
	title_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.25, 0.58))
	title_lbl.add_theme_constant_override("outline_size", 12)
	var sub_lbl = Label.new()
	sub_lbl.text = "4大生态 · 装甲坦克 · 旋转锯片 · 呼叫空袭 · 真实音效"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 16)
	sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	sub_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	sub_lbl.add_theme_constant_override("outline_size", 5)
	title_box.add_child(title_lbl)
	title_box.add_child(sub_lbl)
	ui_home.add_child(title_box)

	var bottom_box = VBoxContainer.new()
	bottom_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_box.offset_left = -310
	bottom_box.offset_right = 310
	bottom_box.offset_top = -232
	bottom_box.offset_bottom = -16
	bottom_box.add_theme_constant_override("separation", 10)
	ui_home.add_child(bottom_box)

	var cta_row = HBoxContainer.new()
	cta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cta_row.add_theme_constant_override("separation", 14)

	var btn_play = Button.new()
	btn_play.text = "▶ 点击 / 空格 立即出击"
	btn_play.custom_minimum_size = Vector2(270, 52)
	btn_play.add_theme_font_size_override("font_size", 21)
	btn_play.add_theme_stylebox_override("normal", _style_box(Color(0.1, 0.56, 0.96), Color(1, 1, 1), 26, 3))
	btn_play.pressed.connect(start_run)
	cta_row.add_child(btn_play)

	var btn_ad_gold = Button.new()
	btn_ad_gold.text = "🎬 看广告领坦克 + 黄金战士"
	btn_ad_gold.custom_minimum_size = Vector2(280, 52)
	btn_ad_gold.add_theme_font_size_override("font_size", 17)
	btn_ad_gold.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.72, 0.38), Color(0.85, 1.0, 0.88), 26, 3))
	btn_ad_gold.pressed.connect(_on_ad_starter_pressed)
	cta_row.add_child(btn_ad_gold)
	bottom_box.add_child(cta_row)

	var upg_row = HBoxContainer.new()
	upg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	upg_row.add_theme_constant_override("separation", 12)
	btn_upg_rate = _make_upg_button("⚡ 射速", Color(0.12, 0.62, 0.36), func(): buy_upgrade("rate_lv"))
	btn_upg_dmg = _make_upg_button("💥 伤害", Color(0.14, 0.44, 0.84), func(): buy_upgrade("dmg_lv"))
	btn_upg_rev = _make_upg_button("🪙 收益", Color(0.82, 0.56, 0.10), func(): buy_upgrade("rev_lv"))
	upg_row.add_child(btn_upg_rate)
	upg_row.add_child(btn_upg_dmg)
	upg_row.add_child(btn_upg_rev)
	bottom_box.add_child(upg_row)

	# 结算弹窗
	ui_result = _make_modal_overlay(root)
	var r_card = PanelContainer.new()
	r_card.custom_minimum_size = Vector2(420, 300)
	r_card.add_theme_stylebox_override("panel", _style_box(Color(0.1, 0.16, 0.28, 0.96), Color(0.45, 0.82, 1.0), 18, 3))
	var rv = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 12)
	lbl_res_title = Label.new()
	lbl_res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_res_title.add_theme_font_size_override("font_size", 32)
	lbl_res_sub = Label.new()
	lbl_res_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_res_sub.add_theme_font_size_override("font_size", 16)
	lbl_res_stats = Label.new()
	lbl_res_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_res_stats.add_theme_font_size_override("font_size", 18)
	lbl_res_stats.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	btn_res_ad = Button.new()
	btn_res_ad.custom_minimum_size = Vector2(0, 48)
	btn_res_ad.add_theme_font_size_override("font_size", 18)
	btn_res_ad.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.72, 0.38), Color(1, 1, 1), 12, 2))
	btn_res_ad.pressed.connect(_on_res_ad_pressed)
	btn_res_next = Button.new()
	btn_res_next.custom_minimum_size = Vector2(0, 48)
	btn_res_next.add_theme_font_size_override("font_size", 18)
	btn_res_next.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.52, 0.92), Color(1, 1, 1), 12, 2))
	btn_res_next.pressed.connect(_on_res_next_pressed)
	rv.add_child(lbl_res_title)
	rv.add_child(lbl_res_sub)
	rv.add_child(lbl_res_stats)
	rv.add_child(btn_res_ad)
	rv.add_child(btn_res_next)
	r_card.add_child(rv)
	ui_result.get_child(0).add_child(r_card)

	# 激励广告弹窗
	ui_ad = _make_modal_overlay(root)
	var a_card = PanelContainer.new()
	a_card.custom_minimum_size = Vector2(380, 240)
	a_card.add_theme_stylebox_override("panel", _style_box(Color(0.1, 0.16, 0.28, 0.96), Color(1.0, 0.78, 0.2), 18, 3))
	var av = VBoxContainer.new()
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	av.add_theme_constant_override("separation", 12)
	var ad_t = Label.new()
	ad_t.text = "🎬 激励广告支援（演示）"
	ad_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad_t.add_theme_font_size_override("font_size", 22)
	lbl_ad_cd = Label.new()
	lbl_ad_cd.text = "3"
	lbl_ad_cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_ad_cd.add_theme_font_size_override("font_size", 44)
	lbl_ad_cd.add_theme_color_override("font_color", Color(0.35, 0.96, 0.68))
	ad_bar = ProgressBar.new()
	ad_bar.custom_minimum_size = Vector2(0, 14)
	ad_bar.show_percentage = false
	btn_ad_claim = Button.new()
	btn_ad_claim.text = "立即领取并继续"
	btn_ad_claim.custom_minimum_size = Vector2(0, 46)
	btn_ad_claim.add_theme_font_size_override("font_size", 18)
	btn_ad_claim.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.72, 0.38), Color(1, 1, 1), 12, 2))
	btn_ad_claim.pressed.connect(_on_ad_claim_pressed)
	av.add_child(ad_t)
	av.add_child(lbl_ad_cd)
	av.add_child(ad_bar)
	av.add_child(btn_ad_claim)
	a_card.add_child(av)
	ui_ad.get_child(0).add_child(a_card)

	update_home_ui()


func _make_modal_overlay(parent: Control) -> Control:
	var bg = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.06, 0.12, 0.78)
	bg.visible = false
	var cc = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(cc)
	parent.add_child(bg)
	return bg


func _make_upg_button(title: String, col: Color, cb: Callable) -> Button:
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(188, 92)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_stylebox_override("normal", _style_box(col, Color(1, 1, 1, 0.9), 14, 2))
	btn.add_theme_stylebox_override("hover", _style_box(col.lightened(0.15), Color(1, 1, 1), 14, 2))
	btn.add_theme_stylebox_override("disabled", _style_box(Color(0.22, 0.25, 0.3, 0.7), Color(0.5, 0.5, 0.5), 14, 2))
	btn.text = title
	btn.pressed.connect(cb)
	return btn


func get_upg_cost(key: String) -> int:
	return int(round(50.0 * pow(1.42, save_data[key])))


func buy_upgrade(key: String) -> void:
	var cost = get_upg_cost(key)
	if save_data["coins"] < cost:
		return
	save_data["coins"] -= cost
	save_data[key] += 1
	persist_save()
	play_sfx("gate_good")
	update_home_ui()
	prepare_stage()


func update_home_ui() -> void:
	lbl_coins.text = "🪙 %d" % (save_data["coins"] + run_coins)
	lbl_stage.text = "第 %d 关 · %s" % [save_data["stage"], cur_biome["name"]]
	var r_cost = get_upg_cost("rate_lv")
	var d_cost = get_upg_cost("dmg_lv")
	var v_cost = get_upg_cost("rev_lv")
	btn_upg_rate.text = "⚡ 射速 Lv.%d\n🪙 %d" % [save_data["rate_lv"] + 1, r_cost]
	btn_upg_rate.disabled = save_data["coins"] < r_cost
	btn_upg_dmg.text = "💥 伤害 Lv.%d\n🪙 %d" % [save_data["dmg_lv"] + 1, d_cost]
	btn_upg_dmg.disabled = save_data["coins"] < d_cost
	btn_upg_rev.text = "🪙 收益 x%.1f\n🪙 %d" % [1.0 + save_data["rev_lv"] * 0.25, v_cost]
	btn_upg_rev.disabled = save_data["coins"] < v_cost


# ==============================================================================
# 构建 4 大生态关卡场景 + 丰富动态机关/油桶/坦克箱/大锯片/神秘盲盒门/双 Boss
# ==============================================================================
func clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func apply_biome_sky() -> void:
	var env = world_env.environment
	if env and env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var sm: ProceduralSkyMaterial = env.sky.sky_material
		sm.sky_top_color = cur_biome["sky_top"]
		sm.sky_horizon_color = cur_biome["sky_hor"]
		env.fog_light_color = cur_biome["sky_hor"]


func prepare_stage() -> void:
	clear_children(world_root)
	clear_children(squad_root)
	clear_children(bullets_root)
	clear_children(vfx_root)
	soldiers.clear()
	gates.clear()
	obstacles.clear()
	saws.clear()
	enemies.clear()
	coins_3d.clear()
	bullets.clear()
	particles.clear()
	float_labels.clear()
	boss_ref = null
	tank_node = null

	cur_biome = BIOMES[(save_data["stage"] - 1) % BIOMES.size()]
	apply_biome_sky()

	stage_length = 235.0 + minf(120.0, (save_data["stage"] - 1) * 20.0)
	var diff = 1.0 + (save_data["stage"] - 1) * 0.32

	# 1. 跑道主路面
	var deck = MeshInstance3D.new()
	var deck_mesh = PlaneMesh.new()
	deck_mesh.size = Vector2(ROAD_WIDTH, stage_length + 65.0)
	deck.mesh = deck_mesh
	var deck_mat = ShaderMaterial.new()
	deck_mat.shader = bridge_shader
	deck_mat.set_shader_parameter("road_width", ROAD_WIDTH)
	deck_mat.set_shader_parameter("road_length", stage_length + 65.0)
	deck_mat.set_shader_parameter("base_color", Vector3(cur_biome["road_base"].r, cur_biome["road_base"].g, cur_biome["road_base"].b))
	deck_mat.set_shader_parameter("dot_color", Vector3(cur_biome["road_dot"].r, cur_biome["road_dot"].g, cur_biome["road_dot"].b))
	deck.material_override = deck_mat
	deck.position = Vector3(0, 0, -stage_length * 0.5 + 12.0)
	world_root.add_child(deck)

	# 2. 路缘 + 生态专属场景建筑（跨海大桥塔 / 沙漠赤红峡谷 / 废土高楼 / 极地冰峰）
	build_biome_scenery()

	# 3. 丰富关卡流程编排（开门双选 -> 敌潮+爆炸油桶+轮胎 -> 移动门/神秘门 -> 大锯片+重装盾兵+坦克箱 -> 关底 Boss）
	spawn_math_gate(-2.6, -24.0, "add", -5, false)
	spawn_math_gate(2.6, -24.0, "add", 5, false)

	var z := -46.0
	var step := 1
	var next_tier := 1
	var tank_box_spawned := false
	while z > -stage_length + 34.0:
		var pattern = step % 4
		if pattern == 1:
			# 猩红敌军 + 紫色重装防爆盾兵 + 红黄爆炸油桶 + 巨型越野轮胎堆
			var side = -1.8 if (step % 2 == 1) else 1.8
			var count = mini(14, 6 + step + save_data["stage"])
			for i in range(count):
				var ex = clamp(side + randf_range(-2.3, 2.3), -LANE_LIMIT, LANE_LIMIT)
				var ez = z + randf_range(-4.0, 4.0)
				var is_heavy = (i == 0 and step >= 2)
				spawn_enemy(ex, ez, int(round((115.0 if is_heavy else 30.0) * diff)), false, is_heavy)
			spawn_barrel_obstacle(side * 0.85, z + 4.8, int(round(26.0 * diff)))
			spawn_tire_obstacle(-side * 1.15, z - 1.0, int(round((150.0 + step * 50.0) * diff)))
		elif pattern == 2:
			# 红蓝数学门（中后段加入左右移动门！）
			var moving = step >= 4
			var good_types = ["add", "mul", "rate", "dmg"]
			var gt = good_types[randi() % good_types.size()]
			var gv = 2 if gt == "mul" else (randi_range(6, 14) if gt == "add" else randi_range(20, 35))
			var bv = -randi_range(6, 14)
			if randf() < 0.5:
				spawn_math_gate(-2.6, z, "add", bv, moving)
				spawn_math_gate(2.6, z, gt, gv, moving)
			else:
				spawn_math_gate(-2.6, z, gt, gv, moving)
				spawn_math_gate(2.6, z, "add", bv, moving)
		elif pattern == 3:
			# 旋转金属大锯片机关 + 玻璃武器箱 / 重装坦克召唤箱
			spawn_saw_trap(z + 3.5, 3.2 if (step % 2 == 1) else -3.2)
			if not tank_box_spawned and step >= 3:
				spawn_weapon_box(2.0, z - 4.0, 99, int(round(160.0 * diff))) # 99 = 召唤重装装甲坦克
				tank_box_spawned = true
			elif next_tier <= 2:
				spawn_weapon_box(-2.0, z - 4.0, next_tier, int(round((120.0 + next_tier * 85.0) * diff)))
				next_tier += 1
			else:
				spawn_tire_obstacle(0.0, z - 4.5, int(round((220.0 + step * 45.0) * diff)))
		else:
			# 金色神秘盲盒门 (?) + 强力猩红+重装护卫波
			spawn_math_gate(-2.6, z, "mystery", 1, false)
			spawn_math_gate(2.6, z, "add", randi_range(5, 11), false)
			for i in range(6):
				spawn_enemy(randf_range(-3.6, 3.6), z - 9.0 + randf_range(-2.5, 2.5), int(round(36.0 * diff)), false, i == 0)

		z -= 25.0
		step += 1

	# 4. 关底双形态轮换 Boss（红帽重装魔王 / 巨型独眼触手怪）
	spawn_enemy(0.0, -stage_length, int(round(1900.0 * diff)), true, false)

	# 5. 初始化小队状态
	squad_x = 0.0
	target_x = 0.0
	squad_z = 0.0
	weapon_tier = 2 if starter_boost else 0
	is_golden = starter_boost
	has_tank = starter_boost
	airstrike_charge = 50.0
	fire_rate_mult = 1.0 + save_data["rate_lv"] * 0.14
	dmg_mult = 1.0 + save_data["dmg_lv"] * 0.18
	squad_count = 1 + (6 if starter_boost else 0)
	run_coins = 0
	run_kills = 0
	combo_count = 0
	combo_timer = 0.0

	squad_badge = Label3D.new()
	squad_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	squad_badge.font_size = 96
	squad_badge.outline_size = 24
	squad_badge.modulate = Color(1, 1, 1)
	squad_badge.outline_modulate = Color(0.05, 0.16, 0.42)
	squad_badge.no_depth_test = true
	squad_root.add_child(squad_badge)

	if has_tank:
		attach_ally_tank()

	sync_soldiers()
	update_inrun_hud()
	update_home_ui()
	prog_bar.value = 0.0
	boss_bar_panel.visible = false


func build_biome_scenery() -> void:
	var curb_mat = StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.86, 0.88, 0.91)
	curb_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	curb_mat.next_pass = outline_mat

	for side in [-1.0, 1.0]:
		var curb = MeshInstance3D.new()
		var cb = BoxMesh.new()
		cb.size = Vector3(0.65, 0.55, stage_length + 65.0)
		curb.mesh = cb
		curb.material_override = curb_mat
		curb.position = Vector3(side * (ROAD_WIDTH * 0.5 + 0.3), 0.25, -stage_length * 0.5 + 12.0)
		world_root.add_child(curb)

	var style: String = cur_biome["style"]
	if style == "bridge" or style == "ice":
		var sea = MeshInstance3D.new()
		var sm = PlaneMesh.new()
		sm.size = Vector2(1800.0, 1800.0)
		sea.mesh = sm
		var sea_mat = ShaderMaterial.new()
		sea_mat.shader = ocean_shader
		sea.material_override = sea_mat
		sea.position = Vector3(0, -4.5, -stage_length * 0.5)
		world_root.add_child(sea)

		var tower_mat = StandardMaterial3D.new()
		tower_mat.albedo_color = Color(0.86, 0.94, 1.0) if style == "ice" else Color(0.92, 0.94, 0.97)
		tower_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		var z_t := -38.0
		while z_t > -stage_length:
			for side in [-1.0, 1.0]:
				var leg = MeshInstance3D.new()
				var lm = BoxMesh.new()
				lm.size = Vector3(1.1, 20.0, 1.2)
				leg.mesh = lm
				leg.material_override = tower_mat
				leg.position = Vector3(side * (ROAD_WIDTH * 0.5 + 1.25), 9.0, z_t)
				world_root.add_child(leg)
			var cross = MeshInstance3D.new()
			var cm = BoxMesh.new()
			cm.size = Vector3(ROAD_WIDTH + 3.6, 1.2, 1.1)
			cross.mesh = cm
			cross.material_override = tower_mat
			cross.position = Vector3(0, 18.2, z_t)
			world_root.add_child(cross)
			z_t -= 72.0
	else:
		# 沙漠峡谷 / 废土都市地面与两侧大型低多边形景物
		var ground = MeshInstance3D.new()
		var gm = PlaneMesh.new()
		gm.size = Vector2(1800.0, 1800.0)
		ground.mesh = gm
		var gmat = StandardMaterial3D.new()
		gmat.albedo_color = Color(0.85, 0.62, 0.36) if style == "desert" else Color(0.28, 0.31, 0.36)
		gmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		ground.material_override = gmat
		ground.position = Vector3(0, -0.4, -stage_length * 0.5)
		world_root.add_child(ground)

		var prop_mat = StandardMaterial3D.new()
		prop_mat.albedo_color = Color(0.76, 0.38, 0.22) if style == "desert" else Color(0.36, 0.42, 0.50)
		prop_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		prop_mat.next_pass = outline_mat
		var zp := -15.0
		while zp > -stage_length - 40.0:
			for side in [-1.0, 1.0]:
				var b = MeshInstance3D.new()
				var bm = BoxMesh.new()
				var h = randf_range(12.0, 32.0)
				bm.size = Vector3(randf_range(6.0, 11.0), h, randf_range(6.0, 11.0))
				b.mesh = bm
				b.material_override = prop_mat
				b.position = Vector3(side * randf_range(13.0, 22.0), h * 0.5 - 0.5, zp)
				world_root.add_child(b)
			zp -= 20.0


func attach_ally_tank() -> void:
	if tank_node and is_instance_valid(tank_node):
		return
	has_tank = true
	tank_node = scn_tank_ally.instantiate()
	squad_root.add_child(tank_node)
	apply_toon_and_outline(tank_node)
	update_inrun_hud()


func spawn_math_gate(gx: float, gz: float, gtype: String, val: int, moving := false) -> void:
	var node = Node3D.new()
	node.position = Vector3(gx, 0, gz)
	world_root.add_child(node)

	var gw := 4.7
	var pillar_mat = StandardMaterial3D.new()
	pillar_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	pillar_mat.next_pass = outline_mat

	var pane_mat = StandardMaterial3D.new()
	pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for sx in [-gw * 0.5, gw * 0.5]:
		var post = MeshInstance3D.new()
		var pm = CylinderMesh.new()
		pm.top_radius = 0.22
		pm.bottom_radius = 0.25
		pm.height = 3.2
		post.mesh = pm
		post.material_override = pillar_mat
		post.position = Vector3(sx, 1.6, 0)
		node.add_child(post)

	var pane = MeshInstance3D.new()
	var qm = QuadMesh.new()
	qm.size = Vector2(gw - 0.2, 2.95)
	pane.mesh = qm
	pane.material_override = pane_mat
	pane.position = Vector3(0, 1.62, 0)
	node.add_child(pane)

	var lbl = Label3D.new()
	lbl.position = Vector3(0, 1.78, 0.12)
	lbl.font_size = 152
	lbl.outline_size = 44
	lbl.modulate = Color(1, 1, 1)
	lbl.outline_modulate = Color(0.02, 0.02, 0.04)
	node.add_child(lbl)

	var gate = {
		"node": node, "x": gx, "base_x": gx, "z": gz, "w": gw,
		"type": gtype, "val": val, "moving": moving, "phase": randf() * TAU,
		"pillar_mat": pillar_mat, "pane_mat": pane_mat, "lbl": lbl,
		"used": false, "shot_acc": 0, "bounce": 1.0,
	}
	refresh_gate_visual(gate)
	gates.append(gate)


func refresh_gate_visual(g: Dictionary) -> void:
	if g["type"] == "mystery":
		g["pillar_mat"].albedo_color = Color(1.0, 0.76, 0.12)
		g["pane_mat"].albedo_color = Color(1.0, 0.78, 0.14, 0.58)
		g["lbl"].text = "?\n神秘盲盒"
		return
	var good: bool = (g["val"] >= 2) if g["type"] == "mul" else (g["val"] >= 0)
	if good:
		g["pillar_mat"].albedo_color = Color(0.08, 0.64, 0.92)
		g["pane_mat"].albedo_color = Color(0.06, 0.62, 0.95, 0.56)
	else:
		g["pillar_mat"].albedo_color = Color(0.88, 0.12, 0.18)
		g["pane_mat"].albedo_color = Color(0.92, 0.10, 0.18, 0.58)

	var v: int = g["val"]
	match g["type"]:
		"mul": g["lbl"].text = "×%d" % v
		"rate": g["lbl"].text = "射速\n+%d%%" % v if v >= 0 else "射速\n%d%%" % v
		"dmg": g["lbl"].text = "伤害\n+%d%%" % v if v >= 0 else "伤害\n%d%%" % v
		_: g["lbl"].text = "+%d" % v if v >= 0 else "%d" % v


func spawn_tire_obstacle(ox: float, oz: float, hp: int) -> void:
	var inst = scn_tire_stack.instantiate()
	inst.position = Vector3(ox, 0, oz)
	world_root.add_child(inst)
	var mats = apply_toon_and_outline(inst)
	var lbl = _make_hp_label(str(hp), Color(1.0, 0.68, 0.14), 2.35)
	inst.add_child(lbl)
	obstacles.append({"kind": "tire", "node": inst, "x": ox, "z": oz, "hp": hp, "lbl": lbl, "mats": mats, "flash": 0.0, "broken": false})


func spawn_barrel_obstacle(ox: float, oz: float, hp: int) -> void:
	var inst = scn_barrel.instantiate()
	inst.position = Vector3(ox, 0, oz)
	world_root.add_child(inst)
	var mats = apply_toon_and_outline(inst)
	var lbl = _make_hp_label("💥%d" % hp, Color(1.0, 0.32, 0.22), 2.15)
	inst.add_child(lbl)
	obstacles.append({"kind": "barrel", "node": inst, "x": ox, "z": oz, "hp": hp, "lbl": lbl, "mats": mats, "flash": 0.0, "broken": false})


func spawn_weapon_box(ox: float, oz: float, tier: int, hp: int) -> void:
	var holder = Node3D.new()
	holder.position = Vector3(ox, 0, oz)
	world_root.add_child(holder)

	var glass = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(2.3, 2.0, 2.0)
	glass.mesh = bm
	var gm = StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.24, 0.85, 1.0, 0.34) if tier != 99 else Color(1.0, 0.78, 0.18, 0.38)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.material_override = gm
	glass.position = Vector3(0, 1.05, 0)
	holder.add_child(glass)

	var preview = (scn_tank_ally if tier == 99 else scn_gatling).instantiate()
	preview.scale = Vector3.ONE * (0.62 if tier == 99 else 1.0)
	preview.position = Vector3(0, 0.45, 0)
	holder.add_child(preview)
	var mats = apply_toon_and_outline(preview)

	var tag = "重装坦克" if tier == 99 else ("紫电步枪" if tier == 1 else "黄金觉醒")
	var col = Color(1.0, 0.88, 0.22) if tier >= 2 else Color(0.45, 0.96, 1.0)
	var lbl = _make_hp_label("%s\n%d" % [tag, hp], col, 2.6)
	holder.add_child(lbl)
	obstacles.append({"kind": "weapon", "tier": tier, "node": holder, "gun": preview, "x": ox, "z": oz, "hp": hp, "lbl": lbl, "mats": mats, "flash": 0.0, "broken": false})


func spawn_saw_trap(sz: float, speed_x: float) -> void:
	var inst = scn_saw_blade.instantiate()
	inst.position = Vector3(0, 0, sz)
	world_root.add_child(inst)
	apply_toon_and_outline(inst)
	saws.append({"node": inst, "x": 0.0, "z": sz, "vx": speed_x, "hit_cd": 0.0})


func _make_hp_label(txt: String, col: Color, y_off: float) -> Label3D:
	var lbl = Label3D.new()
	lbl.position = Vector3(0, y_off, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 98
	lbl.outline_size = 28
	lbl.modulate = col
	lbl.outline_modulate = Color(0.04, 0.04, 0.06)
	lbl.text = txt
	return lbl


func spawn_enemy(ex: float, ez: float, hp: int, is_boss: bool, is_heavy: bool) -> void:
	var scn: PackedScene
	if is_boss:
		scn = scn_boss_eye if cur_biome["boss_type"] == "eye" else scn_boss_titan
	else:
		scn = scn_enemy_heavy if is_heavy else scn_enemy_red
	var inst = scn.instantiate()
	inst.position = Vector3(ex, 0, ez)
	world_root.add_child(inst)
	var mats = apply_toon_and_outline(inst)

	var e = {
		"node": inst, "x": ex, "z": ez, "hp": hp, "max_hp": hp,
		"speed": 2.4 if is_boss else (3.1 if is_heavy else 4.3),
		"is_boss": is_boss, "is_heavy": is_heavy,
		"mats": mats, "flash": 0.0, "phase": randf() * TAU,
	}
	enemies.append(e)
	if is_boss:
		boss_ref = e


func spawn_float_3d(pos: Vector3, txt: String, col: Color) -> void:
	var lbl = Label3D.new()
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 76
	lbl.outline_size = 20
	lbl.modulate = col
	lbl.outline_modulate = Color(0.02, 0.02, 0.04)
	lbl.no_depth_test = true
	lbl.text = txt
	vfx_root.add_child(lbl)
	float_labels.append({"node": lbl, "life": 0.75})


func sync_soldiers(rebuild_all := false) -> void:
	if rebuild_all:
		for s in soldiers:
			s["node"].queue_free()
		soldiers.clear()

	var target_vis = mini(34, maxi(0, squad_count))
	while soldiers.size() < target_vis:
		var inst = (scn_soldier_gold if is_golden else scn_soldier_blue).instantiate()
		squad_root.add_child(inst)
		apply_toon_and_outline(inst)
		soldiers.append({"node": inst, "phase": randf() * TAU})
	while soldiers.size() > target_vis:
		var s = soldiers.pop_back()
		s["node"].queue_free()

	squad_badge.text = str(squad_count)
	squad_badge.visible = squad_count > 0
	lbl_squad.text = "👥 兵力: %d%s" % [squad_count, " + 🚜坦克" if has_tank else ""]


func update_inrun_hud() -> void:
	lbl_coins.text = "🪙 %d" % (save_data["coins"] + run_coins)
	lbl_squad.text = "👥 兵力: %d%s" % [squad_count, " + 🚜坦克" if has_tank else ""]
	lbl_weapon.text = "🔫 银白尖刺" if weapon_tier == 0 else ("⚡ 紫电等离子" if weapon_tier == 1 else "👑 黄金加特林")

	if airstrike_charge >= 100.0:
		btn_airstrike.text = "✈️ 呼叫空袭轰炸 [E]\n⚡ 已就绪！"
	else:
		btn_airstrike.text = "✈️ 呼叫空袭 (%d%%)\n🎬 点击看广告秒放" % int(airstrike_charge)


func show_toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_lbl.visible = true
	toast_timer = 2.1


func start_run() -> void:
	if state != "home":
		return
	state = "playing"
	ui_home.visible = false
	ui_inrun.visible = true
	play_sfx("gate_good")
	update_inrun_hud()


func try_airstrike() -> void:
	if state != "playing" and state != "boss":
		return
	if airstrike_charge >= 100.0:
		airstrike_charge = 0.0
		execute_airstrike()
	else:
		open_ad_modal(func():
			airstrike_charge = 0.0
			execute_airstrike()
		)


func execute_airstrike() -> void:
	play_sfx("airstrike", 1.0, -2.0)
	shake = 14.0
	show_toast("✈️ 武装直升机地毯式空袭轰炸！！")
	# 在前方 6 个落点引爆巨型火球冲击波
	for k in range(6):
		var bx = randf_range(-3.6, 3.6)
		var bz = squad_z - 7.0 - k * 5.0
		spawn_sparks(Vector3(bx, 1.5, bz), Color(1.0, 0.45, 0.12), 18)
		spawn_float_3d(Vector3(bx, 3.0, bz), "💥空袭!", Color(1.0, 0.72, 0.2))
	var strike_dmg = 420.0 * dmg_mult * (1.0 + (save_data["stage"] - 1) * 0.4)
	for i in range(enemies.size() - 1, -1, -1):
		var e = enemies[i]
		if squad_z - e["z"] > -2.0 and squad_z - e["z"] < 38.0:
			damage_enemy(e, strike_dmg * (0.45 if e["is_boss"] else 1.5))
	for ob in obstacles:
		if not ob["broken"] and squad_z - ob["z"] > 0.0 and squad_z - ob["z"] < 36.0:
			ob["hp"] -= strike_dmg
			if ob["hp"] <= 0:
				destroy_obstacle(ob)
	update_inrun_hud()


func _input(event: InputEvent) -> void:
	if ad_active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if state == "home":
				var vp_h = get_viewport().get_visible_rect().size.y
				if event.position.y < vp_h - 240:
					start_run()
			if state == "playing" or state == "boss":
				dragging = true
				last_mouse_x = event.position.x
		else:
			dragging = false
	elif event is InputEventMouseMotion and dragging:
		var dx = event.position.x - last_mouse_x
		last_mouse_x = event.position.x
		var vp_w = maxf(300.0, get_viewport().get_visible_rect().size.x)
		target_x = clamp(target_x + (dx / vp_w) * ROAD_WIDTH * 1.55, -LANE_LIMIT, LANE_LIMIT)
	elif event is InputEventKey and event.pressed:
		if state == "home" and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
			start_run()
		elif (state == "playing" or state == "boss") and event.keycode == KEY_E:
			try_airstrike()


func _process(delta: float) -> void:
	var dt = minf(delta, 0.05)
	time_acc += dt

	if ad_active:
		ad_timer -= dt
		ad_bar.value = clampf((3.0 - maxf(0.0, ad_timer)) / 3.0 * 100.0, 0.0, 100.0)
		lbl_ad_cd.text = str(int(ceil(ad_timer))) if ad_timer > 0.0 else "✓"
		if ad_timer <= 0.0:
			btn_ad_claim.visible = true
		return

	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0:
			toast_lbl.visible = false

	if combo_timer > 0.0:
		combo_timer -= dt
		if combo_timer <= 0.0:
			combo_count = 0
			lbl_combo.visible = false

	if state == "playing" or state == "boss":
		var dir_x := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir_x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir_x += 1.0
		target_x = clamp(target_x + dir_x * 9.8 * dt, -LANE_LIMIT, LANE_LIMIT)

	squad_x = lerpf(squad_x, target_x, minf(1.0, dt * 15.0))

	if state == "playing":
		squad_z -= 11.4 * dt
		prog_bar.value = clampf((-squad_z / (stage_length - 16.0)) * 100.0, 0.0, 100.0)
		if squad_z <= -(stage_length - 28.0):
			state = "boss"
			boss_bar_panel.visible = true
			show_toast("⚠️ 终极 BOSS：%s 现身！" % cur_biome["boss_name"])
	elif state == "boss":
		squad_z -= 1.4 * dt

	var running = (state == "playing" or state == "boss")
	for i in range(soldiers.size()):
		var s = soldiers[i]
		var ang = i * 2.39996
		var rad = 0.0 if i == 0 else sqrt(float(i)) * 0.56
		var sx = clamp(squad_x + cos(ang) * rad, -LANE_LIMIT - 0.25, LANE_LIMIT + 0.25)
		var sz = squad_z + sin(ang) * rad * 0.78
		var bob = absf(sin(time_acc * 12.0 + s["phase"])) * 0.16 if running else 0.0
		s["node"].position = Vector3(sx, bob, sz)
		s["node"].rotation.z = sin(time_acc * 12.0 + s["phase"]) * 0.08 if running else 0.0

	# 重装支援坦克伴随推进并定时轰射重炮！
	if has_tank and tank_node and is_instance_valid(tank_node):
		var tx = clamp(squad_x + 2.0, -LANE_LIMIT + 0.4, LANE_LIMIT - 0.4)
		tank_node.position = Vector3(tx, 0.0, squad_z + 1.4)
		if running:
			tank_fire_cd -= dt
			if tank_fire_cd <= 0.0:
				tank_fire_cd = 1.65
				fire_tank_shell(Vector3(tx, 1.25, squad_z - 0.8))

	squad_badge.position = Vector3(squad_x, 2.75, squad_z)
	sun.position = Vector3(squad_x + 14.0, 26.0, squad_z + 14.0)

	shake = maxf(0.0, shake - dt * 20.0)
	cam.position = Vector3(squad_x * 0.34 + randf_range(-0.1, 0.1) * shake, 8.6 + randf_range(-0.1, 0.1) * shake, squad_z + 10.6)
	cam.look_at(Vector3(squad_x * 0.26, 1.4, squad_z - 15.0), Vector3.UP)

	if running:
		update_firing(dt)
		update_bullets(dt)
		update_gates(dt)
		update_obstacles(dt)
		update_saws(dt)
		update_enemies(dt)
		update_coins(dt)

	update_particles_and_floats(dt)
	_handle_screenshot_capture()


func fire_tank_shell(pos: Vector3) -> void:
	play_sfx("explosion", 1.35, -8.0)
	var b = MeshInstance3D.new()
	b.mesh = mesh_shell
	b.material_override = mat_tank_shell
	b.position = pos
	bullets_root.add_child(b)
	bullets.append({"node": b, "x": pos.x, "z": pos.z, "vz": -50.0, "dmg": 180.0 * dmg_mult, "splash": 4.2, "life": 1.1})


func update_firing(dt: float) -> void:
	if squad_count <= 0:
		return
	var base_rate = 4.6 if weapon_tier == 0 else (7.2 if weapon_tier == 1 else 9.5)
	fire_accum += dt * base_rate * fire_rate_mult
	if fire_accum >= 1.0:
		fire_accum -= 1.0
		var now_ms = Time.get_ticks_msec()
		if now_ms - last_shot_sfx_ms > 75:
			last_shot_sfx_ms = now_ms
			play_sfx("plasma_shot" if weapon_tier >= 1 else "gun_shot", randf_range(0.92, 1.08), -11.0)

		var volley = mini(12, maxi(1, int(ceil(sqrt(float(squad_count)) * 1.65))))
		var base_dmg = 12.0 if weapon_tier == 0 else (18.0 if weapon_tier == 1 else 26.0)
		var per_bullet = (base_dmg * dmg_mult * float(squad_count)) / float(volley)

		for i in range(volley):
			var src = soldiers[i % soldiers.size()]["node"]
			var b = MeshInstance3D.new()
			if weapon_tier == 0:
				b.mesh = mesh_dart
				b.material_override = mat_dart
				b.rotation_degrees.x = -90.0
			elif weapon_tier == 1:
				b.mesh = mesh_plasma
				b.material_override = mat_plasma
				b.rotation_degrees.x = 90.0
			else:
				b.mesh = mesh_plasma
				b.material_override = mat_gold_bolt
				b.rotation_degrees.x = 90.0

			var bx = src.position.x + 0.15 + randf_range(-0.12, 0.12)
			var bz = src.position.z - 0.9
			b.position = Vector3(bx, 1.05, bz)
			bullets_root.add_child(b)
			bullets.append({"node": b, "x": bx, "z": bz, "vz": -66.0 if weapon_tier >= 1 else -58.0, "dmg": per_bullet, "splash": 0.0, "life": 0.85})


func update_bullets(dt: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b = bullets[i]
		b["z"] += b["vz"] * dt
		b["life"] -= dt
		b["node"].position.z = b["z"]
		var hit := false

		for g in gates:
			if g["used"]:
				continue
			if absf(b["z"] - g["z"]) < 0.85 and absf(b["x"] - g["x"]) < g["w"] * 0.52:
				hit = true
				g["bounce"] = 1.15
				spawn_sparks(Vector3(b["x"], 1.5, g["z"]), Color(1.0, 0.72, 0.18), 3)
				if g["type"] != "mul" and g["type"] != "mystery":
					g["shot_acc"] += 1
					if g["shot_acc"] >= 3:
						g["shot_acc"] = 0
						var was_neg = g["val"] < 0
						g["val"] += 1 if g["type"] == "add" else 5
						refresh_gate_visual(g)
						play_sfx("gate_tick", clampf(0.85 + float(g["val"]) * 0.03, 0.7, 1.6), -7.0)
						if was_neg and g["val"] >= 0:
							play_sfx("gate_good")
							show_toast("✨ 红门射爆转蓝门！")
							spawn_sparks(Vector3(g["x"], 1.6, g["z"]), Color(0.2, 0.95, 1.0), 12)
				break

		if not hit:
			for ob in obstacles:
				if ob["broken"]:
					continue
				if absf(b["z"] - ob["z"]) < 1.25 and absf(b["x"] - ob["x"]) < 1.35:
					hit = true
					ob["hp"] -= b["dmg"]
					ob["flash"] = 0.07
					set_flash(ob["mats"], true)
					if ob["kind"] == "tire":
						ob["lbl"].text = str(maxi(0, int(ceil(ob["hp"]))))
					elif ob["kind"] == "barrel":
						ob["lbl"].text = "💥%d" % maxi(0, int(ceil(ob["hp"])))
					else:
						var tag = "重装坦克" if ob["tier"] == 99 else ("紫电步枪" if ob["tier"] == 1 else "黄金觉醒")
						ob["lbl"].text = "%s\n%d" % [tag, maxi(0, int(ceil(ob["hp"])))]
					if ob["hp"] <= 0:
						destroy_obstacle(ob)
					break

		if not hit:
			for ei in range(enemies.size() - 1, -1, -1):
				var e = enemies[ei]
				var rad = 2.3 if e["is_boss"] else (1.1 if e["is_heavy"] else 0.78)
				if absf(b["z"] - e["z"]) < rad and absf(b["x"] - e["x"]) < rad:
					hit = true
					if b["splash"] > 0.0:
						play_sfx("explosion", 1.1, -4.0)
						spawn_sparks(Vector3(b["x"], 1.2, b["z"]), Color(1.0, 0.45, 0.12), 16)
						for sub in enemies.duplicate():
							if Vector2(sub["x"] - b["x"], sub["z"] - b["z"]).length() <= b["splash"] + (2.0 if sub["is_boss"] else 0.0):
								damage_enemy(sub, b["dmg"])
					else:
						damage_enemy(e, b["dmg"])
					break

		if hit or b["life"] <= 0.0:
			b["node"].queue_free()
			bullets.remove_at(i)


func destroy_obstacle(ob: Dictionary) -> void:
	ob["broken"] = true
	ob["node"].queue_free()
	shake = 8.0
	if ob["kind"] == "tire":
		play_sfx("explosion", 1.2, -5.0)
		spawn_sparks(Vector3(ob["x"], 1.0, ob["z"]), Color(1.0, 0.82, 0.15), 14)
		for k in range(6):
			spawn_3d_coin(ob["x"] + randf_range(-1.4, 1.4), ob["z"] + randf_range(-1.2, 1.2))
		show_toast("🪙 轮胎击碎！爆出大堆金币！")
	elif ob["kind"] == "barrel":
		play_sfx("explosion", 0.9, -2.0)
		shake = 12.0
		spawn_sparks(Vector3(ob["x"], 1.2, ob["z"]), Color(1.0, 0.35, 0.12), 26)
		spawn_float_3d(Vector3(ob["x"], 2.5, ob["z"]), "💥 BOOM!", Color(1.0, 0.65, 0.15))
		var b_dmg = 360.0 * (1.0 + (save_data["stage"] - 1) * 0.35)
		for e in enemies.duplicate():
			if Vector2(e["x"] - ob["x"], e["z"] - ob["z"]).length() <= 7.8:
				damage_enemy(e, b_dmg)
	else:
		play_sfx("weapon_unlock")
		if ob["tier"] == 99:
			attach_ally_tank()
			show_toast("🚜 重装装甲坦克空降支援！！")
		else:
			weapon_tier = maxi(weapon_tier, ob["tier"])
			if weapon_tier >= 2:
				is_golden = true
				sync_soldiers(true)
				show_toast("👑 全员觉醒：黄金发光战士！")
			else:
				show_toast("⚡ 全员换装：霓虹紫电等离子！")
		spawn_sparks(Vector3(ob["x"], 1.2, ob["z"]), Color(0.75, 0.35, 1.0), 18)
		update_inrun_hud()


func spawn_3d_coin(cx: float, cz: float) -> void:
	var inst = scn_gold_coin.instantiate()
	inst.position = Vector3(cx, 0.4, cz)
	world_root.add_child(inst)
	apply_toon_and_outline(inst)
	coins_3d.append({"node": inst, "x": cx, "z": cz, "vy": randf_range(4.5, 7.2), "y": 0.5})


func damage_enemy(e: Dictionary, dmg: float) -> void:
	var idx = enemies.find(e)
	if idx == -1:
		return
	e["hp"] -= dmg
	e["flash"] = 0.07
	set_flash(e["mats"], true)
	if not e["is_boss"]:
		e["z"] -= 0.16

	if e["hp"] <= 0:
		enemies.remove_at(idx)
		e["node"].queue_free()
		run_kills += 1
		combo_count += 1
		combo_timer = 2.6
		lbl_combo.text = "🔥 COMBO x%d" % combo_count
		lbl_combo.visible = combo_count >= 3
		airstrike_charge = minf(100.0, airstrike_charge + (20.0 if e["is_heavy"] else 6.0))

		var rev = 1.0 + save_data["rev_lv"] * 0.25
		run_coins += int(round((160.0 if e["is_boss"] else (18.0 if e["is_heavy"] else 6.0)) * rev))
		spawn_sparks(Vector3(e["x"], 1.1, e["z"]), Color(1.0, 0.3, 0.25), 26 if e["is_boss"] else 6)
		if e["is_boss"]:
			play_sfx("explosion", 0.75, -1.0)
			for k in range(14):
				spawn_3d_coin(e["x"] + randf_range(-2.5, 2.5), e["z"] + randf_range(-2.0, 2.0))
			end_run(true)
		else:
			if e["is_heavy"] or randf() < 0.35:
				for k in range(3 if e["is_heavy"] else 1):
					spawn_3d_coin(e["x"] + randf_range(-0.8, 0.8), e["z"] + randf_range(-0.8, 0.8))
		update_inrun_hud()


func set_flash(mats: Array, on: bool) -> void:
	for rec in mats:
		if is_instance_valid(rec["mesh"]):
			rec["mesh"].set_surface_override_material(rec["surf"], flash_white_mat if on else rec["orig"])


func update_gates(dt: float) -> void:
	for g in gates:
		if g["used"]:
			continue
		if g["moving"]:
			g["x"] = clamp(g["base_x"] + sin(time_acc * 2.0 + g["phase"]) * 1.65, -LANE_LIMIT + 1.8, LANE_LIMIT - 1.8)
			g["node"].position.x = g["x"]
		if g["bounce"] > 1.0:
			g["bounce"] = maxf(1.0, g["bounce"] - dt * 2.5)
			g["node"].scale = Vector3.ONE * g["bounce"]

		if absf(squad_z - g["z"]) < 0.95 and absf(squad_x - g["x"]) < g["w"] * 0.56:
			g["used"] = true
			g["node"].visible = false
			for other in gates:
				if not other["used"] and absf(other["z"] - g["z"]) < 0.5:
					other["used"] = true
					other["node"].visible = false

			if g["type"] == "mystery":
				play_sfx("weapon_unlock")
				var roll = randi() % 3
				if roll == 0 and not has_tank:
					attach_ally_tank()
					show_toast("🎁 神秘盲盒：空降重装装甲坦克！")
				elif roll == 1:
					squad_count += 12
					show_toast("🎁 神秘盲盒：精锐援军 +12 人！")
				else:
					airstrike_charge = 100.0
					execute_airstrike()
			elif g["type"] == "add":
				squad_count = maxi(0, squad_count + g["val"])
				play_sfx("gate_good" if g["val"] >= 0 else "gate_bad")
				spawn_float_3d(Vector3(squad_x, 3.2, squad_z), ("+%d 兵" % g["val"]) if g["val"] >= 0 else ("%d 兵" % g["val"]), Color(0.3, 1.0, 0.65) if g["val"] >= 0 else Color(1.0, 0.3, 0.3))
			elif g["type"] == "mul":
				squad_count = mini(260, squad_count * g["val"])
				play_sfx("gate_good")
				show_toast("🔥 军团翻倍 ×%d！" % g["val"])
			elif g["type"] == "rate":
				fire_rate_mult = maxf(0.5, fire_rate_mult + float(g["val"]) / 100.0)
				play_sfx("gate_good")
				show_toast("⚡ 全员射速 +%d%%！" % g["val"])
			elif g["type"] == "dmg":
				dmg_mult = maxf(0.5, dmg_mult + float(g["val"]) / 100.0)
				play_sfx("gate_good")
				show_toast("💥 全员伤害 +%d%%！" % g["val"])

			sync_soldiers()
			update_inrun_hud()
			if squad_count <= 0:
				end_run(false)
				return


func update_saws(dt: float) -> void:
	for sw in saws:
		sw["x"] += sw["vx"] * dt
		if absf(sw["x"]) > LANE_LIMIT - 0.6:
			sw["vx"] = -sw["vx"]
		sw["node"].position.x = sw["x"]
		sw["node"].rotation.y += dt * 11.0
		if sw["hit_cd"] > 0.0:
			sw["hit_cd"] -= dt
		if sw["hit_cd"] <= 0.0 and Vector2(sw["x"] - squad_x, sw["z"] - squad_z).length() < 1.65:
			sw["hit_cd"] = 0.45
			var loss = maxi(1, int(ceil(float(squad_count) * 0.2)))
			squad_count = maxi(0, squad_count - loss)
			play_sfx("gate_bad", 1.25)
			shake = 7.0
			spawn_float_3d(Vector3(squad_x, 3.2, squad_z), "🪚 -%d 兵!" % loss, Color(1.0, 0.28, 0.28))
			sync_soldiers()
			update_inrun_hud()
			if squad_count <= 0:
				end_run(false)
				return


func update_obstacles(dt: float) -> void:
	for ob in obstacles:
		if ob["broken"]:
			continue
		if ob["kind"] == "weapon":
			ob["gun"].rotation.y += dt * 2.4
		if ob["flash"] > 0.0:
			ob["flash"] -= dt
			if ob["flash"] <= 0.0:
				set_flash(ob["mats"], false)


func update_enemies(dt: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e = enemies[i]
		if e["flash"] > 0.0:
			e["flash"] -= dt
			if e["flash"] <= 0.0:
				set_flash(e["mats"], false)

		var dist_z = squad_z - e["z"]
		if dist_z > -2.0 and dist_z < 35.0:
			var dx = squad_x - e["x"]
			var dz = squad_z - e["z"]
			var len_d = maxf(0.01, sqrt(dx * dx + dz * dz))
			e["x"] += (dx / len_d) * e["speed"] * dt
			e["z"] += (dz / len_d) * e["speed"] * dt
			var hop = absf(sin(time_acc * 11.0 + e["phase"])) * (0.32 if e["is_boss"] else 0.14)
			e["node"].position = Vector3(e["x"], hop, e["z"])

		if e["is_boss"] and state == "boss":
			boss_hp_bar.value = clampf(float(e["hp"]) / float(e["max_hp"]) * 100.0, 0.0, 100.0)
			boss_hp_lbl.text = "💀 %s   HP %d / %d" % [cur_biome["boss_name"], maxi(0, int(ceil(e["hp"]))), e["max_hp"]]

		var hit_r = 2.5 if e["is_boss"] else (1.3 if e["is_heavy"] else 1.15)
		if Vector2(e["x"] - squad_x, e["z"] - squad_z).length() < hit_r:
			if e["is_boss"]:
				squad_count = maxi(0, squad_count - 3)
				e["z"] -= 2.2
				shake = 10.0
			else:
				squad_count = maxi(0, squad_count - (2 if e["is_heavy"] else 1))
				enemies.remove_at(i)
				e["node"].queue_free()
				shake = 4.0
			play_sfx("gate_bad")
			sync_soldiers()
			update_inrun_hud()
			if squad_count <= 0:
				end_run(false)
				return


func update_coins(dt: float) -> void:
	for i in range(coins_3d.size() - 1, -1, -1):
		var c = coins_3d[i]
		c["node"].rotation.y += dt * 4.5
		c["vy"] -= 18.0 * dt
		c["y"] = maxf(0.15, c["y"] + c["vy"] * dt)
		var d = Vector2(squad_x - c["x"], squad_z - c["z"]).length()
		if d < 6.0:
			c["x"] = lerpf(c["x"], squad_x, dt * 11.0)
			c["z"] = lerpf(c["z"], squad_z, dt * 11.0)
		c["node"].position = Vector3(c["x"], c["y"], c["z"])
		if d < 1.45:
			var rev = 1.0 + save_data["rev_lv"] * 0.25
			run_coins += int(round(12.0 * rev))
			play_sfx("coin", randf_range(0.95, 1.15), -8.0)
			c["node"].queue_free()
			coins_3d.remove_at(i)
			update_inrun_hud()


func spawn_sparks(pos: Vector3, col: Color, count: int) -> void:
	var m = _unshaded_emissive(col, col, 2.2)
	for i in range(count):
		var p = MeshInstance3D.new()
		p.mesh = mesh_spark
		p.material_override = m
		p.position = pos
		vfx_root.add_child(p)
		particles.append({"node": p, "vel": Vector3(randf_range(-7, 7), randf_range(3, 10), randf_range(-7, 7)), "life": randf_range(0.32, 0.55)})


func update_particles_and_floats(dt: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p["life"] -= dt
		p["vel"].y -= 22.0 * dt
		p["node"].position += p["vel"] * dt
		p["node"].scale = Vector3.ONE * maxf(0.01, p["life"] * 2.0)
		if p["life"] <= 0.0:
			p["node"].queue_free()
			particles.remove_at(i)

	for i in range(float_labels.size() - 1, -1, -1):
		var fl = float_labels[i]
		fl["life"] -= dt
		fl["node"].position.y += 2.6 * dt
		fl["node"].modulate.a = clampf(fl["life"] / 0.75, 0.0, 1.0)
		if fl["life"] <= 0.0:
			fl["node"].queue_free()
			float_labels.remove_at(i)


func _handle_screenshot_capture() -> void:
	if capture_dir == "":
		return
	capture_frames += 1
	if capture_step == 0 and capture_frames >= 12:
		start_run()
		squad_count = 12
		weapon_tier = 1
		attach_ally_tank()
		sync_soldiers()
		update_inrun_hud()
		target_x = 0.8
		capture_step = 1
		capture_frames = 0
	elif capture_step == 1 and capture_frames >= 115:
		get_viewport().get_texture().get_image().save_png(capture_dir.path_join("realwar_v2_tank_combat.png"))
		# 触发空袭 + 黄金觉醒截第二张高潮画面
		is_golden = true
		weapon_tier = 2
		squad_count = 18
		sync_soldiers(true)
		airstrike_charge = 100.0
		execute_airstrike()
		capture_step = 2
		capture_frames = 0
	elif capture_step == 2 and capture_frames >= 18:
		get_viewport().get_texture().get_image().save_png(capture_dir.path_join("realwar_v2_airstrike.png"))
		get_tree().quit()


func open_ad_modal(cb: Callable) -> void:
	ad_active = true
	ad_timer = 3.0
	ad_callback = cb
	btn_ad_claim.visible = false
	ui_ad.visible = true


func _on_ad_claim_pressed() -> void:
	ui_ad.visible = false
	ad_active = false
	if ad_callback.is_valid():
		ad_callback.call()


func _on_ad_starter_pressed() -> void:
	open_ad_modal(func():
		starter_boost = true
		prepare_stage()
		start_run()
		show_toast("🚜 满配空投：重装坦克 + 黄金觉醒战士！")
	)


func end_run(won: bool) -> void:
	state = "ended"
	last_won = won
	boss_bar_panel.visible = false
	var bonus = int(round((120.0 + save_data["stage"] * 45.0) * (1.0 + save_data["rev_lv"] * 0.25))) if won else 0
	last_reward = run_coins + bonus
	save_data["coins"] += last_reward
	if won:
		save_data["stage"] += 1
		play_sfx("win")
	else:
		play_sfx("gate_bad")
	persist_save()

	lbl_res_title.text = "🏆 大获全胜！" if won else "💀 全军覆没"
	lbl_res_sub.text = ("轰爆【%s】，即将进入第 %d 关！" % [cur_biome["boss_name"], save_data["stage"]]) if won else "升级射速与伤害，或看广告空投坦克+黄金战士复活！"
	lbl_res_stats.text = "消灭敌军: %d   |   本关金币: +%d 🪙" % [run_kills, last_reward]
	btn_res_ad.text = "🎬 看广告金币 ×3" if won else "🎬 看广告空投坦克+20兵复活"
	btn_res_next.text = ("进入第 %d 关 ▶" % save_data["stage"]) if won else "返回升级大厅"
	ui_result.visible = true


func _on_res_next_pressed() -> void:
	ui_result.visible = false
	starter_boost = false
	state = "home"
	ui_home.visible = true
	ui_inrun.visible = false
	prepare_stage()


func _on_res_ad_pressed() -> void:
	ui_result.visible = false
	if last_won:
		open_ad_modal(func():
			save_data["coins"] += last_reward * 2
			persist_save()
			play_sfx("win")
			starter_boost = false
			state = "home"
			ui_home.visible = true
			ui_inrun.visible = false
			prepare_stage()
			show_toast("🪙 额外三倍奖励 +%d 金币！" % (last_reward * 2))
		)
	else:
		open_ad_modal(func():
			is_golden = true
			weapon_tier = 2
			squad_count = 20
			attach_ally_tank()
			sync_soldiers(true)
			for e in enemies:
				if not e["is_boss"] and absf(e["z"] - squad_z) < 12.0:
					e["z"] -= 12.0
			state = "boss" if squad_z <= -(stage_length - 28.0) else "playing"
			play_sfx("weapon_unlock")
			show_toast("🚜 空投重装坦克 + 20 黄金战士复活！")
		)
