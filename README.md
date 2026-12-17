# 真·末日军团 (Real War Godot 4)

基于 **Godot 4.8 + Blender 4.3.2** 打造的卡通粗黑描边 3D 超休闲跑道射击游戏（对标《Real War: Not Fake》），内置完整的画面与音频工业化工作流。

## 核心特性
- **Blender 自动化 3D 建模管线**：[tools/build_assets.py](tools/build_assets.py) 一键批量导出 7 套风格统一的 `.glb` 模型（蓝衣特种兵、黄金觉醒战士、猩红敌军、立体深胎纹越野轮胎堆、3D 旋转大金币、六管加特林、巨型红帽魔王 Boss）。
- **Godot 4 卡通描边渲染管线**：2 阶赛璐璐 `DIFFUSE_TOON` + Inverted-Hull 粗黑描边 Shader（`shaders/ink_outline.gdshader`）+ 浅灰点阵水泥跨海大桥 + 深蓝波纹海面 + 晴空 Bloom 泛光。
- **完整魔性玩法闭环**：可射爆红转蓝圆柱数学门、轮胎堆爆 3D 金币、玻璃武器箱进化（银白尖刺 → 紫电等离子 → 黄金觉醒战士）、关底 Boss 战、局外射速/伤害/收益三大升级与激励广告位。

## 画面与音频工作流文档
完整操作规范、AI 3D/音频选型与版权避坑指南请见：[WORKFLOW_VISUAL_AUDIO.md](WORKFLOW_VISUAL_AUDIO.md)

## 快速运行
1. 安装 Godot 4.8 与 Blender 4.3.2（默认路径 `D:\GameDev\`）。
2. 双击 `启动游戏.bat` 即可直接运行，或双击 `打开Godot编辑器.bat` 进行可视化编辑与 Web H5 导出。
