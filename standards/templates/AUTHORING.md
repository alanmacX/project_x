# 新模板设计记录

复制本记录到对应设计目录的 README，再开始实现。

```text
稳定 ID / revision：
名称 / capability：
第一眼读数：
辅助角色（最多 2 个）：
视觉性格与两条参考来源：
background / ink / accent：
方形布局 / 横向布局：
用户定制：数据 / 色彩 / 照片 / 抠图
未配置 / 长内容 / 边界数据的处理：
新增资产和商业授权：无，或来源/许可证
变更的生产文件：
180vp / 方形 / 横向截图：
自动检查 / 原生验收记录：
```

## 组合代码骨架

下面是声明结构，不是已注册模板。几何以实际构图为准。

```ts
// CompositionCatalog.ets：新增稳定 ID；实际落地时还要写横向 compositionLayout 分支。
{id:'mix-example', revision:1, name:'示例', slots:[
  {id:'face-example-clock',kind:'clock',role:'主时间',x:0,y:0,w:300,h:300,primary:true},
  {id:'face-example-agenda',kind:'agenda',role:'下一个日程',x:24,y:180,w:252,h:96,primary:false}
]}
// CardTemplate.ets：公开 ensemble 的 sources 顺序与各槽位 capability 保持一致。
// CompositionScene.ets：每个槽位共用 compositionColors；只画它自己的信息。
// 工厂只创建一张 card；主来源存 capability，其他来源存 template.sources。
// 槽位只生成内部 scene marks，不能插入独立 card 或 group。
// 后续渲染、绑定、存储和刷新继续走原来的 card 管线。
```

不新增模板专属定时器、文件夹、数据仓库或网络请求。需要新能力时先扩展 capability 数据框架，再设计模板。


## 2026-11-26 入选精品模版合入记录（Wave 1 / 2 / 3 / 5，共 14 款单卡）

- **Wave 1（3 款）**：`clock-flux`（潮汐反色 / `clock`）、`agenda-timeblock`（时间胶囊 / `agenda`）、`anniversary-zine`（景深画报 / `anniversary`，接入离线抠像 Layer 3 景深穿插）。
- **Wave 2（7 款全自适应专辑）**：`album-halo`（光晕微边）、`album-mat`（留白画垫）、`album-fullbleed`（满幅浮岛）、`album-bento`（胶囊便当）、`album-swiss`（瑞士网格，保留左上歌手署名）、`album-masthead`（叠印画报，纯刊头无歌手胶囊）、`album-crate`（唱片双叠，后层 8° 倾斜探出下张封面）。统一由 `AlbumAdaptiveColor` 从封面采样色实时派生 CIELAB 海报色、浅瓷底、深曜底与 WCAG 对比字色。
- **Wave 3（3 款）**：`date-vignelli`（撕页巨字 / `date`）、`day-curtain`（昼光推移 / `dayprogress`）、`course-bento`（课表双拼 / `timetable`）。
- **Wave 5（1 款）**：`agenda-receipt`（热敏小票 / `agenda`，含 14 齿锯齿撕边、纸纹叠加与桌面点击吐纸翻页热区）。
- **尺寸与资产**：全部 14 款同时支持 `300×300`（2×2）与 `300×150`（2×4）独立版式；零外部网络或 AI 位图依赖。

## 2026-12-01 模板库与小贴空间精修

见[三款小贴模板的制作与验收记录](../../design/template-refinement-2026-12-01/README.md)。

## 小贴课表

见[小贴课表的制作记录](../../design/pet-timetable/README.md)。

## 小贴天气旧版制作记录（`pet-weather`，已被下方定稿替代）
- 能力：`weatherLocal`（共用本机 `WeatherSnapshot`，仅展示数据进入 Form，配置与凭据不越界）。
- 主信息：实时/逐时预报温度（`digits`）+ 小贴统一状态机 3D 交互立绘（`PetWeatherProps3D` 在同一 Z-buffer 中与小贴融合渲染：晴热/晴为 3D 立体太阳、雨/雷雨为 3D 小雨伞+晶莹雨滴、雪/低温为 3D 雪云+飘雪球、阴天为 3D 蓬松云朵）。
- 景深交互与自适应版式：支持 `petForeground`（小贴+3D天气在前 / 温度在前）；横向 `300×150`（2×4）采用温度与小贴+3D天气横向景深叠排，方形 `300×300`（2×2 / 4×4）采用大温度居中 + 小贴前景景深交错。所有文本显式声明 `w/h/lines`。

## 2026-12-04 定稿 · 小贴课签

- 设计来源：[module_design main @ 992f4f6 / 小贴课签](https://github.com/alanmacX/module_design/tree/992f4f6203997e7e1eb5b36e301733da9d3e9caf/xiaotie-studio/course)。继续使用 `pet-timetable` / `timetable`，不迁移作品、课程数据或 Form 绑定。
- 主课签显示本节、下一节或明日第一节；只有当天确有随后课程时才露出背签。无数据使用短状态；课程名、时间、教室使用分别测量的文字框。
- 方卡上下叠放，宽卡把立体磁贴移向右上。去除旧时间轨道、剩余分钟与分割线。沿用小贴空间装扮、照片覆盖和已有渲染资产；没有新增下载或 provider。

## 2026-12-04 定稿 · 小贴天气

采用 [定稿天气构图与自制 3D 图标](https://github.com/alanmacX/module_design/tree/992f4f6203997e7e1eb5b36e301733da9d3e9caf/xiaotie-studio/weather)。原 `pet-weather`、天气设置、离线快照和四通道 Form 刷新不变；方形以图标与温度为主，横向加城市和天气文字。晴/多云/雨/雪使用仓库自制 WebP；原角色继续跟随小贴空间或单卡照片。无快照显示占位符，不制造示例温度。

## 2026-12-04 定稿 · 两款专辑

设计来源：[module_design main @ 992f4f6 / 专辑](https://github.com/alanmacX/module_design/tree/992f4f6203997e7e1eb5b36e301733da9d3e9caf/catalog-v2/album)。

- `album-sleeve-stage` / 唱片封套：方形上图下字，横版左字右图；用纸边、投影和轻旋转表现封套，不叠假唱机。
- `album-ink` / 对开：保留完整封面，用取色的斜切纸面分区；标题不压图。Latin 字体为随稿 OFL 授权的 Newsreader，其他文字使用系统衬线族。
- 两款使用原专辑能力和素材库、App 与桌面共用的轮换时基；未重新上架任何旧模板，也不替换旧 ID。

## 小贴空间景深时钟与天气穿插

- `pet-depth-clock` 新建时默认跟随当前小贴空间。方形和横向各使用同机位背景／透明角色对；保存的卡不因换环境而改写，画布、画廊和 Form 在投影时更新。渲染失败保留最后可用对或普通角色。切回纯色底不再跟随。
- 环境缓存区分日夜、装扮、世界和有效道具配置；小贴空间内的动态相册、动作和镜头不进入时钟作品。
- 时间和日期使用传统数字与轻微字影，不绘制底板。环境底图含原场景天空底色，背景和角色共用铺满裁切；穿插模式允许小贴遮住部分数字下沿，但保护数字上半部。
- `pet-weather` 只有温度文字切换前后层：「小贴在前」时角色与温度穿插，「温度在前」时完整显示温度。天气图标保持固定层级，不参与遮挡。
