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


## 2026-12-05 · 小贴与画布体验

### 画布的产品契约

- **画布是作品，卡片是图层，模板是卡片的起点。** 把第二个模板加到同一张画布，和放上一张照片是同一类动作：追加一张可移动、可缩放、可撤销的卡片，不替换任何旧作品内容。
- 「铺满画布」是一个几何／主底面的角色，不是删除其他图层的指令。第一张模板默认铺满；有内容时，新模板默认自由摆放、避开现有自由图层。主动选「铺满」可移交该角色，原持有者退回自由位置。组合模板仍是一张卡，内含多种数据；定时场景的「一张中央卡片」不等于普通画布只能放一张模板。
- 根因：此前 `finishCustomizer()` 在加入模板前过滤了所有现存模板，保存和返回首页只显示了被修改后的结果。现在草稿取消不写入，确认只追加；画布级历史记录整笔事务。返回首页优先用缩略图；首张卡若没有有效缩略图，使用画布本身的图层做过渡，不等读盘或 GPU 截图。
- 升级继续用原有画布、卡片、Form 绑定和作品包版本。小贴倒数从新增目录下架，已存作品与导入包继续读、编辑、显示；已保存的景深旧层序保留，新作品不再提供「时间在前」。尚未覆盖安装验证，不把模型回归当成真机升级验收。

### 小贴桌面与帧性能

