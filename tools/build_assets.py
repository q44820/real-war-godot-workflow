"""
Blender 5.x/4.x Headless Python 建模脚本
为《真·末日军团 (Real War Godot 4)》批量生成风格统一、比例扎实、带精致 Bevel/胎纹/装备细节的卡通低多边形 .glb 模型
运行方式: blender --background --python build_assets.py
"""
import math
import os
import bpy
from mathutils import Vector

OUT_DIR = r"D:\GameDev\RealWarGodot\assets\models"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.0, roughness=0.55, emit=None, emit_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if emit and emit_strength > 0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
                bsdf.inputs["Emission Strength"].default_value = emit_strength
            elif "Emission" in bsdf.inputs:
                bsdf.inputs["Emission"].default_value = (*emit, 1.0)
    return mat


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def add_bevel(obj, width=0.035, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def shade_smooth_safe(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel=0.03):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        add_bevel(obj, width=bevel, segments=2)
    if mat:
        assign_mat(obj, mat)
    return obj


def add_cyl(name, radius, depth, loc, rot=(0, 0, 0), verts=16, mat=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    shade_smooth_safe(obj)
    if mat:
        assign_mat(obj, mat)
    return obj


def add_sphere(name, radius, loc, scale=(1, 1, 1), segs=16, mat=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=10, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    shade_smooth_safe(obj)
    if mat:
        assign_mat(obj, mat)
    return obj


def add_cone(name, radius, depth, loc, rot=(0, 0, 0), verts=14, mat=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=0.0, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    shade_smooth_safe(obj)
    if mat:
        assign_mat(obj, mat)
    return obj


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"[EXPORTED] {path} ({os.path.getsize(path)} bytes)")


def build_soldier(filename, golden=False):
    """原版《Real War: Not Fake》同款 3.5 头身结实卡通特种兵（普通蓝衣 / 黄金觉醒版）"""
    clear_scene()
    if golden:
        m_jacket = make_mat("GoldArmor", (1.0, 0.84, 0.12), metallic=0.35, roughness=0.28, emit=(1.0, 0.82, 0.1), emit_strength=0.45)
        m_vest = make_mat("GoldVest", (0.95, 0.65, 0.05), metallic=0.45, roughness=0.3)
        m_pants = make_mat("GoldPants", (1.0, 0.76, 0.08), metallic=0.3, roughness=0.32)
        m_skin = make_mat("GoldSkin", (1.0, 0.9, 0.45), roughness=0.4)
        m_hair = make_mat("GoldHelm", (1.0, 0.94, 0.55), metallic=0.5, roughness=0.25)
        m_boot = make_mat("GoldBoot", (0.28, 0.22, 0.12), roughness=0.5)
        m_gun = make_mat("PlasmaGun", (0.14, 0.12, 0.22), metallic=0.75, roughness=0.25)
        m_glow = make_mat("PlasmaGlow", (0.65, 0.25, 1.0), emit=(0.65, 0.25, 1.0), emit_strength=2.2)
    else:
        m_jacket = make_mat("Jacket", (0.82, 0.86, 0.90), roughness=0.6)
        m_vest = make_mat("TacticalVest", (0.15, 0.46, 0.86), roughness=0.48)
        m_pants = make_mat("BluePants", (0.14, 0.52, 0.92), roughness=0.55)
        m_skin = make_mat("Skin", (0.98, 0.78, 0.62), roughness=0.65)
        m_hair = make_mat("Hair", (0.34, 0.21, 0.12), roughness=0.7)
        m_boot = make_mat("Boots", (0.15, 0.17, 0.21), roughness=0.5)
        m_gun = make_mat("GunMetal", (0.18, 0.21, 0.26), metallic=0.7, roughness=0.3)
        m_glow = make_mat("ScopeGlow", (0.15, 0.9, 1.0), emit=(0.15, 0.9, 1.0), emit_strength=1.5)

    # 注意：Blender 中 Y 轴向前(+Y)导出到 glTF/Godot 会映射为 -Z（朝跑道前方！），Z 轴向上映射为 Godot +Y
    # 腿部与军靴（微微迈步姿态）
    add_box("Boot_L", (0.22, 0.30, 0.18), (-0.17, 0.05, 0.09), mat=m_boot, bevel=0.03)
    add_box("Boot_R", (0.22, 0.30, 0.18), (0.17, -0.06, 0.09), mat=m_boot, bevel=0.03)
    add_box("Leg_L", (0.20, 0.22, 0.44), (-0.17, 0.03, 0.38), rot=(0.12, 0, 0), mat=m_pants, bevel=0.035)
    add_box("Leg_R", (0.20, 0.22, 0.44), (0.17, -0.04, 0.38), rot=(-0.12, 0, 0), mat=m_pants, bevel=0.035)

    # 胯部与上身夹克 + 战术防弹背心
    add_box("Pelvis", (0.52, 0.30, 0.18), (0, 0, 0.62), mat=m_pants, bevel=0.03)
    add_box("Torso", (0.58, 0.36, 0.56), (0, 0, 0.96), mat=m_jacket, bevel=0.05)
    add_box("VestFront", (0.48, 0.40, 0.44), (0, 0.01, 0.97), mat=m_vest, bevel=0.04)
    # 战术弹匣包
    add_box("Pouch_L", (0.14, 0.10, 0.16), (-0.12, 0.22, 0.88), mat=m_boot, bevel=0.02)
    add_box("Pouch_R", (0.14, 0.10, 0.16), (0.12, 0.22, 0.88), mat=m_boot, bevel=0.02)
    # 战术背包
    add_box("Backpack", (0.38, 0.20, 0.42), (0, -0.24, 0.98), mat=m_vest, bevel=0.04)

    # 结实卡通头部 + 棕发/战术帽 + 护目镜
    add_sphere("Head", 0.27, (0, 0.02, 1.48), scale=(1.02, 1.0, 1.04), mat=m_skin)
    add_sphere("Helmet", 0.295, (0, -0.01, 1.56), scale=(1.04, 1.06, 0.82), mat=m_hair)
    add_box("Visor", (0.34, 0.12, 0.11), (0, 0.24, 1.52), mat=m_glow, bevel=0.025)

    # 向前端枪双臂
    add_box("Arm_L", (0.18, 0.44, 0.18), (-0.34, 0.16, 1.02), rot=(0, 0, -0.35), mat=m_jacket, bevel=0.035)
    add_box("Arm_R", (0.18, 0.44, 0.18), (0.34, 0.16, 1.02), rot=(0, 0, 0.18), mat=m_jacket, bevel=0.035)
    add_sphere("Hand_L", 0.09, (-0.18, 0.38, 1.0), mat=m_skin)
    add_sphere("Hand_R", 0.09, (0.24, 0.36, 1.0), mat=m_skin)

    # 精雕突击步枪（朝 +Y 前方瞄准）
    add_box("GunBody", (0.14, 0.72, 0.18), (0.16, 0.54, 1.02), mat=m_gun, bevel=0.02)
    add_cyl("GunBarrel", 0.042, 0.42, (0.16, 1.04, 1.05), rot=(math.pi / 2, 0, 0), mat=m_gun)
    add_box("GunMag", (0.09, 0.14, 0.28), (0.16, 0.62, 0.84), rot=(-0.2, 0, 0), mat=m_gun, bevel=0.015)
    add_box("GunScope", (0.09, 0.26, 0.09), (0.16, 0.56, 1.15), mat=m_glow, bevel=0.015)

    export_glb(filename)


def build_enemy_red():
    """原版同款鲜艳猩红敌军冲锋兵（肉色双臂挥舞向前扑击，面朝 -Y 迎向玩家！）"""
    clear_scene()
    m_red = make_mat("EnemyRed", (0.92, 0.14, 0.16), roughness=0.48)
    m_dark = make_mat("EnemyDark", (0.22, 0.06, 0.08), roughness=0.55)
    m_skin = make_mat("EnemySkin", (0.94, 0.72, 0.58), roughness=0.65)
    m_eye = make_mat("EnemyEye", (1.0, 0.92, 0.2), emit=(1.0, 0.88, 0.15), emit_strength=2.0)

    # 面向 -Y（导出后在 Godot 中面向 +Z 朝玩家冲锋！）
    add_box("Foot_L", (0.22, 0.28, 0.16), (-0.18, -0.05, 0.08), mat=m_dark, bevel=0.03)
    add_box("Foot_R", (0.22, 0.28, 0.16), (0.18, 0.05, 0.08), mat=m_dark, bevel=0.03)
    add_box("Leg_L", (0.20, 0.22, 0.44), (-0.18, -0.03, 0.36), mat=m_dark, bevel=0.035)
    add_box("Leg_R", (0.20, 0.22, 0.44), (0.18, 0.03, 0.36), mat=m_dark, bevel=0.035)

    add_box("Torso", (0.64, 0.38, 0.58), (0, 0, 0.92), mat=m_red, bevel=0.05)
    add_box("Shoulder_L", (0.22, 0.28, 0.22), (-0.40, 0, 1.12), mat=m_red, bevel=0.04)
    add_box("Shoulder_R", (0.22, 0.28, 0.22), (0.40, 0, 1.12), mat=m_red, bevel=0.04)

    # 肉色前伸双臂
    add_box("Arm_L", (0.17, 0.48, 0.17), (-0.40, -0.24, 1.02), rot=(0.2, 0, 0), mat=m_skin, bevel=0.03)
    add_box("Arm_R", (0.17, 0.48, 0.17), (0.40, -0.24, 1.02), rot=(0.2, 0, 0), mat=m_skin, bevel=0.03)

    # 猩红头罩 + 凶狠亮眼
    add_sphere("Head", 0.28, (0, -0.02, 1.46), mat=m_red)
    add_box("Eye_L", (0.10, 0.06, 0.07), (-0.10, -0.26, 1.48), mat=m_eye, bevel=0.01)
    add_box("Eye_R", (0.10, 0.06, 0.07), (0.10, -0.26, 1.48), mat=m_eye, bevel=0.01)

    export_glb("enemy_red.glb")


def build_tire_stack():
    """原版标志性巨型越野轮胎堆（立体 16 块深胎纹 + 金属轮毂 + 6 螺栓）"""
    clear_scene()
    m_rubber = make_mat("TireRubber", (0.11, 0.12, 0.14), roughness=0.78)
    m_rim = make_mat("TireRim", (0.68, 0.72, 0.78), metallic=0.75, roughness=0.28)
    m_bolt = make_mat("TireBolt", (0.24, 0.27, 0.32), metallic=0.85, roughness=0.25)

    for layer in range(2):
        z_off = 0.34 + layer * 0.66
        x_off = 0.08 if layer == 1 else 0.0
        # 轮胎主体环形
        bpy.ops.mesh.primitive_torus_add(
            major_radius=0.78,
            minor_radius=0.33,
            major_segments=24,
            minor_segments=12,
            location=(x_off, 0, z_off),
        )
        t = bpy.context.active_object
        t.name = f"TireBody_{layer}"
        shade_smooth_safe(t)
        assign_mat(t, m_rubber)

        # 16 块立体越野深花纹胎块
        for i in range(16):
            a = (i * math.pi * 2) / 16.0
            lx = x_off + math.cos(a) * 1.07
            ly = math.sin(a) * 1.07
            add_box(f"Lug_{layer}_{i}", (0.14, 0.22, 0.56), (lx, ly, z_off), rot=(0, 0, a), mat=m_rubber, bevel=0.02)

        # 金属轮毂与 6 颗螺栓
        add_cyl(f"Rim_{layer}", 0.52, 0.44, (x_off, 0, z_off), verts=18, mat=m_rim)
        add_cyl(f"Hub_{layer}", 0.16, 0.52, (x_off, 0, z_off), verts=12, mat=m_bolt)
        for b in range(6):
            ba = (b * math.pi * 2) / 6.0
            add_cyl(f"Bolt_{layer}_{b}", 0.045, 0.50, (x_off + math.cos(ba) * 0.30, math.sin(ba) * 0.30, z_off), verts=8, mat=m_bolt)

    export_glb("tire_stack.glb")


def build_gold_coin():
    """原版标志性 3D 旋转大金币（凸起镶边 + 浮雕五角星）"""
    clear_scene()
    m_gold = make_mat("CoinGold", (1.0, 0.80, 0.10), metallic=0.82, roughness=0.22, emit=(0.8, 0.55, 0.05), emit_strength=0.25)
    m_star = make_mat("CoinStar", (1.0, 0.93, 0.42), metallic=0.9, roughness=0.16, emit=(1.0, 0.86, 0.2), emit_strength=0.5)

    # 竖立金币（绕 Z 轴旋转展示最帅）
    add_cyl("CoinDisc", 0.56, 0.13, (0, 0, 0.58), rot=(math.pi / 2, 0, 0), verts=24, mat=m_gold)
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.54,
        minor_radius=0.075,
        major_segments=24,
        minor_segments=10,
        location=(0, 0, 0.58),
        rotation=(math.pi / 2, 0, 0),
    )
    rim = bpy.context.active_object
    shade_smooth_safe(rim)
    assign_mat(rim, m_star)

    # 正反面中央菱星浮雕
    add_box("Emblem1", (0.26, 0.18, 0.26), (0, 0, 0.58), rot=(0, math.pi / 4, 0), mat=m_star, bevel=0.02)
    export_glb("gold_coin.glb")


def build_gatling():
    """玻璃武器箱展示用：六管蓝火加特林"""
    clear_scene()
    m_dark = make_mat("GatDark", (0.16, 0.20, 0.26), metallic=0.75, roughness=0.28)
    m_steel = make_mat("GatSteel", (0.48, 0.56, 0.66), metallic=0.85, roughness=0.22)
    m_glow = make_mat("GatGlow", (0.18, 0.95, 1.0), emit=(0.18, 0.95, 1.0), emit_strength=2.0)

    add_cyl("Drum", 0.30, 0.58, (0, -0.32, 0.6), rot=(math.pi / 2, 0, 0), mat=m_dark)
    add_box("Handle", (0.14, 0.44, 0.12), (0, -0.25, 0.98), mat=m_dark, bevel=0.02)
    for i in range(6):
        a = (i * math.pi * 2) / 6.0
        add_cyl(f"Barrel_{i}", 0.042, 1.15, (math.cos(a) * 0.15, 0.48, 0.6 + math.sin(a) * 0.15), rot=(math.pi / 2, 0, 0), verts=10, mat=m_steel)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.20, minor_radius=0.045, location=(0, 0.85, 0.6), rotation=(math.pi / 2, 0, 0))
    assign_mat(bpy.context.active_object, m_glow)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.20, minor_radius=0.045, location=(0, 0.25, 0.6), rotation=(math.pi / 2, 0, 0))
    assign_mat(bpy.context.active_object, m_glow)

    export_glb("weapon_gatling.glb")


