# 03. 工程架构与目录规范

> 本架构以首选方案 **Godot 4.x（GDScript）** 为蓝本设计；若最终选用 Unity 6，核心分层与状态机/事件/存档模型可 1:1 平移至 C# + ScriptableObject 体系。

---

## 1. 推荐项目目录结构

坚持**按功能模块内聚**与**代码/资源/数据分离**，避免资产膨胀后难以维护：

```text
project-root/
├── docs/                           # 策划案、架构文档、迭代日志
├── game/                           # Godot 工程根目录 (project.godot)
│   ├── autoload/                   # 全局单例 (AutoLoad)
│   │   ├── event_bus.gd            # 全局信号总线（解耦 UI/音频/成就/战斗）
│   │   ├── game_manager.gd         # 游戏状态机（主菜单/游玩/暂停/转场）
│   │   ├── save_manager.gd         # 多槽位存档与世界持久化读写
│   │   ├── audio_manager.gd        # BGM 淡入淡出、SFX 对象池、动态混音
│   │   └── scene_transition.gd     # 房间无缝切换与黑屏/渐变转场
│   ├── core/                       # 通用底层框架
│   │   ├── state_machine/          # 通用有限状态机 (StateMachine / State)
│   │   ├── combat/                 # Hitbox / Hurtbox / DamageData / Knockback
│   │   ├── camera/                 # 2D 智能镜头（前瞻/震屏/房间限位）
│   │   └── interaction/            # 可交互组件（存档点/宝箱/拉杆/NPC）
│   ├── entities/                   # 实体模块（每个实体自包含场景与脚本）
│   │   ├── player/                 # 玩家控制器、状态脚本、能力组件、动画树
│   │   ├── enemies/                # 按敌人分目录（含 AI 状态机与资源配置）
│   │   ├── bosses/                 # Boss 多阶段行为树/状态机
│   │   └── projectiles/            # 弹幕、刀波、陷阱对象
│   ├── world/                      # 关卡与世界系统
│   │   ├── areas/                  # 按大区划分（如 area_01_ruins/room_01.tscn）
│   │   ├── props/                  # 可破坏物件、单向门、电梯、机关、存档点
│   │   ├── tilesets/               # TileSet 与自动铺砖规则 / LDtk 导入映射
│   │   └── world_map_data.tres     # 大地图拓扑与小地图元数据
│   ├── ui/                         # 界面模块
│   │   ├── hud/                    # 血条、能量槽、小地图、Boss 血条
│   │   ├── menus/                  # 主菜单、暂停、按键设置、音频/画质设置
│   │   ├── map_screen/             # 全屏交互大地图 + 自定义图钉
│   │   └── dialogue/               # 轻量对话气泡与剧情演出框
│   ├── data/                       # 数据驱动配置（.tres / .json）
│   │   ├── abilities/              # 能力参数配置
│   │   ├── items/                  # 护符/道具/收集品定义
│   │   └── localization/           # 多语言 CSV/PO 文本表（中/英/日等）
│   └── assets/                     # 原始导入美术、音频、字体、着色器
│       ├── sprites/
│       ├── shaders/
│       ├── audio/
│       └── fonts/
├── art_source/                     # 源文件（.aseprite/.psd/.spine/.ldtk，不打包进游戏）
└── tools/                          # 自动化校验脚本（配置检查、导出脚本等）
```

---

## 2. 核心架构设计

### 2.1 角色控制系统：层次有限状态机（HFSM）
避免在 `_physics_process` 里写上千行 `if/else` 布尔标志位泥潭，采用**节点化状态机**：
- **移动状态组**：`Idle`, `Run`, `Jump`, `Fall`, `WallSlide`, `Dash`, `LedgeClimb`
- **动作/战斗覆盖组**：`AttackGround`, `AttackAir`, `Parry`, `Heal`, `Hurt`, `Dead`
- **能力解锁守卫（Ability Inventory）**：状态切换前统一查询 `PlayerAbilities` 资源，例如未解锁 `wall_jump` 时自动忽略贴墙状态。
- **输入采样器（InputBuffer）**：独立组件记录最近 `150ms` 内的按键时间戳，供 `JumpBuffer`、`AttackBuffer`、`DashBuffer` 统一消费。

