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

## 小贴天气（`pet-weather`）
- 能力：`weatherLocal`（共用本机 `WeatherSnapshot`，仅展示数据进入 Form，配置与凭据不越界）。
- 主信息：实时/逐时预报温度（`digits`）+ 小贴统一状态机 3D 交互立绘（`PetWeatherProps3D` 在同一 Z-buffer 中与小贴融合渲染：晴热/晴为 3D 立体太阳、雨/雷雨为 3D 小雨伞+晶莹雨滴、雪/低温为 3D 雪云+飘雪球、阴天为 3D 蓬松云朵）。
- 景深交互与自适应版式：支持 `petForeground`（小贴+3D天气在前 / 温度在前）；横向 `300×150`（2×4）采用温度与小贴+3D天气横向景深叠排，方形 `300×300`（2×2 / 4×4）采用大温度居中 + 小贴前景景深交错。所有文本显式声明 `w/h/lines`。