def build_boss_titan():
    """原版风关底巨型红帽/猩红重装魔王 Boss（面朝 -Y 迎击玩家）"""
    clear_scene()
    m_armor = make_mat("BossArmor", (0.94, 0.95, 0.98), roughness=0.45)
    m_crimson = make_mat("BossCrimson", (0.88, 0.12, 0.18), roughness=0.4)
    m_dark = make_mat("BossDark", (0.16, 0.17, 0.22), metallic=0.65, roughness=0.35)
    m_eye = make_mat("BossEye", (1.0, 0.25, 0.12), emit=(1.0, 0.2, 0.1), emit_strength=3.0)
    m_gold = make_mat("BossGold", (1.0, 0.78, 0.12), metallic=0.8, roughness=0.25)

    # 巨型下盘与战靴
    add_box("Boot_L", (0.55, 0.75, 0.42), (-0.52, -0.05, 0.21), mat=m_dark, bevel=0.06)
    add_box("Boot_R", (0.55, 0.75, 0.42), (0.52, 0.05, 0.21), mat=m_dark, bevel=0.06)
    add_box("Leg_L", (0.48, 0.52, 1.05), (-0.52, 0, 0.92), mat=m_dark, bevel=0.07)
    add_box("Leg_R", (0.48, 0.52, 1.05), (0.52, 0, 0.92), mat=m_dark, bevel=0.07)

    # 壮硕白甲胸膛 + 猩红重装肩铠 + 黄金胸核
    add_box("Chest", (1.58, 0.98, 1.48), (0, 0, 2.15), mat=m_armor, bevel=0.14)
    add_box("Belt", (1.64, 1.02, 0.28), (0, 0, 1.48), mat=m_crimson, bevel=0.05)
    add_sphere("Core", 0.34, (0, -0.45, 2.25), mat=m_eye)

    # 巨型护肩与双拳
    add_sphere("Pauldron_L", 0.52, (-1.05, 0, 2.65), scale=(1.1, 1.0, 0.95), mat=m_crimson)
    add_sphere("Pauldron_R", 0.52, (1.05, 0, 2.65), scale=(1.1, 1.0, 0.95), mat=m_crimson)
    add_box("Arm_L", (0.46, 0.48, 1.15), (-1.12, -0.18, 1.92), rot=(0.25, 0, 0.12), mat=m_armor, bevel=0.08)
    add_box("Arm_R", (0.46, 0.48, 1.15), (1.12, -0.18, 1.92), rot=(0.25, 0, -0.12), mat=m_armor, bevel=0.08)
    add_box("Fist_L", (0.56, 0.58, 0.56), (-1.18, -0.42, 1.25), mat=m_dark, bevel=0.09)
    add_box("Fist_R", (0.56, 0.58, 0.56), (1.18, -0.42, 1.25), mat=m_dark, bevel=0.09)

    # 巨首 + 原版红毛线帽/战盔 + 双角 + 炽红巨眼
    add_sphere("Head", 0.62, (0, -0.05, 3.32), mat=m_dark)
    add_sphere("Beanie", 0.68, (0, 0.04, 3.62), scale=(1.02, 1.04, 0.86), mat=m_crimson)
    add_sphere("Pom", 0.22, (0, 0.12, 4.22), mat=m_gold)
    add_box("VisorEye", (0.76, 0.18, 0.22), (0, -0.58, 3.34), mat=m_eye, bevel=0.04)

    export_glb("boss_titan.glb")


