# Jump & Learn Design System (v2)

全站统一使用 **Indigo + Neutral Slate** 极简设计语言。所有页面必须通过 `context.tokens`（`lib/core/theme/app_tokens.dart`）与 `AppTheme`（`lib/core/theme/app_theme.dart`）获取样式，严禁在业务页面编写硬编码色值。

---

## 1. Color Tokens (`context.tokens`)

| Token | Light | Dark | 用途 |
| :--- | :--- | :--- | :--- |
| `bg` | `#F9FAFB` | `#0B0F1A` | 页面默认底色 |
| `surface` | `#FFFFFF` | `#111627` | 卡片、表单区域、弹层表面 |
| `surfaceSubtle` | `#F2F4F7` | `#1A2036` | 输入框默认底色、次级容器、开关轨 |
| `border` | `#E4E7EC` | `#2A3150` | 卡片描边、分割线、次级按钮边框 |
| `borderStrong` | `#D0D5DD` | `#3D476E` | 输入框 Hover 边框、复选框未选边框 |
| `text` | `#101828` | `#F2F4F7` | 主标题、正文、表单标签 |
| `textSecondary` | `#475467` | `#A6AEC4` | 副标题、说明文案、图标默认色 |
| `textMuted` | `#667085` | `#7C86A2` | 输入框占位符、禁用文案 |
| `primary` | `#4F46E5` | `#6366F1` | 主按钮背景、聚焦描边 |
| `primaryHover` | `#4338CA` | `#818CF8` | 主按钮 Hover |
| `primaryPressed` | `#3730A3` | `#4F46E5` | 主按钮按下态 |
| `primarySoft` | `#EEF2FF` | `rgba(99,102,241,0.16)` | Tonal 按钮底、选中胶囊底 |
| `primaryRing` | `rgba(79,70,229,0.24)` | `rgba(99,102,241,0.30)` | 4px 聚焦外环 |
| `primaryText` | `#4F46E5` | `#A5B4FC` | 文字链接、品牌纯文本 |
| `panelGradient` | `160° #3730A3 → #4F46E5 → #7C3AED` | 同左 | 品牌展示面板与平板横幅 |
| `accentMint` | `#2DD4BF` | `#2DD4BF` | 辅助点缀、图表 |
| `accentSun` | `#FBBF24` | `#FBBF24` | 星星、奖励点缀 |
| `accentCoral` | `#FB7185` | `#FB7185` | 活力点缀 |
| `success` | `#12B76A` | `#12B76A` | 正确反馈、强密码、满足规则 |
| `warning` | `#F79009` | `#F79009` | Caps Lock 提醒、Fair 密码 |
| `streak` | `#FF8A3D` | `#FF8A3D` | 连击与学习打卡 |
| `error` | `#D92D20` | `#D92D20` | 校验错误、危险操作 |
| `info` | `#2E90FA` | `#2E90FA` | 提示横幅、Good 密码 |
| `rankGold` / `rankSilver` / `rankBronze` | `#F5B301` / `#B8C0D0` / `#D9894B` | 同左 | 排行榜前三名徽章 |
| `chartPalette` | `#4F46E5, #2DD4BF, #FBBF24, #FB7185, #38BDF8, #A78BFA` | 同左 | 统计图表序列色 |

---

## 2. Typography, Radii & Elevation

* **字体**：主字体 `Plus Jakarta Sans`，中文回退 `Noto Sans SC`。
  * Display `40/48` (`displaySmall`) · H1 `32/40` (`headlineLarge`) · H2 `24/32` (`headlineMedium`) · Title `18/26` (`titleLarge`) · Body `16/24` (`bodyLarge`) · Small `14/20` (`bodyMedium`) · Caption `12/16` (`bodySmall`)。
* **圆角 (`AppRadii`)**：面板 `32` · 卡片 `20` · 输入框/按钮 `14` · 标签/胶囊 `999` · 底部弹层顶部 `28`。
* **中性灰阴影 (`AppShadows`)**：
  * `e1`: `0 1px 2px rgba(16, 24, 40, 0.06)`
  * `e2`: `0 8px 24px -8px rgba(16, 24, 40, 0.12)`
  * `e3`: `0 24px 48px -12px rgba(16, 24, 40, 0.18)`

---

## 3. Component Standards

