extends Node3D

# ==============================================================================
# 《Real War: Not Fake》v3 商业级改版 — Godot 4 + Blender 3D
# 核心升级：
#   1. 1:1 复刻高转化商业休闲卡通 UI（3px 黑描边 + 立体阴影 + 5格进度点升级卡 + 顶部双货币 + 每日奖励 + 排位模式）
#   2. 永久装备商店（SHOP）：穿甲弹 / 凯夫拉甲 / 激光暴击瞄具 / 永久支援坦克
#   3. 14 套 Blender .glb 模型：新增橙色自爆怪(Bomber) + 绿色毒液远程怪(Spitter) + 可躲避敌方酸液弹
#   4. 紧绷商业难度曲线：高血量轮胎/护盾/自爆/毒液混编，强驱动升级、加兵、空袭与复活广告点
# ==============================================================================

const ROAD_WIDTH := 11.2
const LANE_LIMIT := 4.4
const SAVE_PATH := "user://realwar_godot_save_v3.json"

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

const SHOP_ITEMS := [
	{"key": "gear_ap", "icon": "🔥", "name": "穿甲弹头", "desc": "永久基础伤害 +35%", "coins": 350, "gems": 2, "col": Color(0.86, 0.28, 0.24)},
	{"key": "gear_vest", "icon": "🛡️", "name": "凯夫拉防弹衣", "desc": "锯片 / 自爆 / 毒液减员减半", "coins": 450, "gems": 2, "col": Color(0.20, 0.58, 0.86)},
	{"key": "gear_crit", "icon": "🎯", "name": "激光暴击瞄具", "desc": "30% 概率触发 2.2x 暴击", "coins": 600, "gems": 3, "col": Color(0.62, 0.26, 0.86)},
	{"key": "gear_tank", "icon": "🚜", "name": "重装支援坦克", "desc": "每局开局自带装甲坦克轰炸", "coins": 1200, "gems": 5, "col": Color(0.86, 0.62, 0.12)},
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

# 17 套 Blender 精雕卡通 .glb 模型
var scn_soldier_blue: PackedScene
var scn_soldier_gold: PackedScene
var scn_enemy_red: PackedScene
var scn_enemy_heavy: PackedScene
var scn_enemy_bomber: PackedScene
var scn_enemy_spitter: PackedScene
var scn_enemy_runner: PackedScene
var scn_enemy_summoner: PackedScene
var scn_enemy_juggernaut: PackedScene
var scn_tire_stack: PackedScene
var scn_gold_coin: PackedScene
var scn_gatling: PackedScene
var scn_boss_titan: PackedScene
var scn_boss_eye: PackedScene
var scn_tank_ally: PackedScene
var scn_saw_blade: PackedScene
var scn_barrel: PackedScene

# 5 套自绘高清矢量卡通 UI 图标
var tex_icon_firerate: Texture2D
var tex_icon_damage: Texture2D
var tex_icon_revenue: Texture2D
var tex_icon_coin: Texture2D
var tex_icon_gem: Texture2D

# 10 套真实音效资源 + 多通道播放器池
var sfx_streams: Dictionary = {}
var sfx_players: Array = []
var sfx_cursor := 0
var sfx_muted := false
var last_shot_sfx_ms := 0

var save_data := {
	"coins": 308,
	"gems": 1,
	"stage": 1,
	"rate_lv": 1,
	"dmg_lv": 1,
	"rev_lv": 1,
	"gear_ap": 0,
	"gear_vest": 0,
	"gear_crit": 0,
	"gear_tank": 0,
	"daily_claimed": 0,
}

var state := "home"
var time_acc := 0.0
var shake := 0.0
var stage_length := 245.0
var cur_biome: Dictionary = BIOMES[0]
var ranked_mode := false
var extra_run_soldiers := 0
var daily_cd_sec := 0.0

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
var airstrike_charge := 35.0

var fire_rate_mult := 1.0
var dmg_mult := 1.0
var fire_accum := 0.0
var run_coins := 0
var run_kills := 0
var combo_count := 0
var combo_timer := 0.0
var last_won := false
var last_reward := 0

var soldiers: Array = []
var gates: Array = []
var obstacles: Array = []
var saws: Array = []
var enemies: Array = []
var enemy_bullets: Array = []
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
var ui_shop: Control
var ui_settings: Control

var lbl_coins: Label
var lbl_gems: Label
var lbl_level_banner: Label
var prog_wrap: Control
var prog_bar: ProgressBar

var lbl_weapon: Label
var lbl_squad: Label
var lbl_combo: Label
var btn_airstrike: Button
var boss_bar_panel: PanelContainer
var boss_hp_bar: ProgressBar
var boss_hp_lbl: Label
var toast_lbl: Label
var toast_timer := 0.0

# Home 商业控件引用
var upg_cards: Dictionary = {}
var btn_add_soldier_act: Button
var lbl_add_soldier_info: Label
var btn_ranked: Button
var lbl_ranked_tag: Label
var lbl_daily_timer: Label
var btn_daily_claim: Button
var shop_buttons: Dictionary = {}
var btn_settings_mute: Button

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
var mesh_acid: SphereMesh
var mesh_spark: BoxMesh
var mat_dart: StandardMaterial3D
var mat_plasma: StandardMaterial3D
var mat_gold_bolt: StandardMaterial3D
var mat_tank_shell: StandardMaterial3D
var mat_acid_orb: StandardMaterial3D


func _ready() -> void:
	capture_dir = OS.get_environment("REALWAR_CAPTURE_DIR")
	load_save()
	init_shared_materials()
	init_audio_pool()
	load_blender_models()
	build_ui()
	prepare_stage()


func load_save() -> void:
	if capture_dir != "":
		return
	if FileAccess.file_exists(SAVE_PATH):
		var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				for k in save_data.keys():
					if parsed.has(k):
						save_data[k] = int(parsed[k])


func persist_save() -> void:
	if capture_dir != "":
		return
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
	mesh_acid = SphereMesh.new()
	mesh_acid.radius = 0.30
	mesh_acid.height = 0.60
	mesh_spark = BoxMesh.new()
	mesh_spark.size = Vector3(0.24, 0.24, 0.24)

	mat_dart = _unshaded_emissive(Color(0.95, 0.98, 1.0), Color(0.8, 0.92, 1.0), 1.4)
	mat_plasma = _unshaded_emissive(Color(0.86, 0.45, 1.0), Color(0.75, 0.25, 1.0), 2.5)
	mat_gold_bolt = _unshaded_emissive(Color(1.0, 0.92, 0.45), Color(1.0, 0.80, 0.18), 2.5)
	mat_tank_shell = _unshaded_emissive(Color(1.0, 0.42, 0.12), Color(1.0, 0.35, 0.08), 3.0)
	mat_acid_orb = _unshaded_emissive(Color(0.32, 1.0, 0.22), Color(0.22, 0.96, 0.16), 2.8)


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
	scn_enemy_bomber = load("res://assets/models/enemy_bomber.glb")
	scn_enemy_spitter = load("res://assets/models/enemy_spitter.glb")
	scn_enemy_runner = load("res://assets/models/enemy_runner.glb")
	scn_enemy_summoner = load("res://assets/models/enemy_summoner.glb")
	scn_enemy_juggernaut = load("res://assets/models/enemy_juggernaut.glb")
	scn_tire_stack = load("res://assets/models/tire_stack.glb")
	scn_gold_coin = load("res://assets/models/gold_coin.glb")
	scn_gatling = load("res://assets/models/weapon_gatling.glb")
	scn_boss_titan = load("res://assets/models/boss_titan.glb")
	scn_boss_eye = load("res://assets/models/boss_eye.glb")
	scn_tank_ally = load("res://assets/models/tank_ally.glb")
	scn_saw_blade = load("res://assets/models/saw_blade.glb")
	scn_barrel = load("res://assets/models/explosive_barrel.glb")

	tex_icon_firerate = load("res://assets/ui/icon_firerate.png")
	tex_icon_damage = load("res://assets/ui/icon_damage.png")
	tex_icon_revenue = load("res://assets/ui/icon_revenue.png")
	tex_icon_coin = load("res://assets/ui/icon_coin.png")
	tex_icon_gem = load("res://assets/ui/icon_gem.png")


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


# ==============================================================================
# 1:1 商业休闲卡通 UI 构建（粗黑描边 + 阴影 + 5格进度点升级卡 + 双货币 + 装备商店）
# ==============================================================================
func _cartoon_box(bg: Color, border := Color(0.05, 0.06, 0.08), radius := 12, bw := 3, shadow := 4, pad_x := 10, pad_y := 6) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _outline_lbl(txt: String, size: int, col := Color(1, 1, 1), out_size := 5) -> Label:
	var l = Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.07))
	l.add_theme_constant_override("outline_size", out_size)
	return l


func _style_btn(btn: Button, bg: Color, radius := 10, bw := 3, shadow := 3) -> void:
	btn.add_theme_stylebox_override("normal", _cartoon_box(bg, Color(0.05, 0.06, 0.08), radius, bw, shadow, 8, 5))
	btn.add_theme_stylebox_override("hover", _cartoon_box(bg.lightened(0.12), Color(0.05, 0.06, 0.08), radius, bw, shadow, 8, 5))
	btn.add_theme_stylebox_override("pressed", _cartoon_box(bg.darkened(0.12), Color(0.05, 0.06, 0.08), radius, bw, 1, 8, 5))
	btn.add_theme_stylebox_override("disabled", _cartoon_box(Color(0.32, 0.35, 0.40, 0.9), Color(0.10, 0.12, 0.15), radius, bw, 2, 8, 5))
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.95, 0.95))
	btn.add_theme_color_override("font_disabled_color", Color(0.72, 0.75, 0.78))
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.07))
	btn.add_theme_constant_override("outline_size", 5)


