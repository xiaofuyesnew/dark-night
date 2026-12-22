# Dark Knight — 现代横版 2D 类恶魔城项目

> **当前阶段**：M0 环境已确认 ✅，准备启动工程脚手架与 M1 白盒手感/弹反原型  
> **已锁定方案**：Godot 4.8 Stable（GDScript 强类型） · 日式西幻 · 高清手绘（先白盒启动） · 精准弹反战斗 · Godot + LDtk · 单人开发

---

## 文档导航

| 序号 | 文档 | 内容概要 |
| --- | --- | --- |
| 01 | [引擎选型与技术栈规划](docs/01-engine-and-tech-stack.md) | 已锁定 Godot 4.8 + GDScript + LDtk 技术栈、高清 1080p 与 60Hz 物理插值规范 |
| 02 | [核心玩法与设计支柱](docs/02-game-design-pillar.md) | 日式西幻《Dark Knight》精准弹反核心循环、3C 手感参数标准与能力锁设计 |
| 03 | [工程架构与目录规范](docs/03-architecture-and-repo-layout.md) | 仓库目录结构、角色状态机、Hitbox/Hurtbox/Parry、房间流式切换与存档模型 |
| 04 | [开发路线图与里程碑](docs/04-roadmap-and-milestones.md) | 从白盒手感原型 → 垂直切片 → 内容量产 → 打磨发行的分阶段交付标准 |
| 05 | [待您协助与确认事项](docs/05-user-action-items.md) | 已确认的决策记录、本地环境校验结果与 M2 前待办项 |

---

## 当前推进状态

- [x] 清理旧演示文件，重置项目目录
- [x] 完成引擎选型评估与技术栈规划
- [x] 完成类恶魔城核心设计支柱与 3C 手感基线
- [x] 完成工程架构、目录规范与数据/存档模型草案
- [x] 完成分阶段开发里程碑规划
- [x] 用户已确认全部 P0 决策并完成本地开发环境校验（Godot 4.8 + Git + Git LFS + LDtk 全部就绪）
- [x] **M0 工程初始化完成**：Git + LFS、Godot 4.8 工程、11 层碰撞规范、双轨输入、4 个 AutoLoad 全局单例
- [x] **M1 白盒手感与精准弹反原型完成**：骑士 HFSM 控制器、精准弹反/防御/红光技/架势处决、箭矢反弹、合成战斗音效、Gym Room 测试房与 16 项自动化测试全通过
- [ ] **下一步**：请您打开 Godot 4.8 亲自试玩并反馈 3C 与弹反手感调优意见，调优满意后进入 **M2 垂直切片（接入 LDtk 互联多房间大地图）**

---

## 快速启动试玩（M1 白盒原型）

1. 打开 **Godot 4.8**，导入工程：`game/project.godot`，按 `F5` 运行；
2. 或直接命令行启动试玩：
   ```bash
   D:\Godot\Godot_v4.8-stable_win64.exe --path game
   ```
3. 运行 M1 自动化战斗校验：
   ```bash
   D:\Godot\Godot_v4.8-stable_win64_console.exe --headless --path game res://tools/test_m1_runner.tscn
   ```
