# 3D 卡通超休闲游戏：画面与音频工业化工作流手册

> 适用管线：**Godot 4.8 + Blender 4.3.2 + AI 辅助开发**（全部安装于 `D:\GameDev\`，零占用 C 盘）
> 硬件基准：NVIDIA GeForce RTX 4060 Ti（Vulkan 1.4 Forward+）

---

## 一、本机工具链与目录规范

| 工具 / 目录 | 本地路径 | 用途 |
| :--- | :--- | :--- |
| **Godot Engine 4.8** | `D:\GameDev\Godot\Godot_v4.8-stable_win64.exe` | 3D 游戏主引擎（场景、灯光、卡通 Shader、UI、导出 H5/APK） |
| **Godot 控制台版** | `D:\GameDev\Godot\Godot_v4.8-stable_win64_console.exe` | 命令行导入资产、自动化验收、无头测试 |
| **Blender 4.3.2（便携版）** | `D:\GameDev\Blender\blender-4.3.2-windows-x64\blender.exe` | 3D 建模、减面、材质分区、批量导出 `.glb` |
| **主工程目录** | `D:\GameDev\RealWarGodot\` | 《真·末日军团》Godot 4 工程源码与资产 |
| **独立工作流备份** | `D:\GameDev\WorkflowBackup\` | 可跨项目直接复用的 Shader、Blender 建模模板与本手册 |

---

## 二、画面工作流（Visual Pipeline）

### 2.1 美术风格基调（对标《Real War: Not Fake》商业超休闲质感）
- **核心着色**：明亮 **2 阶卡通赛璐璐（`DIFFUSE_TOON` + `SPECULAR_TOON`）** + **Inverted-Hull 粗黑外轮廓描边（`cull_front` 法线外扩）**。
- **场景配色**：澄澈晴空蓝（无灰暗脏雾）+ 浅灰点阵水泥桥面（`#808A99` 左右，避免纯白过曝）+ 深蓝波纹卡通海面（放大至 `1800×1800` 并配合远景天蓝水平雾无缝融天）。
- **相机构图**：第三人称尾随俯角约 `25°`，`FOV = 55°`，地平线压在视口上方 `15%~20%`，前方留足跑道纵深视野。
- **角色与敌我辨识**：
  - 我方普通兵：3.5~4 头身结实低多边形、浅灰夹克 + 亮蓝长裤 + 粗黑描边；
  - 我方觉醒兵：浓郁鎏金色战甲 + 粗黑描边 + 紫电/金光弹幕；
  - 敌军与 Boss：高饱和猩红战衣 + 肉色双臂 + 粗黑描边；
  - 障碍物与反馈：立体 16 块深胎纹越野轮胎堆（打爆喷射旋转 3D 大金币）、高透双圆柱红蓝能量数学门（超大粗黑描边白字）。

### 2.2 3D 模型生产两条路线

#### 路线 A：Blender Python 自动化批量生成（快速原型 / 风格极度统一）
1. 编辑 `tools/build_assets.py`（使用 `bpy` 建模 + `Bevel` 倒角 + `Smooth Shading` + `Principled BSDF` 分区着色）。
2. **坐标朝向约定**（Blender 导出 glTF → Godot）：
   - Blender `+Y` → Godot `-Z`（面向跑道前方，我方士兵/武器朝 `+Y` 建）；
   - Blender `-Y` → Godot `+Z`（面向玩家冲锋，敌军/Boss 朝 `-Y` 建）；
   - Blender `+Z` → Godot `+Y`（向上）。
3. 一键批量导出 `.glb`：
   ```powershell
   & "D:\GameDev\Blender\blender-4.3.2-windows-x64\blender.exe" --background --python "D:\GameDev\RealWarGodot\tools\build_assets.py"
   ```
4. 一键导入 Godot 4 资产缓存：
   ```powershell
   & "D:\GameDev\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path "D:\GameDev\RealWarGodot" --import --quit
   ```

#### 路线 B：商业上架级高精模型 + 真实骨骼动画（8 分 → 9.5 分跃升）
1. **AI 生成高精低模**：使用 **混元3D / Tripo3D / Meshy** 输入文字或概念图，1 分钟生成带高清贴图的 `.glb` 角色、武器或 Boss。
2. **Blender 轻量化减面**：导入 Blender 使用 `Decimate` 修改器将单角色压至 `2,000 ~ 5,000` 三角面（保障 H5 秒开和同屏 30+ 角色 60 FPS）。
3. **自动绑定骨骼动画**：上传角色至免费网页工具 **Adobe Mixamo**（https://www.mixamo.com），自动绑定人形骨骼并下载 `Run Forward`、`Rifle Run`、`Hit Reaction`、`Dying` 动画，导出 `.glb` 覆盖 `assets/models/` 同名文件即可零代码生效。

