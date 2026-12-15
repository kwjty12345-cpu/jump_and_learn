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