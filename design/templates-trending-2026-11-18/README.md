# 2026-11-18 新增 10 款高定趋势模板与景深壁纸升级记录

按 [模板规范](../../standards/templates/STANDARD.md) 与 [制作记录](../../standards/templates/AUTHORING.md) 交付 7 款单卡模板 + 3 款一体式组合模板（总计由 39+5 扩充至 46+8 = 54 款），并重构景深壁纸交互流。所有模板共享 `TemplateScene` / `CompositionScene` 纯函数模型，未引入任何 AI 生成位图或网络请求。

---

## 1. `clock-duo` · 双叠
- 稳定 ID / revision：`clock-duo` / v1
- 名称 / capability：双叠 / `clock`
- 第一眼读数：上下双层巨幅时分数字（`HH` / `MM`）
- 辅助角色：左侧竖排月日与星期色标
- 视觉性格与两条参考来源：Apple Watch *Numerals Duo* 双色字形张力 + iPhone *StandBy* 远距大字海报感
- background / ink / accent：`#141619` / `#F4F0E6` / `#FF6442`（支持 `cream` / `cobalt` / `ink`）
- 方形布局 / 横向布局：300×300 左栏 48vp 日期轨 + 右侧 210vp 双层 110vp `TemplateDigits`；铺满横向自动居中缩放
- 用户定制：色彩 / 铺满画布（模板底色或智能多色）
- 未配置 / 长内容 / 边界数据的处理：纯系统时间驱动，00:00–23:59 双位补零固定宽度无溢出
- 新增资产和商业授权：无（复用已授权 `TemplateDigits`）

## 2. `clock-solar` · 晨昏
- 稳定 ID / revision：`clock-solar` / v1
- 名称 / capability：晨昏 / `clock`
- 第一眼读数：随昼夜时辰实时位移的太阳轨迹天球盘面与双针 + 数字时间窗
- 辅助角色：时辰状态（破晓 / 白昼 / 暮色 / 星夜）与 24h 地平线弧
- 视觉性格与两条参考来源：Apple Watch *Solar Dial* 天穹渐变与太阳高度角 + Braun 精密仪表刻度
- background / ink / accent：`#121C2D` / `#F5EFE4` / `#F49D52`
- 方形布局 / 横向布局：300×300 同心 60 分刻度 + r=93 昼夜轨迹环 + 下半球胶囊数字窗
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：`progressOf('dayprogress', now)` 驱动 0–360° 连续轨道，跨日平滑衔接
- 新增资产和商业授权：无

## 3. `clock-california` · 加州
- 稳定 ID / revision：`clock-california` / v1
- 名称 / capability：加州 / `clock`
- 第一眼读数：经典上罗马（`I, II, X, XI`）下阿拉伯（`4, 5, 7, 8`）双针表盘与 6 点位日历窗
- 辅助角色：星期副标与 6 点位框线日历视窗
- 视觉性格与两条参考来源：Apple Watch *California* 表盘 + 传统制表铁轨分钟圈（Chemin de Fer）
- background / ink / accent：`#192332` / `#F3E7CF` / `#D98245`
- 方形布局 / 横向布局：300×300 双圈铁轨刻度 + 12 点位倒三角夜光标 + 6 点位日历窗
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：1–31 日自动居中缩放于 36×26 视窗
- 新增资产和商业授权：无

## 4. `portrait-magazine` · 杂志景深
- 稳定 ID / revision：`portrait-magazine` / v1
- 名称 / capability：杂志景深 / `clock`
- 第一眼读数：刊头通栏大号时间（`HH:MM`）与前景人物/宠物穿插遮挡
- 辅助角色：顶部刊期行（`M月D日 · 星期X`）
- 视觉性格与两条参考来源：iOS / HarmonyOS 杂志锁屏景深壁纸 + Apple Watch *Portraits* 封面排版
- background / ink / accent：`#23282E` / `#F7F4EC` / `#E09F67`
- 方形布局 / 横向布局：自适应卡片/画布真实长宽比（`300 × 300*h/w`），支持 6 方位与横竖铺满
- 用户定制：相册直选 / 素材库 / 自动离线抠图 / 壁纸景深与抠图贴纸切换 / 5 款胶片影调 / 缩放滑杆与触控拖拽 / 6 方位与深浅字色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：无图时展示柔和渐变拱门与引导文案；主体遮挡单字超 45% 或整体超 38% 时自动前置时间保证可读
- 新增资产和商业授权：无（使用用户本地照片与离线主体提取）

## 5. `day-rings` · 三环
- 稳定 ID / revision：`day-rings` / v1
- 名称 / capability：三环 / `dayprogress`
- 第一眼读数：今日 / 本周 / 本月三层圆头同心能量环与百分比读数
- 辅助角色：底部三栏今日、本周、本月精确百分比对照
- 视觉性格与两条参考来源：Apple Watch *Activity Rings* 圆环几何张力 + 真实时间节律仪表（零虚假运动数据）
- background / ink / accent：`#111317` / `#F4F1E8` / `#FF4D6D`（三环随四套主题色自动谐波配比）
- 方形布局 / 横向布局：上方 r=84/65/46 三同心环 + 下方三等分数值列
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：闰年 2 月、大小月（28/29/30/31 天）、周日跨周一均由真实日历精确归一化至 `[0, 1]`
- 新增资产和商业授权：无

