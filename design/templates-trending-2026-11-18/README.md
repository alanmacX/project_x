# 2026-11-18 新增 10 款高定趋势模板与景深壁纸引擎重制记录（V2）

按 [模板规范](../../standards/templates/STANDARD.md) 与 [制作记录](../../standards/templates/AUTHORING.md) 交付 7 款单卡模板 + 3 款一体式组合模板（总计 46+8 = 54 款），并同步升级共享场景渲染管线（`TemplateMark` 支持矢量路径 `path`、偏心径向渐变 `radial`/`fx`/`fy`、物理投影 `shadowBlur`/`shadowY`/`shadowColor` 与 100–900 连续字重）及像素级 `16×16` 轮廓 `depthGrid` 零灰边满幅景深壁纸工坊。

---

## 1. `clock-duo` · 双叠
- 稳定 ID / revision：`clock-duo` / v1（V2 几何重制）
- 名称 / capability：双叠 / `clock`
- 第一眼读数：全画幅上下双层几何雕塑数字（上层双线霓虹中空轮廓 `HH` + 下层实心柔光色块 `MM`）
- 辅助角色：无冗余小字干扰，纯粹几何字形张力
- 视觉性格与两条参考来源：Apple Watch *Numerals Duo* 双色中空/实心几何字形 + 现代海报构成主义
- background / ink / accent：`#0C0E12` / `#F2EEE4` / `#FF5A36`（支持 `cream` / `cobalt` / `ink`）
- 方形布局 / 横向布局：300×300 自研 `duoCenterline` 二阶贝塞尔几何路径双层构图 + 底部径向氛围光晕
- 用户定制：色彩 / 铺满画布（模板底色或智能多色）
- 未配置 / 长内容 / 边界数据的处理：0–9 全字形矢量绘制，00:00–23:59 固定几何边界无溢出
- 新增资产和商业授权：无（纯矢量 `Path2D` 代码绘制）

## 2. `clock-solar` · 晨昏
- 稳定 ID / revision：`clock-solar` / v1（V2 光影重制）
- 名称 / capability：晨昏 / `clock`
- 第一眼读数：以实时太阳坐标为光源中心的偏心径向天穹、磨砂暗色 24h 太阳内盘与双阶夜光表针
- 辅助角色：时辰状态（破晓 / 白昼 / 暮色 / 星夜）与内嵌胶囊数字时间窗
- 视觉性格与两条参考来源：Apple Watch *Solar Dial* 动态偏心天穹光感 + 精密腕表 120 刻度外圈与两段式夜光针
- background / ink / accent：`#0C1A30` / `#F6F1E7` / `#F59E42`
- 方形布局 / 横向布局：300×300 偏心径向渐变天穹 + 120 分度外圈 + r=80 磨砂内盘 + 三层日冕光球 + 投影夜光双针
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：`progressOf('dayprogress', now)` 实时驱动光源焦点 `(fx, fy)` 与日冕轨迹
- 新增资产和商业授权：无

## 3. `clock-california` · 加州
- 稳定 ID / revision：`clock-california` / v1（V2 制表重制）
- 名称 / capability：加州 / `clock`
- 第一眼读数：放射纹盘面、12 点位倒圆角三角夜光标、上衬线罗马（`I, II, X, XI`）下几何无衬线阿拉伯（`4, 5, 7, 8`）与双阶夜光指针
- 辅助角色：星期副标与 3 点位内侧下沉式日历视窗
- 视觉性格与两条参考来源：Apple Watch *California* 经典混排盘面 + 传统制表铁轨分钟圈（Chemin de Fer）与三层立体中轴帽
- background / ink / accent：`#141D2B` / `#F2E5CA` / `#E07A38`
- 方形布局 / 横向布局：300×300 径向太阳纹光泽 + 双圈铁轨刻度 + 立体胶囊夜光条钉 + 3 点位日历窗
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：1–31 日自动居中适配 30×22 日历窗，浅色 `cream` 盘面自动切换深色钢针壳体保证对比
- 新增资产和商业授权：无

