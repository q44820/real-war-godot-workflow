import math
import os
from PIL import Image, ImageDraw

OUT_DIR = r"D:\GameDev\RealWarGodot\assets\ui"
os.makedirs(OUT_DIR, exist_ok=True)

S = 512  # 2x supersampling -> resize to 256x256 with LANCZOS for crisp cartoon vector edges
FINAL = 256
OUTLINE = (18, 20, 26, 255)


def save_icon(img: Image.Image, name: str):
    out = img.resize((FINAL, FINAL), Image.Resampling.LANCZOS)
    path = os.path.join(OUT_DIR, name)
    out.save(path, "PNG")
    print("Wrote", path)


def draw_poly_outline(draw: ImageDraw.ImageDraw, pts, fill, outline=OUTLINE, width=14):
    draw.polygon(pts, fill=fill)
    n = len(pts)
    for i in range(n):
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        draw.line([p1, p2], fill=outline, width=width, joint="curve")
    for p in pts:
        r = width // 2
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=outline)


def build_icon_firerate():
    """3 枚斜向疾驰的金属子弹 + 白色动态尾迹（1:1 商业射击游戏射速图标）"""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    bullets = [
        (335, 130, 0.92),
        (375, 245, 1.00),
        (330, 360, 0.94),
    ]
    ang = math.radians(-26)
    ca, sa = math.cos(ang), math.sin(ang)

    def rot(cx, cy, x, y, sc=1.0):
        rx = x * sc * ca - y * sc * sa
        ry = x * sc * sa + y * sc * ca
        return (cx + rx, cy + ry)

    for (cx, cy, sc) in bullets:
        # 白色速度尾迹（双层透明流线）
        t_pts = [
            rot(cx, cy, -245, -10, sc),
            rot(cx, cy, -40, -24, sc),
            rot(cx, cy, -40, 24, sc),
            rot(cx, cy, -245, 10, sc),
        ]
        d.polygon(t_pts, fill=(255, 255, 255, 125))
        t_core = [
            rot(cx, cy, -185, -5, sc),
            rot(cx, cy, -40, -11, sc),
            rot(cx, cy, -40, 11, sc),
            rot(cx, cy, -185, 5, sc),
        ]
        d.polygon(t_core, fill=(255, 255, 255, 210))

        # 弹壳主体（黄铜）+ 铜红弹头
        shell = [
            rot(cx, cy, -55, -24, sc),
            rot(cx, cy, 20, -24, sc),
            rot(cx, cy, 20, 24, sc),
            rot(cx, cy, -55, 24, sc),
        ]
        tip = [
            rot(cx, cy, 18, -24, sc),
            rot(cx, cy, 58, -16, sc),
            rot(cx, cy, 88, 0, sc),
            rot(cx, cy, 58, 16, sc),
            rot(cx, cy, 18, 24, sc),
        ]
        # 先画外描边轮廓
        full = [
            rot(cx, cy, -55, -24, sc),
            rot(cx, cy, 20, -24, sc),
            rot(cx, cy, 58, -16, sc),
            rot(cx, cy, 88, 0, sc),
            rot(cx, cy, 58, 16, sc),
            rot(cx, cy, 20, 24, sc),
            rot(cx, cy, -55, 24, sc),
        ]
        draw_poly_outline(d, full, fill=(224, 182, 82, 255), width=16)
        d.polygon(shell, fill=(232, 196, 104, 255))
        d.polygon(tip, fill=(214, 112, 54, 255))
        # 高光条
        hl = [
            rot(cx, cy, -46, -16, sc),
            rot(cx, cy, 46, -12, sc),
            rot(cx, cy, 46, -4, sc),
            rot(cx, cy, -46, -6, sc),
        ]
        d.polygon(hl, fill=(255, 246, 210, 210))
        # 弹壳分界线
        d.line([rot(cx, cy, 18, -24, sc), rot(cx, cy, 18, 24, sc)], fill=OUTLINE, width=10)

    save_icon(img, "icon_firerate.png")


def build_icon_damage():
    """硬核战术钢灰手枪 + 明亮枪口火花 + 粗黑卡通描边（彻底替代丑陋水枪 emoji）"""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 枪口星芒火花
    fx, fy = 432, 162
    spark_pts = []
    for i in range(12):
        a = i * math.pi / 6.0
        r = 66 if i % 2 == 0 else 28
        spark_pts.append((fx + math.cos(a) * r, fy + math.sin(a) * r))
    draw_poly_outline(d, spark_pts, fill=(255, 212, 42, 255), width=12)
    inner_pts = []
    for i in range(12):
        a = i * math.pi / 6.0
        r = 38 if i % 2 == 0 else 16
        inner_pts.append((fx + math.cos(a) * r, fy + math.sin(a) * r))
    d.polygon(inner_pts, fill=(255, 252, 220, 255))

    # 握把（深战术蓝灰）
    grip = [(126, 232), (222, 232), (186, 404), (90, 392)]
    draw_poly_outline(d, grip, fill=(64, 78, 96, 255), width=16)
    # 握把内嵌纹理板
    grip_in = [(134, 258), (194, 258), (168, 376), (110, 368)]
    d.polygon(grip_in, fill=(44, 54, 68, 255))

    # 扳机护圈
    guard = [(210, 238), (288, 238), (274, 304), (196, 304)]
    draw_poly_outline(d, guard, fill=(0, 0, 0, 0), width=14)
    # 扳机
    d.line([(238, 246), (226, 286)], fill=OUTLINE, width=12)

    # 枪身下框架（中灰钢）
    lower = [(108, 198), (382, 198), (376, 246), (118, 246)]
    draw_poly_outline(d, lower, fill=(116, 134, 154, 255), width=16)

    # 枪管滑套（亮银钢 + 顶部高光）
    slide = [(94, 128), (398, 128), (398, 202), (94, 202)]
    draw_poly_outline(d, slide, fill=(176, 194, 214, 255), width=16)
    # 滑套顶部高光带
    d.rectangle([108, 140, 384, 162], fill=(224, 238, 252, 230))
    # 准星
    sight_f = [(368, 108), (392, 108), (392, 128), (368, 128)]
    draw_poly_outline(d, sight_f, fill=(235, 92, 62, 255), width=10)
    sight_r = [(106, 110), (132, 110), (132, 128), (106, 128)]
    draw_poly_outline(d, sight_r, fill=(90, 106, 124, 255), width=10)
    # 滑套防滑锯齿纹
    for sx in [132, 154, 176]:
        d.line([(sx, 142), (sx - 8, 190)], fill=OUTLINE, width=9)

    save_icon(img, "icon_damage.png")