def build_tank_ally():
    """重装蓝灰支援装甲坦克（召唤后伴随军团推进并轰射重型爆破炮弹！）"""
    clear_scene()
    m_hull = make_mat("TankHull", (0.16, 0.48, 0.88), metallic=0.35, roughness=0.4)
    m_dark = make_mat("TankDark", (0.14, 0.17, 0.22), metallic=0.6, roughness=0.45)
    m_steel = make_mat("TankSteel", (0.58, 0.65, 0.74), metallic=0.75, roughness=0.28)
    m_glow = make_mat("TankGlow", (0.2, 0.95, 1.0), emit=(0.2, 0.95, 1.0), emit_strength=2.2)

    # 左右履带
    add_box("Track_L", (0.42, 2.35, 0.56), (-0.86, 0, 0.28), mat=m_dark, bevel=0.08)
    add_box("Track_R", (0.42, 2.35, 0.56), (0.86, 0, 0.28), mat=m_dark, bevel=0.08)
    # 车体主装甲
    add_box("Hull", (1.42, 2.15, 0.58), (0, 0, 0.62), mat=m_hull, bevel=0.07)
    add_box("FrontPlate", (1.32, 0.45, 0.36), (0, 1.05, 0.54), rot=(0.45, 0, 0), mat=m_steel, bevel=0.04)
    # 炮塔 + 粗长主炮管（朝 +Y 前方）
    add_box("Turret", (1.06, 1.18, 0.52), (0, -0.05, 1.14), mat=m_hull, bevel=0.08)
    add_cyl("Cannon", 0.14, 1.95, (0, 1.35, 1.18), rot=(math.pi / 2, 0, 0), verts=14, mat=m_steel)
    add_cyl("MuzzleBrake", 0.20, 0.28, (0, 2.32, 1.18), rot=(math.pi / 2, 0, 0), verts=14, mat=m_dark)
    add_box("Optics", (0.48, 0.18, 0.16), (0, 0.52, 1.44), mat=m_glow, bevel=0.03)
    export_glb("tank_ally.glb")