func build_ui() -> void:
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# ── 1. 顶部居中：经典黑金红丝带 Level X 牌匾（常驻） ──
	var level_holder = Control.new()
	level_holder.set_anchors_preset(Control.PRESET_CENTER_TOP)
	level_holder.offset_left = -125
	level_holder.offset_right = 125
	level_holder.offset_top = 18
	level_holder.offset_bottom = 72
	level_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(level_holder)

	# 左右红丝带尾翼
	for sx in [0, 214]:
		var ear = Panel.new()
		ear.position = Vector2(sx, 11)
		ear.size = Vector2(36, 30)
		ear.add_theme_stylebox_override("panel", _cartoon_box(Color(0.76, 0.16, 0.22), Color(0.05, 0.06, 0.08), 6, 3, 3, 0, 0))
		level_holder.add_child(ear)

	var level_plaque = PanelContainer.new()
	level_plaque.position = Vector2(22, 0)
	level_plaque.size = Vector2(206, 52)
	var lp_sb = _cartoon_box(Color(0.11, 0.26, 0.17), Color(0.96, 0.78, 0.24), 8, 4, 4, 14, 4)
	level_plaque.add_theme_stylebox_override("panel", lp_sb)
	lbl_level_banner = _outline_lbl("第 1 关", 28, Color(1, 1, 1), 6)
	level_plaque.add_child(lbl_level_banner)
	level_holder.add_child(level_plaque)

	# ── 2. 顶部右上角：双货币条（金币绿胶囊 + 钻石红胶囊带绿+号） ──
	var curr_col = VBoxContainer.new()
	curr_col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	curr_col.offset_left = -195
	curr_col.offset_right = -18
	curr_col.offset_top = 18
	curr_col.offset_bottom = 126
	curr_col.add_theme_constant_override("separation", 8)
	root.add_child(curr_col)

	# 金币胶囊
	var coin_row = HBoxContainer.new()
	coin_row.alignment = BoxContainer.ALIGNMENT_END
	coin_row.add_theme_constant_override("separation", -14)
	var coin_pill = PanelContainer.new()
	coin_pill.custom_minimum_size = Vector2(138, 42)
	coin_pill.add_theme_stylebox_override("panel", _cartoon_box(Color(0.28, 0.56, 0.28), Color(0.05, 0.06, 0.08), 10, 3, 4, 14, 2))
	lbl_coins = _outline_lbl("308", 24, Color(1, 1, 1), 6)
	lbl_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	coin_pill.add_child(lbl_coins)
	var coin_icon = TextureRect.new()
	coin_icon.texture = tex_icon_coin
	coin_icon.custom_minimum_size = Vector2(48, 48)
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_row.add_child(coin_pill)
	coin_row.add_child(coin_icon)
	curr_col.add_child(coin_row)

	# 钻石胶囊（带绿色 + 广告加钻按钮）
	var gem_row = HBoxContainer.new()
	gem_row.alignment = BoxContainer.ALIGNMENT_END
	gem_row.add_theme_constant_override("separation", -12)
	var btn_add_gem = Button.new()
	btn_add_gem.text = "+"
	btn_add_gem.custom_minimum_size = Vector2(36, 36)
	btn_add_gem.add_theme_font_size_override("font_size", 22)
	_style_btn(btn_add_gem, Color(0.24, 0.78, 0.30), 18, 3, 2)
	btn_add_gem.pressed.connect(_on_ad_gems_pressed)
	var gem_pill = PanelContainer.new()
	gem_pill.custom_minimum_size = Vector2(118, 40)
	gem_pill.add_theme_stylebox_override("panel", _cartoon_box(Color(0.68, 0.22, 0.24), Color(0.05, 0.06, 0.08), 10, 3, 4, 16, 2))
	lbl_gems = _outline_lbl("1", 23, Color(1, 1, 1), 6)
	lbl_gems.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gem_pill.add_child(lbl_gems)
	var gem_icon = TextureRect.new()
	gem_icon.texture = tex_icon_gem
	gem_icon.custom_minimum_size = Vector2(46, 46)
	gem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem_row.add_child(btn_add_gem)
	gem_row.add_child(gem_pill)
	gem_row.add_child(gem_icon)
	curr_col.add_child(gem_row)

	# ── 3. 顶部左上角：设置齿轮 + SHOP 商店入口（大厅显示） ──
	ui_home = Control.new()
	ui_home.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui_home)

	var left_col = VBoxContainer.new()
	left_col.offset_left = 20
	left_col.offset_top = 18
	left_col.add_theme_constant_override("separation", 14)
	ui_home.add_child(left_col)

	var btn_gear = Button.new()
	btn_gear.text = "⚙"
	btn_gear.custom_minimum_size = Vector2(58, 58)
	btn_gear.add_theme_font_size_override("font_size", 30)
	_style_btn(btn_gear, Color(0.92, 0.96, 1.0), 29, 3, 4)
	btn_gear.add_theme_color_override("font_color", Color(0.14, 0.36, 0.62))
	btn_gear.pressed.connect(func(): ui_settings.visible = true)
	left_col.add_child(btn_gear)

	var shop_box = VBoxContainer.new()
	shop_box.alignment = BoxContainer.ALIGNMENT_CENTER
	shop_box.add_theme_constant_override("separation", 2)
	var btn_shop = Button.new()
	btn_shop.text = "🏪"
	btn_shop.custom_minimum_size = Vector2(66, 56)
	btn_shop.add_theme_font_size_override("font_size", 30)
	_style_btn(btn_shop, Color(0.88, 0.24, 0.22), 14, 3, 4)
	btn_shop.pressed.connect(open_shop_modal)
	shop_box.add_child(btn_shop)
	shop_box.add_child(_outline_lbl("商店", 16, Color(1, 1, 1), 5))
	left_col.add_child(shop_box)

	# ── 4. 大厅中上方：半透明操作引导胶囊 按 [←] [→] 或拖动 🖱 ──
	var hint_pill = PanelContainer.new()
	hint_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_pill.offset_left = -190
	hint_pill.offset_right = 190
	hint_pill.offset_top = 80
	hint_pill.offset_bottom = 128
	hint_pill.add_theme_stylebox_override("panel", _cartoon_box(Color(0.06, 0.10, 0.16, 0.62), Color(1, 1, 1, 0.15), 16, 1, 0, 14, 6))
	var h_row = HBoxContainer.new()
	h_row.alignment = BoxContainer.ALIGNMENT_CENTER
	h_row.add_theme_constant_override("separation", 8)
	h_row.add_child(_outline_lbl("按", 18, Color(1, 1, 1), 4))
	for ktxt in ["←", "→"]:
		var keycap = PanelContainer.new()
		keycap.custom_minimum_size = Vector2(34, 32)
		keycap.add_theme_stylebox_override("panel", _cartoon_box(Color(1, 1, 1), Color(0.08, 0.10, 0.14), 7, 2, 2, 4, 0))
		var kl = Label.new()
		kl.text = ktxt
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 18)
		kl.add_theme_color_override("font_color", Color(0.08, 0.10, 0.14))
		keycap.add_child(kl)
		h_row.add_child(keycap)
	h_row.add_child(_outline_lbl("或拖动  🖱", 18, Color(1, 1, 1), 4))
	hint_pill.add_child(h_row)
	ui_home.add_child(hint_pill)

	# ── 5. 右侧功能列：增援士兵 (仅限本局) + 排位赛徽章 ──
	var right_col = VBoxContainer.new()
	right_col.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right_col.offset_left = -126
	right_col.offset_right = -18
	right_col.offset_top = -95
	right_col.offset_bottom = 165
	right_col.add_theme_constant_override("separation", 14)
	ui_home.add_child(right_col)

	var add_card = PanelContainer.new()
	add_card.custom_minimum_size = Vector2(106, 126)
	add_card.add_theme_stylebox_override("panel", _cartoon_box(Color(0.92, 0.96, 1.0), Color(0.05, 0.06, 0.08), 10, 3, 4, 6, 6))
	var av_box = VBoxContainer.new()
	av_box.alignment = BoxContainer.ALIGNMENT_CENTER
	av_box.add_theme_constant_override("separation", 3)
	av_box.add_child(_outline_lbl("🪖", 34, Color(1, 1, 1), 3))
	lbl_add_soldier_info = _outline_lbl("增援士兵", 13, Color(0.96, 0.98, 1.0), 4)
	btn_add_soldier_act = Button.new()
	btn_add_soldier_act.custom_minimum_size = Vector2(88, 34)
	btn_add_soldier_act.add_theme_font_size_override("font_size", 14)
	_style_btn(btn_add_soldier_act, Color(0.14, 0.64, 0.96), 8, 2, 2)
	btn_add_soldier_act.pressed.connect(_on_add_soldier_pressed)
	av_box.add_child(lbl_add_soldier_info)
	av_box.add_child(btn_add_soldier_act)
	add_card.add_child(av_box)
	var add_wrap = VBoxContainer.new()
	add_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	add_wrap.add_theme_constant_override("separation", 2)
	add_wrap.add_child(add_card)
	add_wrap.add_child(_outline_lbl("仅限本局", 12, Color(1, 1, 1), 4))
	right_col.add_child(add_wrap)

	var rank_wrap = VBoxContainer.new()
	rank_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	rank_wrap.add_theme_constant_override("separation", 2)
	btn_ranked = Button.new()
	btn_ranked.text = "★"
	btn_ranked.custom_minimum_size = Vector2(68, 68)
	btn_ranked.add_theme_font_size_override("font_size", 34)
	_style_btn(btn_ranked, Color(0.96, 0.76, 0.14), 34, 3, 4)
	btn_ranked.pressed.connect(_on_ranked_toggled)
	lbl_ranked_tag = _outline_lbl("排位赛", 15, Color(1, 1, 1), 5)
	rank_wrap.add_child(btn_ranked)
	rank_wrap.add_child(lbl_ranked_tag)
	right_col.add_child(rank_wrap)

	# ── 6. 底部左侧：看广告 +600 🪙 激励广告金币按钮 ──
	var btn_watch_ad = Button.new()
	btn_watch_ad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_watch_ad.offset_left = 155
	btn_watch_ad.offset_right = 295
	btn_watch_ad.offset_top = -104
	btn_watch_ad.offset_bottom = -20
	btn_watch_ad.text = "🎬 看广告\n+600 🪙"
	btn_watch_ad.add_theme_font_size_override("font_size", 16)
	_style_btn(btn_watch_ad, Color(0.94, 0.68, 0.14), 16, 3, 4)
	btn_watch_ad.pressed.connect(_on_ad_coins_pressed)
	ui_home.add_child(btn_watch_ad)

	# ── 7. 底部居中：3 张商业精绘垂直升级卡（射速 / 伤害 / 收益，等高对齐 + 自绘高清图标 + 5 格进度点） ──
	var cards_row = HBoxContainer.new()
	cards_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cards_row.offset_left = -238
	cards_row.offset_right = 238
	cards_row.offset_top = -194
	cards_row.offset_bottom = -14
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 18)
	ui_home.add_child(cards_row)

	cards_row.add_child(_build_upgrade_card("rate_lv", "射速", tex_icon_firerate, Color(0.17, 0.40, 0.25), Color(0.45, 0.67, 0.45), Color(0.32, 0.92, 0.38), Color(0.30, 0.62, 0.34)))
	cards_row.add_child(_build_upgrade_card("dmg_lv", "伤害", tex_icon_damage, Color(0.68, 0.18, 0.22), Color(0.31, 0.50, 0.69), Color(0.18, 0.76, 1.0), Color(0.12, 0.60, 0.94)))
	cards_row.add_child(_build_upgrade_card("rev_lv", "收益", tex_icon_revenue, Color(0.76, 0.52, 0.10), Color(0.92, 0.72, 0.16), Color(1.0, 0.92, 0.22), Color(0.95, 0.78, 0.12)))

	# ── 8. 底部右侧：每日奖励卡片 ──
	var daily_card = PanelContainer.new()
	daily_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	daily_card.offset_left = -305
	daily_card.offset_right = -24
	daily_card.offset_top = -104
	daily_card.offset_bottom = -20
	daily_card.add_theme_stylebox_override("panel", _cartoon_box(Color(0.62, 0.16, 0.24), Color(0.05, 0.06, 0.08), 10, 3, 4, 10, 6))
	var d_hbox = HBoxContainer.new()
	d_hbox.add_theme_constant_override("separation", 10)
	var d_left = VBoxContainer.new()
	d_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_left.alignment = BoxContainer.ALIGNMENT_CENTER
	d_left.add_theme_constant_override("separation", 2)
	d_left.add_child(_outline_lbl("每日奖励", 14, Color(1, 0.94, 0.80), 4))
	lbl_daily_timer = _outline_lbl("可领取!", 20, Color(1, 1, 1), 5)
	btn_daily_claim = Button.new()
	btn_daily_claim.text = "立即领取"
	btn_daily_claim.custom_minimum_size = Vector2(96, 26)
	btn_daily_claim.add_theme_font_size_override("font_size", 13)
	_style_btn(btn_daily_claim, Color(0.28, 0.72, 0.98), 7, 2, 2)
	btn_daily_claim.pressed.connect(_on_daily_claim_pressed)
	d_left.add_child(lbl_daily_timer)
	d_left.add_child(btn_daily_claim)

	var d_gift = PanelContainer.new()
	d_gift.custom_minimum_size = Vector2(68, 66)
	d_gift.add_theme_stylebox_override("panel", _cartoon_box(Color(0.36, 0.34, 0.72), Color(0.05, 0.06, 0.08), 10, 2, 2, 4, 4))
	var dg_v = VBoxContainer.new()
	dg_v.alignment = BoxContainer.ALIGNMENT_CENTER
	dg_v.add_child(_outline_lbl("🪙", 22, Color(1, 1, 1), 3))
	dg_v.add_child(_outline_lbl("+600", 13, Color(1, 0.92, 0.30), 4))
	d_gift.add_child(dg_v)

	d_hbox.add_child(d_left)
	d_hbox.add_child(d_gift)
	daily_card.add_child(d_hbox)
	ui_home.add_child(daily_card)

	# ── 9. 局内极简商业 HUD（进度条 + 兵力/武器角标 + 右下角空袭大招 + Boss血条） ──
	ui_inrun = Control.new()
	ui_inrun.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_inrun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_inrun.visible = false
	root.add_child(ui_inrun)

	prog_wrap = HBoxContainer.new()
	prog_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prog_wrap.offset_left = -160
	prog_wrap.offset_right = 160
	prog_wrap.offset_top = 76
	prog_wrap.offset_bottom = 104
	prog_wrap.add_theme_constant_override("separation", 6)
	prog_bar = ProgressBar.new()
	prog_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_bar.custom_minimum_size = Vector2(0, 20)
	prog_bar.show_percentage = false
	prog_bar.add_theme_stylebox_override("background", _cartoon_box(Color(0.08, 0.14, 0.24, 0.85), Color(0.04, 0.05, 0.07), 10, 3, 2, 0, 0))
	prog_bar.add_theme_stylebox_override("fill", _cartoon_box(Color(0.16, 0.72, 1.0), Color(0.04, 0.05, 0.07), 8, 0, 0, 0, 0))
	prog_wrap.add_child(prog_bar)
	prog_wrap.add_child(_outline_lbl("🏁", 22, Color(1, 1, 1), 4))
	ui_inrun.add_child(prog_wrap)

	var chip_col = VBoxContainer.new()
	chip_col.offset_left = 18
	chip_col.offset_top = 18
	chip_col.add_theme_constant_override("separation", 8)
	ui_inrun.add_child(chip_col)

	var wp_p = PanelContainer.new()
	wp_p.add_theme_stylebox_override("panel", _cartoon_box(Color(0.12, 0.24, 0.44, 0.90), Color(0.05, 0.06, 0.08), 10, 3, 3, 12, 5))
	lbl_weapon = _outline_lbl("🔫 银白尖刺", 15, Color(1, 1, 1), 4)
	wp_p.add_child(lbl_weapon)
	chip_col.add_child(wp_p)

	var sq_p = PanelContainer.new()
	sq_p.add_theme_stylebox_override("panel", _cartoon_box(Color(0.12, 0.46, 0.30, 0.90), Color(0.05, 0.06, 0.08), 10, 3, 3, 12, 5))
	lbl_squad = _outline_lbl("👥 1", 15, Color(1, 1, 1), 4)
	sq_p.add_child(lbl_squad)
	chip_col.add_child(sq_p)

	lbl_combo = _outline_lbl("", 28, Color(1.0, 0.86, 0.16), 7)
	lbl_combo.offset_left = 20
	lbl_combo.offset_top = 112
	lbl_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl_combo.visible = false
	ui_inrun.add_child(lbl_combo)

	btn_airstrike = Button.new()
	btn_airstrike.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_airstrike.offset_left = -210
	btn_airstrike.offset_right = -20
	btn_airstrike.offset_top = -86
	btn_airstrike.offset_bottom = -20
	btn_airstrike.add_theme_font_size_override("font_size", 16)
	_style_btn(btn_airstrike, Color(0.86, 0.22, 0.16), 14, 3, 4)
	btn_airstrike.pressed.connect(try_airstrike)
	ui_inrun.add_child(btn_airstrike)

	# Boss 血条
	boss_bar_panel = PanelContainer.new()
	boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar_panel.offset_left = -220
	boss_bar_panel.offset_right = 220
	boss_bar_panel.offset_top = 108
	boss_bar_panel.offset_bottom = 172
	boss_bar_panel.add_theme_stylebox_override("panel", _cartoon_box(Color(0.28, 0.06, 0.08, 0.94), Color(0.05, 0.06, 0.08), 12, 3, 4, 12, 6))
	boss_bar_panel.visible = false
	var bv = VBoxContainer.new()
	boss_hp_lbl = _outline_lbl("BOSS", 16, Color(1, 0.92, 0.35), 4)
	boss_hp_bar = ProgressBar.new()
	boss_hp_bar.custom_minimum_size = Vector2(0, 18)
	boss_hp_bar.show_percentage = false
	boss_hp_bar.add_theme_stylebox_override("background", _cartoon_box(Color(0.12, 0.04, 0.06), Color(0.04, 0.04, 0.06), 6, 2, 0, 0, 0))
	boss_hp_bar.add_theme_stylebox_override("fill", _cartoon_box(Color(0.95, 0.18, 0.22), Color(0.04, 0.04, 0.06), 6, 0, 0, 0, 0))
	bv.add_child(boss_hp_lbl)
	bv.add_child(boss_hp_bar)
	boss_bar_panel.add_child(bv)
	root.add_child(boss_bar_panel)

	# 中央提示文字
	toast_lbl = _outline_lbl("", 26, Color(1.0, 0.92, 0.24), 7)
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.offset_left = -300
	toast_lbl.offset_right = 300
	toast_lbl.offset_top = 148
	toast_lbl.visible = false
	root.add_child(toast_lbl)

	# ── 10. 永久装备商店弹窗 (SHOP) ──
	ui_shop = _make_modal_overlay(root)
	var s_card = PanelContainer.new()
	s_card.custom_minimum_size = Vector2(560, 420)
	s_card.add_theme_stylebox_override("panel", _cartoon_box(Color(0.12, 0.20, 0.32, 0.98), Color(0.05, 0.06, 0.08), 18, 4, 6, 18, 16))
	var sv = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	var s_head = HBoxContainer.new()
	var s_title = _outline_lbl("🏪 永久军备商店", 24, Color(1.0, 0.88, 0.25), 6)
	s_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn_shop_close = Button.new()
	btn_shop_close.text = "✕"
	btn_shop_close.custom_minimum_size = Vector2(40, 40)
	btn_shop_close.add_theme_font_size_override("font_size", 20)
	_style_btn(btn_shop_close, Color(0.84, 0.22, 0.22), 10, 3, 2)
	btn_shop_close.pressed.connect(func(): ui_shop.visible = false)
	s_head.add_child(s_title)
	s_head.add_child(btn_shop_close)
	sv.add_child(s_head)

	for item in SHOP_ITEMS:
		var row = PanelContainer.new()
		row.add_theme_stylebox_override("panel", _cartoon_box(Color(0.18, 0.28, 0.42), Color(0.05, 0.06, 0.08), 12, 3, 3, 12, 8))
		var rh = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		var ic = PanelContainer.new()
		ic.custom_minimum_size = Vector2(54, 54)
		ic.add_theme_stylebox_override("panel", _cartoon_box(item["col"], Color(0.05, 0.06, 0.08), 10, 3, 2, 0, 0))
		ic.add_child(_outline_lbl(item["icon"], 26, Color(1, 1, 1), 3))
		var info = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm = _outline_lbl(item["name"], 18, Color(1, 1, 1), 4)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var ds = _outline_lbl(item["desc"], 13, Color(0.82, 0.92, 1.0), 3)
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.add_child(nm)
		info.add_child(ds)

		var btn_buy_c = Button.new()
		btn_buy_c.custom_minimum_size = Vector2(116, 44)
		btn_buy_c.add_theme_font_size_override("font_size", 15)
		_style_btn(btn_buy_c, Color(0.24, 0.74, 0.34), 10, 3, 2)
		btn_buy_c.pressed.connect(func(): buy_shop_item(item, false))

		var btn_buy_g = Button.new()
		btn_buy_g.custom_minimum_size = Vector2(96, 44)
		btn_buy_g.add_theme_font_size_override("font_size", 15)
		_style_btn(btn_buy_g, Color(0.16, 0.62, 0.94), 10, 3, 2)
		btn_buy_g.pressed.connect(func(): buy_shop_item(item, true))

		shop_buttons[item["key"]] = {"coin": btn_buy_c, "gem": btn_buy_g}
		rh.add_child(ic)
		rh.add_child(info)
		rh.add_child(btn_buy_c)
		rh.add_child(btn_buy_g)
		row.add_child(rh)
		sv.add_child(row)

	s_card.add_child(sv)
	ui_shop.get_child(0).add_child(s_card)

	# ── 11. 设置弹窗 (SETTINGS) ──
	ui_settings = _make_modal_overlay(root)
	var set_card = PanelContainer.new()
	set_card.custom_minimum_size = Vector2(340, 220)
	set_card.add_theme_stylebox_override("panel", _cartoon_box(Color(0.14, 0.22, 0.34, 0.98), Color(0.05, 0.06, 0.08), 16, 4, 6, 18, 16))
	var set_v = VBoxContainer.new()
	set_v.alignment = BoxContainer.ALIGNMENT_CENTER
	set_v.add_theme_constant_override("separation", 14)
	set_v.add_child(_outline_lbl("⚙ 游戏设置", 24, Color(1, 1, 1), 5))
	btn_settings_mute = Button.new()
	btn_settings_mute.text = "🔊 音效：开启"
	btn_settings_mute.custom_minimum_size = Vector2(0, 48)
	btn_settings_mute.add_theme_font_size_override("font_size", 18)
	_style_btn(btn_settings_mute, Color(0.24, 0.68, 0.36), 12, 3, 3)
	btn_settings_mute.pressed.connect(func():
		sfx_muted = not sfx_muted
		btn_settings_mute.text = "🔇 音效：静音" if sfx_muted else "🔊 音效：开启"
	)
	var btn_set_close = Button.new()
	btn_set_close.text = "返回游戏"
	btn_set_close.custom_minimum_size = Vector2(0, 44)
	btn_set_close.add_theme_font_size_override("font_size", 18)
	_style_btn(btn_set_close, Color(0.16, 0.56, 0.92), 12, 3, 3)
	btn_set_close.pressed.connect(func(): ui_settings.visible = false)
	set_v.add_child(btn_settings_mute)
	set_v.add_child(btn_set_close)
	set_card.add_child(set_v)
	ui_settings.get_child(0).add_child(set_card)

	# ── 12. 结算弹窗 ──
	ui_result = _make_modal_overlay(root)
	var r_card = PanelContainer.new()
	r_card.custom_minimum_size = Vector2(430, 310)
	r_card.add_theme_stylebox_override("panel", _cartoon_box(Color(0.12, 0.20, 0.32, 0.98), Color(0.05, 0.06, 0.08), 18, 4, 6, 18, 16))
	var rv = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 12)
	lbl_res_title = _outline_lbl("关卡胜利！", 34, Color(1.0, 0.90, 0.25), 7)
	lbl_res_sub = _outline_lbl("", 15, Color(0.92, 0.96, 1.0), 4)
	lbl_res_stats = _outline_lbl("", 18, Color(1.0, 0.90, 0.35), 5)
	btn_res_ad = Button.new()
	btn_res_ad.custom_minimum_size = Vector2(0, 50)
	btn_res_ad.add_theme_font_size_override("font_size", 18)
	_style_btn(btn_res_ad, Color(0.20, 0.74, 0.34), 12, 3, 3)
	btn_res_ad.pressed.connect(_on_res_ad_pressed)
	btn_res_next = Button.new()
	btn_res_next.custom_minimum_size = Vector2(0, 48)
	btn_res_next.add_theme_font_size_override("font_size", 18)
	_style_btn(btn_res_next, Color(0.16, 0.56, 0.94), 12, 3, 3)
	btn_res_next.pressed.connect(_on_res_next_pressed)
	rv.add_child(lbl_res_title)
	rv.add_child(lbl_res_sub)
	rv.add_child(lbl_res_stats)
	rv.add_child(btn_res_ad)
	rv.add_child(btn_res_next)
	r_card.add_child(rv)
	ui_result.get_child(0).add_child(r_card)

	# ── 13. 激励广告弹窗 ──
	ui_ad = _make_modal_overlay(root)
	var a_card = PanelContainer.new()
	a_card.custom_minimum_size = Vector2(380, 240)
	a_card.add_theme_stylebox_override("panel", _cartoon_box(Color(0.12, 0.20, 0.32, 0.98), Color(0.98, 0.80, 0.22), 18, 4, 6, 18, 16))
	var av = VBoxContainer.new()
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	av.add_theme_constant_override("separation", 12)
	av.add_child(_outline_lbl("🎬 激励广告（演示）", 22, Color(1, 1, 1), 5))
	lbl_ad_cd = _outline_lbl("3", 44, Color(0.35, 0.96, 0.68), 6)
	ad_bar = ProgressBar.new()
	ad_bar.custom_minimum_size = Vector2(0, 14)
	ad_bar.show_percentage = false
	btn_ad_claim = Button.new()
	btn_ad_claim.text = "领取奖励并继续"
	btn_ad_claim.custom_minimum_size = Vector2(0, 46)
	btn_ad_claim.add_theme_font_size_override("font_size", 18)
	_style_btn(btn_ad_claim, Color(0.20, 0.74, 0.34), 12, 3, 3)
	btn_ad_claim.pressed.connect(_on_ad_claim_pressed)
	av.add_child(lbl_ad_cd)
	av.add_child(ad_bar)
	av.add_child(btn_ad_claim)
	a_card.add_child(av)
	ui_ad.get_child(0).add_child(a_card)

	update_home_ui()


