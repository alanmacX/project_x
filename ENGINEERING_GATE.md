# FridgeMemo 工程规范与交付门禁（Engineering Gate）

> **强制约束**：所有人类开发者与 AI Agent 在修改 `FridgeMemo` 代码时，必须严格遵守以下 5 条工程铁律与交付门禁。禁止跳过自动化门禁或靠“肉眼推测”宣布完成。

---

## 一、5 条核心架构铁律

### 1. 模板与自定义器单一事实源（Single Source of Truth）
- **禁止**在 `CardCustomizer.ets` 中继续堆叠散落的 `if (id === '...')` 硬编码判断。
- 所有模板的编辑控件可见性、色板预览角色（`swatchUsesInk`）、取色器标签与照片模式，统一在 **[TemplateEditorSchema.ets](entry/src/main/ets/model/TemplateEditorSchema.ets)** 中声明，`CardCustomizer.ets` 只按 Schema 渲染。
- 任何在自定义器中暴露的颜色/预设/开关，必须在对应渲染层（`TemplateScene.ets` / `CompositionScene.ets` / `PetTimetableScene.ets`）真实生效，**零死控件**。

### 2. 自定义配色对比度护栏
- 禁止用 `personal.palette === 'ink'` 或 `=== 'cream'` 硬编码判断深浅模式；所有子卡片、指针、表盘、图标的深浅自适应必须基于**实际渲染背景亮度**（`templateContrastInk(s.background) === '#FFFFFF'`）。
- 顶层 `templateColors` / `CompositionScene` / `PetTimetableScene` 在用户仅修改 `card.paper`（底色）未修改 `card.ink`（主色）时，必须通过 `ensureReadableInk` 自动保障文本可读对比度（`>= 3.0:1`）。

### 3. 双渲染引擎一致性（Live Canvas vs Snapshot/Widget）
- 凡涉及图层（`layer 0/1/2/3`）、出血（`bleed`）、阴影缩放（`shadowBlur * scale`）、旋转、裁剪（`clipX/Y/W/H`）、动画（如 `petHop` 仅作用于 `layer > 0`），必须同步核对：
  - App 内实时画布：`TemplateFace.ets` + `TemplatePaint.ets`
  - 桌面小组件/快照：`TemplateSnapshot.ets`
- 注意：`TemplateFace` 仅在 `layer === 0` 和 `layer === 2` 上绘制非图片 mark（`layer 1/3` 仅渲染 `kind === 'image'`），遮罩/文字等非图片 mark 不得放在 `layer === 1` 或 `layer === 3`。

### 4. `Index.ets` 状态机收口与零泄漏
- 新增任何弹窗/抽屉/编辑态 `@State` 标志时，必须同步评估并登记到：
  1. `loadCanvas()` 与 `reloadWidgetRoute()` 的瞬态清理路径；
  2. `scheduleInteractionBusy()`（防止定时场景在模态窗打开时在底层篡改画布）；
  3. `onAreaChange()` 窗口跨断点切换（如 Pad 分屏 `<600vp` ↔ 全屏 `>=600vp`）的状态复位。
- 新建画布（`newCanvas()`）受 `scheduleSuppressedCanvasId` 保护，不得被全局旧定时规则立即劫持。

### 5. UI 层级与交互防重入规范
- **设置面板与弹窗**：禁止把 5~6 个平级胶囊按钮平铺塞进一个盒子造成无层级与大片留白；统一采用**「单主视觉/内联预览 + 原生分组设置列表（细分割线 + 右侧摘要与箭头）」**。
- **异步桥接与弹窗提交**（如 `SchoolImportDialog`、`CardCustomizer` 能力编辑）：
  - 异步操作必须加防重入锁（如 `@State replying`）并在提交期间禁用按钮；
  - `ForEach` 回调禁止捕获可能陈旧的 item 闭包，必须通过实时索引函数（如 `liveCap(index, cap)`）读取最新状态；
  - 跨端 JS 桥接 `reply(id, value)` 必须对重复同序号调用保持幂等。

### 6. 桌面小组件刷新架构规范（4 通道契约）
- **通道分工**：
  1. **卡片内置计时器（`TextTimer`）**：驱动时钟、翻页、进度条、课表节次、倒数日等纯时间跳动，零系统配额消耗。
  2. **App 主动推送（`WidgetSync.pushWidgets`）**：画布编辑/装扮/手动改数据立即推桌面，**禁止阻塞在慢网络上**（`allowWeatherFetch = false`）。
  3. **卡片亮屏脉冲（`refreshProvider`）**：亮屏可见时唤醒 `FridgeFormAbility` 现场刷新电量/系统日历。
  4. **后台定时/定点唤醒（`updateDuration: 1` + `WidgetSchedule`）**：`FridgeFormAbility.pushForm` 传 `allowWeatherFetch = true`，仅当缓存过期且超过 30 分钟冷却时静默联网拉新；**断网或接口失败必须保留上次缓存，严禁白屏清空桌面**。
- **能力遍历统一**：所有桌面投影与调度必须遍历 `cardCapabilities(card)`（同时覆盖单卡与组合卡 `template.sources`），禁止只查顶层 `card.capability`。

---

## 二、提交前必跑的一键交付门禁（Definition of Done）

> **一键总门禁（Codex 及所有 Agent 汇报前必跑）**：
> ```bash
> npm run gate && hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
> ```
> `npm run gate` 会按序自动执行：
> 1. `node previewer/build.cjs --check`（纯模型契约指纹校验）
> 2. `npm run templates:check`（11 组模板测试，含 `tests/template-invariants.test.cjs` 死控件/重复预设/越界/遮挡/对比度门禁）
> 3. `node tests/architecture-guard.test.cjs`（架构静态与行为警察：图层一致性、快照阴影与弹跳、`TemplateEditorSchema`、`Index.ets` 状态机、`AddFormMenuItem`、`school-bridge.js` 幂等）
> 4. `node tests/widget-weather-refresh.test.cjs`（桌面后台天气刷新与保旧兜底）
> 5. `npm run test:storage`（7/7 存储完整性门禁）
> 6. `npm test`（全量 133+ 单元测试）

### 分项补充要求
- 若修改了纯模型文件，先执行 `node previewer/build.cjs` 再跑 `npm run gate`。
- **视觉与多端布局改动（必须实机/模拟器验收）**：
  - 至少在手机（`Mate 80 RS`）或平板（`MatePad Pro 12`）模拟器上装包截图核对真实渲染与预览一致性；
  - 通过 `hdc shell hilog -x | grep -iE "JsError|TypeError|ReferenceError|RangeError|Unhandled"` 确认零运行时 JS 异常。