def build_saw_blade():
    """左右横扫跑道的巨型旋转金属大锯片机关"""
    clear_scene()
    m_steel = make_mat("SawSteel", (0.78, 0.82, 0.88), metallic=0.88, roughness=0.2)
    m_red = make_mat("SawHub", (0.92, 0.16, 0.18), metallic=0.4, roughness=0.35)
    m_warn = make_mat("SawWarn", (1.0, 0.78, 0.12), roughness=0.4)

    add_cyl("SawDisc", 1.25, 0.12, (0, 0, 0.55), verts=24, mat=m_steel)
    add_cyl("SawHub", 0.38, 0.26, (0, 0, 0.55), verts=16, mat=m_red)
    add_cyl("SawPost", 0.18, 0.6, (0, 0, 0.25), verts=12, mat=m_warn)
    # 12 颗锐利锯齿
    for i in range(12):
        a = (i * math.pi * 2) / 12.0
        add_box(f"Tooth_{i}", (0.34, 0.22, 0.11), (math.cos(a) * 1.32, math.sin(a) * 1.32, 0.55), rot=(0, 0, a + 0.35), mat=m_steel, bevel=0.015)
    export_glb("saw_blade.glb")


def build_explosive_barrel():
    """高辨识度红黄爆炸油桶"""
    clear_scene()
    m_red = make_mat("BarrelRed", (0.90, 0.14, 0.16), metallic=0.35, roughness=0.36)
    m_yel = make_mat("BarrelYel", (1.0, 0.80, 0.12), roughness=0.4)
    m_dark = make_mat("BarrelRim", (0.20, 0.22, 0.26), metallic=0.75, roughness=0.3)

    add_cyl("Body", 0.66, 1.56, (0, 0, 0.78), verts=20, mat=m_red)
    add_cyl("Band", 0.68, 0.34, (0, 0, 0.78), verts=20, mat=m_yel)
    for rz in [0.08, 0.52, 1.04, 1.48]:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.67, minor_radius=0.045, major_segments=20, minor_segments=8, location=(0, 0, rz))
        assign_mat(bpy.context.active_object, m_dark)
    export_glb("explosive_barrel.glb")