### 2.2 战斗判定系统：Hitbox / Hurtbox 分离
- `Hitbox`（Area2D，监测层）：挂载在武器挥砍动画的关键帧上，随 `AnimationPlayer` 精准开关，携带 `DamageData`（伤害、削韧、击退向量、是否可弹反、顿帧时长）。
- `Hurtbox`（Area2D，被监测层）：挂载在角色与敌人身上，管理无敌帧状态与受击冷却，收到伤害后通过信号通知宿主扣血、触发击退与受击特效。
- **弹反判定（若采用）**：在格挡激活帧窗口内开启 `ParryBox` 或拦截 `Hurtbox` 回调，触发专属长顿帧、清脆金属音效与敌人硬直。

### 2.3 碰撞层规范（Collision Layers / Masks）

提前锁定标准层级，避免后期几十种机关相互乱撞：

| Layer 编号 | 名称 | 说明 |
| --- | --- | --- |
| 1 | `WorldSolid` | 实心墙壁、地面、天花板 |
| 2 | `OneWayPlatform` | 单向穿透平台（支持下+跳下落） |
| 3 | `PlayerBody` | 玩家物理碰撞体 |
| 4 | `EnemyBody` | 敌人物理碰撞体（不与玩家互相卡死，或按需接触伤害） |
| 5 | `PlayerHurtbox` | 玩家受击判定区 |
| 6 | `EnemyHurtbox` | 敌人受击判定区 |
| 7 | `PlayerHitbox` | 玩家攻击与弹幕判定区 |
| 8 | `EnemyHitbox` | 敌人攻击与敌方弹幕判定区 |
| 9 | `Hazard` | 尖刺、岩浆、即死/地形伤害区 |
| 10 | `Interactable` | 宝箱、门、拉杆、NPC、存档点触发区 |
| 11 | `CameraZone` | 房间边界、镜头切换触发器、入口传送门 |

### 2.4 房间切换与大世界架构
采用 **单房间场景 + 轻量级流式加载（Room Streaming）** 架构：
- 每个房间是一个独立 `.tscn`，包含明确命名的入口标记点 `EntryPoints/door_left`、`door_right` 等。
- 当玩家触碰房间边缘门触发器 `RoomTransitionTrigger`：
  1. 冻结输入 `0.15s` 并平滑淡出/平移镜头。
  2. 异步加载目标房间（或从相邻预加载缓存中瞬间切换），销毁旧房间。
  3. 根据 `target_entry_id` 将玩家放置到对应入口，同步更新镜头边界与小地图“已探索”标记。
  4. 查询 `SaveManager` 恢复该房间的持久状态（已拉开的捷径门保持开启、已击杀的 Boss 不再刷新、已拾取的道具不再生）。

### 2.5 存档与世界状态持久化模型

采用结构化 JSON（支持版本迁移 `schema_version` 与自动备份槽位）：

```json
{
  "schema_version": 1,
  "play_time_sec": 1420,
  "last_checkpoint": {
    "room_id": "area01_room03",
    "spawn_point": "bench_main"
  },
  "player": {
    "max_hp": 5,
    "max_energy": 100,
    "currency": 420,
    "abilities": ["dash", "wall_jump"],
    "equipped_charms": ["quick_slash"],
    "inventory": ["key_rusty"]
  },
  "world_flags": {
    "area01_room04:gate_shortcut_01": true,
    "area01_room05:chest_01": true,
    "boss_warden_defeated": true
  },
  "visited_rooms": [
    "area01_room01",
    "area01_room02",
    "area01_room03"
  ],
  "map_markers": [
    { "room_id": "area01_room02", "x": 320, "y": 140, "icon": "lock" }
  ]
}
```

### 2.6 事件解耦原则
- **向上发信号，向下调方法（Call Down, Signal Up）**：子节点不直接引用父节点或 UI；全局跨模块通知统一经由 `EventBus`（如 `player_damaged`、`boss_defeated`、`ability_unlocked`、`room_entered`），确保每个房间和实体都能独立按 F6 单独运行测试！