func _build_upgrade_card(key: String, title: String, icon_tex: Texture2D, head_col: Color, body_col: Color, pip_col: Color, btn_col: Color) -> Control:
	var wrap = Control.new()
	wrap.custom_minimum_size = Vector2(146, 180)

	# 整体粗黑描边卡片外框（三张卡严格等高 166px，彻底杜绝参差不齐）
	var frame = PanelContainer.new()
	frame.position = Vector2(0, 12)
	frame.size = Vector2(142, 166)
	frame.add_theme_stylebox_override("panel", _cartoon_box(Color(0.06, 0.07, 0.09), Color(0.05, 0.06, 0.08), 12, 3, 5, 0, 0))
	wrap.add_child(frame)

	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	frame.add_child(vb)

	# 1. 顶部色块标题栏（带顶部亮光边缘）
	var head = PanelContainer.new()
	head.custom_minimum_size = Vector2(0, 32)
	var h_sb = StyleBoxFlat.new()
	h_sb.bg_color = head_col
	h_sb.corner_radius_top_left = 9
	h_sb.corner_radius_top_right = 9
	h_sb.border_width_top = 2
	h_sb.border_color = head_col.lightened(0.28)
	h_sb.border_width_bottom = 2
	head.add_theme_stylebox_override("panel", h_sb)
	head.add_child(_outline_lbl(title, 16, Color(1, 1, 1), 5))
	vb.add_child(head)

	# 2. 中央自绘高清图标展示区（固定 70px 高度 + 内部高光框）
	var mid_panel = Panel.new()
	mid_panel.custom_minimum_size = Vector2(0, 70)
	var m_sb = StyleBoxFlat.new()
	m_sb.bg_color = body_col
	m_sb.border_width_top = 2
	m_sb.border_width_bottom = 2
	m_sb.border_color = Color(0.06, 0.07, 0.09)
	mid_panel.add_theme_stylebox_override("panel", m_sb)

	# 顶部高光柔光条
	var sheen = ColorRect.new()
	sheen.position = Vector2(4, 3)
	sheen.size = Vector2(128, 12)
	sheen.color = Color(1, 1, 1, 0.16)
	mid_panel.add_child(sheen)

	var icon_rect = TextureRect.new()
	icon_rect.texture = icon_tex
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if key == "rev_lv":
		icon_rect.position = Vector2(36, 3)
		icon_rect.size = Vector2(64, 52)
	else:
		icon_rect.position = Vector2(28, 4)
		icon_rect.size = Vector2(80, 62)
	mid_panel.add_child(icon_rect)

	# 收益倍率浮层角标（叠在图标区底部，绝不撑高卡片！）
	var sub_val = _outline_lbl("x1.0", 14, Color(1.0, 0.98, 0.85), 5)
	sub_val.position = Vector2(0, 48)
	sub_val.size = Vector2(136, 20)
	sub_val.visible = (key == "rev_lv")
	mid_panel.add_child(sub_val)
	vb.add_child(mid_panel)

	# 3. 5 格方块进度点（带立体槽位）
	var pip_bar = PanelContainer.new()
	pip_bar.custom_minimum_size = Vector2(0, 20)
	pip_bar.add_theme_stylebox_override("panel", _cartoon_box(Color(0.08, 0.10, 0.13), Color(0.05, 0.06, 0.08), 0, 1, 0, 5, 3))
	var pip_row = HBoxContainer.new()
	pip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pip_row.add_theme_constant_override("separation", 4)
	var pips: Array = []
	for i in range(5):
		var p = Panel.new()
		p.custom_minimum_size = Vector2(21, 12)
		p.add_theme_stylebox_override("panel", _cartoon_box(pip_col, Color(0.05, 0.06, 0.08), 3, 1, 0, 0, 0))
		pip_row.add_child(p)
		pips.append(p)
	pip_bar.add_child(pip_row)
	vb.add_child(pip_bar)

	# 4. 底部立体 3D 升级按钮（带自绘小金币图标 + 价格）
	var btn = Button.new()
	btn.custom_minimum_size = Vector2(0, 44)
	var b_norm = StyleBoxFlat.new()
	b_norm.bg_color = btn_col
	b_norm.corner_radius_bottom_left = 9
	b_norm.corner_radius_bottom_right = 9
	b_norm.border_width_top = 2
	b_norm.border_width_bottom = 4
	b_norm.border_color = btn_col.darkened(0.28)
	var b_hov = b_norm.duplicate()
	b_hov.bg_color = btn_col.lightened(0.12)
	var b_dis = b_norm.duplicate()
	b_dis.bg_color = Color(0.32, 0.35, 0.40)
	b_dis.border_color = Color(0.20, 0.22, 0.26)
	btn.add_theme_stylebox_override("normal", b_norm)
	btn.add_theme_stylebox_override("hover", b_hov)
	btn.add_theme_stylebox_override("pressed", b_norm)
	btn.add_theme_stylebox_override("disabled", b_dis)
	btn.pressed.connect(func(): buy_upgrade(key))

	var btn_vb = VBoxContainer.new()
	btn_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_vb.add_theme_constant_override("separation", -2)
	btn_vb.add_child(_outline_lbl("升级", 14, Color(1, 1, 1), 4))
	var price_row = HBoxContainer.new()
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_theme_constant_override("separation", 4)
	var mini_coin = TextureRect.new()
	mini_coin.texture = tex_icon_coin
	mini_coin.custom_minimum_size = Vector2(18, 18)
	mini_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mini_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var price_lbl = _outline_lbl("80", 14, Color(1.0, 0.96, 0.72), 4)
	price_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price_row.add_child(mini_coin)
	price_row.add_child(price_lbl)
	btn_vb.add_child(price_row)
	btn.add_child(btn_vb)
	vb.add_child(btn)

	# 5. 右上角圆形白底黑描边等级徽章
	var lv_badge = PanelContainer.new()
	lv_badge.position = Vector2(110, 0)
	lv_badge.size = Vector2(34, 34)
	lv_badge.add_theme_stylebox_override("panel", _cartoon_box(Color(0.98, 0.99, 1.0), Color(0.05, 0.06, 0.08), 17, 3, 2, 0, 0))
	var lv_lbl = _outline_lbl("1", 16, Color(1, 1, 1), 5)
	lv_badge.add_child(lv_lbl)
	wrap.add_child(lv_badge)

	upg_cards[key] = {
		"btn": btn,
		"price_lbl": price_lbl,
		"lv_lbl": lv_lbl,
		"sub_val": sub_val,
		"pips": pips,
		"pip_col": pip_col,
	}
	return wrap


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