### 2.3 Godot 4 核心着色器清单（`shaders/`）
- `shaders/ink_outline.gdshader`：Inverted-Hull 粗黑卡通描边（挂载为所有角色/轮胎/Boss 材质的 `next_pass`，`outline_width = 0.032`）。
- `shaders/gold_glow_outline.gdshader`：白金辉光描边（用于特殊武器或无敌觉醒高亮）。
- `shaders/bridge_deck.gdshader`：程序化浅灰点阵水泥桥面 + 洁白边缘线 + 中央虚线。
- `shaders/ocean_water.gdshader`：双层正弦波纹卡通海面（`UV * 280.0` 适配 `1800×1800` 大海面）。

### 2.4 自动化真机 Vulkan 截屏验收流程
在 `scripts/Main.gd` 中内置环境变量钩子 `REALWAR_CAPTURE_DIR`，可一键在 RTX 4060 Ti 上自动截取 1280×720 开局/激战/黄金觉醒三连实机截图用于远程视觉质检：
```powershell
$env:REALWAR_CAPTURE_DIR = "D:\GameDev\WorkflowBackup\shots"
& "D:\GameDev\Godot\Godot_v4.8-stable_win64_console.exe" --path "D:\GameDev\RealWarGodot"
```

---

## 三、音频工作流（Audio Pipeline）

### 3.1 免费商用免版权专业音效库（优先用于核心打击感）

| 来源 | 网址 | 授权协议 | 最推荐下载分类 |
| :--- | :--- | :--- | :--- |
| **Kenney Audio** | https://kenney.nl/assets/category:Audio | **CC0（免费商用、免署名）** | `Sci-Fi Sounds`（枪声/紫电）、`Impact Sounds`（重击/碎裂）、`Interface Sounds`（清脆金币/穿门/升级） |
| **Mixkit** | https://mixkit.co/free-sound-effects/game/ | Mixkit 免费商用许可（免登录） | 实录枪械连射、油桶爆炸、大获全胜号角 |
| **Freesound** | https://freesound.org | 筛选 **CC0** 后可免费商用 | 真实枪械/玻璃碎裂/重低音爆破（务必避开 `NC` 非商用协议） |

> **版权归档规范**：将下载的音效放入 `assets/audio/`，并在 `assets/audio/CREDITS.txt` 中记录来源网址与协议（如 `Kenney CC0`），方便后续小游戏平台提审。

### 3.2 AI 音频生成模型选型（消除机械感、定制专属声音）

| 需求类型 | 推荐模型 / 工具 | 实用提示词示例（英文效果最佳） |
| :--- | :--- | :--- |
| **短促游戏音效 (SFX)** | **ElevenLabs Sound Effects** | `heavy futuristic gatling gun burst, punchy arcade` / `juicy bright gold coin pickup chime` / `rubber tire stack exploding into coins` |
| **配音 + 场景复合音效** | **Qwen-Audio 3.0 / 3.1 & Qwen3-TTS** | 角色热血语音播报、复合环境音（海风+引擎+枪战） |
| **游戏背景音乐 (BGM)** | **Stable Audio** | `upbeat hyper-casual action game loop, energetic synth rock, 128 bpm, seamless loop` |

### 3.3 Godot 4 音频工程接入规范
- **格式选择**：
  - 短音效（枪声、命中、金币、UI 点击）：优先 `.wav` 或低延迟 `.ogg`，挂载 `AudioStreamPlayer`（多音轨池避免高频连射截断）。
  - 循环 BGM：优先 `.ogg`（勾选 Loop），大幅压缩 H5 包体体积。
- **超休闲“上头解压”调音秘诀**：
  - **射门上升音调**：每射中数学门一次，动态提高 `AudioStreamPlayer.pitch_scale`（如 `0.85 → 1.45`），越打数字越大音调越高，形成极强多巴胺正反馈；
  - **射击防审美疲劳**：每次开火在 `0.92 ~ 1.08` 之间随机微调 `pitch_scale`，并限制最小触发间隔（`>= 0.055s`），避免上百士兵齐射炸音。

---

## 四、多端发布与日常快捷命令

- **本机直接游玩**：双击 `D:\GameDev\RealWarGodot\启动游戏.bat`
- **可视化编辑场景/灯光/导出 H5**：双击 `D:\GameDev\RealWarGodot\打开Godot编辑器.bat`
- **发布平台路线建议**：
  - **海外 Web H5（CrazyGames / Poki / itch.io）**：Godot 4 安装 Web Export Templates → 一键导出 HTML5。
  - **国内微信小游戏 / 抖音小游戏**：如做正式商业化 IAA（激励广告变现），可将已验证的 Blender `.glb` 模型与本音效库直接迁入 **Cocos Creator 3.8**，原生适配 4MB 首包与微信/抖音广告 SDK。