## 4. `portrait-magazine` · 杂志景深
- 稳定 ID / revision：`portrait-magazine` / v1（V2 满幅零灰边重制）
- 名称 / capability：杂志景深 / `clock`
- 第一眼读数：100% 边缘满幅真实照片（零顶部人工灰条）与主体前后穿插的几何无衬线锁屏大时间
- 辅助角色：顶部日期星期行（`M月D日 · 星期X`）
- 视觉性格与两条参考来源：iOS 锁屏景深壁纸（Lock Screen Depth Effect）+ Apple Watch *Portraits* 柔光层次
- background / ink / accent：`#182230` / `#F7F4EC` / `#E59560`
- 方形布局 / 横向布局：自适应卡片/画布真实长宽比（`300 × 300*h/w`），支持 6 方位直点选位与横竖满幅
- 用户定制：相册直选 / 素材库 / 自动离线抠图 / `16×16` 像素轮廓 `depthGrid` 遮挡判定 / 5 款胶片影调 / 全页签直拖双指缩放 / 点画面直调 6 方位 / 深浅字色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：无图时呈现双焦点极光径向渐变；全画幅抠图（如猫耳两侧留空）按真实像素 alpha 判定遮挡，保持照片 100% 顶天立地无灰边
- 新增资产和商业授权：无（复用用户本地照片与离线主体提取）

## 5. `day-rings` · 三环
- 稳定 ID / revision：`day-rings` / v1（V2 数字仪表重制）
- 名称 / capability：三环 / `dayprogress`
- 第一眼读数：左上非对称三层高饱和霓虹同心环（匹配同色系暗轨与柔光环端）+ 右上实时数字时间 + 底部三色百分比遥测
- 辅助角色：右上星期/时间/月日与底部今日、本周、本月三栏进度
- 视觉性格与两条参考来源：Apple Watch *Activity Digital* 非对称圆环构图 + 真实日/周/月时间节律（零虚假运动数据）
- background / ink / accent：`#0B0D11` / `#F5F2EA` / `#FA114F`
- 方形布局 / 横向布局：300×300 左上 `(104, 106)` r=74/55/36 宽环 + 右上时间副标 + 底部三栏彩色无衬线百分比
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：闰年 2 月、大小月、周日跨周一均由真实日历精确归一化至 `[0, 1]`
- 新增资产和商业授权：无

## 6. `lunar-phase` · 月相
- 稳定 ID / revision：`lunar-phase` / v1（V2 球面光影重制）
- 名称 / capability：月相 / `lunar`
- 第一眼读数：偏心径向临边昏暗 3D 月球、地照暗面、月海肌理与精确正交投影晨昏线
- 辅助角色：干支纪年、月相雅称、60 分度天球方位圈与农历/公历对照
- 视觉性格与两条参考来源：Apple Watch *Lunar / Astronomy* 真实球体照明 + 东方天文历法留白
- background / ink / accent：`#090E1A` / `#F4EFE4` / `#E5B96E`
- 方形布局 / 横向布局：300×300 径向月晕 + 60 刻度天球圈 + r=52 立体月球（`cream` 主题自动嵌入深空星盘保证月面对比）+ 衬线农历月日
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：覆盖朔月、蛾眉月、上弦月、盈凸月、望月、亏凸月、下弦月、残月全周期正交椭圆投影
- 新增资产和商业授权：无

## 7. `album-standby` · 黑胶电台
- 稳定 ID / revision：`album-standby` / v1（V2 拟物重制）
- 名称 / capability：黑胶电台 / `album`
- 第一眼读数：带真实物理投影的立体专辑封套 + 蝴蝶状对角高光扇面黑胶唱盘 + S 型金属唱臂与电源指示灯
- 辅助角色：专辑名 / 音乐人副标题与本地专辑定时轮播
- 视觉性格与两条参考来源：Dieter Rams *Braun SK 4* 极简唱机 + Apple Music / StandBy 实体封套质感
- background / ink / accent：`#ECE8DE` / `#222426` / `#E05334`
- 方形布局 / 横向布局：300×300 下沉转盘槽 + 13 圈微纹沟槽与高光扇面 + 三阶贝塞尔金属唱臂 + 悬浮投影封套
- 用户定制：封面库（最多 12 张定时轮换）/ 标题与音乐人 / 色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：未选封面时呈现极简深蓝几何爵士默认封套；超长标题与歌手名自动缩字截断
- 新增资产和商业授权：无