func get_upg_cost(key: String) -> int:
	return int(round(80.0 * pow(1.48, max(0, save_data[key] - 1))))


func buy_upgrade(key: String) -> void:
	var cost = get_upg_cost(key)
	if save_data["coins"] < cost:
		show_toast("🪙 金币不足！点击左下角看广告免费领 +600！")
		play_sfx("gate_bad")
		return
	save_data["coins"] -= cost
	save_data[key] += 1
	persist_save()
	play_sfx("gate_good")
	update_home_ui()
	prepare_stage()


func open_shop_modal() -> void:
	refresh_shop_ui()
	ui_shop.visible = true


func refresh_shop_ui() -> void:
	for item in SHOP_ITEMS:
		var k: String = item["key"]
		var owned: bool = save_data[k] > 0
		var bc: Button = shop_buttons[k]["coin"]
		var bg: Button = shop_buttons[k]["gem"]
		if owned:
			bc.text = "✓ 已装备"
			bc.disabled = true
			bg.visible = false
		else:
			bc.text = "🪙 %d" % item["coins"]
			bc.disabled = save_data["coins"] < item["coins"]
			bg.visible = true
			bg.text = "💎 %d" % item["gems"]
			bg.disabled = save_data["gems"] < item["gems"]


func buy_shop_item(item: Dictionary, use_gems: bool) -> void:
	var k: String = item["key"]
	if save_data[k] > 0:
		return
	if use_gems:
		if save_data["gems"] < item["gems"]:
			return
		save_data["gems"] -= item["gems"]
	else:
		if save_data["coins"] < item["coins"]:
			return
		save_data["coins"] -= item["coins"]
	save_data[k] = 1
	persist_save()
	play_sfx("weapon_unlock")
	refresh_shop_ui()
	update_home_ui()
	prepare_stage()
	show_toast("🎉 解锁永久装备：%s！" % item["name"])


