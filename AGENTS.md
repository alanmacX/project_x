# Repository Instructions（Codex & 所有 AI Agent 必读）

> **强制执行**：在本仓库做任何前端打磨、交互重构、模板修改或功能迭代时，**必须先阅读 [ENGINEERING_GATE.md](ENGINEERING_GATE.md)**，并在每次提交/汇报前跑通一键工程门禁：
> ```bash
> npm run gate && hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
> ```

## 一、绝对红线（自动化门禁会直接拦截）
1. **模板自定义器单一事实源**：所有模板编辑控件显隐、色板角色、标签与照片模式统一在 [TemplateEditorSchema.ets](entry/src/main/ets/model/TemplateEditorSchema.ets) 声明，**禁止**在 `CardCustomizer.ets` 新增散落 `if (id === '...')` 分支。
2. **严禁硬编码深浅模式**：禁止写 `palette === 'ink' | 'cream'` 判断深浅；必须基于实际背景亮度（`templateContrastInk` / `ensureReadableInk`）自适应，保证单改底色也绝不出现白字白底/黑字黑底。
3. **双渲染引擎图层一致**：`TemplateFace` 仅在 `layer 0` / `layer 2` 绘制非图片元素（`layer 1/3` 仅渲染 `image`），**禁止**在 `TemplateScene.ets` / `CompositionScene.ets` 给非图片 mark 设置 `.layer = 1` 或 `3`；`TemplateSnapshot.ets` 必须使用 `#00000055`（RRGGBBAA）且 `petHop` 仅作用于 `m.layer > 0`。
4. **`Index.ets` 状态机收口**：新增任何弹窗/抽屉/编辑态 `@State` 必须同步清理于 `loadCanvas()`、`reloadWidgetRoute()`、`scheduleInteractionBusy()` 与 `onAreaChange()`；新建画布保留 `scheduleSuppressedCanvasId` 保护；画布尺寸规范值永远是 `'2*2' | '2*4' | '4*4'`（星号，不是 `x`）。
5. **交互防重入与原生层级**：设置弹窗采用「主预览/主动作 + 原生分组设置行」，禁止堆叠平级胶囊与大片留白；`ForEach` 回调禁止捕获陈旧闭包（使用 `liveCap()`）；异步提交必须加防重入锁。
6. **桌面小组件 4 通道刷新与一键加桌**：`FridgeFormAbility` 后台刷新必须保持 `allowWeatherFetch = true` 且断网保旧；统一遍历 `cardCapabilities(card)`；首页画布卡片保留 `AddFormMenuItem` 原地一键精准加桌。

## 二、前端打磨推荐工作流（给 Codex）
1. 改前先读涉及模块 + `ENGINEERING_GATE.md` + `standards/templates/STANDARD.md`（若改模板）。
2. 纯模型有改动时先跑 `node previewer/build.cjs` 更新生成产物，再跑 `npm run gate`（涵盖 11 组模板与性质不变量 Fuzzer + `architecture-guard` 架构警察 + 桌面刷新 + 7 组存储 + 133 组单测）。
3. 原生 `.ets` 改动必须通过 `hvigorw assembleHap --no-daemon`，UI 改动在 `Mate 80 RS` / `MatePad Pro 12` 模拟器截图并检查 `hilog` 零 `JsError`。
