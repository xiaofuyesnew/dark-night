# 01. 引擎选型与技术栈规划

## 1. 引擎选型评估

现代 2D 横版类恶魔城项目对引擎的核心诉求包括：
1. **精准可控的 2D 物理与碰撞**（自定义斜坡、单向平台、边缘修正、极低输入延迟）。
2. **现代 2D 视觉表现力**（2D 实时光照/法线贴图、视差滚动、自定义 Shader、后期泛光与色彩分级）。
3. **高效的大地图关卡生产管线**（上百个互联房间的拼接、导航与快速迭代）。
4. **良好的工程可维护性与 AI 协作友好度**（纯文本场景/配置、Git 友好、快速热重载）。

### 候选引擎对比

| 维度 | **Godot 4.x（推荐首选）** | **Unity 6（主力备选）** | **GameMaker** |
| --- | --- | --- | --- |
| **2D 原生体验** | ⭐⭐⭐⭐⭐ 独立 2D 引擎与像素级坐标系，启动秒开 | ⭐⭐⭐⭐ 基于 3D 架构（URP 2D），启动与编译偏重 | ⭐⭐⭐⭐ 专注 2D，适合像素风 |
| **现代 2D 光影/Shader** | ⭐⭐⭐⭐⭐ `PointLight2D`、法线贴图、CanvasGroup、简洁 GLSL 类着色器 | ⭐⭐⭐⭐⭐ URP 2D 光照、Shader Graph、Cinemachine 极成熟 | ⭐⭐⭐ 基础完善，高级管线偏弱 |
| **关卡与动画工具** | ⭐⭐⭐⭐⭐ `TileMapLayer` + 内置 `AnimationPlayer/Tree` + 完美对接 LDtk | ⭐⭐⭐⭐⭐ Tilemap + RuleTile + Spine 2D 官方支持极佳 | ⭐⭐⭐ Room 编辑器轻量，复杂大地图管理一般 |
| **商业条款与成本** | ⭐⭐⭐⭐⭐ MIT 开源，永久零抽成、零授权费 | ⭐⭐⭐ 免费版可用，商业化需关注 Pro 许可及条款变动 | ⭐⭐⭐⭐ 商用买断/订阅清晰 |
| **主机移植路径** | ⭐⭐⭐ PC/Mac/Linux/Steam Deck 原生极佳；主机需第三方移植（如 W4 Games） | ⭐⭐⭐⭐⭐ 官方原生支持 Switch / PS / Xbox SDK | ⭐⭐⭐⭐ 官方支持主流主机 |
| **Git 与 AI 协作效率** | ⭐⭐⭐⭐⭐ `.tscn`/`.tres`/`.gd` 全纯文本可读，AI 可直接读写调试 | ⭐⭐⭐ `.unity`/`.prefab` YAML 冗长，重度依赖 Inspector | ⭐⭐⭐ `.yy` JSON 结构较琐碎 |

---

## 2. 推荐技术栈结论

### 首选方案：**Godot 4（最新稳定版，如 4.4 / 4.5）**

**推荐理由**：
- 对于现代独立/中小团队规模的 2D 类恶魔城，Godot 4 在开发敏捷度、2D 渲染画质、物理定制能力与 AI 结对编程效率上综合得分最高。
- **脚本语言建议**：
  - **GDScript（首选推荐）**：与 Godot 节点树、信号（Signal）、导出变量（`@export`）、热重载无缝契合，开发原型和调手感极快，静态类型标注（`var speed: float = 320.0`）已非常完善，性能足以支撑 60~144fps 的大型 2D 类恶魔城。
  - **C#（可选）**：如果团队已有资深 C#/.NET 背景，或计划编写极其复杂的通用算法/跨引擎逻辑，可选用 Godot .NET 版；缺点是编译重启略慢、Web 导出受限。

> **何时改选 Unity 6？**  
> 若项目已明确要求**全程自主完成 Switch/PS5/Xbox 主机编译发布**，或者美术管线重度绑定 **Spine 2D Pro + Unity URP 插件生态**，则切换至 Unity 6（C# + URP 2D + Cinemachine + New Input System）。

---

## 3. 配套现代工具链规划

| 环节 | 推荐工具 | 用途与协作方式 |
| --- | --- | --- |
| **版本控制** | Git + Git LFS | 代码与 `.tscn` 走 Git；大图、音频、工程源文件走 Git LFS |
| **大地图关卡设计** | **LDtk**（或 Godot 原生 `TileMapLayer`） | LDtk 专为类恶魔城互联世界设计，支持自动规则铺砖、实体标记、世界总览，导出 JSON 可直接导入 Godot |
| **2D 美术（像素风）** | Aseprite | 逐帧精灵动画、导出 SpriteSheet + JSON |
| **2D 美术（手绘/矢量）** | Photoshop / Krita / Spine 2D / DragonBones | 高清逐帧或 2D 骨骼动画 + 法线贴图（Normal Map） |
| **音频制作与中间件** | Audacity / Reaper + Godot 原生 AudioBus（后期可选 FMOD） | 原型期用 Godot 原生分层音轨（BGM/SFX/UI/环境音）与动态混音即可，中后期视复杂度接入 FMOD |
| **文档与配置管理** | Markdown + JSON / Godot `Resource (.tres)` | 策划数值与技能参数配置化，避免硬编码 |

---

## 4. 已锁定技术基准规范（Dark Knight）

- **引擎精确版本**：**Godot 4.8 Stable**（`4.8.stable.official.6b1d9928d`）+ **GDScript（强类型）**
  - 本机 GUI 路径：`D:\Godot\Godot_v4.8-stable_win64.exe`
  - 本机 CLI/Headless 路径：`D:\Godot\Godot_v4.8-stable_win64_console.exe`
- **地图管线**：M1 白盒阶段采用 Godot 原生节点快速迭代；M2 起结合 **LDtk + Godot 导入插件**管理互联大世界地图。
- **目标首发平台**：Windows PC（Steam / Steam Deck 认证友好），兼顾 macOS / Linux。
- **基础画幅与分辨率**：
  - 锁定**现代高清手绘 2D 基准**：逻辑分辨率 **1920×1080（16:9）**，拉伸模式 `canvas_items` + `expand`（通过相机边界限制适配超宽屏防穿帮）。
- **帧率与物理步长**：
  - 物理更新固定 `60 Hz`（`physics_ticks_per_second = 60`），开启 **2D Physics Interpolation（物理插值）**，在 120Hz/144Hz/240Hz 高刷显示器上呈现丝滑画面且保持精准弹反/跳跃判定帧完全一致。
- **输入支持**：
  - 原生双轨支持：**键盘（键位自定义）+ 主流手柄（Xbox / DualSense / Switch Pro）**，热插拔自动切换键位图标提示。