def build_enemy_heavy():
    """紫色重装防爆盾兵（高血量、举钢盾冲锋，打爆掉大把金币）"""
    clear_scene()
    m_purp = make_mat("HeavyPurp", (0.58, 0.18, 0.82), roughness=0.42)
    m_dark = make_mat("HeavyDark", (0.16, 0.14, 0.22), metallic=0.55, roughness=0.4)
    m_shield = make_mat("HeavyShield", (0.32, 0.36, 0.44), metallic=0.82, roughness=0.25)
    m_eye = make_mat("HeavyEye", (1.0, 0.35, 0.15), emit=(1.0, 0.3, 0.1), emit_strength=2.5)

    add_box("Leg_L", (0.28, 0.30, 0.56), (-0.24, 0, 0.28), mat=m_dark, bevel=0.04)
    add_box("Leg_R", (0.28, 0.30, 0.56), (0.24, 0, 0.28), mat=m_dark, bevel=0.04)
    add_box("Torso", (0.86, 0.54, 0.78), (0, 0, 0.96), mat=m_purp, bevel=0.07)
    add_sphere("Head", 0.34, (0, -0.02, 1.62), mat=m_dark)
    add_box("Visor", (0.44, 0.12, 0.12), (0, -0.32, 1.64), mat=m_eye, bevel=0.02)
    # 前方巨型防爆钢盾（朝 -Y 迎向玩家）
    add_box("Shield", (0.98, 0.14, 1.32), (0, -0.56, 0.88), mat=m_shield, bevel=0.04)
    add_box("ShieldTrim", (0.64, 0.17, 0.22), (0, -0.58, 1.18), mat=m_eye, bevel=0.02)
    export_glb("enemy_heavy.glb")