func update_home_ui() -> void:
	lbl_coins.text = str(save_data["coins"] + run_coins)
	lbl_gems.text = str(save_data["gems"])
	lbl_level_banner.text = ("第 %d 关 ★" % save_data["stage"]) if ranked_mode else ("第 %d 关" % save_data["stage"])

	for k in ["rate_lv", "dmg_lv", "rev_lv"]:
		var card: Dictionary = upg_cards[k]
		var lv: int = save_data[k]
		var cost = get_upg_cost(k)
		card["lv_lbl"].text = str(lv)
		card["price_lbl"].text = str(cost)
		card["btn"].disabled = save_data["coins"] < cost
		if k == "rev_lv":
			card["sub_val"].text = "x%.1f" % (1.0 + (lv - 1) * 0.2)
		var filled = ((lv - 1) % 5) + 1
		for i in range(5):
			var p: Panel = card["pips"][i]
			var col = card["pip_col"] if i < filled else Color(0.28, 0.30, 0.34)
			p.add_theme_stylebox_override("panel", _cartoon_box(col, Color(0.05, 0.06, 0.08), 3, 1, 0, 0, 0))

	if save_data["gems"] >= 1:
		btn_add_soldier_act.text = "💎 1"
	else:
		btn_add_soldier_act.text = "🎬 看广告"
	lbl_add_soldier_info.text = ("+%d 已就绪" % extra_run_soldiers) if extra_run_soldiers > 0 else "增援士兵"

	lbl_ranked_tag.text = "排位 2倍" if ranked_mode else "排位赛"
	lbl_ranked_tag.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22) if ranked_mode else Color(1, 1, 1))

	if daily_cd_sec <= 0.0 and save_data["daily_claimed"] == 0:
		lbl_daily_timer.text = "可领取!"
		btn_daily_claim.text = "立即领取"
		btn_daily_claim.disabled = false
	else:
		var rem = maxi(1, int(ceil(daily_cd_sec)))
		var hh = rem / 3600
		var mm = (rem % 3600) / 60
		var ss = rem % 60
		lbl_daily_timer.text = "%02d:%02d:%02d" % [hh, mm, ss]
		btn_daily_claim.text = "已领取"
		btn_daily_claim.disabled = true


