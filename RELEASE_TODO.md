# FridgeMemo 上线前 To-Do List

> 记录 2.0 阶段上线前必须完成并逐项验收的核心事项。

- [x] **1. 使用教程**
  - 已完成原生实景动画使用指南 `AppTutorialOverlay.ets`（纯 ArkUI 原生 `Swiper` + `CardFace` 真实组件 + 弹簧动效与触控波纹演示），按序覆盖 5 章：**传统自由画布与满画布 → 定时场景自动换装 → 顶部「更多」一键添加到桌面 → 小贴空间装扮与 3D 景深模板同步 → AI + 创作 Skill 生成 `.fridge` 画布并导入**；支持首次启动自动呈现（`fridge_tutorial_seen_v2`，不劫持桌面小组件冷启动）与首页「更多 → 使用教程」随时重看，已适配手机竖屏与平板/折叠屏宽屏布局。

- [ ] **2. 配套 AI Skill 升级与同步**
  - 同步升级 `skills/fridge-create/` 及外部镜像（`published-skills/` 下 GitHub `fridge-creating-skill` 与 Gitee `fridge-signing-system`），确保 `.fridge` 创作规范与教程中的 AI 生成链路完全对齐：覆盖最新 31 款模板（含 `pet-depth-clock` 3D 环境模式、`pet-weather`、`album-sleeve-stage`、`album-ink`）、本地天气能力、定时场景规则与最新 `design-contract.json`。

- [x] **3. 桌面数据确保能刷新**
  - 已完成 `FormExtensionAbility` / `WidgetSchedule` / `WidgetSync` / `CapabilityProjection` 全链路审计与加固：修复了后台定时唤醒时天气只读旧缓存不联网拉新的高危缺陷（新增 `refreshLocalWeatherIfExpired`，带过期判断、30 分钟冷却与断网保旧兜底），统一通过 `cardCapabilities(card)` 覆盖单卡与组合卡，新增 `tests/widget-weather-refresh.test.cjs` 自动化门禁并将 4 通道刷新契约沉淀入 `ENGINEERING_GATE.md`。

- [ ] **4. 多种设备横竖屏适配**
  - 在直板机（如 `MLR-AL10` / `Mate 80 RS`）、大折叠（`Mate X7`）、三折叠（`Huawei_TripleFold`）、阔折叠（`Pura X Max`）、平板（`MatePad Pro 12`）上完整验证竖屏、横屏、展开/折叠切换时的首页画廊、画布编辑、模板自定义、素材库、小贴空间与弹窗布局，确保无截断、错位或安全区遮挡。

- [ ] **5. 小贴空间 UI 动画微调**
  - 打磨小贴空间入场/退场过渡、底部三按钮与面板切换、挂画/装扮/布置切换手感，以及夜间灯光与 3D 音符/专辑的视觉节奏。

- [ ] **6. 传统 Canvas + 天气 Capability 压力测试**
  - 对自由卡片与传统 Canvas 中的本地天气能力（`weatherLocal`）做全组合压力测试：覆盖 `2×2` / `2×4` / `4×4` 画布尺寸、各种卡片形状（圆角/圆形/胶囊/异形抠图）、多卡叠加、横竖缩放极值、弱网/无定位/缓存过期/极端温度与长城市名等边界状态，确保 App 内与桌面小组件均能完美显示与稳定运行。

- [x] **7. 导入课程表 Web 界面屏幕空间利用优化**
  - 已将导入弹窗扩展至 `height: '100%'`（平板放宽至 `1200vp`），进入教务网页后合并为单行 36vp 紧凑地址栏（点按才展开编辑 URL）、移除网页四边内边距与多余行，并将「子页面」按钮合入底部操作条，大幅释放网页可视面积。

- [x] **8. 导入课程表「请求已失效」Bug 排查与修复**
  - 根因：`SchoolImportDialog.reply()` 缺少防重入锁，双击或快速连续点击弹窗按钮会重复调用 `window.__fridgeSchool.reply(id, value)`，第二次因 `pending.delete(id)` 返回 `'请求已失效'` 且弹窗不退出；同时 `school-bridge.js` 的 `bounded()` 未兼容数组入参、校验器未捕获异常。已加 `@State replying` 防重入锁、桥接层 `reply()` 幂等容错与异常捕获、以及 `请求已失效` 自愈续轮询，并通过单测验证。

- [x] **9. 模版设计仔细 QA**
  - 已完成全部 29 套在售模版静态审计 + 性质不变量 Fuzzer（死控件/重复预设/越界/遮挡均 0，补齐顶层自定义底色自动对比度护栏 `ensureReadableInk`）+ `Mate 80 RS` 与 `MatePad Pro 12` 双端实机截图验收。
  - 2026-12-04：按 `module_design` 的 `992f4f6` 定稿新增 2 款专辑，更新小贴课签与天气。未恢复已下架的设计；当前模板库 31 款。