def build_boss_eye():
    """原版第 2 种经典关底 Boss：巨型悬浮猩红触手独眼怪"""
    clear_scene()
    m_white = make_mat("EyeWhite", (0.96, 0.96, 0.98), roughness=0.35)
    m_red = make_mat("EyeRed", (0.88, 0.12, 0.18), roughness=0.4)
    m_iris = make_mat("EyeIris", (1.0, 0.22, 0.10), emit=(1.0, 0.18, 0.08), emit_strength=3.0)
    m_pupil = make_mat("EyePupil", (0.06, 0.05, 0.08), roughness=0.2)

    add_sphere("MainEye", 1.55, (0, 0, 2.55), segs=24, mat=m_white)
    add_sphere("Iris", 0.78, (0, -1.18, 2.55), scale=(1.0, 0.55, 1.0), mat=m_iris)
    add_sphere("Pupil", 0.36, (0, -1.52, 2.55), scale=(1.0, 0.45, 1.0), mat=m_pupil)
    # 6 条环绕触手
    for i in range(6):
        a = (i * math.pi * 2) / 6.0
        tx = math.cos(a) * 1.45
        ty = math.sin(a) * 1.15
        add_cyl(f"TentacleA_{i}", 0.24, 1.5, (tx, ty, 1.55), rot=(0.35 * math.sin(a), -0.35 * math.cos(a), 0), verts=12, mat=m_red)
        add_cyl(f"TentacleB_{i}", 0.16, 1.2, (tx * 1.25, ty * 1.25, 0.65), rot=(-0.25 * math.sin(a), 0.25 * math.cos(a), 0), verts=10, mat=m_red)
    export_glb("boss_eye.glb")