* **输入框**：外置上方标签（`14/600`），高度 `56`，字号 `16`，默认 `surfaceSubtle` 无描边；Hover `1px borderStrong`；Focus 切换 `surface` 底 + `2px primary` 描边 + `4px primaryRing` 外环（`200ms`）；错误态 `error` 描边 + 下方 `AnimatedSize` 行内提示。
* **按钮 (`AppButtonStyles`)**：提供 `Primary`、`Secondary`、`Tonal`、`Ghost`、`Danger` 五类样式与 `56 / 48 / 40` 三档高度，所有可点击控件最小触控热区 `48×48`。
* **卡片 (`AppSurfaceCard`)**：`surface` 底 + `1px border`，圆角 `20`，默认无阴影，Hover 抬升至 `e2`。
* **图标**：全站统一使用 `Material Symbols Rounded`（`package:material_symbols_icons/symbols.dart`），字重 `weight: 500`。

---

## 4. Motion Guidelines (`lib/core/motion.dart`)

* 路由切换（`/login` ⇄ `/register`）：`SharedAxisTransition(horizontal)` `350ms fastOutSlowIn`，仅表单区域切换，左侧面板静止。
* 按钮按下：`scale 0.98`（`120ms`）；提交变形：`300ms easeInOut`；强度条：`250ms`；失败抖动：3 次共 `400ms`。
* 无障碍：所有动效必须检测 `AppMotion.reduceMotion(context)`（`MediaQuery.disableAnimationsOf`），开启后取消位移/缩放动画，仅保留 `100ms` 淡入淡出。

---

## 5. Prohibitions (禁止项)

1. **禁止硬编码颜色**：页面与业务组件中不得出现 `Color(0x...)`、`Colors.pink` 等硬编码颜色，必须通过 `context.tokens` 获取。
2. **禁止彩色发光阴影**：除输入框聚焦环 `primaryRing` 外，按钮与卡片只允许中性灰阴影（`e1`–`e3`）。
3. **禁止虚构 Logo / 占位图标**：本应用无 Logo，禁止使用 `layers` 等通用图标冒充品牌 Logo，仅用纯文本 `"Jump & Learn"`。
4. **禁止 `ColorScheme.fromSeed`**：Light / Dark 主题必须显式映射全部语义色。

---

## 6. Selection State Spec (`SelectableCard` & `StepSection`)

* **默认态**：`surface` 底 + `1px border`，无阴影；Hover 描边切换 `borderStrong` 并抬升至中性阴影 `e2`。
* **选中态**：`primarySoft` 底 + `2px primary` 描边（`200ms` 渐变）+ 右上角 `22px` 圆形 `primary` 对勾徽章（`scale 0 → 1`, `240ms easeOutBack`）。
* **步骤完成态**：`StepSection` 左侧 `28px` 数字圆标由 `primarySoft` 切换为 `success` 实心圆 + 白色对勾（`200ms`）。

---

## 7. Difficulty Color Spec

| 难度 | 主色 Token (Light / Dark) | 12% 软底 Token | 显示文案 |
| :--- | :--- | :--- | :--- |
| Easy | `difficultyEasy` (`#12B76A` / `#32D583`) | `difficultyEasySoft` | `Easy`（禁止全大写） |
| Medium | `difficultyMedium` (`#F79009` / `#FDB022`) | `difficultyMediumSoft` | `Medium` |
| Hard | `difficultyHard` (`#F04438` / `#F97066`) | `difficultyHardSoft` | `Hard` |

---

## 8. Study & Gamification Metrics Spec (Real-Data-Only)

* **XP 进度条 (`XpBar`)**：高 `10px`、圆角 `999`，常规表面使用 `xpBarGradient`（`#4F46E5 → #2DD4BF`），深色渐变面板内使用白 `24%` 轨道 + 白色填充；填充动效 `800ms easeOutCubic` 同步数字计数；`disableAnimations` 开启时直接显示终值。
* **指标胶囊 (`StatChip`)**：连胜用 `streak`（`#FF8A3D`）、XP/奖励用 `accentSun`（`#FBBF24`）、卡片/学习元数据用 `textSecondary` + `surfaceSubtle`。
* **严格降级原则**：只渲染后端真实存在的字段，严禁伪造等级、XP、连胜或分数；数据缺失时隐藏对应徽章并降级为简洁的学习欢迎卡片。

---

## 9. Launch Countdown Transition Spec

* 点击 Start 后先展示全屏 3-2-1 倒计时层（`LobbyCountdownOverlay`），每个数字停留 `700ms`，使用 `scale 0.6 → 1.0` + `fade` 动画，并通过 `Semantics(liveRegion: true)` 播报。
* 开启系统减少动画（`MediaQuery.disableAnimations`）时取消缩放，改为 `100ms` 淡入淡出。
* 若启动流程报错，立即取消倒计时并在面板内以行内错误条反馈。