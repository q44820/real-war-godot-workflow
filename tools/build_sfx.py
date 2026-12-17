"""
高品质游戏音效（SFX）DSP 合成器
使用多层瞬态噪声、低通/带通滤波、和声包络与尾音衰减，生成 10 个可直接用于 Godot 4 商业游戏的 .wav 音效（CC0 自研无版权纠纷）
"""
import math
import os
import random
import struct
import wave

OUT_DIR = r"D:\GameDev\RealWarGodot\assets\audio"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 44100


def save_wav(name, samples):
    path = os.path.join(OUT_DIR, name)
    peak = max((abs(s) for s in samples), default=1.0)
    scale = 0.88 / peak if peak > 0.001 else 1.0
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        raw = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s * scale))
            raw += struct.pack("<h", int(v * 32767))
        wf.writeframes(raw)
    print(f"[SFX] {name} ({len(samples)/SR:.2f}s, {os.path.getsize(path)} bytes)")


def gen_gun_shot():
    """清脆有力的步枪点射（高频击针瞬态 + 中低频火药冲击）"""
    n = int(SR * 0.11)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        noise = random.uniform(-1, 1)
        lp = lp * 0.72 + noise * 0.28
        crack = noise * math.exp(-t * 95.0) * 0.7
        punch = math.sin(2 * math.pi * (190 * math.exp(-t * 28.0) + 55) * t) * math.exp(-t * 36.0) * 0.85
        body = lp * math.exp(-t * 32.0) * 0.65
        out.append(crack + punch + body)
    save_wav("gun_shot.wav", out)


def gen_plasma_shot():
    """霓虹紫电等离子连射（科技高频扫频 + 能量尾音）"""
    n = int(SR * 0.13)
    out = []
    for i in range(n):
        t = i / SR
        f = 1350 * math.exp(-t * 22.0) + 220
        s = (math.sin(2 * math.pi * f * t) + 0.35 * math.sin(4 * math.pi * f * t)) * math.exp(-t * 26.0)
        z = random.uniform(-1, 1) * math.exp(-t * 80.0) * 0.25
        out.append(s + z)
    save_wav("plasma_shot.wav", out)


def gen_gate_tick():
    """射中数学门的多巴胺清脆敲击音（Godot 中配合动态 pitch_scale 节节升高！）"""
    n = int(SR * 0.09)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 34.0)
        s = (math.sin(2 * math.pi * 660 * t) + 0.45 * math.sin(2 * math.pi * 1320 * t)) * env
        out.append(s)
    save_wav("gate_tick.wav", out)


def gen_gate_good():
    """穿过蓝门 / 军团暴涨（明亮大三和弦琶音）"""
    notes = [523.25, 659.25, 783.99, 1046.5]
    n = int(SR * 0.36)
    out = [0.0] * n
    for idx, f in enumerate(notes):
        start = int(idx * 0.045 * SR)
        for i in range(start, n):
            t = (i - start) / SR
            env = min(1.0, t * 80.0) * math.exp(-t * 9.5)
            out[i] += (math.sin(2 * math.pi * f * t) + 0.3 * math.sin(4 * math.pi * f * t)) * env * 0.45
    save_wav("gate_good.wav", out)


def gen_gate_bad():
    """穿红门 / 撞锯片扣兵警告（重低音下行警告）"""
    n = int(SR * 0.26)
    out = []
    for i in range(n):
        t = i / SR
        f = 220 - 110 * (t / 0.26)
        env = math.exp(-t * 7.5)
        s = (math.sin(2 * math.pi * f * t) + 0.5 * math.sin(2 * math.pi * f * 1.5 * t)) * env
        out.append(s)
    save_wav("gate_bad.wav", out)


def gen_explosion():
    """油桶 / 坦克炮弹 / 武装直升机轰炸（浑厚低频冲击 + 火焰碎裂爆破）"""
    n = int(SR * 0.58)
    out = []
    lp1, lp2 = 0.0, 0.0
    for i in range(n):
        t = i / SR
        white = random.uniform(-1, 1)
        lp1 = lp1 * 0.92 + white * 0.08
        lp2 = lp2 * 0.80 + white * 0.20
        sub = math.sin(2 * math.pi * (95 * math.exp(-t * 8.0) + 28) * t) * math.exp(-t * 5.2) * 1.1
        rumble = lp1 * math.exp(-t * 4.5) * 1.2
        crackle = lp2 * math.exp(-t * 16.0) * 0.65
        out.append(sub + rumble + crackle)
    save_wav("explosion.wav", out)


def gen_coin():
    """捡起 3D 金币清脆金属双泛音叮当"""
    n = int(SR * 0.22)
    out = []
    for i in range(n):
        t = i / SR
        f = 1318.5 if t < 0.06 else 1760.0
        env = math.exp(-t * 14.0)
        s = (math.sin(2 * math.pi * f * t) + 0.35 * math.sin(2 * math.pi * f * 2.0 * t)) * env
        out.append(s)
    save_wav("coin.wav", out)


def gen_weapon_unlock():
    """打爆玻璃武器箱 / 黄金觉醒 / 坦克空降"""
    notes = [440.0, 554.37, 659.25, 880.0, 1108.73]
    n = int(SR * 0.52)
    out = [0.0] * n
    for idx, f in enumerate(notes):
        start = int(idx * 0.055 * SR)
        for i in range(start, n):
            t = (i - start) / SR
            env = min(1.0, t * 70.0) * math.exp(-t * 7.0)
            out[i] += (math.sin(2 * math.pi * f * t) + 0.25 * math.sin(3 * math.pi * f * t)) * env * 0.4
    save_wav("weapon_unlock.wav", out)


def gen_win():
    """大获全胜凯旋号角"""
    notes = [523.25, 659.25, 783.99, 1046.5, 1318.5]
    n = int(SR * 0.78)
    out = [0.0] * n
    for idx, f in enumerate(notes):
        start = int(idx * 0.09 * SR)
        for i in range(start, n):
            t = (i - start) / SR
            env = min(1.0, t * 50.0) * math.exp(-t * 4.2)
            out[i] += (math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 2 * t)) * env * 0.38
    save_wav("win.wav", out)


def gen_airstrike():
    """武装直升机空袭呼啸 + 连环爆破"""
    n = int(SR * 0.72)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        w = random.uniform(-1, 1)
        lp = lp * 0.88 + w * 0.12
        whistle = math.sin(2 * math.pi * (920 - 650 * (t / 0.72)) * t) * math.exp(-t * 2.5) * 0.45
        boom = lp * math.exp(-max(0, t - 0.18) * 5.0) * (1.2 if t > 0.18 else 0.2)
        out.append(whistle + boom)
    save_wav("airstrike.wav", out)


if __name__ == "__main__":
    gen_gun_shot()
    gen_plasma_shot()
    gen_gate_tick()
    gen_gate_good()
    gen_gate_bad()
    gen_explosion()
    gen_coin()
    gen_weapon_unlock()
    gen_win()
    gen_airstrike()
    print("ALL 10 GAME SFX WAV FILES GENERATED!")