def build_enemy_bomber():
    """橙红自爆巨胖丧尸（圆滚滚发光毒囊巨腹，靠近引爆，优先集火可炸伤周围敌军！）"""
    clear_scene()
    m_body = make_mat("BomberBody", (0.86, 0.28, 0.14), roughness=0.5)
    m_sac = make_mat("BomberSac", (1.0, 0.72, 0.12), emit=(1.0, 0.55, 0.08), emit_strength=2.2)
    m_dark = make_mat("BomberDark", (0.22, 0.10, 0.08), roughness=0.6)

    add_box("Leg_L", (0.28, 0.30, 0.44), (-0.28, 0, 0.22), mat=m_dark, bevel=0.04)
    add_box("Leg_R", (0.28, 0.30, 0.44), (0.28, 0, 0.22), mat=m_dark, bevel=0.04)
    # 巨型发光自爆肚囊
    add_sphere("Belly", 0.72, (0, -0.08, 0.98), scale=(1.05, 1.0, 0.92), mat=m_sac)
    add_sphere("Back", 0.62, (0, 0.16, 1.05), scale=(1.02, 0.85, 0.95), mat=m_body)
    add_sphere("Head", 0.28, (0, -0.18, 1.62), mat=m_body)
    add_box("Arm_L", (0.22, 0.48, 0.22), (-0.64, -0.22, 1.08), mat=m_body, bevel=0.04)
    add_box("Arm_R", (0.22, 0.48, 0.22), (0.64, -0.22, 1.08), mat=m_body, bevel=0.04)
    export_glb("enemy_bomber.glb")


def build_enemy_spitter():
    """幽绿远程毒液喷吐怪（远距离发射毒液球逼迫左右走位闪避！）"""
    clear_scene()
    m_green = make_mat("SpitGreen", (0.16, 0.78, 0.32), roughness=0.45)
    m_acid = make_mat("SpitAcid", (0.52, 1.0, 0.18), emit=(0.45, 1.0, 0.15), emit_strength=2.4)
    m_dark = make_mat("SpitDark", (0.10, 0.26, 0.14), roughness=0.55)

    add_box("Leg_L", (0.18, 0.22, 0.48), (-0.18, 0, 0.24), mat=m_dark, bevel=0.03)
    add_box("Leg_R", (0.18, 0.22, 0.48), (0.18, 0, 0.24), mat=m_dark, bevel=0.03)
    add_box("Torso", (0.52, 0.34, 0.62), (0, 0, 0.82), mat=m_green, bevel=0.05)
    add_sphere("AcidBack", 0.34, (0, 0.24, 0.98), mat=m_acid)
    add_sphere("Head", 0.30, (0, -0.06, 1.38), mat=m_green)
    add_sphere("Mouth", 0.16, (0, -0.32, 1.32), mat=m_acid)
    export_glb("enemy_spitter.glb")


def build_enemy_runner():
    """极速刺客魔犬（低趴高速冲锋 + 左右蛇形走位，脆皮爽快割草！）"""
    clear_scene()
    m_body = make_mat("RunBody", (0.58, 0.10, 0.34), roughness=0.4)
    m_spike = make_mat("RunSpike", (1.0, 0.24, 0.56), emit=(0.95, 0.20, 0.50), emit_strength=1.4)
    m_eye = make_mat("RunEye", (1.0, 0.92, 0.16), emit=(1.0, 0.90, 0.15), emit_strength=2.8)
    m_claw = make_mat("RunClaw", (0.12, 0.10, 0.16), roughness=0.45)

    # 低趴四足流线躯干（朝向 -Y 玩家方向）
    add_box("Body", (0.48, 0.88, 0.36), (0, 0.05, 0.52), mat=m_body, bevel=0.06)
    add_box("Leg_FL", (0.14, 0.16, 0.44), (-0.22, -0.30, 0.22), mat=m_claw, bevel=0.03)
    add_box("Leg_FR", (0.14, 0.16, 0.44), (0.22, -0.30, 0.22), mat=m_claw, bevel=0.03)
    add_box("Leg_BL", (0.16, 0.18, 0.46), (-0.22, 0.34, 0.23), mat=m_claw, bevel=0.03)
    add_box("Leg_BR", (0.16, 0.18, 0.46), (0.22, 0.34, 0.23), mat=m_claw, bevel=0.03)
    add_sphere("Head", 0.26, (0, -0.48, 0.70), scale=(1.0, 1.25, 0.85), mat=m_body)
    add_sphere("Eye_L", 0.07, (-0.11, -0.72, 0.74), mat=m_eye)
    add_sphere("Eye_R", 0.07, (0.11, -0.72, 0.74), mat=m_eye)
    for k in range(3):
        add_cone(f"Spike_{k}", 0.10, 0.32, (0, -0.15 + k * 0.26, 0.84), mat=m_spike)
    export_glb("enemy_runner.glb")