# ==============================================================================
# 关卡生成：紧绷商业难度曲线 + 自爆怪(Bomber) + 远程毒液怪(Spitter) + 重装盾兵 + Boss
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
	enemy_bullets.clear()
	coins_3d.clear()
	bullets.clear()
	particles.clear()
	float_labels.clear()
	boss_ref = null
	tank_node = null

	cur_biome = BIOMES[(save_data["stage"] - 1) % BIOMES.size()]
	apply_biome_sky()

	stage_length = 245.0 + minf(120.0, (save_data["stage"] - 1) * 20.0)
	var rank_mult = 1.50 if ranked_mode else 1.0
	# 难度整体降低一半，爽快割草与适度策略并存
	var diff = (0.50 + (save_data["stage"] - 1) * 0.18) * rank_mult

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

	# 2. 场景生态建筑
	build_biome_scenery()

	# 3. 开局可见先遣红衣小队（复刻参考图一进入画面就能看到前方桥面敌群！）
	for i in range(6):
		var ex = randf_range(-2.2, 2.2)
		var ez = -13.5 - float(i) * 1.45
		spawn_enemy(ex, ez, int(round(36.0 * diff)), "red")

	# 开门第一道温和红蓝选择门（难度减半）
	spawn_math_gate(-2.6, -28.0, "add", -4, false)
	spawn_math_gate(2.6, -28.0, "add", 5, false)

	var z := -50.0
	var step := 1
	var next_tier := 1
	var tank_box_spawned := false
	while z > -stage_length + 34.0:
		var pattern = step % 4
		if pattern == 1:
			# 7 种怪物丰富混编：红衣兵 / 极速魔犬 / 橙色自爆怪 / 绿色毒液怪 / 暗影召唤师 / 紫色重装盾兵 / 钢铁巨锤狂战士
			var side = -1.7 if (step % 2 == 1) else 1.7
			var count = mini(12, 6 + step + save_data["stage"])
			for i in range(count):
				var ex = clamp(side + randf_range(-2.4, 2.4), -LANE_LIMIT, LANE_LIMIT)
				var ez = z + randf_range(-4.5, 4.0)
				var etype = "red"
				if i == 0:
					etype = "bomber" if (step % 2 == 1) else "juggernaut"
				elif i == 1:
					etype = "spitter" if (step % 2 == 1) else "summoner"
				elif i == 2 or i == 3:
					etype = "runner"
				elif i == 4 and step >= 2:
					etype = "heavy"
				var base_hp = 175.0 if etype == "juggernaut" else (120.0 if etype == "heavy" else (60.0 if etype in ["bomber", "spitter", "summoner"] else (26.0 if etype == "runner" else 34.0)))
				spawn_enemy(ex, ez, maxi(10, int(round(base_hp * diff))), etype)
			spawn_barrel_obstacle(side * 0.85, z + 5.2, maxi(12, int(round(28.0 * diff))))
			spawn_tire_obstacle(-side * 1.15, z - 1.2, maxi(45, int(round((180.0 + step * 60.0) * diff))))
		elif pattern == 2:
			# 红蓝数学门（减员惩罚减半，更容易打爆翻蓝！）
			var moving = step >= 4
			var good_types = ["add", "mul", "rate", "dmg"]
			var gt = good_types[randi() % good_types.size()]
			var gv = 2 if gt == "mul" else (randi_range(6, 12) if gt == "add" else randi_range(20, 32))
			var bv = -randi_range(5, 11)
			if randf() < 0.5:
				spawn_math_gate(-2.6, z, "add", bv, moving)
				spawn_math_gate(2.6, z, gt, gv, moving)
			else:
				spawn_math_gate(-2.6, z, gt, gv, moving)
				spawn_math_gate(2.6, z, "add", bv, moving)
		elif pattern == 3:
			# 旋转金属大锯片 + 远程召唤师/毒液狙击 + 玻璃武器箱 / 重装坦克箱
			spawn_saw_trap(z + 3.8, 3.0 if (step % 2 == 1) else -3.0)
			var sniper_type = "summoner" if (step % 2 == 1) else "spitter"
			spawn_enemy(2.6 if (step % 2 == 1) else -2.6, z - 6.5, maxi(18, int(round(62.0 * diff))), sniper_type)
			if not tank_box_spawned and step >= 3 and save_data["gear_tank"] == 0:
				spawn_weapon_box(2.0, z - 4.0, 99, maxi(60, int(round(200.0 * diff))))
				tank_box_spawned = true
			elif next_tier <= 2:
				spawn_weapon_box(-2.0, z - 4.0, next_tier, maxi(50, int(round((150.0 + next_tier * 95.0) * diff))))
				next_tier += 1
			else:
				spawn_tire_obstacle(0.0, z - 4.5, maxi(70, int(round((240.0 + step * 55.0) * diff))))
		else:
			# 金色神秘盲盒门 (?) + 多兵种精锐混编小队
			spawn_math_gate(-2.6, z, "mystery", 1, false)
			spawn_math_gate(2.6, z, "add", randi_range(5, 10), false)
			for i in range(7):
				var et = "juggernaut" if i == 0 else ("summoner" if i == 1 else ("bomber" if i == 2 else ("runner" if i <= 4 else "red")))
				var bhp = 175.0 if et == "juggernaut" else (62.0 if et in ["summoner", "bomber"] else (26.0 if et == "runner" else 36.0))
				spawn_enemy(randf_range(-3.6, 3.6), z - 9.0 + randf_range(-2.5, 2.5), maxi(10, int(round(bhp * diff))), et)

		z -= 25.0
		step += 1

	# 4. 关底双形态 Boss（血量减半，爽快轰杀）
	spawn_enemy(0.0, -stage_length, maxi(600, int(round(2300.0 * diff))), "boss")

	# 5. 初始化小队与永久装备加成
	squad_x = 0.0
	target_x = 0.0
	squad_z = 0.0
	weapon_tier = 0
	is_golden = false
	has_tank = (save_data["gear_tank"] > 0)
	airstrike_charge = 35.0
	fire_rate_mult = 1.0 + (save_data["rate_lv"] - 1) * 0.14
	dmg_mult = (1.0 + (save_data["dmg_lv"] - 1) * 0.18) * (1.35 if save_data["gear_ap"] > 0 else 1.0)
	squad_count = 1 + extra_run_soldiers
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


func spawn_enemy(ex: float, ez: float, hp: int, etype: String) -> void:
	var scn: PackedScene
	match etype:
		"boss": scn = scn_boss_eye if cur_biome["boss_type"] == "eye" else scn_boss_titan
		"heavy": scn = scn_enemy_heavy
		"bomber": scn = scn_enemy_bomber
		"spitter": scn = scn_enemy_spitter
		"runner": scn = scn_enemy_runner
		"summoner": scn = scn_enemy_summoner
		"juggernaut": scn = scn_enemy_juggernaut
		_: scn = scn_enemy_red

	var inst = scn.instantiate()
	inst.position = Vector3(ex, 0, ez)
	world_root.add_child(inst)
	var mats = apply_toon_and_outline(inst)

	var spd = 2.1 if etype == "boss" else (2.4 if etype == "juggernaut" else (2.7 if etype == "heavy" else (4.2 if etype == "bomber" else (5.4 if etype == "runner" else (2.6 if etype in ["spitter", "summoner"] else 3.6)))))
	var e = {
		"node": inst, "x": ex, "z": ez, "hp": hp, "max_hp": hp,
		"speed": spd, "etype": etype,
		"is_boss": etype == "boss", "is_heavy": (etype == "heavy" or etype == "juggernaut"),
		"spit_cd": randf_range(1.2, 2.2),
		"summon_cd": randf_range(2.2, 3.4),
		"mats": mats, "flash": 0.0, "phase": randf() * TAU,
	}
	enemies.append(e)
	if etype == "boss":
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
	squad_badge.visible = squad_count > 1 or state != "home"
	lbl_squad.text = "👥 兵力: %d%s" % [squad_count, " + 🚜" if has_tank else ""]