## 8. `mix-nightstand` · 床头夜光（一体式组合）
- 稳定 ID / revision：`mix-nightstand` / rev 1（槽位：`face-night-clock`, `face-night-agenda`, `face-night-battery`）
- 名称 / capability：床头夜光 / `ensemble` (`clock` + `agenda` + `battery`)
- 第一眼读数：纯黑 OLED 底面上的绯红荧光柔光大时间（`HH:MM`）
- 辅助角色（2 个）：无框悬浮近期日程（`agenda`）、发光环形电量仪表（`battery`）
- 视觉性格与两条参考来源：iPhone *StandBy Night Mode* 暗室红光护眼屏 + Apple Watch *Night Mode* 荧光层级
- background / ink / accent：`#060709` / `#FF4D2E` / `#FF9538`
- 方形布局 / 横向布局：仅主槽位绘制底面，辅助槽位 `surface=false` 零内嵌盒零分割线；横向 300×150 左大时间右日程与环形电量
- 用户定制：日程与数据 / 整组主题色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：空日程显示「今晚暂无日程」，未知电量显示 `—`，0% 精确显示 `0%`

## 9. `mix-duo` · 双栏看板（一体式组合）
- 稳定 ID / revision：`mix-duo` / rev 1（槽位：`face-duo-clock`, `face-duo-countdown`, `face-duo-calendar`）
- 名称 / capability：双栏看板 / `ensemble` (`clock` + `countdown` + `calendar`)
- 第一眼读数：精密两段式夜光模拟表盘 + 国际橙强调色七列月历与倒数日双栏并置
- 辅助角色（2 个）：无框倒数日读数（`countdown`）、七列当月日历（`calendar`）
- 视觉性格与两条参考来源：iPhone *StandBy* 发布会标志性左表盘右月历双栏画面 + Apple Watch 精密指针工艺
- background / ink / accent：`#0C0E12` / `#F5F2EA` / `#FF6B2C`
- 方形布局 / 横向布局：方形上模拟+数字双显、下左倒数右月历；横向 300×150 左模拟表盘右紧凑倒数+七列完整月历（兼容六行月份，零内嵌灰框）
- 用户定制：倒数日标题与目标日期 / 整组主题色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：无效日期显示 `—`，今日高亮胶囊按 `accentInk` 自动反色保证深浅可读

## 10. `mix-portrait` · 人物画报（一体式组合）
- 稳定 ID / revision：`mix-portrait` / rev 1（槽位：`face-portrait-clock`, `face-portrait-date`, `face-portrait-agenda`）
- 名称 / capability：人物画报 / `ensemble` (`clock` + `date` + `agenda`)
- 第一眼读数：满幅照片与像素轮廓景深前景穿插的锁屏大时间
- 辅助角色（2 个）：顶部日期星期（`date`）、底部渐变暗角上的无框日程（`agenda`）
- 视觉性格与两条参考来源：iOS 锁屏景深壁纸复杂功能组件 + Apple Watch *Portraits* 层叠构图
- background / ink / accent：`#162230` / `#F7F4EC` / `#E59560`
- 方形布局 / 横向布局：主槽位绘制满幅原图、底部柔和暗角与前景主体，辅助槽位无框悬浮于 `layer=2`；支持方形与横向 300×150

---

## 变更的生产文件
- 共享渲染引擎：`TemplateSceneTypes.ets`、`TemplateGeometry.ets`、`TemplatePaint.ets`、`TemplateSnapshot.ets`、`CardColorDistribution.ets`、`previewer/renderer.js`
- 制表与拟物图形库：`TemplateHorology.ets`
- 模板目录与场景：`CardTemplate.ets`、`TemplateScene.ets`、`CompositionCatalog.ets`、`CompositionScene.ets`
- 满幅景深壁纸工坊：`TemplatePhotoCover.ets`、`TemplatePhotoComposition.ets`、`CardCustomizer.ets`、`TemplatePhotoEditor.ets`