## 6. `lunar-phase` · 月相
- 稳定 ID / revision：`lunar-phase` / v1
- 名称 / capability：月相 / `lunar`
- 第一眼读数：按真实农历朔望日（初一至三十）动态绘制的立体月相圆盘与月相名
- 辅助角色：干支纪年、月相雅称（朔月/蛾眉月/上弦月/盈凸月/望月/亏凸月/下弦月/残月）、农历月日与公历对照
- 视觉性格与两条参考来源：Apple Watch *Lunar* 天文月相盘 + 东方夜空留白美学
- background / ink / accent：`#101726` / `#F4EFE4` / `#E5B96E`
- 方形布局 / 横向布局：300×300 中央深空星盘勋章（保证铺满浅色画布时月影边缘依旧锐利）+ 上下衬线读数
- 用户定制：色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：ICU 农历解析异常时回退至十五望月，所有月影椭圆严格收敛在 144×144 星盘内
- 新增资产和商业授权：无

## 7. `album-standby` · 黑胶电台
- 稳定 ID / revision：`album-standby` / v1
- 名称 / capability：黑胶电台 / `album`
- 第一眼读数：圆角专辑封套 + 半露纹理黑胶唱片 + 精密唱臂与底部曲目信息
- 辅助角色：专辑名 / 音乐人副标题与定时封面轮播
- 视觉性格与两条参考来源：iPhone *StandBy Now Playing* + Braun *SK 4* 极简黑胶唱机工业设计
- background / ink / accent：`#EFECE4` / `#262826` / `#E05A3A`
- 方形布局 / 横向布局：300×300 阳极氧化浅灰托盘 + 左封套右唱盘唱臂构图
- 用户定制：封面库（最多 12 张定时轮换）/ 标题与音乐人 / 色彩 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：未选封面时在固定浅米色封套上使用深棕对比字 `#40382C`；超长专辑名自动缩字截断
- 新增资产和商业授权：无

## 8. `mix-nightstand` · 床头夜光（一体式组合）
- 稳定 ID / revision：`mix-nightstand` / rev 1（槽位：`face-night-clock`, `face-night-agenda`, `face-night-battery`）
- 名称 / capability：床头夜光 / `ensemble` (`clock` + `agenda` + `battery`)
- 第一眼读数：黑曜石底面上的琥珀红夜视大号时间（`HH:MM`）
- 辅助角色（2 个）：近期日程（`agenda`）、12 段发光格电量条（`battery`）
- 视觉性格与两条参考来源：iPhone *StandBy Night Mode* 暗房红光 + Apple Watch *Modular Ultra* 秒点外圈
- background / ink / accent：`#0D0F12` / `#FF643B` / `#FF9F47`
- 方形布局 / 横向布局：方形 300×300 上下三层无分割线构图；横向 300×150 左半巨幅时间 + 右上日程 + 右下分段电量条（标准床头横屏钟比例）
- 用户定制：日程与数据 / 整组主题色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：空日程显示「今晚暂无安排」，未知电量显示 `—`，0% 精确显示 `0%`

## 9. `mix-duo` · 双栏看板（一体式组合）
- 稳定 ID / revision：`mix-duo` / rev 1（槽位：`face-duo-clock`, `face-duo-countdown`, `face-duo-calendar`）
- 名称 / capability：双栏看板 / `ensemble` (`clock` + `countdown` + `calendar`)
- 第一眼读数：主时间读数与双栏日历/倒数日信息矩阵
- 辅助角色（2 个）：倒数日卡片块（`countdown`）、当月七列迷你日历（`calendar`）
- 视觉性格与两条参考来源：iPhone *StandBy Split View* 双组件并置 + Apple Watch *Infograph Modular*
- background / ink / accent：`#181D26` / `#F4F0E6` / `#5F8FF2`
- 方形布局 / 横向布局：方形上时间下左倒数右月历；横向 300×150 左栏时间+紧凑倒数日，右栏完整七列月历（兼容六行月份）
- 用户定制：倒数日标题与目标日期 / 整组主题色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：无效日期显示 `—`，今日高亮圆点按 `accentInk` 自动反色保证深浅可读

## 10. `mix-portrait` · 人物画报（一体式组合）
- 稳定 ID / revision：`mix-portrait` / rev 1（槽位：`face-portrait-clock`, `face-portrait-date`, `face-portrait-agenda`）
- 名称 / capability：人物画报 / `ensemble` (`clock` + `date` + `agenda`)
- 第一眼读数：人物/宠物景深主体穿插刊头大时间
- 辅助角色（2 个）：顶部刊头日期（`date`）、底部柔光遮罩日程条（`agenda`）
- 视觉性格与两条参考来源：Apple Watch *Portraits* 多复杂功能表盘 + 杂志封面人物摄影构图
- background / ink / accent：`#242C28` / `#F6F2E9` / `#DF9D67`
- 方形布局 / 横向布局：方形 300×300 居中刊头与全幅景深照片；横向 300×150 左侧刊头时间日程 + 全画幅背景与前景抠图穿插
- 用户定制：照片与自动主体抠图 / 缩放拖拽构图 / 深浅字色 / 日程编辑 / 整组配色 / 铺满画布
- 未配置 / 长内容 / 边界数据的处理：默认 `fit` 完整保留人物主体不裁头脚，切至壁纸模式支持无白边 `cover` 满铺；底部渐变暗角保障白色日程文字清晰可读
