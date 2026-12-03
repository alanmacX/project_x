# Repository Instructions（所有 Agent 必读）

> **强制前置阅读**：在本仓库进行任何开发、修 Bug 或模板/UI 迭代前，**必须先阅读 [ENGINEERING_GATE.md](ENGINEERING_GATE.md)** 并严格遵守其中的 5 条架构铁律与提交门禁。

## 核心规则速查
1. **模板与自定义器单一事实源**：
   - 涉及内置模板、组合、模板预览或模板定制时，先读 [模板规范](standards/templates/STANDARD.md) 与 [ENGINEERING_GATE.md](ENGINEERING_GATE.md)；新增设计按 [制作记录](standards/templates/AUTHORING.md) 补齐记录。
   - 所有模板编辑控件的显隐、色板角色、标签与照片模式统一在 [TemplateEditorSchema.ets](entry/src/main/ets/model/TemplateEditorSchema.ets) 声明，禁止在 `CardCustomizer.ets` 散落新增 `if (id === '...')` 硬编码。
   - 禁止按 `palette === 'ink' | 'cream'` 写死深浅模式，必须基于实际背景亮度（`templateContrastInk` / `ensureReadableInk`）自适应对比度。
2. **组合规范**：
   - 组合必须设计为一个共享底面的完整画面；一个模板是一张 card；辅助来源保存在 `template.sources`，内部排版不成为独立图层；禁止将独立小卡网格当作新组合设计。
3. **状态机与 UI 规范**：
   - 修改 `Index.ets` 弹窗/抽屉/定时状态时，必须同步维护 `loadCanvas()`、`reloadWidgetRoute()`、`scheduleInteractionBusy()` 与 `onAreaChange()` 清理逻辑。
   - 表单/设置页采用「主预览/主动作 + 原生分组设置行」，禁止平铺堆叠胶囊按钮；异步提交必须加防重入锁与实时状态读取。
4. **提交前必跑门禁（缺一不可）**：
   - 纯模型/模板改动：`node previewer/build.cjs && npm run templates:check`（自动运行 `tests/template-invariants.test.cjs` 性质不变量门禁，拦截死控件/重复预设/低对比度/越界/遮挡）。
   - 存储/核心逻辑改动：`npm run test:storage && npm test`。
   - 原生 `.ets` / UI 改动：`hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon`，并在模拟器（`Mate 80 RS` / `MatePad Pro 12`）实机截图与 `hilog` 零异常验证。