def build_enemy_summoner():
    """暗影法杖祭司（远程悬浮兜帽法师，周期召唤红衣小兵，优先点杀目标！）"""
    clear_scene()
    m_robe = make_mat("SumRobe", (0.22, 0.10, 0.42), roughness=0.55)
    m_trim = make_mat("SumTrim", (0.72, 0.26, 0.96), roughness=0.35)
    m_orb = make_mat("SumOrb", (0.20, 0.96, 1.0), emit=(0.18, 0.92, 1.0), emit_strength=3.0)
    m_staff = make_mat("SumStaff", (0.26, 0.20, 0.18), roughness=0.5)

    add_cone("Robe", 0.48, 1.38, (0, 0, 0.72), mat=m_robe)
    add_box("Shoulders", (0.74, 0.34, 0.24), (0, 0, 1.28), mat=m_trim, bevel=0.05)
    add_sphere("Hood", 0.32, (0, -0.02, 1.62), mat=m_robe)
    add_sphere("Eye_L", 0.06, (-0.10, -0.28, 1.62), mat=m_orb)
    add_sphere("Eye_R", 0.06, (0.10, -0.28, 1.62), mat=m_orb)
    add_cyl("Staff", 0.05, 1.85, (0.48, -0.18, 1.05), mat=m_staff)
    add_sphere("Crystal", 0.22, (0.48, -0.18, 2.05), mat=m_orb)
    export_glb("enemy_summoner.glb")


def build_enemy_juggernaut():
    """钢铁巨锤狂战士（宽肩重甲精英小Boss，手提战锤，击杀爆大堆金币与高额空袭充能！）"""
    clear_scene()
    m_steel = make_mat("JugSteel", (0.30, 0.34, 0.42), metallic=0.65, roughness=0.35)
    m_red = make_mat("JugRed", (0.86, 0.16, 0.18), roughness=0.4)
    m_visor = make_mat("JugVisor", (1.0, 0.22, 0.12), emit=(1.0, 0.20, 0.10), emit_strength=3.0)
    m_gold = make_mat("JugGold", (0.95, 0.74, 0.18), metallic=0.75, roughness=0.3)

    add_box("Leg_L", (0.32, 0.34, 0.68), (-0.28, 0, 0.34), mat=m_steel, bevel=0.04)
    add_box("Leg_R", (0.32, 0.34, 0.68), (0.28, 0, 0.34), mat=m_steel, bevel=0.04)
    add_box("Chest", (1.02, 0.66, 0.92), (0, 0, 1.12), mat=m_steel, bevel=0.07)
    add_box("ChestPlate", (0.72, 0.16, 0.56), (0, -0.34, 1.18), mat=m_red, bevel=0.04)
    add_sphere("Pauldron_L", 0.38, (-0.68, 0, 1.48), mat=m_red)
    add_sphere("Pauldron_R", 0.38, (0.68, 0, 1.48), mat=m_red)
    add_box("Helmet", (0.48, 0.48, 0.48), (0, -0.02, 1.82), mat=m_steel, bevel=0.06)
    add_box("Visor", (0.36, 0.10, 0.12), (0, -0.25, 1.84), mat=m_visor, bevel=0.02)
    # 巨型战锤
    add_cyl("HammerShaft", 0.06, 1.6, (0.74, -0.38, 1.05), rot=(0.35, 0, 0), mat=m_steel)
    add_box("HammerHead", (0.36, 0.72, 0.44), (0.74, -0.68, 1.72), mat=m_gold, bevel=0.05)
    export_glb("enemy_juggernaut.glb")


if __name__ == "__main__":
    build_soldier("soldier_blue.glb", golden=False)
    build_soldier("soldier_gold.glb", golden=True)
    build_enemy_red()
    build_tire_stack()
    build_gold_coin()
    build_gatling()
    build_boss_titan()
    build_tank_ally()
    build_saw_blade()
    build_explosive_barrel()
    build_enemy_heavy()
    build_boss_eye()
    build_enemy_bomber()
    build_enemy_spitter()
    build_enemy_runner()
    build_enemy_summoner()
    build_enemy_juggernaut()
    print("ALL 17 BLENDER CARTOON GLB MODELS GENERATED SUCCESSFULLY!")