- 桌面的 Form 投递读取保存的画布／定时规则，投影能力数据和当前小贴外观，写入图片与一份显示包，不因换装改写其他作品。景深底图由场景、光线、可见布置和横竖规格决定；角色前景再带外观键。仅换装跳过背景 PNG 合成与写入，命中工作线程的深度缓冲时也跳过场景栅格化；冷工作线程仍要计算遮挡。
- 原子边界：每张 PNG 先写独立临时文件，完整后同目录重命名；前景只在所需底图就绪后提交；投影只在两张图可用时换成新组。多个 Form 不承诺同时切换，每个 Form 独立投递、失败保留旧画面。
- 清理范围：空闲维护扫掉超过一天的孤立临时文件；不会在换装时删除成品。部分成品曾入旧画布、恢复快照或旧 Form，不能按年龄或配色猜是否废弃。后续把纯投影单独放进有容量上限的缓存，并做引用安全回收。素材库多选移出只删目录可见性，不删底层照片。
- 已确认的软件路径浪费：纯软件降级每 90ms 重画整场，即使没有交互。现在只在入场、动作和控件变化时刷新。原生 3D 偶发掉帧的原因尚未经过设备 trace 验证。
- 离线复核：生产软件渲染器，384×384，每组 7 次取中位数。沙滩完整渲染 10.5 ms → 热缓存只渲角色 2.0 ms；玻璃屋 17.2 ms → 2.0 ms。两场景角色前景和冷渲输出逐像素一致，换装前后背景逐像素一致。只测栅格化/图像生成，不计 PNG、Form 投递或真机帧。另存 [底部控件三版对比](design/pet-space-refresh-2026-12-05/dock-material.png) 和 [墨镜模型前后对比](design/pet-space-refresh-2026-12-05/eyewear.png)。
- [ ] 真机帧验收：从首页进出三个小贴场景、切昼夜、换装、连点角色/空景、退回并排队更新 Form。录制 DevEco Profiler Frame，按 App / RenderService / GPU 分开看，关联 `Fridge.PetStage.SoftwareFrame`、`Fridge.PetClock.RoomAndActor`、`Fridge.PetClock.Actor`；对照首次、缓存热命中、连换几套、后台恢复。记录 P50/P95/P99 和丢帧数，区分静态 GPU 负担与 UI 线程任务。按 [华为 Frame 分析](https://developer.huawei.com/consumer/cn/doc/harmonyos-Guides/ide-insight-session-frame/) 操作。
- [ ] 覆盖安装验收：旧版测试作品至少含两张模板图层、小贴倒数、时间在前的景深、真实导入素材、已固定桌面 Form；不卸载直接升级。检查两张图层、撤销/重做、旧布局、Form binding、离线保旧、素材和备份/恢复。API 24 和 26 都测，手机横竖屏和平板横屏分别截图。

### 后续优先级

- [ ] 教程文案和卖点重新设计。先明确用户第一次打开要做成什么，再决定六章是否都需保留；本轮只调整播放、翻页和点击示意。
- [ ] 跟踪鸿蒙独占能力。优先验证 API 26 原生底部页签材质实际生效范围、折叠/多窗口和当前 API 24 回退；有明确的持续任务（例如专注倒计时）才试本地实况窗，不把普通时钟再做一份。关注 [API 26 新能力](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/os-new-feature-2600/)、[沉浸光感作用范围](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/changelogs-for-all-apps-7003/) 和 [实况窗](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/liveview-introduction/)。
- [ ] **最后优先级／下一 milestone：** 首页画布小文件夹。先做轻量归类和取消归类，不改画布 ID、桌面绑定、定时规则或导出格式。核心拼贴、设备与升级验收完成前不排入本轮。

### 真机阶段记录 · 2026-12-05

- USB 真机，旧包入场与新版覆盖安装后入场分别录制。覆盖安装未卸载，首页作品数前后均为 12；作品内容、桌面 Form 绑定和备份往返仍需独立检查。
- 新包首次入场出现约 255 ms 的应用 VSync 回调，其中 `SceneAdapter::propSyncSync_` 约 254 ms；录制中 10 次 `vkCreateGraphicsPipelines` 持续约 43 ms（中位数）、最长约 75 ms。RenderService 的 `RenderFrame` 中位数约 9.2 ms；这些是 trace 切片耗时，不是 FPS 或 GPU 单独耗时。
- 原始 trace 保存在本地 `output/device-trace-2026-12-05/`。后续优先对照热重入与首次切各场景，核对 Vulkan 首编译与 SceneAdapter 同步等待是否重合，再决定预热或减少首帧材质变体。
- 同进程热重入：最长应用 VSync 回调 34.5 ms，`SceneAdapter::RenderFunction` 最长 16.3 ms；剩余峰值主要落在 `Index` 重渲染（约 31 ms）及 Component3D 渲染任务（约 21 ms）。首进和热重入应分开优化；当前均为单次样本。

### 架构重构、120Hz 渲染管线优化与升级迁移加固 · 2026-12-06

- **严格零视觉篡改原则**：完整保留原生 `HdsTabs` + `hdsMaterial.MaterialType.IMMERSIVE`、原生 `HdsNavigation`、既有暖纸色体系与 `camera.msaa = true`，所有重构聚焦渲染管线、内存、状态正确性、定时器与架构清理。
- **主页闪烁、返回卡顿 & 顺滑过渡**：`CanvasGallery.ets` 拆出 `@Observed class GalleryTileState` + `@ObjectLink` 隔离的 `@Component struct GalleryTile`，稳定 `tile.id` key 避免整块销毁闪烁同时响应式更新坐标与尺寸（真机 4 列瀑布流 0 重叠）；双缓冲缩略图切换加 `150ms` 淡入、`loadItems()` 单次批量提交、返回动画期间暂停后台截图与 3D 徽章、筛选切换补原生 `240ms Curve.Friction` 过渡；修复 `clockPulse()` 每分钟无条件推桌面小组件；清理 `CanvasGallery` 与 `CalendarRulesDialog` 悬挂定时器；补齐 `TemplateFace.ets` layer-2 `ink` Canvas `onAreaChange` 重绘。
- **小贴空间 120Hz 渲染管线与内存修复**：`PetStage3D.ets` 去掉 `stageRenderScale()` 对 `!this.expanded` 的切换（消除进出户外场景时 23.62 ms 主线程 `Component3D::RenderTask` + `CreateSwapchainKHR 12.5 ms` + `CreateImages 12.2 ms` 交换链重建）、改用显式布尔 `cameraApplied` 判重相机、自发光贴图去重、昼夜切光迁入 VSync 帧循环、`raycastPending` 在关闭/释放时重置；`PetPoseEngine.ets` 展开态解锁 120Hz `DisplaySync`；`NavigationChrome.ets` 新增 `scrollable = false` 供 `PetSpaceOverlay` 非滚动 3D 顶栏使用（保留原生 `IMMERSIVE` 按钮玻璃，关闭无效的滚动渐变模糊快照，同时消除天空透出底层首页残影）；`PetSpaceOverlay` 面板与底栏补充原生轻过渡。
- **数据完整性、内存与桌面耗电修复**：修复 `BoardCard.copyCard()` 漏拷贝 8 个 `FridgeCard` 字段（`memento`、`html`、`hidden`、`capFree`、`subjectDepth`、`depthCapabilityFront`、`depthGroup`、`reliefSrc`）；`PetThumbnailCache.ets` / `PetSoftware3D.ets` 热工作线程改用零拷贝空 buffer 派发并在空闲 5s 回收主线程 ~8 MB GLB 原始缓冲（冷重启自动 `PET_WORKER_COLD` 回载）；`FridgeWidgetCard.ets` 将小贴被动 `petPhase++` 从每秒 1 次节流至每 4 秒 1 次；移除死文件 `FridgePreviewWorker.ets`。
- **应用市场上架版本升级保护**：定位上次上架版本为 `1.2.0`（`versionCode 1002006`, commit `419aa1bb`），同步兼容 `1.1`（`5287b809`）与 `1.0.0`（`18108e5`）。加固 `LibraryStorage.ets` 旧 XML 迁移兜底与 `weatherLocal` 遥测防误冲突；新增 `tests/upgrade-migration.test.cjs`（8/8 存储套件）与 `tests/architecture-guard.test.cjs` 永久防退化守卫。
- **真机实测结果（`MLR-AL10 / 5KLBB25C19200110`，1600×2560，120Hz，覆盖安装保留全部 12 张用户画布）**：
  - **小贴空间（入场 → 打开布置面板 → 退出）**：`RS DoComposition` 中位周期 **8.34 ms（~119.9 Hz）**、P95 **8.50 ms**；`CreateSwapchainKHR` / `CreateImages` **1× → 0×**；`FlushRenderTask` max **24.43 ms → 0.96 ms**（>8.3ms = 0）；`SceneAdapter::RenderFunction` P50 **0.21 ms**、max **40.10 ms → 10.86 ms**（>16.7ms = 0）；`Index CustomNodeUpdate` max **36.88 ms → 12.58 ms**（>16.7ms = 0）；`DisplaySync` max **38.53 ms → 15.22 ms**（>16.7ms = 0）；`RenderFrame` P50 **0.41 ms**、P95 **0.62 ms**（>8.3ms = 0）；Native Heap PSS **119.0 MB → 93.1 MB**（-25.9 MB）。
  - **首页（筛选切换 + 滑动 + 进画布 + 返回首页）**：`CustomNodeUpdate` max **3.28 ms**（>8.3ms = 0）、`OnVsync` max **7.90 ms**（>8.3ms = 0）、`DisplaySync` max **7.84 ms**（>8.3ms = 0）、`FlushRenderTask` max **2.30 ms**（>8.3ms = 0），中位帧率 **~119 Hz**，首页卡片 0 重叠、0 闪烁、原生 `HdsTabs` 玻璃完整保留。