def _draw_coin_disc(d: ImageDraw.ImageDraw, cx: int, cy: int, rx: int, ry: int, thickness: int):
    # 底部厚度（深金边）
    d.ellipse([cx - rx - 8, cy - ry + thickness - 8, cx + rx + 8, cy + ry + thickness + 8], fill=OUTLINE)
    d.ellipse([cx - rx, cy - ry + thickness, cx + rx, cy + ry + thickness], fill=(208, 132, 16, 255))
    # 顶面描边 + 金面
    d.ellipse([cx - rx - 8, cy - ry - 8, cx + rx + 8, cy + ry + 8], fill=OUTLINE)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(255, 206, 36, 255))
    # 内圈凹槽
    irx, iry = int(rx * 0.72), int(ry * 0.72)
    d.ellipse([cx - irx, cy - iry, cx + irx, cy + iry], fill=(244, 176, 22, 255), outline=(188, 118, 12, 255), width=6)
    # 高光月牙
    d.arc([cx - rx + 12, cy - ry + 10, cx + rx - 12, cy + ry - 10], start=200, end=330, fill=(255, 250, 210, 235), width=12)


def build_icon_revenue():
    """三枚立体重叠的厚实金币堆（亮金高光 + 粗黑卡通描边）"""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # 后排大金币
    _draw_coin_disc(d, 220, 210, 124, 118, 22)
    # 右前金币堆（叠 2 枚）
    _draw_coin_disc(d, 336, 318, 92, 66, 22)
    _draw_coin_disc(d, 336, 276, 92, 66, 20)
    # 左前金币
    _draw_coin_disc(d, 168, 344, 88, 62, 20)

    # 闪光四角星
    for (sx, sy, sr) in [(112, 118, 36), (402, 134, 28)]:
        pts = [
            (sx, sy - sr), (sx + sr * 0.28, sy - sr * 0.28),
            (sx + sr, sy), (sx + sr * 0.28, sy + sr * 0.28),
            (sx, sy + sr), (sx - sr * 0.28, sy + sr * 0.28),
            (sx - sr, sy), (sx - sr * 0.28, sy - sr * 0.28),
        ]
        d.polygon(pts, fill=(255, 255, 240, 245))

    save_icon(img, "icon_revenue.png")


def build_icon_coin():
    """单枚精致卡通大金币（用于货币栏与按钮价格）"""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    _draw_coin_disc(d, 256, 250, 196, 196, 18)
    # 中央四角星浮雕
    cx, cy, sr = 256, 250, 86
    pts = [
        (cx, cy - sr), (cx + sr * 0.30, cy - sr * 0.30),
        (cx + sr, cy), (cx + sr * 0.30, cy + sr * 0.30),
        (cx, cy + sr), (cx - sr * 0.30, cy + sr * 0.30),
        (cx - sr, cy), (cx - sr * 0.30, cy - sr * 0.30),
    ]
    d.polygon(pts, fill=(255, 240, 150, 255), outline=(188, 118, 12, 255))
    save_icon(img, "icon_coin.png")


def build_icon_gem():
    """多切面亮蓝卡通钻石（用于顶部钻石栏与商店）"""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    top_l = (146, 98)
    top_r = (366, 98)
    mid_l = (66, 206)
    mid_r = (446, 206)
    bot = (256, 434)
    in_l = (182, 206)
    in_r = (330, 206)

    outer = [top_l, top_r, mid_r, bot, mid_l]
    draw_poly_outline(d, outer, fill=(32, 188, 252, 255), width=20)
    # 切面明暗
    d.polygon([top_l, top_r, in_r, in_l], fill=(168, 240, 255, 255))
    d.polygon([top_l, in_l, mid_l], fill=(92, 214, 255, 255))
    d.polygon([top_r, mid_r, in_r], fill=(22, 162, 236, 255))
    d.polygon([mid_l, in_l, bot], fill=(20, 154, 228, 255))
    d.polygon([in_l, in_r, bot], fill=(54, 198, 255, 255))
    d.polygon([in_r, mid_r, bot], fill=(14, 122, 198, 255))
    # 切面线条
    for a, b in [(mid_l, mid_r), (top_l, in_l), (top_r, in_r), (in_l, bot), (in_r, bot)]:
        d.line([a, b], fill=(14, 72, 122, 180), width=7)
    # 白色高光闪点
    d.ellipse([160, 126, 212, 158], fill=(255, 255, 255, 220))

    save_icon(img, "icon_gem.png")


if __name__ == "__main__":
    build_icon_firerate()
    build_icon_damage()
    build_icon_revenue()
    build_icon_coin()
    build_icon_gem()
    print("ALL 5 CUSTOM CARTOON UI ICONS GENERATED SUCCESSFULLY!")