func update_inrun_hud() -> void:
	lbl_coins.text = str(save_data["coins"] + run_coins)
	lbl_gems.text = str(save_data["gems"])
	lbl_squad.text = "👥 兵力: %d%s" % [squad_count, " + 🚜" if has_tank else ""]
	lbl_weapon.text = "🔫 银白尖刺" if weapon_tier == 0 else ("⚡ 紫电等离子" if weapon_tier == 1 else "👑 黄金加特林")

	if airstrike_charge >= 100.0:
		btn_airstrike.text = "✈️ 呼叫空袭 [E]\n⚡ 已就绪！"
	else:
		btn_airstrike.text = "✈️ 呼叫空袭 (%d%%)\n🎬 看广告秒放" % int(airstrike_charge)


func show_toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_lbl.visible = true
	toast_timer = 2.1


func start_run() -> void:
	if state != "home":
		return
	if ui_shop.visible or ui_settings.visible:
		return
	state = "playing"
	ui_home.visible = false
	ui_inrun.visible = true
	extra_run_soldiers = 0
	play_sfx("gate_good")
	sync_soldiers()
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
	for k in range(6):
		var bx = randf_range(-3.6, 3.6)
		var bz = squad_z - 7.0 - k * 5.0
		spawn_sparks(Vector3(bx, 1.5, bz), Color(1.0, 0.45, 0.12), 18)
		spawn_float_3d(Vector3(bx, 3.0, bz), "💥空袭!", Color(1.0, 0.72, 0.2))
	var strike_dmg = 440.0 * dmg_mult * (1.0 + (save_data["stage"] - 1) * 0.4)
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
	if ad_active or ui_shop.visible or ui_settings.visible or ui_result.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if state == "home":
				var vp = get_viewport().get_visible_rect().size
				# 仅在点击中央桥面安全区域时立即开跑（避免误触四周商业按钮）
				if event.position.y > 140 and event.position.y < vp.y - 195 and event.position.x > 120 and event.position.x < vp.x - 150:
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

	if daily_cd_sec > 0.0:
		daily_cd_sec = maxf(0.0, daily_cd_sec - dt)
		if state == "home":
			update_home_ui()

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

	if has_tank and tank_node and is_instance_valid(tank_node):
		var tx = clamp(squad_x + 2.15, -LANE_LIMIT + 0.4, LANE_LIMIT - 0.4)
		tank_node.position = Vector3(tx, 0.0, squad_z - 0.15)
		if running:
			tank_fire_cd -= dt
			if tank_fire_cd <= 0.0:
				tank_fire_cd = 1.65
				fire_tank_shell(Vector3(tx, 1.25, squad_z - 1.8))

	squad_badge.position = Vector3(squad_x, 2.75, squad_z)
	sun.position = Vector3(squad_x + 14.0, 26.0, squad_z + 14.0)

	shake = maxf(0.0, shake - dt * 20.0)
	if state == "home":
		# 大厅构图对齐参考图：主角完整站立于桥面正中央（约 56% 屏高），完全高于底部 3 张升级卡
		cam.position = Vector3(0.0, 10.2, 13.0)
		cam.look_at(Vector3(0.0, 0.3, -6.2), Vector3.UP)
	else:
		cam.position = Vector3(squad_x * 0.34 + randf_range(-0.1, 0.1) * shake, 9.2 + randf_range(-0.1, 0.1) * shake, squad_z + 12.0)
		cam.look_at(Vector3(squad_x * 0.26, 1.2, squad_z - 14.5), Vector3.UP)

	if running:
		update_firing(dt)
		update_bullets(dt)
		update_enemy_bullets(dt)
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
	bullets.append({"node": b, "x": pos.x, "z": pos.z, "vz": -50.0, "dmg": 185.0 * dmg_mult, "splash": 4.2, "crit": false, "life": 1.1})


func fire_enemy_acid(from_pos: Vector3, target_px: float) -> void:
	var b = MeshInstance3D.new()
	b.mesh = mesh_acid
	b.material_override = mat_acid_orb
	b.position = from_pos
	bullets_root.add_child(b)
	var dx = clamp(target_px - from_pos.x, -4.5, 4.5)
	var vx = dx * 0.85
	enemy_bullets.append({"node": b, "x": from_pos.x, "z": from_pos.z, "vx": vx, "vz": 14.5, "life": 2.4})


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
			var is_crit = (save_data["gear_crit"] > 0 and randf() < 0.30)
			var b = MeshInstance3D.new()
			if weapon_tier == 0:
				b.mesh = mesh_dart
				b.material_override = mat_gold_bolt if is_crit else mat_dart
				b.rotation_degrees.x = -90.0
			elif weapon_tier == 1:
				b.mesh = mesh_plasma
				b.material_override = mat_gold_bolt if is_crit else mat_plasma
				b.rotation_degrees.x = 90.0
			else:
				b.mesh = mesh_plasma
				b.material_override = mat_gold_bolt
				b.rotation_degrees.x = 90.0

			var bx = src.position.x + 0.15 + randf_range(-0.12, 0.12)
			var bz = src.position.z - 0.9
			b.position = Vector3(bx, 1.05, bz)
			bullets_root.add_child(b)
			bullets.append({
				"node": b, "x": bx, "z": bz,
				"vz": -66.0 if weapon_tier >= 1 else -58.0,
				"dmg": per_bullet * (2.2 if is_crit else 1.0),
				"splash": 0.0, "crit": is_crit, "life": 0.85,
			})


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
				var rad = 2.3 if e["is_boss"] else (1.1 if e["is_heavy"] else 0.82)
				if absf(b["z"] - e["z"]) < rad and absf(b["x"] - e["x"]) < rad:
					hit = true
					if b["crit"] and randf() < 0.25:
						spawn_float_3d(Vector3(e["x"], 2.2, e["z"]), "暴击!", Color(1.0, 0.92, 0.20))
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


