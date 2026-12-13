# 光环 Halo 设计语言（原 Orbit，2026-12-13 改名）（学自 DawnUI，2026-12-13）

参考：csuyincs-creator/dawnui（180 个黑白微交互，PolyForm Noncommercial）。
只学设计语言与参数，不搬代码。以下为实测统计提炼。

## 核心气质
- 黑白克制：全灰阶，颜色只给状态。站点唯一彩色是黎明橙 #FE4D00，极少用。
- 仪器感：像精密仪表/机械结构，不是可爱风。五组命名：弹性 Elastic、瞬间 Instant、机制 Mechanisms、仪器 Instruments、精简 Essentials。
- 微交互优先：每个控件都要有物理反馈，按压、滑动、回弹都是设计的一部分。

## 色彩令牌（深色）
- 背景 #0A0A0A / #121212，表面阶梯 #171717 → #1D1D1D → #252525 → #2F2F2F
- 描边三档：#272727 / #343434 / #4A4A4A（多用 inset 1px 内描边代替外边框）
- 文字：主 #E8E8E8 / 高亮 #FAFAFA，次 #8A8A8A，弱 #6E6E6E
- 浅色对应：底 #FAFAFA，字 #0D0D0D，线 #E7E7E7，按钮黑底白字
- 阴影：0 2px 6px / 0 6px 14px rgba(0,0,0,.5)，深而柔，不用彩色阴影

## 字体
- Inter / PingFang SC；数字与代码用等宽 ui-monospace / SF Mono
- 小字号为主（9–13px 占多数），字重以 600/700 为主，标题才放大
- 微标签：uppercase + letter-spacing 1–3px；标题 letter-spacing -0.01~-0.035em 收紧

## 形状
- 圆角两极：小圆角 2–10px（仪器感）与全圆胶囊/圆（99px / 50%）并存
- 卡片 12–18px，按钮胶囊，状态点正圆

## 动效（灵魂）
- 统一弹簧曲线 --spring: cubic-bezier(.34, 1.56, .64, 1)，带过冲回弹
- 变体：.3,1.2–1.7（弹性强弱分档）；缓出 .2,.8,.2,1；进出 .6,0,.3,1
- 时长：颜色/背景 .2–.3s，位移 .35–.5s 弹簧，透明度 .15–.4s
- 按压：scale 缩小 + 松开回弹过冲；切换：胶囊滑动而非跳变

## 落到 Halo（SwiftUI 映射）
- 背景 #0A0A0A + 白色微光晕/轨道线，液态玻璃卡透出层次
- 玻璃卡：glassEffect + 1px 高光渐变描边（对应 inset 内描边）+ 黑柔影
- 弹簧：按压 spring(response:.28, damping:.55)；切换 spring(response:.42, damping:.78)
- 当前账号 = 白胶囊黑字（黑白反转即强调，不用彩色）
- 强调色只给状态：进度白、成功绿、失败红；其余全灰阶
- 数字（进度%、大小、版本）用等宽数字 monospacedDigit

## Clay 参考（clay.global/work，2026-12-13）
旧金山设计机构，客户含 Snapchat、Slack、Stripe、Google、Meta、Speedtest。
与 DawnUI 互补：DawnUI 管微交互与黑白令牌，Clay 管品牌与版式。
- 大字排版：标题巨大、字距收紧，一屏一个主张，不堆信息
- 3D/主视觉：每案一个标志性三维视觉锚点，Halo 对应液态玻璃光环
- 留白奢侈：元素少而大，呼吸感即高级感
- 设计系统化：品牌、UI、插画、3D 同一套语言，不拼凑
- 案例式叙事：空状态/引导页像作品页，一图一句话讲清价值
借法：Halo 保持黑白液态玻璃，只借大标题、主视觉、留白与系统一致性，不借其彩色品牌色。

## Clutch UI/UX 机构榜（2026-12-13）
目录站，非设计语言本身；价值是参考名单与流程标准。
2026 秋季榜前列：HTEC、Momentum、Excited、Qubstudio、The Gradient、Eleken、Linkup ST、Creative Navy、Spaceberry、Flying Bisons、Neuron、Bricx、U1CORE、K&Z Design、Guidea、Glow。
行业价：独立项目 $10k–50k，时薪 $50–150，企业级 $75k+。
流程标准：用户研究→信息架构→原型→可用性测试→设计系统→交付→数据迭代。