func update_enemy_bullets(dt: float) -> void:
	for i in range(enemy_bullets.size() - 1, -1, -1):
		var eb = enemy_bullets[i]
		eb["x"] += eb["vx"] * dt
		eb["z"] += eb["vz"] * dt
		eb["life"] -= dt
		eb["node"].position = Vector3(eb["x"], 1.05, eb["z"])
		var hit := false
		if Vector2(eb["x"] - squad_x, eb["z"] - squad_z).length() < 1.35:
			hit = true
			var loss = 1 if save_data["gear_vest"] > 0 else 2
			squad_count = maxi(0, squad_count - loss)
			play_sfx("gate_bad", 1.15)
			shake = 5.0
			spawn_sparks(Vector3(eb["x"], 1.1, eb["z"]), Color(0.32, 1.0, 0.24), 10)
			spawn_float_3d(Vector3(squad_x, 3.1, squad_z), "🧪 -%d" % loss, Color(0.38, 1.0, 0.30))
			sync_soldiers()
			update_inrun_hud()
			if squad_count <= 0:
				end_run(false)
				return
		if hit or eb["life"] <= 0.0 or eb["z"] > squad_z + 4.0:
			eb["node"].queue_free()
			enemy_bullets.remove_at(i)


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
		var b_dmg = 380.0 * (1.0 + (save_data["stage"] - 1) * 0.35)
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
		lbl_combo.text = "🔥 连击 x%d" % combo_count
		lbl_combo.visible = combo_count >= 3
		airstrike_charge = minf(100.0, airstrike_charge + (18.0 if e["is_heavy"] else 5.5))

		# 自爆怪提前击杀会连锁炸伤周围敌军！
		if e["etype"] == "bomber":
			play_sfx("explosion", 1.15, -4.0)
			spawn_sparks(Vector3(e["x"], 1.2, e["z"]), Color(1.0, 0.48, 0.12), 20)
			spawn_float_3d(Vector3(e["x"], 2.4, e["z"]), "💥 连锁引爆!", Color(1.0, 0.62, 0.15))
			var aoed = 140.0 * (1.0 + (save_data["stage"] - 1) * 0.35)
			for sub in enemies.duplicate():
				if Vector2(sub["x"] - e["x"], sub["z"] - e["z"]).length() <= 4.5:
					damage_enemy(sub, aoed)

		var rev = (1.0 + (save_data["rev_lv"] - 1) * 0.2) * (2.0 if ranked_mode else 1.0)
		var base_c = 180.0 if e["is_boss"] else (32.0 if e["etype"] == "juggernaut" else (20.0 if e["is_heavy"] else (14.0 if e["etype"] != "red" else 7.0)))
		run_coins += int(round(base_c * rev))
		spawn_sparks(Vector3(e["x"], 1.1, e["z"]), Color(1.0, 0.3, 0.25), 26 if e["is_boss"] else 6)
		if e["is_boss"]:
			play_sfx("explosion", 0.75, -1.0)
			for k in range(14):
				spawn_3d_coin(e["x"] + randf_range(-2.5, 2.5), e["z"] + randf_range(-2.0, 2.0))
			end_run(true)
		else:
			if e["etype"] == "juggernaut":
				airstrike_charge = minf(100.0, airstrike_charge + 25.0)
				spawn_float_3d(Vector3(e["x"], 2.6, e["z"]), "🔨 精英击破!", Color(1.0, 0.85, 0.2))
				for k in range(5):
					spawn_3d_coin(e["x"] + randf_range(-1.2, 1.2), e["z"] + randf_range(-1.0, 1.0))
			elif e["is_heavy"] or e["etype"] in ["bomber", "summoner"] or randf() < 0.35:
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
			g["x"] = clamp(g["base_x"] + sin(time_acc * 2.1 + g["phase"]) * 1.7, -LANE_LIMIT + 1.8, LANE_LIMIT - 1.8)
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
			var raw_loss = maxi(1, int(ceil(float(squad_count) * 0.22)))
			var loss = maxi(1, int(ceil(float(raw_loss) * (0.5 if save_data["gear_vest"] > 0 else 1.0))))
			squad_count = maxi(0, squad_count - loss)
			play_sfx("gate_bad", 1.25)
			shake = 7.0
			spawn_float_3d(Vector3(squad_x, 3.2, squad_z), "🪚 -%d" % loss, Color(1.0, 0.28, 0.28))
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
			if e["etype"] == "spitter" and dist_z > 11.0 and dist_z < 26.0:
				# 远程毒液怪停在中距喷射酸液弹！
				e["spit_cd"] -= dt
				if e["spit_cd"] <= 0.0:
					e["spit_cd"] = 2.1
					fire_enemy_acid(Vector3(e["x"], 1.2, e["z"] + 0.5), squad_x)
				e["node"].position = Vector3(e["x"], absf(sin(time_acc * 7.0 + e["phase"])) * 0.08, e["z"])
			elif e["etype"] == "summoner" and dist_z > 13.0 and dist_z < 28.0:
				# 暗影祭司悬浮施法，周期召唤 2 名红衣小兵！
				e["summon_cd"] -= dt
				if e["summon_cd"] <= 0.0:
					e["summon_cd"] = 3.6
					spawn_sparks(Vector3(e["x"], 1.8, e["z"]), Color(0.2, 0.96, 1.0), 10)
					spawn_float_3d(Vector3(e["x"], 2.6, e["z"]), "✨ 召唤!", Color(0.35, 0.96, 1.0))
					for k in [-1.0, 1.0]:
						spawn_enemy(clamp(e["x"] + k * 1.1, -LANE_LIMIT, LANE_LIMIT), e["z"] + 1.2, 16, "red")
				e["node"].position = Vector3(e["x"], 0.25 + sin(time_acc * 5.0 + e["phase"]) * 0.14, e["z"])
			else:
				var dx = squad_x - e["x"]
				var dz = squad_z - e["z"]
				var len_d = maxf(0.01, sqrt(dx * dx + dz * dz))
				var zig = (sin(time_acc * 6.5 + e["phase"]) * 2.8) if e["etype"] == "runner" else 0.0
				e["x"] = clamp(e["x"] + ((dx / len_d) * e["speed"] + zig) * dt, -LANE_LIMIT, LANE_LIMIT)
				e["z"] += (dz / len_d) * e["speed"] * dt
				var hop = absf(sin(time_acc * 11.0 + e["phase"])) * (0.32 if e["is_boss"] else 0.14)
				e["node"].position = Vector3(e["x"], hop, e["z"])

		if e["is_boss"] and state == "boss":
			boss_hp_bar.value = clampf(float(e["hp"]) / float(e["max_hp"]) * 100.0, 0.0, 100.0)
			boss_hp_lbl.text = "💀 %s   HP %d / %d" % [cur_biome["boss_name"], maxi(0, int(ceil(e["hp"]))), e["max_hp"]]

		var hit_r = 2.5 if e["is_boss"] else (1.3 if e["is_heavy"] else 1.15)
		if Vector2(e["x"] - squad_x, e["z"] - squad_z).length() < hit_r:
			var vest_mult = 0.5 if save_data["gear_vest"] > 0 else 1.0
			if e["is_boss"]:
				squad_count = maxi(0, squad_count - maxi(1, int(ceil(3.0 * vest_mult))))
				e["z"] -= 2.2
				shake = 10.0
			elif e["etype"] == "bomber":
				var bl = maxi(1, int(ceil(3.0 * vest_mult)))
				squad_count = maxi(0, squad_count - bl)
				play_sfx("explosion", 1.0, -3.0)
				spawn_sparks(Vector3(e["x"], 1.2, e["z"]), Color(1.0, 0.45, 0.12), 20)
				spawn_float_3d(Vector3(squad_x, 3.2, squad_z), "💣 -%d" % bl, Color(1.0, 0.42, 0.14))
				enemies.remove_at(i)
				e["node"].queue_free()
				shake = 9.0
			else:
				var loss = 2 if e["is_heavy"] else 1
				squad_count = maxi(0, squad_count - loss)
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
			var rev = (1.0 + (save_data["rev_lv"] - 1) * 0.2) * (2.0 if ranked_mode else 1.0)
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
		# 截第一张：1:1 商业化大厅 UI + 桥面全景
		get_viewport().get_texture().get_image().save_png(capture_dir.path_join("realwar_v3_home.png"))
		open_shop_modal()
		capture_step = 1
		capture_frames = 0
	elif capture_step == 1 and capture_frames >= 10:
		# 截第二张：永久军备商店 (GEAR SHOP)
		get_viewport().get_texture().get_image().save_png(capture_dir.path_join("realwar_v3_shop.png"))
		ui_shop.visible = false
		start_run()
		squad_count = 10
		weapon_tier = 1
		attach_ally_tank()
		sync_soldiers()
		update_inrun_hud()
		# 在前方展示全套新怪物阵容（钢铁巨锤狂战士 / 暗影召唤师 / 极速魔犬 / 橙色自爆怪 / 绿色毒液怪 + 酸液弹）
		spawn_enemy(-2.4, -44.0, 50, "bomber")
		spawn_enemy(2.4, -48.0, 48, "spitter")
		spawn_enemy(-0.6, -49.0, 55, "summoner")
		spawn_enemy(0.9, -45.5, 110, "juggernaut")
		spawn_enemy(-1.6, -42.0, 22, "runner")
		spawn_enemy(1.6, -42.5, 22, "runner")
		fire_enemy_acid(Vector3(2.4, 1.2, -46.0), 0.2)
		target_x = 0.6
		capture_step = 2
		capture_frames = 0
	elif capture_step == 2 and capture_frames >= 125:
		# 截第三张：激战画面（自爆怪 + 毒液怪酸液弹 + 装甲坦克 + 极简进度条 HUD）
		get_viewport().get_texture().get_image().save_png(capture_dir.path_join("realwar_v3_combat.png"))
		get_tree().quit()


# ==============================================================================
# 商业广告 / 钻石 / 排位 / 每日奖励 / 结算回调
# ==============================================================================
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


func _on_ad_coins_pressed() -> void:
	open_ad_modal(func():
		save_data["coins"] += 600
		persist_save()
		play_sfx("win")
		update_home_ui()
		show_toast("🪙 广告奖励到账：+600 金币！")
	)


func _on_ad_gems_pressed() -> void:
	open_ad_modal(func():
		save_data["gems"] += 3
		persist_save()
		play_sfx("weapon_unlock")
		update_home_ui()
		show_toast("💎 广告奖励到账：+3 钻石！")
	)


func _on_add_soldier_pressed() -> void:
	if save_data["gems"] >= 1:
		save_data["gems"] -= 1
		extra_run_soldiers += 5
		persist_save()
		play_sfx("gate_good")
		prepare_stage()
		show_toast("🪖 本局出击兵力 +5（仅限本局）！")
	else:
		open_ad_modal(func():
			extra_run_soldiers += 5
			play_sfx("gate_good")
			prepare_stage()
			show_toast("🪖 广告支援：本局出击兵力 +5！")
		)


func _on_ranked_toggled() -> void:
	ranked_mode = not ranked_mode
	play_sfx("gate_tick", 1.2 if ranked_mode else 0.85)
	prepare_stage()
	show_toast("★ 排位高难模式开启（收益×2 + 过关送钻石）！" if ranked_mode else "已切换回普通模式")


func _on_daily_claim_pressed() -> void:
	if daily_cd_sec > 0.0 or save_data["daily_claimed"] > 0:
		return
	save_data["coins"] += 600
	save_data["gems"] += 1
	save_data["daily_claimed"] = 1
	daily_cd_sec = 51184.0
	persist_save()
	play_sfx("win")
	update_home_ui()
	show_toast("🎁 每日奖励已领取：+600 🪙  +1 💎！")


func end_run(won: bool) -> void:
	state = "ended"
	last_won = won
	boss_bar_panel.visible = false
	var rev = (1.0 + (save_data["rev_lv"] - 1) * 0.2) * (2.0 if ranked_mode else 1.0)
	var bonus = int(round((140.0 + save_data["stage"] * 50.0) * rev)) if won else 0
	last_reward = run_coins + bonus
	save_data["coins"] += last_reward
	if won:
		save_data["stage"] += 1
		if ranked_mode:
			save_data["gems"] += 1
		play_sfx("win")
	else:
		play_sfx("gate_bad")
	persist_save()

	lbl_res_title.text = "🏆 关卡胜利！" if won else "💀 挑战失败"
	lbl_res_sub.text = ("轰爆【%s】%s！" % [cur_biome["boss_name"], " · 排位奖励 +1💎" if ranked_mode else ""]) if won else "关卡火力凶猛！看广告空投坦克+20黄金战士直接反杀！"
	lbl_res_stats.text = "击杀: %d   |   金币: +%d 🪙" % [run_kills, last_reward]
	btn_res_ad.text = "🎬 看广告金币 ×3" if won else "🎬 看广告空投坦克+20兵复活"
	btn_res_next.text = ("进入第 %d 关 ▶" % save_data["stage"]) if won else "返回升级大厅"
	ui_result.visible = true


func _on_res_next_pressed() -> void:
	ui_result.visible = false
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
