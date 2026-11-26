-- xenomath-runtime.lua —— v1 运行时覆盖驱动 fallback（数学侧引擎）。
--
-- 数学侧机制：pre_mlist_to_hlist_filter 遍历数学列，对每个 math_char 查「当前数学族字体
-- 是否实有该字形」；缺则按注册顺序（FBFAMS 链）逐级重指后备数学族的 fam 字段。
-- 层0 = 当前族有字形（unicode-math 原生路由，零触碰）；层1 = 只对裸字符/`\mathit`
-- （sym 模式，现为默认值——见下方 `\mathit` 专节）这条默认路径生效，三步各自独立
-- 查询、不设前提（逐字符判断，不是按字体整体判断）：
-- ① 数学字体的官方姐妹正文字体真斜体（M.sibling_realitalic_fam，按 \setmathfont 的
-- 字体名查 M.math_font_companions 配对表解析，查不到给表外档位后备 M.companion_backup）；② family 0
-- 现场 FakeSlant 克隆（M.layer1_fakeslant_fam）；③ 姐妹字体自己的现场 FakeSlant 克隆
-- （M.sibling_fakeslant_fam，无条件构建，不管①有没有找到）。三步都失败**不退回
-- family 0 本身不假斜**——那样会让 force_italic 触发的场景（digamma/希伯来字母/裸打
-- 大写希腊字母，这些字符 family 0 原生就有字形）悄悄退化成正体，没有警告，是重构前
-- 旧实现藏着的正确性问题。三步都失败，或不是默认路径，才进两轮链式回退（合并原
-- "层2/层3"——两者在代码层面从来就是同一条扁平链，只是
-- 注册时一次性定死真斜体/假斜体策略；实测 7 款数学字体证实"层1命中≠真斜体"是结构性
-- 现象后，改成注册时自动探测每个字体有没有真斜体，运行时分两轮扫：第一轮扫全部探测到
-- 真斜体的候选，全灭了才进第二轮扫"至少有正体、假斜顶上"的候选，见 fix() 与 .sty 的
-- \pn@addnf）。\mathrm 不吃层1，走自己独立的三级链：(a) 首选字体（sym=数学字体本身，
-- 字符来自 range=up 字体时=那个 range 族；text=正文路线族，即 \setmathrm 的字体，不写时
-- =正文字体；M.mathrm_primary_fam）→ (b) 首选字体的配对搭档（M.mathrm_companion_fam，按层 0
-- 实际字体的家族名双向查配对表，查不到给表外档位后备；见文件后部"层 1 以层 0 实际字体为锚"）→ (c) 现有注册
-- 正体链（M.fams_upright，不变）。默认分支下 unicode-math 自己不认识的字符没有 fam
-- 信号，靠 g__um_switchto_up_tl attribute 插桩补（跟 \mathbfit 同一套机制）。\mathbf
-- 复用 \mathrm 解析出的首选/搭档字体，走对称的四级链（首选真Bold→搭档真Bold→首选假
-- Bold→搭档假Bold→现有注册粗体链，见 is_bf 分支）。\mathrm/\mathbf 的首选/搭档字体
-- 目标响应式跟随 unicode-math 原生 `\unimathsetup{mathrm|mathup=sym|text}`（预建
-- "跟数学字体"/"跟正文字体"两套 profile，开关变化时只切换生效哪套，见
-- M.mathrm_profiles/M.activate_mathrm_profile）。
-- \mathbfit 没有 unicode-math 路由可蹭，主字体粗斜体字重改由 .sty 侧主动构建
-- （\bfseries\itshape 抓取），同样在链前优先查。链上全无字形 → 不动 noad（静默，
-- 同 v0 盲区行为；debug 模式下告警）。
--
-- `\mathit` sym/text 对称化（本次改动）：跟 `\mathrm`/`\mathbf` 一样响应式跟随
-- unicode-math 原生 `\unimathsetup{mathit=sym|text}`，默认 `sym`（.sty 包加载时
-- 强制覆盖 unicode-math 自己"mathit=text"的持久默认值）。`sym` 模式下 `\mathit`
-- **完全等同裸字符**——不打任何 attribute 标记，走上面同一条层1三步链，不需要
-- 任何专属机制（旧版 `is_mathit_native` 一刀切检测已删除：它命中的范围既包含
-- 数学字体自己就有专属斜体码位的常见字母(x/α，Unicode 官方给了 U+1D465/U+1D6FC
-- 这类专属变体，层0原生查这类码位天然安全，不需要绕道姐妹字体)，也包含真正需要
-- 姐妹字体救援的生僻字符，一刀切处理对前者是不必要的浪费）。用户显式
-- `\unimathsetup{mathit=text}` 之后，`\mathit` 改走经典 NFSS `\mathtextit` 路径
-- （.sty 侧手动包一层，打 STYLE_IT attribute，仿照 `\mathtextrm`/`STYLE_UP`），
-- 走独立四级链：主字体真斜体（层0，M.mathit_text_fam，原生检查不拦截）→ ①反查
-- 主字体的官方数学搭档得到的姐妹字体真斜体（M.mathit_sibling_realitalic_fam，
-- resolve_mathit_sibling：正文字体名->官方数学搭档，LM Roman->LM Math、Cambria->
-- Cambria Math，主字体无搭档如 Arial 才给表外档位后备；这个数学搭档是主字体自己
-- 的配对方，跟本文 \setmathfont 设的公式字体是两回事）→ ②主字体假斜切
-- （M.mathit_primary_fakeslant_fam）→ ③姐妹字体假斜切
-- （M.mathit_sibling_fakeslant_fam）→ 落到跟 sym 模式共用的两轮注册链
-- （M.default_realitalic/M.default_fakeslant，语义上是同一份用户注册的斜体后备
-- 字体，不新建独立注册链类别）+ 兜底槽位（is_it_text 分支，见 fix()）。
--
-- sans 四件套（2026-11-02 ~ 03，Phase 4a 条目 2，design-principles §6）：\mathsf / \mathsfit /
-- \mathbfsf / \mathbfsfit 跟上面四个衬线命令一一对照，凭 unicode-math sans 字母表切换上的样式
-- 标记（6–12）进 fix_sans，不走衬线的任何一步。第 0 级只认该样式对应的 sans 码位；第 1 级是层 0
-- 字体的 sans 搭档（表外给档位后备 M.sans_companion_backup）；第 2 级是 M.sans 那条注册链 + sans
-- 兜底，两条链互不借用。\mathsf / \mathbfsf 固定正体（sans_style_of），\mathbf 遇粗斜码位也纠回
-- 粗正——都不看 sans-style= / bold-style=，上游原样留给"一键回原生"（plan 条目 3）。
--
-- 范围声明：本包只管**数学模式**。正文/prose 环境永远不提供任何工具（不管自动还是显式
-- 调用型）——字符渲染完全由用户自行负责，如同 CJK 需要用户自己 \setCJKmainfont。曾经有
-- 一个显式正体工具 `\up{}`，因 `\mathrm{}` 现在已经能正确处理后备字符（见下）而退役——
-- 公式内直接写 `\mathrm{<text>}` 即可，不需要专门的替代命令；正文场景本就不在范围内，
-- 没有替代品，也不打算再造一个（详见 known_pits.md 与 REPORT.md 的退役记录）。
--
-- TeX 侧接口：
--   xenomath.register_default_realitalic(fam)  默认路径第一轮候选（真斜体，探测到/
--                                                    声明真斜体时注册，优先级=注册顺序）
--   xenomath.register_default_fakeslant(fam)   默认路径第二轮候选（假斜体/显式 upright，
--                                                    第一轮全灭才查，优先级=注册顺序）
--   xenomath.register_family_upright(fam)  同上，正体重指链（供 \mathrm/\mathup 用）
--   xenomath.register_family_bold(fam)     同上，粗体重指链（供 \mathbf 用）
--   xenomath.register_bfit_font{best=,round=,fsfb=,plain=,fs=,final=}  \mathbfit 第 2 级按质量
--                                               分轮的每字体记录（取代旧的粗斜体重指链，2026-10-06）
--   xenomath.set_bfit_role(mode, role, fam) \mathbfit 层 1 角色族（sym/text 两套，见 .sty 的
--                                               \pn@buildbfitprofiles）
--   xenomath.set_mathbfit_mode(mode)        \unimathsetup{mathbfit=sym|text}（本包补的开关）
--   xenomath.set_alphabet_fam(which, fam)  登记 \mathrm/\mathbf/\mathit 各自"转经典
--                                               text-route"的稳定族号（which = "rm"/"bf"/
--                                               "it"，探测目标是模式无关的 \mathtextrm/
--                                               \mathtextbf/\mathtextit，不是命令本身，
--                                               见 .sty 侧一次性探针）
--   xenomath.resolve_companion(mathfontname) 查 M.math_font_companions 配对表，返回
--                                               这个数学字体的官方姐妹正文字体名（查不到
--                                               默认 M.companion_backup），供 .sty 侧 hook 建
--                                               姐妹字体真斜体族时调用
--   xenomath.set_sibling_realitalic_fam(fam) 登记层1第一级用的姐妹正文字体真斜体族号
--                                               （hook 自动构建，见 .sty）
--   xenomath.set_layer1_fakeslant_fam(fam) 登记层1第二级用的 family 0 FakeSlant 克隆
--                                               族号（hook 自动构建，见 .sty）
--   xenomath.resolve_companion_bidirectional(fontname) 查 M.math_font_companions 配对表
--                                               的双向版本（数学字体名或姐妹正文字体名皆可
--                                               作为输入），查不到默认 M.companion_backup；供
--                                               \mathrm 新链、\mathit=text 新链的"姐妹
--                                               字体"步骤共用（\mathit=sym/裸字符继续用
--                                               单向的 resolve_companion，两者物理分开）
--   xenomath.set_mathit_sibling_realitalic_fam(fam)  登记 \mathit=text 模式 Level 1①
--                                               用的姐妹字体真斜体族号（反查
--                                               \g_pn_mainfontname_tl 得到，hook 自动
--                                               构建，见 .sty 的 \pn@buildmathitfakeslant）
--   xenomath.set_mathit_primary_fakeslant_fam(fam)   登记 \mathit=text 模式 Level 1②
--                                               用的主字体 FakeSlant 克隆族号
--   xenomath.set_mathit_sibling_fakeslant_fam(fam)   登记 \mathit=text 模式 Level 1③
--                                               用的姐妹字体 FakeSlant 克隆族号
--   xenomath.set_mathrm_profile_primary(profile, fam)   登记 profile（"math"|"text"）
--                                               的"首选字体"族号（math=数学字体本身=0，
--                                               text=正文/\setmathrm 指定的字体，见 .sty）
--   xenomath.set_mathrm_companion_fam(profile, fam)     登记 profile 的"首选字体配对
--                                               搭档"族号（hook 自动构建，见 .sty）
--   xenomath.set_mathbf_primary_realbold_fam/primary_fakebold_fam/
--     companion_realbold_fam/companion_fakebold_fam(profile, fam)  登记 profile 对应的
--                                               \mathbf 首选/搭档字体 真Bold/FakeBold 族号
--   xenomath.is_distinct_face_of(base_cs, cand_cs, want_italic)  核对全名补找到的
--                                               粗体/粗斜体字重是同家族另一个真字重（供
--                                               .sty 的 \pn@findfullnameface）
--   xenomath.activate_mathrm_profile(profile)  切换"math"/"text"两套 profile 中的
--                                               哪一套写入 fix() 实际读取的扁平字段
--   xenomath.sync_mathrm_profile_from_live()   读 unicode-math 实时 mathrm/mathup
--                                               sym|text bool，激活对应 profile（.sty 侧
--                                               \unimathsetup 观察器每次调用后触发）
--   xenomath.register_default_paired(realitalic_fam_or_false, fakeslant_fam)
--                                               registry-chain 模式专用：同一候选字体的
--                                               真斜体/假斜体族号配对记账（前两个注册函数
--                                               各自独立，不知道谁对应谁），见 .sty 的
--                                               \pn@addnf 第三次注册
--   xenomath.set_chain_mode(mode)          fallback-priority 包选项传值（"default"/
--                                               "true-design"/"registry-chain"），包加载期
--                                               定型，见 .sty
--   xenomath.set_final_realitalic_fam(fam) \registerfont[final-fallback]{...} 专用：
--   xenomath.set_final_fakeslant_fam(fam)  独立单值槽位（写入即替换，不追加），fix()
--   xenomath.set_final_upright_fam(fam)    在对应链耗尽后额外查一次，跟注册顺序无关，
--   xenomath.set_final_bold_fam(fam)       见 .sty 的 \pn@registerfinalfallback
--   xenomath.clear_final_fallback()        清空全部 5 个最终兜底槽位（None/Null/Remove）
--   xenomath.style_attr_id                 LuaTeX attribute 编号（数字常量，模块加载时
--                                               分配），供 .sty 侧向 unicode-math 内部样式切换
--                                               token list 插桩时构造 \attribute<N>=<value>
--   xenomath.enable()                      注册数学侧回调（幂等）
--   xenomath.set_debug(true)                编译日志输出重指过程
xenomath = xenomath or {}
local M = xenomath

M.debug = false
M.default_realitalic = {}  -- 默认路径第一轮：注册时探测到/声明真斜体的候选，按优先级
M.default_fakeslant = {}   -- 默认路径第二轮：只有正体（含显式 upright 声明）的候选，按优先级
M.default_paired = {}      -- registry-chain 模式专用：{realitalic=fam_or_nil, fakeslant=fam}
                            -- 按候选注册顺序的配对表（同一物理字体的真斜体/假斜体族号配对，
                            -- 供严格"逐个候选耗尽"扫描用，见 .sty 的 \pn@addnf 第三次注册）
M.chain_mode = "default"   -- "default" | "true-design" | "registry-chain"，包加载期定型，
                            -- 见 .sty 的 fallback-priority 选项
-- 三种取值怎么排：2026-11-09 起所有多档命令共用"回退优先级统一模型"的排序器（order_steps），步骤表按锚缓存
-- （M.step_cache）；以前只有斜体链有、靠 M.pools 候选池。
M.fams_upright = {}     -- \mathrm/\mathup 命中时用的正体重指链
M.fams_bold = {}        -- \mathbf 命中时用的粗体重指链

-- \registerfont[final-fallback]{...} 专用：独立单值槽位，不进入上面几条"按注册顺序
-- 排队"的链，语义是"每条链耗尽之后，最后再多试一次"，跟调用顺序无关（替换语义，
-- 见 .sty 的 \pn@registerfinalfallback）。nil 表示未设置/已清空。
M.final_realitalic_fam = nil
M.final_fakeslant_fam = nil
M.final_upright_fam = nil
M.final_bold_fam = nil
-- 衬线最终兜底的第二档 NewCM Math（2026-11-03）：ℵ ℶ ℏ ℘ 这类只有数学字体才收的符号，NewCM 正文字面没有。
-- 角色 up（Book）/ fs（Book + 合成斜）/ bf（Bold 真粗）/ bfs（Bold + 合成斜），.sty 的 \pn@buildfinalmath 在
-- \begin{document} 建；用户自己设过 final-fallback（换字体或 None）就不建。各链查完 final_* 槽位后再查这一档。
M.final_math = {}
function M.set_final_math(role, fam) M.final_math[role] = fam end
-- 第 2 级分衬线 / sans 两条链（2026-11-02，Phase 4a 条目 2-1，design-principles §6"Level 2"）：上面
-- 几张表 / 槽位是**衬线链**（裸打、\mathit、\mathrm、\mathbf、\mathbfit 用），M.sans 是结构相同的
-- **sans 链**（sans 四件套用，2-5 起才有读者）。\registerfont 每次建好族后按 M.reg_sides 登记进一边
-- 或两边（.sty 在调 \pn@addnf 前用 M.set_reg_sides 设好）。两条链互不借用。
M.reg_sides = {serif = true}
M.sans = {realitalic = {}, fakeslant = {}, paired = {}, upright = {}, bold = {}, bfit_l2 = {}, final = {}}
-- 三个"模式无关"的稳定 text-route 族号：探测目标是 unicode-math 内部捕获的经典命令
-- \mathtextrm/\mathtextbf/\mathtextit（这些不受 \mathrm/\mathbf/\mathit 当前
-- sym|text 模式影响，永远走经典 NFSS 数学字母表这条路），不是探测 \mathrm/\mathbf/
-- \mathit 本身——旧做法探测这三个命令本身，在 sym 模式下会跟原生真正成功的 family 0
-- 撞在一起，产生"族0歧义"（分不清"这次真的是数学字体自己原生成功"还是"转主字体后
-- 凑巧也落在 0"），已用真实场景实测坐实（.consult/tasks/completed/
-- task-006-unimathsetup-reactive-rebuild-design/）。改探这三个模式无关命令后，
-- 探测结果永远稳定、永远非零（经典数学字母表分配的族号不会跟 family 0 撞），一次
-- 探定，不需要随 sym|text 切换重探。
M.mathrm_text_fam = nil  -- \mathrm 转经典正体的稳定族号
M.mathbf_text_fam = nil  -- \mathbf 转经典粗体的稳定族号——用于 fix() 里"强制跳过层0"
                          -- 的检测（is_mathbf_native），不管 \mathbf 当前是 sym 还是
                          -- text 模式，命中这个族就说明落到了经典转主字体路径。
M.mathit_text_fam = nil  -- \mathit=text 模式的 Level 0："主字体+itshape"稳定族号，
                          -- 原生检查（fix() 顶部 fam_has(mc.fam, mc.char) 天然覆盖，
                          -- 不需要专门代码；sym 模式下 \mathit 不会落在这个族，检测
                          -- 不到也不影响裸字符默认路径）。
M.mathit_sibling_realitalic_fam = nil    -- \mathit=text 模式 Level 1①：反查主字体的
                                          -- 官方数学搭档（resolve_mathit_sibling）得到的
                                          -- "姐妹字体"的**真斜体字重**族号——只有当姐妹
                                          -- 有独立斜体字重（正文字体，如表外后备 NewCM）才
                                          -- 注册；数学字体姐妹（LM Math）没有斜体字重，
                                          -- 这个保持 nil，改用下面的 plain 族查专属码位。
                                          -- 见 .sty 的 \pn@buildmathitsiblingrealitalic。
M.mathit_sibling_plain_fam = nil          -- \mathit=text 模式 Level 1①.5：姐妹字体的
                                          -- **正体裸载**族号（不加任何倾斜），专门用来查
                                          -- 希腊字母的专属数学斜体码位 U+1D6xx（那个码位
                                          -- 字形本身就斜，必须拿正体族查，拿假斜切族会
                                          -- 双重倾斜）。数学字体姐妹才有意义（有专属码位）；
                                          -- 正文字体姐妹查不到自然跳过。见 .sty
                                          -- \pn@buildmathitsiblingplain。
M.mathit_primary_fakeslant_fam = nil      -- \mathit=text 模式 Level 1②：主字体自己的
                                          -- 现场 FakeSlant 克隆族号。
M.mathit_sibling_fakeslant_fam = nil      -- \mathit=text 模式 Level 1③：姐妹字体自己的
                                          -- 现场 FakeSlant 克隆族号。

-- \mathrm/\mathbf 响应式 profile：预建"跟数学字体"（math）和"跟正文字体"（text）
-- 两套完整的首选/搭档/Bold 字体族，unicode-math 原生开关变化时只是切换指向哪一套，
-- 不现造字体（现造会消耗 NFSS 只能从 255 向下分配的有限族号）。fix() 完全不关心
-- profile 概念，只读下面这几个"当前生效视图"扁平字段。
--
-- \mathrm（跟 \mathup 共用同一个开关）和 \mathbf（自己独立的开关）各自独立激活，
-- 互不联动：M.active_mathrm_profile 由 activate_mathrm_profile 写（只影响
-- M.mathrm_primary_fam/M.mathrm_companion_fam），M.active_mathbf_profile 由
-- activate_mathbf_profile 写（只影响 M.mathbf_*_realbold_fam/*_fakebold_fam）。
-- 本包默认把两个 unicode-math 开关都拨到 sym（见 .sty 包加载期初始化），所以默认
-- 情况下两者恰好指向同一套（"\mathbf 默认跟随 \mathrm"是这个默认值巧合的结果，
-- 不是耦合）——用户之后单独 \unimathsetup{mathbf=text}，只有 \mathbf 切换。
M.mathrm_profiles = {
  math = {}, -- primary/companion/bf_primary_realbold/bf_primary_fakebold/
  text = {}, -- bf_companion_realbold/bf_companion_fakebold，.sty 建族完成后写入
}
M.active_mathrm_profile = "math"
M.active_mathbf_profile = "math"
M.profiles_ready = false  -- \AtBeginDocument 两套 profile 建完之前，禁止激活

M.mathrm_primary_fam = nil    -- \mathrm 新链层0/1-a："首选字体"族号，来自当前生效 profile
M.mathrm_companion_fam = nil  -- \mathrm 新链层1-b：首选字体的配对搭档族号，来自当前生效 profile

-- \mathbf 新链：首选字体/配对搭档字体名完全复用 \mathrm 当前生效 profile 的那两个名字，
-- 各自独立探测真 Bold/合成 FakeBold，互斥（同一个字体只会产生这两个字段之一，见 .sty
-- 的 \pn@buildmathbfbold 的 if/else）。fix() 里查询顺序固定："真的不分是谁的都优先于
-- 假的"：primary_realbold -> companion_realbold -> primary_fakebold ->
-- companion_fakebold，不是"耗尽首选字体真假再试搭档"。
M.mathbf_primary_realbold_fam = nil    -- 首选字体自己的真 Bold 族号
M.mathbf_primary_fakebold_fam = nil    -- 首选字体没有真 Bold 时的 FakeBold 合成版本（强度 2）
M.mathbf_companion_realbold_fam = nil  -- 配对搭档字体自己的真 Bold 族号
M.mathbf_companion_fakebold_fam = nil  -- 配对搭档字体没有真 Bold 时的 FakeBold 合成版本

-- 表外档位后备（2026-11-02，design-principles"各指令"§0）：层 0 字体不在配对表里（也没有用户
-- 登记）时，搭档那个位置放这个字体——但它**不是**同一家的搭档，只给层 0 字体自己有的字补样式
-- （斜 / 粗 / 粗斜），层 0 字体没有的字直接去第 2 级（fix() 里的 backup_gate）。默认 New Computer
-- Modern（跟最终兜底同一家，不多出第三家）；\setcompanion[fallback]{X} 换掉、{None} 去掉（空串 =
-- 没有后备，各建族宏 \IfFontExistsTF{} 判不存在、自然不建）。2026-11-02 前这里是 Noto Serif，
-- 而且当完整搭档用（能补层 0 字体没有的字、排在注册字体前面）。设置入口 M.set_companion_backup
-- 在文件后部（跟 M.resolve_anchor_companion 放一起）。
M.companion_backup = "New Computer Modern"

-- 数学字体 -> 官方姐妹正文字体名的配对表，手工维护，查不到给表外档位后备（见上；2026-11-02 前
-- 默认 Noto Serif）。只匹配 \setmathfont 用的系统字体名精确字符串，不处理
-- 按文件名/路径加载的情况（已知限制，见 known_pits.md）。收录原则：只收没有争议、官方
-- 明确配对设计的字体对；Asana Math、Neo Euler 等没有官方声明固定搭档的数学字体不收录。
-- 本机未装 Garamond Math/EB Garamond/Erewhon(Math)/Fira Math/Fira Sans，这三对未能
-- 实测渲染，只核实了官方文档declare的配对关系，见 conversationlog。
M.math_font_companions = {
  ["Cambria Math"] = "Cambria",
  ["Latin Modern Math"] = "Latin Modern Roman",
  ["STIX Two Math"] = "STIX Two Text",
  ["TeX Gyre Termes Math"] = "TeX Gyre Termes",
  ["TeX Gyre Pagella Math"] = "TeX Gyre Pagella",
  ["TeX Gyre Schola Math"] = "TeX Gyre Schola",
  ["TeX Gyre Bonum Math"] = "TeX Gyre Bonum",
  ["TeX Gyre DejaVu Math"] = "DejaVu Serif",
  ["Libertinus Math"] = "Libertinus Serif",
  ["New Computer Modern Math"] = "New Computer Modern",
  ["XITS Math"] = "XITS",
  ["Garamond Math"] = "EB Garamond",
  ["Erewhon Math"] = "Erewhon",
  ["Fira Math"] = "Fira Sans",
}
-- resolve_companion / resolve_companion_bidirectional / resolve_mathit_sibling：2026-10-05 起层 1
-- 改走 M.resolve_anchor_companion（按层 0 实际字体的家族名查），这三个已无调用方，保留不删；
-- 默认值随 2026-11-02 改成表外档位后备。
function M.resolve_companion(mathfontname)
  return M.math_font_companions[mathfontname] or M.companion_backup
end

-- 搭档按名字加载时要额外带的 fontspec 选项（2026-11-01）。New Computer Modern：按名字加载时正体 /
-- 粗体 / 粗斜都是 10 pt，唯独斜体落到 NewCM08-Italic（8 pt 光学尺寸）——NewCM08-Italic 的元数据写着
-- "不斜"（倾斜角 0、斜体标志 0），把字体查找带偏了（.dev/tests/sans-companion/t2-newcm-optical.tex）。
-- \setmathfont{New Computer Modern Math} 实际是 Book 字重（NewCMMath-Book），所以配 Book 斜体。
-- 只在本包建搭档字体的那一段生效（.sty \pn@cfeatpush / \pn@cfeatpop），用户自己的加载不受影响。
M.companion_load_features = {
  ["New Computer Modern"] = "ItalicFont=NewCM10-BookItalic",
  -- NewCM Sans 同病：按名字加载斜体落 NewCMSans08-Oblique（2026-11-02，.dev/tests/mathsf-impl/f1-sans-faces.tex）
  ["New Computer Modern Sans"] = "ItalicFont=NewCMSans10-BookOblique",
}
function M.emit_companion_load_features()
  for name, feat in pairs(M.companion_load_features) do
    tex.sprint("\\csname pn@cfeatpush\\endcsname{" .. name .. "}{" .. feat .. "}")
  end
end

-- \mathrm/\mathbf 搭档专用：双向查 M.math_font_companions。
--   · 正向（输入是数学字体名，sym 模式首选 = 数学字体本身）→ 返回它的正文搭档；
--   · 反向（输入是正文字体名，text 模式 / \setmathrm 首选 = 正文字体）→ 返回它的官方
--     数学搭档（LM Roman -> LM Math、Cambria -> Cambria Math）。
-- 两个方向都查不到给 M.companion_backup（跟 M.resolve_companion 默认值语义一致）。
--
-- 反向为什么安全（返回数学字体当搭档，不会污染成斜体）：\mathrm/\mathbf 查搭档前，希腊
-- 字母已经被纠正回**基础码位**（见 fix() 里 GREEK_ITALIC_TO_UPRIGHT 那段），而数学字体
-- 的基础码位放的是**正体**（U+1D6xx 才是数学斜体；已用字形倾斜实测坐实 LM Math /
-- Cambria Math / STIX Two Math 的基础码位希腊字母都是正体，符合 Unicode 数学字体惯例：
-- 基础码位=正体、Math Alphanumeric 区块=斜体）；非希腊字符本就落在基础码位、数学字体
-- 基础码位同样是正体。所以查搭档拿到的正合 \mathrm/\mathbf 所需的正体。
--
-- 历史注记（2026-07-23 改回双向）：曾一度把反向砍掉，理由写作"数学字体当搭档带数学
-- 斜味"——那其实是希腊码位纠错到位**之前**、查的还是斜体码位 U+1D6xx 时的观察，纠错
-- 到位后根因已从另一头解决，"移除反向"这个当年的绕路补丁及其理由都过时了，改回双向
-- 才对。\mathit=text 要的是数学搭档的**斜体**（走 resolve_mathit_sibling 查专属斜体
-- 码位），跟这里查基础码位取正体是两条不同的路，别混。
function M.resolve_companion_bidirectional(fontname)
  if M.math_font_companions[fontname] then return M.math_font_companions[fontname] end
  for mathname, textname in pairs(M.math_font_companions) do
    if textname == fontname then return mathname end
  end
  return M.companion_backup
end

-- \mathit=text 模式 Level 1① 专用：反查主字体的官方数学搭档（正文字体名 -> 数学字体名）。
-- 只做反向（\mathit=text 的输入永远是主字体=正文字体，用不到正向）；跟
-- resolve_companion_bidirectional 的反向那一半其实是同一件事，只是那个函数还兼做正向、
-- 这个只做反向，所以为清晰各留一个（两者对"正文字体输入"给出的结果相同）。
-- 关键区别在**查什么风格**，不在反查本身：\mathit=text 要数学搭档的**斜体**（下面 fix()
-- 的 is_it_text 分支拿 mathit_sibling_plain_fam 去查专属斜体码位 U+1D6xx）；\mathrm/\mathbf
-- 要数学搭档的**正体**（查基础码位）——同一个数学搭档、两条路查不同码位。
-- 这个数学搭档是"主字体自己的官方配对方"，跟本文 \setmathfont 设的公式字体是两回事
-- （主字体=LM Roman、\setmathfont=Cambria Math 时，姐妹是 LM Math，不是 Cambria Math）。
-- 主字体没有已知数学搭档（比如 Arial）给 M.companion_backup。动态遍历（不预建反向表）；表很小（~14 条）
-- 且这里每次建族才调一次（非逐字符），开销可忽略。（\addmathrmcompanion 2026-11-08 已删，内建表不再被用户改。）
function M.resolve_mathit_sibling(textfontname)
  for mathname, textname in pairs(M.math_font_companions) do
    if textname == textfontname then return mathname end
  end
  return M.companion_backup
end

-- 全名补找粗体字重的确认步骤（.sty 的 \pn@findfullnameface 调用）：fontspec 按"家族 +
-- 粗体"找 Bold 字重，有些字体会被 luaotfload 解析回普通字重（已实测：Cambria 的普通
-- 字重放在 cambria.ttc 合集里跟 Cambria Math 同装，`name:Cambria/B`、`/BI` 都落回
-- cambria.ttc 普通款，fontspec 于是不登记 b/n 档，本包就误判"没有真粗体"）。用全名
-- `<字体名> Bold` 去查能找到真文件，但全名查找也可能模糊匹配到别的东西，所以这里核对
-- `cand_cs` 这个已加载字体确实是 `base_cs` 同一家族里、另一个、粗的（want_italic 时
-- 还得是斜的）字重：
--   · familyname 相同——没被模糊匹配到别家；
--   · psname 不同——不是又落回普通字重；
--   · pfmweight >= 600 且倾斜角符合 want_italic——确实是粗体 / 粗斜体，不是斜体等别的字重。
-- 字段名已实测（Cambria/Cambria Bold/Cambria Bold Italic/Cambria Italic：pfmweight
-- 400/700/700/400，italicangle 0/0/-12.4/-12.4）。参数是 \font 定义的控制序列名（不带
-- 反斜杠）。
-- 名字是不是一个字体文件名（带 .otf/.ttf/.ttc/.otc/.woff 等扩展名）。\pn@findfullnameface
-- 据此跳过文件名：`<文件名> Bold` 会被 luaotfload 误当扩展名解析并抛 Lua 错误。
function M.looks_like_font_file(name)
  local ext = name and name:match("%.(%w+)%s*$")
  if not ext then return false end
  ext = ext:lower()
  return ext == "otf" or ext == "ttf" or ext == "ttc" or ext == "otc"
      or ext == "woff" or ext == "woff2" or ext == "pfb" or ext == "afm"
end

-- 字面是不是斜的（metadata = shared.rawdata.metadata）。倾斜角字段不可全信：New Computer Modern 有
-- 真斜字面把它写成 0（NewCM08-Italic、NewCMSans10-BoldOblique，量过外框确实是斜的；2026-11-01，
-- .dev/tests/sans-companion/README.md）。所以倾斜角 ≠ 0，或字面名 / PostScript 名里有 Italic / Oblique，
-- 都算斜。NFSS 拿正体代替斜体档时（current_face_is 要防的情况），选中的字面名是 Regular 之类，照样拦得住。
local function metadata_slanted(md)
  if (md.italicangle or 0) ~= 0 then return true end
  for _, key in ipairs({"subfamily", "subfamilyname", "fontname"}) do
    local s = md[key]
    if type(s) == "string" then
      s = s:lower()
      if s:find("italic", 1, true) or s:find("oblique", 1, true) then return true end
    end
  end
  return false
end

function M.is_distinct_face_of(base_cs, cand_cs, want_italic)
  local function metadata(cs)
    local id = font.id(cs)
    local f = id and id >= 0 and font.getfont(id)
    local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
    return f, md
  end
  local fb, mb = metadata(base_cs)
  local fc, mc = metadata(cand_cs)
  if not (mb and mc) then return false end
  if not mb.familyname or mb.familyname ~= mc.familyname then return false end
  if fb.psname == fc.psname then return false end
  if not mc.pfmweight or mc.pfmweight < 600 then return false end
  local slanted = metadata_slanted(mc)
  return slanted == (want_italic and true or false)
end

-- 用户改搭档（2026-11-08 起）：`\setcompanion` 按位置指定（M.user_companions，见 resolve_anchors 附近），
-- 不再写这张内建表（旧入口 `\addmathrmcompanion` 已删）。

M.sibling_realitalic_fam = nil  -- 层1第一级：数学字体的姐妹正文字体真斜体族号（hook 按
                                 -- \setmathfont 的字体名查 M.math_font_companions 配对表
                                 -- 自动构建，姐妹字体本机未装/没有真斜体则保持 nil，见 .sty）
                                 -- 赋值函数 M.set_sibling_realitalic_fam 定义在 dbg() 之后

M.layer1_fakeslant_fam = nil  -- 层1第二级：family 0 的现场 FakeSlant 克隆族号（hook 自动
                               -- 构建，构建失败则保持 nil，见 .sty）
M.sibling_fakeslant_fam = nil  -- 层1第三级：姊妹字体（跟 M.sibling_realitalic_fam 同一个）
                                -- 的现场 FakeSlant 克隆族号——无条件构建（不管姊妹字体真
                                -- 斜体有没有找到），逐字符查询精神：真斜体覆盖不到的字符，
                                -- 假斜体备胎可能覆盖得到。构建失败/姊妹字体本机未装则保持
                                -- nil，见 .sty

-- \mathbfit/整个 \sym... 系列被动无信号（fam 不变、码位对后备字符也不变，已实测确认，见
-- REPORT.md 与 .consult/tasks/completed/task-002-mathbfit-signal-detection）。主动插桩：
-- 向 unicode-math 内部样式切换 token list（g__um_switchto_<style>_tl，私有 API，.sty 侧
-- 挂载时做存在性门禁）追加局部 attribute 赋值，标记随后建立的 math_char 节点。这里只分配
-- attribute 编号本身，具体赋值由 .sty 侧完成（TeX 层面才能拿到 unicode-math 的内部 token
-- list 名字）。四个样式值与 .sty 侧插桩代码一一对应，不在这里改动就不需要同步改 .sty。
M.style_attr_id = luatexbase.new_attribute("xenomath.mathstyle")
local STYLE_UP, STYLE_IT, STYLE_BF, STYLE_BFIT = 1, 2, 3, 4
-- sym 下 \mathit（\symit）的标记（2026-10-06，数字例外）：只对数字 0–9 起作用，不算 styled，
-- 见 fix() 里 styled / force_italic 两处与 .sty 的 \pn_style_tag_itsym:。
local STYLE_IT_SYM = 5
-- sans 四件套（2026-11-02，Phase 4a 条目 2-2，design-principles §6）：unicode-math 六个 sans 字母表切换
-- 各装一个标记（.sty \pn_style_tag_sans:n）。sf / bfsf（= \mathsf / \mathbfsf）固定正体，不看 sans-style=
-- （2026-11-03 严格贴合语义，见 sans_style_of）；SF_TEXT 是 \mathtextsf（mathsf=text 时 \mathsf 走这里）。
local STYLE_SFUP, STYLE_SFIT, STYLE_BFSFUP, STYLE_BFSFIT, STYLE_SF, STYLE_BFSF, STYLE_SF_TEXT =
  6, 7, 8, 9, 10, 11, 12
-- \sym... 与 \math... 解耦（2026-11-15 Phase 4b 批 5b A3）：带这些标记的一律走 sym 路线（无视 ...=text 开关）。
local STYLE_BFIT_SYM, STYLE_SFIT_SYM, STYLE_BFSF_SYM, STYLE_BFSFUP_SYM, STYLE_BFSFIT_SYM, STYLE_SFUP_SYM =
  16, 17, 18, 19, 20, 21
local function is_sans_attr(a)
  return a ~= nil and ((a >= STYLE_SFUP and a <= STYLE_SF_TEXT) or (a >= STYLE_SFIT_SYM and a <= STYLE_SFUP_SYM))
end
-- \mathbfup / \symbfup（2026-11-08）：unicode-math 带样式的切换里唯一一个以前没打标记的（内容被当成裸打，
-- Ж、Ꭰ 补成斜体）。按 sym 的 \mathbf 处理（粗正）。
-- STYLE_UP_TEXT（同日）：正文路线 \mathrm（\mathtextrm，mathrm=text 时 \mathrm 走这里）以前跟 \symup 共用
-- STYLE_UP，分不出 sym / 正文路线。拆开后 fix() 里两者照旧同等对待，只在调补字链时区分：sym 的标记
-- （STYLE_UP / STYLE_BF / STYLE_BFUP，来自 \symup、\symbf、\symbfup 等上游永远 sym 的切换）固定用公式字体那一套，
-- 不跟 mathrm= / mathbf= 开关；正文路线照旧用开关选中的那套。
local STYLE_BFUP, STYLE_UP_TEXT = 13, 14
-- \symtt（= sym 下的 \mathtt，2026-11-08 Phase 4a 条目 2b，design-principles §7）：等宽字母表切换的标记。正文路线
-- \mathtt（\mathtexttt）不打标记，凭族认（M.mathtt_text_fam），同 \mathrm / \mathbf 的正文路线。
local STYLE_TT = 15
-- STYLE_BF_TEXT（2026-11-15 Phase 4b 收口，用户定"要做"）：正文路线 \mathbf（\mathtextbf，mathbf=text 时 \mathbf 走这里）的标记，
-- 同 STYLE_UP_TEXT。经典字母表不给 \mathord 类的字（如 ϶）改族，它们留在公式字体、以前没有标记，被当裸打补成斜体；
-- 现在 fix() 当 \mathbf 内容（归成 STYLE_BF，但不算 bf_sym），补字走正文路线那套粗体链。
local STYLE_BF_TEXT = 22

local MATH_CHAR = node.id("math_char")
local NOAD      = node.id("noad")
local ACCENT    = node.id("accent")
local RADICAL   = node.id("radical")
local FRACTION  = node.id("fraction")
local CHOICE    = node.id("choice")   -- \mathchoice（2026-11-20 task-019：四个分支以前不遍历，里面的字缺字 / 不走样式）

local function dbg(fmt, ...)
  if M.debug then
    texio.write_nl("xenomath: " .. string.format(fmt, ...))
  end
end

-- 数学族 fam 在 text 尺寸档的字体是否实有码位 ch（nullfont/未挂族防御）
local function fam_has(fam, ch)
  local fid = tex.getfontoffamily(fam, 0)
  if not fid or fid <= 0 then return false end
  local f = font.getfont(fid)
  return f and f.characters and f.characters[ch] ~= nil
end

-- range 字体的类别判定（2026-11-10 Phase 4b 批 3b）：定义在下面的码位表之后（要用 unicode-math 符号表），
-- 各补字链先按上值引用。range_style_anchor（3c）：按 sans / 等宽的样式找声明了那个字母表的 range 字体。
-- out_of_table_range_fam（2026-11-16 Phase 4c 批 1/2a）：按样式前缀（或无前缀）覆盖的表外码位 → 族号。
-- prefixed_range_fam（2026-11-16 Phase 4c 批 2a 第二轮）：只看带前缀项覆盖的表内码位 → 族号（决定 ①）。
-- pfx_range_fam（2026-11-16 Phase 4c 批 2b）：sans / 等宽单样式前缀（sfup / sfit / bfsfup / bfsfit / tt）
-- 覆盖的表内 / 表外码位 → 族号（只看这个前缀，不带前缀项不参与）。
local range_class, range_covers, range_style_anchor, out_of_table_range_fam, spec_has_items, prefixed_range_fam,
  pfx_range_fam

-- 经典 \mathcal 的 cmsy（\boldmath 下是 cmbsy）：OMS 编码里只有大写 A–Z 是花体字母，别的位置放的是符号
-- （1 = ∞、a = ⊣）。这个族里只认 A–Z，其余当字体没有（2026-11-09 Phase 4b 批 1，用户定"跟 unicode-math 一致"：
-- 它的 \mathcal 只管大写，其余字符等于裸打）。认字体名，按字体号缓存。
local cmsy_font_cache = {}
local function is_cmsy_fam(fam)
  local fid = tex.getfontoffamily(fam, 0)
  if not fid or fid <= 0 then return false end
  local is_cmsy = cmsy_font_cache[fid]
  if is_cmsy == nil then
    local f = font.getfont(fid)
    is_cmsy = (f and f.name and f.name:match("^cmb?sy%d") ~= nil) or false
    cmsy_font_cache[fid] = is_cmsy
  end
  return is_cmsy
end
local function cal_classic_lacks(fam, ch)
  return is_cmsy_fam(fam) and not (ch >= 0x41 and ch <= 0x5A)
end

-- 衬线最终兜底第二档 NewCM Math（M.final_math，见文件开头）：命中就重指，返回 true
local function final_math_try(mc, role, label)
  local fam = M.final_math[role]
  if fam and fam_has(fam, mc.char) then
    mc.fam = fam
    dbg("  -> U+%04X re-pointed to fam %d (%s, final-fallback NewCM Math %s)", mc.char, fam, label, role)
    return true
  end
  return false
end

-- 表外档位后备门禁（2026-11-02，design-principles"各指令"§0）：某条链的搭档是表外档位后备
-- （M.anchor_is_backup / range 表的 companion_is_backup）时，后备只给**层 0 字体自己有的字**补
-- 样式——own（层 0 字体的几个族）里任一族有 cps 里任一码位才放行；不放行时调用方把这条链的搭档
-- 步骤整个当不存在，字符直接去第 2 级（注册字体优先，最后最终兜底）。表内 / 用户登记的搭档恒放行。
-- own / cps 用 table.pack 传（n 字段记长度），里面的 nil 自动跳过（调用方直接传可能没建成的族）。
local function backup_gate(is_backup, own, cps, label)
  if not is_backup then return true end
  for i = 1, own.n do
    local fam = own[i]
    if fam then
      for j = 1, cps.n do
        local cp = cps[j]
        if cp and fam_has(fam, cp) then return true end
      end
    end
  end
  dbg("  off-table backup companion skipped for %s (layer-0 font lacks U+%04X)", label, cps[1] or 0)
  return false
end
-- text 模式的层 0 字体 = 正文路线字体 X：它的几个族（正体 / 粗体 / 斜体字母表探测到的族，加直接
-- 按名字加载的正体合成斜克隆——经典 NFSS 的斜体有时换了别的字体，如 Arial → Arial Narrow Italic）。
local function text_route_fams()
  return table.pack(M.mathrm_text_fam, M.mathbf_text_fam, M.mathit_text_fam, M.mathit_primary_fakeslant_fam)
end

-- 原生 unicode-math 的 \mathrm{} 缺陷（我们顺手补掉，不是后备字符专属逻辑）：
-- 数学斜体希腊字母（\alpha 等，Unicode 没有独立的"数学正体希腊字母"码位区块）→
-- 换算回基础希腊码位（fam 0 原生数学字体实测两种码位都收录）。经验数据来自
-- .dev/tests/v1-stress/c-mixed/probe-greek-codepoints.tex（全部 24 大写+24 小写实测）与
-- probe-greek-variants.tex（epsilon/phi/sigma/pi 各自 var/非 var 两种字形，fam 0 都收录，
-- 按 LaTeX 惯常语义配对：\epsilon/\phi/\pi 配"常规"码位，\varepsilon/\varphi/\varpi 配
-- "符号变体"码位——两边字形都存在、不会缺字，配对本身只是审美取舍，非功能性风险）。
-- 小写：\mathrm 不换码位（裸打已经是斜体样式码位，\mathrm 也不换，只把 fam 指错）；
-- 大写：\mathrm 反而**把本来已经正确的正体码位换成了斜体样式码位**（bare Γ 用 U+0393，
-- \mathrm{\Gamma} 却变成 U+1D6E4）——同一张表统一处理这两种方向，键都是"\mathrm 传下来的
-- 那个码位"，值是"fam 0 里能正确显示为正体的基础码位"。
-- 【2026-11-04 订正，plan 条目 3 Q2】上面两句描述的上游行为**在现在的 unicode-math 上没复现**：实测 \mathrm{α}、
-- \mathrm{Γ} 在 sym / text、math-style=TeX / ISO 四种组合下上游给的都已是正体（.dev/tests/native-style/summary.md），
-- 可能是旧版 unicode-math 或当时测的别的组合。纠错保留（结果一样、没代价）；native-style 下不做（照上游）。
--
-- 大小写分开声明（2026-07-23 修正）：下面"裸字符强制跳过层0"分支只应该对大写生效——
-- 大写希腊字母裸打时，unicode-math 的 normal-style=ISO 只保证给对了斜体样式码位，
-- 没有保证"强制跳过层0、不依赖数学字体是否凑巧也收了这个码位"，所以需要强制；小写
-- 希腊字母（\alpha 等）本来就有 Unicode 官方专属斜体码位，且实测各主流数学字体
-- （Cambria Math/Latin Modern Math/STIX Two Math 等）原生都正确收录、渲染成斜体
-- 设计，层0直接信任、放行即可，不需要强制跳过——之前的实现把大写和小写并入同一张
-- 表判断，被这条"强制跳过层0"分支一并覆盖，小写因此被误拉进姊妹字体链，是实现疏忽
-- 不是设计意图（大写专属处理的历史见 conversationlog Session 三十五，验证范围
-- 从始至终只覆盖大写）。\mathrm 纠错方向（下面 rm_signal 分支）两个方向都需要，
-- 继续用下方合并表 GREEK_ITALIC_TO_UPRIGHT，不受这次拆分影响。
local GREEK_LOWER_ITALIC_TO_UPRIGHT = {
  [0x1D6FC]=0x03B1, [0x1D6FD]=0x03B2, [0x1D6FE]=0x03B3, [0x1D6FF]=0x03B4,
  [0x1D700]=0x03B5, [0x1D701]=0x03B6, [0x1D702]=0x03B7, [0x1D703]=0x03B8,
  [0x1D704]=0x03B9, [0x1D705]=0x03BA, [0x1D706]=0x03BB, [0x1D707]=0x03BC,
  [0x1D708]=0x03BD, [0x1D709]=0x03BE, [0x1D70A]=0x03BF, [0x1D70B]=0x03C0,
  [0x1D70C]=0x03C1, [0x1D70D]=0x03C2, [0x1D70E]=0x03C3, [0x1D70F]=0x03C4,
  [0x1D710]=0x03C5, [0x1D711]=0x03C6, [0x1D712]=0x03C7, [0x1D713]=0x03C8,
  [0x1D714]=0x03C9, [0x1D716]=0x03F5, [0x1D719]=0x03D5, [0x1D71B]=0x03D6,
  -- 2026-11-03 补：ϑ ϰ ϱ 三个符号变体，以及同在这个区块的 ∂ ∇（漏了它们，\mathbf{ϑ} 拿到的粗斜码位
  -- 认不出来、换不回粗正）。∇ 的斜体码位排在大写那段末尾，但放这张表：放大写表会让 \mathit{∇}
  -- 被当成大写希腊强制改走搭档斜体。
  [0x1D717]=0x03D1, [0x1D718]=0x03F0, [0x1D71A]=0x03F1, [0x1D715]=0x2202, [0x1D6FB]=0x2207,
}
local GREEK_UPPER_ITALIC_TO_UPRIGHT = {
  [0x1D6E2]=0x0391, [0x1D6E3]=0x0392, [0x1D6E4]=0x0393, [0x1D6E5]=0x0394,
  [0x1D6E6]=0x0395, [0x1D6E7]=0x0396, [0x1D6E8]=0x0397, [0x1D6E9]=0x0398,
  [0x1D6EA]=0x0399, [0x1D6EB]=0x039A, [0x1D6EC]=0x039B, [0x1D6ED]=0x039C,
  [0x1D6EE]=0x039D, [0x1D6EF]=0x039E, [0x1D6F0]=0x039F, [0x1D6F1]=0x03A0,
  [0x1D6F2]=0x03A1, [0x1D6F4]=0x03A3, [0x1D6F5]=0x03A4, [0x1D6F6]=0x03A5,
  [0x1D6F7]=0x03A6, [0x1D6F8]=0x03A7, [0x1D6F9]=0x03A8, [0x1D6FA]=0x03A9,
  [0x1D6F3]=0x03F4,   -- ϴ（大写 θ 符号，2026-11-03 补）
}
local GREEK_ITALIC_TO_UPRIGHT = {}
for k, v in pairs(GREEK_LOWER_ITALIC_TO_UPRIGHT) do GREEK_ITALIC_TO_UPRIGHT[k] = v end
for k, v in pairs(GREEK_UPPER_ITALIC_TO_UPRIGHT) do GREEK_ITALIC_TO_UPRIGHT[k] = v end

-- 反向表（普通希腊码位 -> 专属数学斜体码位）：`mathit=text` 下用来在层0之前记住"这个
-- 希腊字母的专属斜体码位是哪个"。为什么需要它：正文字体（Arial/Noto Serif）的斜体
-- 希腊在普通码位（U+03xx，靠斜体字重），数学字体（LM Math/Cambria Math）的真斜体
-- 希腊在专属码位（U+1D6xx，字形本身就斜）——同一个希腊字母，查正文字体要普通码位、
-- 查数学字体要专属码位，两个码位都得留着（见 fix() 里 it_greek_dedicated 的用法 +
-- conversationlog 的"只对希腊字母做双码位"讨论）。从合并表机械反转生成，单一数据源。
-- 值域可能有个别碰撞（某普通码位对应多个专属码位的符号变体，如 epsilon 常规/lunate），
-- 后写的赢即可——都是同一个字母的斜体变体，查数学字体有没有它，用哪个都对。
local GREEK_UPRIGHT_TO_ITALIC = {}
for italic_cp, base_cp in pairs(GREEK_ITALIC_TO_UPRIGHT) do
  GREEK_UPRIGHT_TO_ITALIC[base_cp] = italic_cp
end

-- 裸字符"字母就该斜体"原则的例外覆盖清单：unicode-math 认领（\mathalpha，路由到
-- family 0）但 Unicode 数学斜体字母表里根本没有对应斜体码位可切的**真实字母**——
-- digamma（古希腊字母）、aleph/beth/gimel/daleth（希伯来字母，常见集合论基数用法）。
-- 跟 GREEK_ITALIC_TO_UPRIGHT 不同：那张表是码位替换（有斜体码位可切，只是 \mathrm
-- 原生不做），这里字体压根没有对应的"斜体版"码位，只能靠字体选择（真斜体/假斜体）
-- 实现斜体观感，同 M.sibling_realitalic_fam/M.layer1_fakeslant_fam 机制。默认强制
-- 走裸字符默认斜体链（哪怕 family 0 原生就有这个字形）；`native-style` 包选项下整个不介入
-- （fix_native 不查这张表，见文件后部）。`\ell`（花体小写 l）经用户明确排除：本身就是花体字形，
-- 套 \mathrm 语义上不成立，不收录。
local FORCE_ITALIC_LETTERS = {
  [0x03DC]=true, [0x03DD]=true,                    -- digamma 大小写
  [0x2135]=true, [0x2136]=true, [0x2137]=true, [0x2138]=true,  -- aleph beth gimel daleth
}
-- （原 M.native_upright_letters / native-upright-letters 选项只管这张表和大写希腊，2026-11-05 并入
-- native-style：开关打开时 walk() 改调 fix_native，本包所有样式主张整个不走，见文件后部。）

-- 数学粗体专属码位 → 原始码位。跟 GREEK_ITALIC_TO_UPRIGHT 同一类"码位换错/换了
-- 当前数学字体不认识"问题，但方向不同：这次是 unicode-math 在 \mathbf 内容上主动
-- 换成 Unicode 数学字母数字符号区块的专属粗体码位，数学字体没收全这个专属码位就
-- 整字消失（非本包场景、纯 unicode-math 同样症状，已实测坐实，不是本包引入的
-- bug）。digamma 大小写（U+1D7CA/U+1D7CB）码位单独、不在下面的偏移体系里，手写。
-- 希腊字母全集（大小写）另收：Unicode 数学字母数字符号区块里"斜体"→"粗斜体"码位
-- 的偏移量对全部条目统一是 +0x3A（已用 Python unicodedata 逐段核对：小写 α 系列、
-- 希腊符号变体 varepsilon/varphi/varpi 系列、大写系列，偏移量处处一致，非巧合）。
-- 直接从 GREEK_ITALIC_TO_UPRIGHT 派生，不手输 ~50 个码位——单一数据源，避免打错；
-- GREEK_ITALIC_TO_UPRIGHT 本身如果以后有增删，这里自动跟着变。
-- 这张表跟 \mathrm/\mathbf/\mathbfit 具体哪个命令无关——\mathrm 结构上不产生这个
-- 问题（不存在"专属粗体码位"这一行样式），但让这份表共用不会改变 \mathrm 现在的
-- 行为（默认首选字体本来就是数学字体本身，强制跳过层0只是绕道查同一个字体），
-- 预留给以后 \mathbfit 直接复用。
-- dotless i / j（ı ȷ，\imath \jmath）的数学斜体码位 → 普通码位（2026-11-15 Phase 4b 批 5b A1）：
-- 裸打与 \mathit(sym) 保持 U+1D6A4/5；\mathbf / \mathbfit / sans / \mathtt 及 text 路线还原成 U+0131/0237。
local DOTLESS_IJ = {
  [0x1D6A4]=0x0131, [0x1D6A5]=0x0237,
}
local BOLD_STYLED_TO_BASE = {
  [0x1D7CA]=0x03DC, [0x1D7CB]=0x03DD,  -- MATHEMATICAL BOLD CAPITAL/SMALL DIGAMMA
}
for italic_cp, base_cp in pairs(GREEK_ITALIC_TO_UPRIGHT) do
  BOLD_STYLED_TO_BASE[italic_cp + 0x3A] = base_cp
end

-- \mathrm/\mathup/\mathbf 各自把内容路由到 unicode-math 自己的专属族（与字符本身无关，
-- 实测证实：mc.fam 在到达这里之前已经被换成该命令的专属族号），链上没有覆盖时该族的
-- 字体（通常是主文本字体）大概率也没有这个字符——这正是「层0 放行」检测不到、需要走
-- 后备链的触发点。按原始 fam 命中哪个探测出的族号，选用对应的重指链：
--   命中 mathrm_text_fam → 正体链（fams_upright）；命中 mathbf_text_fam → 粗体链
--   （fams_bold）；其余（含 mathit_text_fam、原生默认族、无法识别的族）→ 默认链（fams，本就是斜体，
--   \mathit 语义正好是斜体，直接复用不需要单独建链）。
--
-- \mathbfit 与全部 \sym... 系列对 fam 不产生信号（原生靠 Unicode 样式码位替换或压根不处理，
-- 都不换族），fam 层面查不出来；用 attribute 兜底——.sty 侧向 unicode-math 内部样式切换
-- token list 插桩，给随后建立的节点打样式标记（见 .consult/tasks/completed/
-- task-002-mathbfit-signal-detection 的探路结论）。attribute 只在 fam 信号完全没命中时才
-- 查（即 chain 仍是默认链的时候）——\mathrm/\mathit/\mathbf 已经被 fam 信号正确分流，
-- attribute 即使同时存在也不会被这里读到，两套信号不冲突、不重复处理。
--
-- 两层兜底（只在命中 mathrm_text_fam/mathbf_text_fam，或 attribute 命中 up/bf/bfit 样式，且自身
-- 重指链未命中时才触发，对后备字符是安全 no-op——fam 0 从不收录后备字符，不会误伤）：这些
-- 是 unicode-math 自己的实现缺陷/限制，我们顺手当作默认超集补掉，不是后备字符专属逻辑，
-- 见 REPORT.md D 域记录。
--   ① 希腊字母正体修复：命中上面的表就换码位 + 转 fam 0，实现真正的正体渲染（不只是不崩）。
--   ② 通用符号兜底（hbar/beth/wp 等"没有样式变体"的数学符号）：码位不变，直接查 fam 0——
--      这类符号本来就不该被样式命令影响外观，回退到原生渲染就是正确行为。
-- （2026-11-09 条目 5 删除）build_pools / M.pools：fallback-priority 非 default 时斜体链的候选池。改由下面"回退优先级
-- 统一模型"的排序器统一排（所有多档命令共用），见 order_steps。

-- ===== \mathbfit（粗斜体）专属链（2026-10-06 重写，design-principles §5）=====
-- unicode-math 的 \mathbfit 永远是公式字体的粗斜体字母表（\symbfit，没有 sym/text 开关）；本包
-- 补了 \unimathsetup{mathbfit=sym|text}（见 .sty），默认 sym。凭 STYLE_BFIT 标记进这里——不能凭
-- 码位：unicode-math 默认 bold-style=TeX 下 \mathbf{α} 也落在粗斜码位 U+1D736，旧实现按码位一律
-- 送进 \mathbf 链，\mathbfit{α} 于是成了正体 + 合成粗。
--
-- 码位表（拉丁粗斜无缺位；希腊粗斜 = 斜体码位 + 0x3A，跟 BOLD_STYLED_TO_BASE 同一个偏移）。
local BFIT_TO_BASE, BASE_TO_BFIT, BASE_TO_BOLD, BASE_TO_IT, IT_TO_BASE = {}, {}, {}, {}, {}
for i = 0, 25 do
  BFIT_TO_BASE[0x1D468 + i] = 0x41 + i; BFIT_TO_BASE[0x1D482 + i] = 0x61 + i
  BASE_TO_BOLD[0x41 + i] = 0x1D400 + i; BASE_TO_BOLD[0x61 + i] = 0x1D41A + i
  BASE_TO_IT[0x41 + i] = 0x1D434 + i;   BASE_TO_IT[0x61 + i] = 0x1D44E + i
  IT_TO_BASE[0x1D434 + i] = 0x41 + i;   IT_TO_BASE[0x1D44E + i] = 0x61 + i
end
BASE_TO_IT[0x68] = 0x210E; IT_TO_BASE[0x210E] = 0x68 -- 数学斜体小写 h 在 Letterlike 区（U+1D455 是空位）
BASE_TO_IT[0x0131] = 0x1D6A4; IT_TO_BASE[0x1D6A4] = 0x0131 -- dotless i (\imath)
BASE_TO_IT[0x0237] = 0x1D6A5; IT_TO_BASE[0x1D6A5] = 0x0237 -- dotless j (\jmath)
for i = 0, 9 do BASE_TO_BOLD[0x30 + i] = 0x1D7CE + i end
BASE_TO_BOLD[0x03DC] = 0x1D7CA; BASE_TO_BOLD[0x03DD] = 0x1D7CB   -- 粗体 digamma
for it_cp, base in pairs(GREEK_ITALIC_TO_UPRIGHT) do
  BFIT_TO_BASE[it_cp + 0x3A] = base
  BASE_TO_BOLD[base] = it_cp - 0x3A
  BASE_TO_IT[base] = it_cp
  IT_TO_BASE[it_cp] = base
end
for bfit, base in pairs(BFIT_TO_BASE) do BASE_TO_BFIT[base] = bfit end
local BOLD_TO_BASE = {}
for base, bold in pairs(BASE_TO_BOLD) do BOLD_TO_BASE[bold] = base end
local GREEK_UPPER_BASE = {}
for _, base in pairs(GREEK_UPPER_ITALIC_TO_UPRIGHT) do GREEK_UPPER_BASE[base] = true end

-- ===== 回退优先级统一模型（2026-11-09，Phase 4a 条目 5，design-principles"回退优先级"）=====
-- 每条多档补字链（斜体 2 档：真斜 > 合成斜；粗体 2 档：真粗 > 合成粗；粗斜 4 档：真粗斜 > 真斜 + 合成粗 > 真粗 + 合成斜 >
-- 双合成）拆成三组带档号的步骤：
--   own  公式字体一家（text 路线 = 正文路线字体一家），按这个命令自己定的顺序（原则 3 的同系列取舍就在这里）
--   reg  注册字体，每个字体一组（按注册顺序）
--   fin  最终兜底，每个字体一组（兜底字体；衬线另有 NewCM Math 一档）
-- fallback-priority 三种取值 = 三种排法（用户 2026-11-09 定）：
--   default        分层：own 原样 → reg 按档轮（所有字体第 1 档、再第 2 档…）→ fin 按档轮
--   true-design    不分层：第 k 轮 = own、reg、fin 里第 k 档的步骤（同一轮里 own → reg → fin），k = 1…N
--   registry-chain 不分档：own 原样 → reg 逐个字体用尽（字体内按档）→ fin 逐个字体
-- 单档命令（\mathrm、sans 正、等宽）三种排法结果一样，不走这里。
-- 步骤 {tier, fam, kind, label}；kind 决定查哪个码位：nil = 调用方给的基础字符；"bfit" / "it" / "bold" = 该样式的数学码位；
-- "ded" = 调用方另给的码位（text \mathit 的希腊专属斜体）；表 = 用基础字符查这张表（sans 码位）。
local STEP_CP = {bfit = BASE_TO_BFIT, it = BASE_TO_IT, bold = BASE_TO_BOLD}
local function step_cp(kind, base, extra)
  if kind == nil then return base end
  if kind == "ded" then return extra end
  local t = type(kind) == "table" and kind or STEP_CP[kind]
  return t and t[base]
end
-- 一步；fam 为 nil（这个角色没建成 / 被门禁拦下）就没有这一步
local function S(tier, fam, kind, label)
  if fam then return {tier = tier, fam = fam, kind = kind, label = label} end
  return nil
end
-- 收集非 nil 的步骤成一组（参数里可以有 nil）
local function group(...)
  local g = {}
  for i = 1, select("#", ...) do
    local s = select(i, ...)
    if s then g[#g + 1] = s end
  end
  return g
end
local function order_steps(own, reg, fin, ntier)
  local out, mode = {}, M.chain_mode
  local function tier_of(g, k)
    for _, s in ipairs(g) do if s.tier == k then out[#out + 1] = s end end
  end
  if mode == "true-design" then
    for k = 1, ntier do
      tier_of(own, k)
      for _, g in ipairs(reg) do tier_of(g, k) end
      for _, g in ipairs(fin) do tier_of(g, k) end
    end
    return out
  end
  for _, s in ipairs(own) do out[#out + 1] = s end
  for _, groups in ipairs({reg, fin}) do
    if mode == "registry-chain" then
      for _, g in ipairs(groups) do for k = 1, ntier do tier_of(g, k) end end
    else
      for k = 1, ntier do for _, g in ipairs(groups) do tier_of(g, k) end end
    end
  end
  return out
end
-- 排好的步骤表按 key（哪条链、哪个锚、门禁结果、用到的角色族）缓存。\begin{document} 建完所有族之后才缓存
-- （M.steps_ready，.sty 在最后一个 \AtBeginDocument 置位）；之后再注册字体（正文里 \registerfont）清空缓存。
M.step_cache = {}
M.steps_ready = false
function M.mark_steps_ready()
  M.step_cache = {}
  M.steps_ready = true
end
local function cached_steps(key, ntier, build)
  local st = M.steps_ready and M.step_cache[key]
  if not st then
    local own, reg, fin = build()
    st = order_steps(own, reg, fin, ntier)
    if M.steps_ready then M.step_cache[key] = st end
  end
  return st
end
local function run_steps(mc, steps, base, extra, what)
  for _, s in ipairs(steps) do
    local cp = step_cp(s.kind, base, extra)
    if cp and fam_has(s.fam, cp) then
      mc.fam, mc.char = s.fam, cp
      dbg("  -> U+%04X re-pointed to fam %d (%s: %s, tier %d, %s)", cp, s.fam, what, s.label, s.tier, M.chain_mode)
      return true
    end
  end
  return false
end
-- 族里的粗体是真粗（1）还是合成粗（2）：看实际装的字体——带合成粗（embolden），或字重低于 600（nofakebold 时
-- NFSS 拿普通字重顶替），都算合成档。读不到元数据（TFM）且没合成 = 真粗。注册时不另记，第一次用时看、缓存。
local bold_tier_cache = {}
local function bold_tier(fam)
  local v = bold_tier_cache[fam]
  if v == nil then
    local id = node.family_font(fam, 0)
    local f = id and font.getfont(id)
    local feat = f and f.specification and f.specification.features and f.specification.features.normal or {}
    local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
    v = ((tonumber(feat.embolden) or 0) ~= 0 or (md and (md.pfmweight or 0) < 600)) and 2 or 1
    bold_tier_cache[fam] = v
  end
  return v
end
-- 注册字体 / 最终兜底的几种分组
local function reg_italic(paired)      -- 每个字体：真斜（1）、合成斜 / 正体（2）
  local reg = {}
  for i, p in ipairs(paired) do
    reg[#reg + 1] = group(S(1, p.realitalic, nil, "registered " .. i .. " real italic"),
                          S(2, p.fakeslant, nil, "registered " .. i .. " fake slant"))
  end
  return reg
end
local function reg_bold(list)          -- 每个字体一个粗体族，按实际装的是真粗还是合成粗定档
  local reg = {}
  for i, fam in ipairs(list) do reg[#reg + 1] = group(S(bold_tier(fam), fam, nil, "registered " .. i .. " bold")) end
  return reg
end
-- \mathbfit 第 2 级每个字体一条记录（register_bfit_font）：四档族；衬线另有三个码位版（注册的是数学字体时才可能命中），
-- sans 不用码位版（那是衬线的数学码位）
local function bfit_rec_group(rec, label, with_cp)
  if not rec then return {} end
  local T = rec.tiers
  return group(S(1, T[1], nil, label .. " real bold italic"), with_cp and S(1, rec.plain, "bfit", label .. " bold-italic codepoint") or nil,
               S(2, T[2], nil, label .. " real italic + fake bold"), with_cp and S(2, rec.fb, "it", label .. " italic codepoint + fake bold") or nil,
               S(3, T[3], nil, label .. " real bold + fake slant"), with_cp and S(3, rec.fs, "bold", label .. " bold codepoint + fake slant") or nil,
               S(4, T[4], nil, label .. " fake slant + fake bold"))
end
local function reg_bfit(recs, with_cp)
  local reg = {}
  for i, rec in ipairs(recs) do reg[#reg + 1] = bfit_rec_group(rec, "registered " .. i, with_cp) end
  return reg
end
local function fin_italic()            -- 衬线：兜底真斜 / 合成斜，NewCM Math（Book + 合成斜）
  return {group(S(1, M.final_realitalic_fam, nil, "final real italic"), S(2, M.final_fakeslant_fam, nil, "final fake slant")),
          group(S(2, M.final_math.fs, nil, "final NewCM Math fake slant"))}
end
local function fin_bold()
  return {group(M.final_bold_fam and S(bold_tier(M.final_bold_fam), M.final_bold_fam, nil, "final bold") or nil),
          group(S(1, M.final_math.bf, nil, "final NewCM Math bold"))}
end
local function fin_bfit()
  return {bfit_rec_group(M.final_bfit, "final", true), group(S(3, M.final_math.bfs, nil, "final NewCM Math bold + fake slant"))}
end

-- 正文路线字体的字重文件（2026-10-08，Phase 4a 条目 1b-1）：text 模式各链要正文路线字体 X 的
-- 某个字重加合成效果（如"真粗 + 合成斜"），以前按 X 的**名字**重新加载，\setmainfont / \setmathrm
-- 里写的 BoldItalicFont= / Path= 等选项全丢。现在先用 NFSS 选中 fontspec 已为正文路线建好的那个
-- 字重（选项都在里面），读出它的**确切文件**再按文件重新加载加合成；重新加载后核对 psname 一致
-- （合集文件取错子字体等情况就不用）。.sty 的 \pn@buildfileface 调用。
M.captured_face = {}
function M.capture_current_face(nominal_pt)
  local f = font.getfont(font.current())
  local file = f and (f.filename or (f.specification and f.specification.filename))
  local C = M.captured_face
  C.psname = f and f.psname or nil
  C.file = file
  C.dir, C.base = nil, nil
  if file then C.dir, C.base = file:match("^(.*)[/\\]([^/\\]+)$") end
  -- 这个字面的实际缩放比（2026-11-20 task-019，Antigravity 报）：用户 \setmainfont[Scale=0.5]{…} 时按文件重载
  -- 不带 Scale=，合成档比真字面大一号。量法同 resolve_sans_text_anchor（f.size / 名义字号），1 附近留空。
  C.scale = nil
  local nom_str = (type(nominal_pt) == "string" and nominal_pt ~= "") and nominal_pt or "10pt"
  if tonumber(nom_str) then nom_str = nom_str .. "pt" end
  local nom = tex.sp(nom_str)
  if f and f.size and f.size > 0 and nom and nom > 0 and math.abs(f.size / nom - 1) >= 1e-4 then
    C.scale = string.format("%.6f", f.size / nom)
  end
end
-- 当前选中的字面是不是真的是所要的字重 / 字形（输出 1/0）。NFSS 的"档存在"不可信：找不到粗体时
-- fontspec/NFSS 会拿普通字重代替 b/n，代替发生后该档的名字也就"有定义"了（实测普通
-- \setmainfont{Cambria}：b/n 被代成 m/n，曾把普通 Cambria 当成真粗）。series b / bx → 字重 ≥ 600
-- （正文路线粗体档跟 unicode-math 一样用 bx，见 .sty \pn@trbfseries）；shape it → 字面是斜的
-- （metadata_slanted：倾斜角或字面名）。
-- 读不到元数据（如 TFM 字体）时不拦。
function M.current_face_is(series, shape)
  local f = font.getfont(font.current())
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
  local ok = true
  if md then
    if (series == "b" or series == "bx") and (md.pfmweight or 0) < 600 then ok = false end
    if shape == "it" and not metadata_slanted(md) then ok = false end
  end
  tex.sprint(ok and "1" or "0")
end
function M.captured_face_field(key)
  tex.sprint(-2, M.captured_face[key] or "")
end
-- 族 fam 里装的字体是不是刚才捕获的那个字重（psname 相同）
function M.fam_matches_captured(fam)
  local id = node.family_font(fam, 0)
  local f = id and font.getfont(id)
  return f ~= nil and M.captured_face.psname ~= nil and f.psname == M.captured_face.psname
end

-- 层 1 角色族（.sty 的 \pn@buildbfitprofiles 在 \begin{document} 建，sym / text 各一套）
M.bfit_roles = {sym = {}, text = {}}
function M.set_bfit_role(mode, role, fam)
  M.bfit_roles[mode][role] = fam
  dbg("mathbfit %s role %s -> fam %d", mode, role, fam)
end

-- mathcode 类别 7（"变量族"）：经典 NFSS 字母表（\mathtextit 等）会把它们挪到正文字体的那批
-- 字符——text 模式下本包接管的范围以此为准（同 mathit=text 实际挪走的范围：拉丁、数字、
-- digamma、aleph 等）；+ 这类运算符不接管。
local function is_variable_class(ch)
  local mcode = tex.getmathcode(ch)
  return type(mcode) == "table" and mcode[1] == 7
end

local function bfit_try(mc, fam, cp, label)
  if fam and cp and fam_has(fam, cp) then
    mc.fam = fam; mc.char = cp
    dbg("  -> U+%04X re-pointed to fam %d (mathbfit %s)", cp, fam, label)
    return true
  end
  return false
end

-- Unicode 类别（2026-11-15 Phase 4b 批 5b C/A4：从 fix_native 提成全局唯一数据源，sans / 等宽 / \mathbf / 裸打 / \mathit /
-- \mathbfit / native-style 共用）。只收 L*（字母）和 N*（数字），含 <..., First>..<..., Last> 区间（如 CJK/韩文等）。
local UNICODE_CAT, UNICODE_CAT_RANGES
local function unicode_cat(cp)
  if not UNICODE_CAT then
    UNICODE_CAT = {}
    UNICODE_CAT_RANGES = {}
    local path = kpse.find_file("UnicodeData.txt")
    if path then
      local range_start = nil
      for line in io.lines(path) do
        local hex, name, cat = line:match("^(%x+);([^;]*);(%a%a);")
        if hex then
          local major = cat:sub(1, 1)
          local code = tonumber(hex, 16)
          if name:match(", First>$") then
            range_start = (major == "L" or major == "N") and code or nil
          elseif name:match(", Last>$") then
            if range_start and (major == "L" or major == "N") then
              UNICODE_CAT_RANGES[#UNICODE_CAT_RANGES + 1] = {range_start, code, cat}
            end
            range_start = nil
          elseif major == "L" or major == "N" then
            UNICODE_CAT[code] = cat
          end
        end
      end
    else
      dbg("UnicodeData.txt not found; falling back to ASCII letter/digit classes")
      for c = 0x30, 0x39 do UNICODE_CAT[c] = "Nd" end
      for c = 0x41, 0x5A do UNICODE_CAT[c] = "Lu" end
      for c = 0x61, 0x7A do UNICODE_CAT[c] = "Ll" end
    end
  end
  local c = UNICODE_CAT[cp]
  if c then return c end
  for _, r in ipairs(UNICODE_CAT_RANGES) do
    if cp >= r[1] and cp <= r[2] then return r[3] end
  end
  return nil
end

-- 大写字母按拉丁大写的样式补；小写和无大小写的字母（音节文字等）按拉丁小写（plan §4 3-3）
local function is_upper(cp)
  local c = unicode_cat(cp)
  return c == "Lu" or c == "Lt"
end
local function is_other_digit(cp)
  return unicode_cat(cp) == "Nd"
end
-- 区间 [lo, hi] 内是否有不在符号表里的 Unicode 字母（L*，用于 range "含字母"判定）。
-- 区间较小时直接扫；大区间（如开区间）先查 UNICODE_CAT_RANGES 再扫 UNICODE_CAT 键表，算一次后由 t.range_letters 缓存。
local function interval_has_out_letter(lo, hi, tbl)
  if lo > hi then return false end
  unicode_cat(0)
  if hi - lo <= 2048 then
    for cp = lo, hi do
      if not tbl.by_cp[cp] then
        local c = unicode_cat(cp)
        if c and c:sub(1, 1) == "L" then return true end
      end
    end
    return false
  end
  for _, r in ipairs(UNICODE_CAT_RANGES) do
    if r[3]:sub(1, 1) == "L" and r[2] >= lo and r[1] <= hi then
      local a, b = math.max(lo, r[1]), math.min(hi, r[2])
      for cp = a, b do
        if not tbl.by_cp[cp] then return true end
      end
    end
  end
  for cp, c in pairs(UNICODE_CAT) do
    if cp >= lo and cp <= hi and c:sub(1, 1) == "L" and not tbl.by_cp[cp] then
      return true
    end
  end
  return false
end

-- Letterlike 区（U+2100–214F）里预带数学字母表样式或特例的字符：花体/尖角/双线/\ell/ℎ/ℏ 等。
-- 不含 Å(212B)、Ω(2126)、K(212A) 与 ℵℶℷℸ(2135–2138)，这些按普通字母处理（A4）；ℏ(210F) 另有 B4 专条。
local NON_PLAIN_LETTERLIKE = {
  [0x2102]=true, [0x2107]=true,
  [0x210A]=true, [0x210B]=true, [0x210C]=true, [0x210D]=true, [0x210E]=true, [0x210F]=true,
  [0x2110]=true, [0x2111]=true, [0x2112]=true, [0x2113]=true, [0x2115]=true,
  [0x2119]=true, [0x211A]=true, [0x211B]=true, [0x211C]=true, [0x211D]=true,
  [0x2124]=true, [0x2128]=true, [0x212C]=true, [0x212D]=true, [0x212F]=true,
  [0x2130]=true, [0x2131]=true, [0x2132]=true, [0x2133]=true, [0x2134]=true,
  [0x2139]=true, [0x213C]=true, [0x213D]=true, [0x213E]=true, [0x213F]=true,
  [0x2145]=true, [0x2146]=true, [0x2147]=true, [0x2148]=true, [0x2149]=true, [0x214E]=true,
}
local function is_prestyled_letter(cp)
  return (cp >= 0x1D400 and cp <= 0x1D7FF) or NON_PLAIN_LETTERLIKE[cp] == true
end
local function is_plain_stylable_letter(cp)
  if is_prestyled_letter(cp) then return false end
  local c = unicode_cat(cp)
  return c ~= nil and c:sub(1, 1) == "L"
end
-- unicode-math 当前 normal-style 的四个正体开关（2026-11-23 task-027 冷审第九轮，用户定）：.sty 在 \begin{document} 与每次
-- \unimathsetup 之后同步（\pn@syncmathstyle:）。本包默认 normal-style=ISO，四个都是 false，裸打字母一律斜体（原行为）；
-- 用户选 math-style=upright / french / TeX 时，引擎自己决定斜体的那几处（range 交出去的字母、表外字母、ϝ / ℵ）跟着它：
-- 希腊按希腊的两个开关，拉丁与表外文字按拉丁的两个开关（README：表外字母"按拉丁字母的样子"），大写 = Lu / Lt，其余按小写。
-- 以前这几处不看 math-style，upright / french 下 range=Greek 交出去的 α、裸打的 ж 仍是斜体。literal 照旧（按全 false）。
M.um_upright = {Latin = false, latin = false, Greek = false, greek = false}
function M.set_um_upright(L, l, G, g, literal)
  if literal then L, l, G, g = false, false, false, false end
  M.um_upright = {Latin = L, latin = l, Greek = G, greek = g}
  dbg("normal-style upright switches: Latin=%s latin=%s Greek=%s greek=%s", tostring(L), tostring(l), tostring(G), tostring(g))
end
-- 裸打这个字母（普通码位）在当前 math-style 下该不该保持正体
local function bare_letter_upright(cp)
  local u = M.um_upright
  if not (u.Latin or u.latin or u.Greek or u.greek) then return false end
  local c = unicode_cat(cp)
  if not c or c:sub(1, 1) ~= "L" or is_prestyled_letter(cp) then return false end
  local upper = (c == "Lu" or c == "Lt")
  if (cp >= 0x0370 and cp <= 0x03FF) or (cp >= 0x1F00 and cp <= 0x1FFF) then
    if upper then return u.Greek else return u.greek end
  end
  if upper then return u.Latin else return u.latin end
end
local function is_letter_or_digit(cp)
  if is_prestyled_letter(cp) then return false end
  local c = unicode_cat(cp)
  if not c then return false end
  local p = c:sub(1, 1)
  return p == "L" or p == "N"
end

-- "是不是字母 / 数字"（sans 四件套与等宽、\mathbfit text 接管共用；用 unicode_cat 的 L* + N*，2026-11-15 C）
local function is_sans_target(base)
  return is_letter_or_digit(base)
end

-- \mathbfit sym 第 1 级六步（2026-11-04 从 fix_bfit 原样抽出，native-style 也用）。base = 基础字母（粗斜码位
-- 已还原）；entry_fam = 字进来时的族（range=bfit 字体当锚用）。返回 true = 已补上。
local function bfit_sym_chain(mc, base, entry_fam)
  local r = M.range_anchors[entry_fam]
  -- 角色：默认是公式字体（family 0）那一套；字符来自用户 range=bfit 的字体时改用那个字体自己的一套
  -- （它当"公式字体"、它的搭档当"姐妹"，2026-10-08）。缺的角色跳过，不借 family 0 的。
  -- range 字体是正文字体时（2026-11-14 Phase 4b 批 3d）另有同家族真字面 / 混合档（own_bi / own_itfb / own_bfs，
  -- 排在搭档数学码位之前）；它的搭档是数学字体，姐妹的 ①②⑤ 各多一个"码位版"（2026-11-09 批 3a，同 text 链 1b/2b/5b）：
  -- 姐妹的粗斜码位 / 斜体码位 + 合成粗 / 粗体码位 + 合成斜。默认那套（姐妹是正文字体）没有这六个。
  local own_bi, own_itfb, own_bfs
  local sib_bi, sib_itfb, own_fs, own_fsfb, sib_bfs, sib_fsfb
  local sib_plain, sib_fb, sib_fs
  local anchor_fam, sib_backup
  if r and range_class(r, "bfit") then
    own_bi, own_itfb, own_bfs = r.bfit_own_bi, r.bfit_own_itfb, r.bfit_own_bfs
    sib_bi, sib_itfb, own_fs = r.bfit_sib_bi, r.bfit_sib_itfb, r.bfit_own_fs
    own_fsfb, sib_bfs, sib_fsfb = r.bfit_own_fsfb, r.bfit_sib_bfs, r.bfit_sib_fsfb
    sib_plain, sib_fb, sib_fs = r.bfit_sib_plain, r.bfit_sib_fb, r.bfit_sib_fs
    anchor_fam, sib_backup = entry_fam, r.companion_is_backup
    dbg("  (range anchor fam %d for \\mathbfit)", entry_fam)
  else
    local R = M.bfit_roles.sym
    sib_bi, sib_itfb, own_fs = R.sib_bi, R.sib_itfb, M.layer1_fakeslant_fam
    own_fsfb, sib_bfs, sib_fsfb = R.own_fsfb, R.sib_bfs, R.sib_fsfb
    anchor_fam, sib_backup = 0, M.anchor_is_backup.sym_sibling
  end
  -- 表外档位后备只给公式字体自己有的字（正体或粗体码位）补样式；否则姐妹步骤全跳过
  local gate = backup_gate(sib_backup, table.pack(anchor_fam), table.pack(base, BASE_TO_BOLD[base]), "mathbfit sym")
  -- 第 1 级六步（+ range 正文字体时同家族三档与姐妹三个码位版，同家族排在搭档码位之前），顺序同以前
  -- （"斜跨家、粗守家"，design-principles §5），每步带档号；跟第 2 级四档、兜底一起按 fallback-priority 排
  local steps = cached_steps("bfit:sym:" .. anchor_fam .. (gate and "" or ":nosibling"), 4, function()
    local function sib(tier, fam, kind, label) return gate and S(tier, fam, kind, label) or nil end
    local own = group(S(1, own_bi, nil, "sym 1a: range own real bold italic"),
                      sib(1, sib_bi, nil, "sym 1: sibling real bold italic"),
                      sib(1, sib_plain, "bfit", "sym 1b: sibling bold-italic codepoint"),
                      S(2, own_itfb, nil, "sym 2a: range own real italic + fake bold"),
                      sib(2, sib_itfb, nil, "sym 2: sibling real italic + fake bold"),
                      sib(2, sib_fb, "it", "sym 2b: sibling italic codepoint + fake bold"),
                      S(3, own_bfs, nil, "sym 3a: range own real bold + fake slant"),
                      S(3, own_fs, "bold", "sym 3: formula font bold codepoint + fake slant"),
                      S(4, own_fsfb, nil, "sym 4: formula font fake slant + fake bold"),
                      sib(3, sib_bfs, nil, "sym 5: sibling real bold + fake slant"),
                      sib(3, sib_fs, "bold", "sym 5b: sibling bold codepoint + fake slant"),
                      sib(4, sib_fsfb, nil, "sym 6: sibling fake slant + fake bold"))
    return own, reg_bfit(M.bfit_l2, true), fin_bfit()
  end)
  return run_steps(mc, steps, base, nil, "mathbfit sym")
end

-- 按码位 / 类别交出去的 range 是否覆盖带样式的数学字母码位 cp（2026-11-15 Phase 4b 批 3d 补，跟 bf_upright_fam 对称；
-- 2026-11-16 Phase 4c 批 2a 加 pfx 样式过滤）：range="1D6FC 或 range=it/{"1D6FC} 交给正文字体时，unicode-math
-- 因正文字体没有（或忽略带前缀码位）而把字留在 family 0；第 0 级判断前查 range_covers(t, cp, pfx)（多个取族号最大），
-- 把 mc.fam 换成那个 range 族。
-- cur_fam（2026-11-19 批 3b 第二轮）：字进来时所在的族。它是一个**声明了这条样式字母表**的 range 族（range=it 等）、
-- 又比命中的 range 后写（族号更大）时不换——后写的赢；否则"先 range={"03B1} 交 X、后 range=it 交数学字体 Y"时，
-- 不带前缀项的样式别名（range_covers）会把 Y 已接管的 \mathit{α} 抢回 X，跟裸打 α（Y）不一致。
local PFX_ALPHA_CLASS = {up = "rm", it = "it", bfup = "bf", bfit = "bfit"}
local function styled_range_fam(cp, pfx, cur_fam)
  local best = nil
  for fam, t in pairs(M.range_anchors) do
    if (not best or fam > best) and range_covers(t, cp, pfx) then best = fam end
  end
  local cur = best and cur_fam and M.range_anchors[cur_fam]
  local cls = PFX_ALPHA_CLASS[pfx]
  if cur and cls and cur.classes[cls] and cur_fam > best then return nil end
  return best
end

local bf_chain

local function fix_bfit(mc, force_sym)
  local ch, entry_fam = mc.char, mc.fam
  local base = BFIT_TO_BASE[ch] or DOTLESS_IJ[ch] or ch
  local route_sym = force_sym or M.active_mathbfit_mode ~= "text"
  -- B4 / A5（2026-11-15）：ℏ（U+210F）本身已斜，\mathbfit / \symbfit 只加粗不加斜（sym / text 一样）。
  if ch == 0x210F then
    local P = route_sym and M.mathrm_profiles.math or M.mathrm_profiles.text
    if bf_chain(mc, entry_fam, route_sym, P.bf_primary_realbold, P.bf_companion_realbold,
                P.bf_primary_fakebold, P.bf_companion_fakebold) then return end
    dbg("U+%04X \\mathbfit: no bold rescue found (B4, no slant added)", ch)
    return
  end
  if not route_sym then
    -- text：本包接管层 0。粗斜码位还原成普通字母、交给正文路线字体 X 的真粗斜；mathcode 类别 7
    -- 的字符（数字、digamma 等）同样接管；其余（运算符等）公式字体有就放行。字母另按 Unicode 类别认
    -- （2026-11-03；2026-11-15 改用 unicode_cat）：ℵ 等在 unicode-math 里不是类别 7，以前被当运算符留在公式字体
    -- （不斜不粗，还违反 "text 路线不用公式字体"），现在跟别的字母一样走 X → 搭档 → 第 2 级。
    local takeover = BFIT_TO_BASE[ch] ~= nil or DOTLESS_IJ[ch] ~= nil or is_variable_class(base) or is_sans_target(base)
    if not takeover and fam_has(entry_fam, ch) then return end
    local R = M.bfit_roles.text
    if bfit_try(mc, R.x_bi, base, "text L0: X real bold italic") then return end
    -- 搭档 C = X 的数学搭档（同 \mathit=text）；表外档位后备只给 X 自己有的字补样式（backup_gate）
    local cok = backup_gate(M.anchor_is_backup.text_it_sibling, text_route_fams(),
                            table.pack(base), "mathbfit text")
    -- 正文路线一家六步（顺序同以前），跟第 2 级四档、兜底一起按 fallback-priority 排（2026-11-09 起）
    local steps = cached_steps("bfit:text" .. (cok and "" or ":nosibling"), 4, function()
      local function c(tier, fam, kind, label) return cok and S(tier, fam, kind, label) or nil end
      local own = group(c(1, R.c_bi, nil, "text 1a: companion real bold italic"),
                        c(1, M.mathit_sibling_plain_fam, "bfit", "text 1b: companion bold-italic codepoint"),
                        c(2, R.c_itfb, nil, "text 2a: companion real italic + fake bold"),
                        c(2, R.c_fb, "it", "text 2b: companion italic codepoint + fake bold"),
                        S(3, R.x_bfs, nil, "text 3: X real bold + fake slant"),
                        S(4, R.x_fsfb, nil, "text 4: X fake slant + fake bold"),
                        c(3, R.c_bfs, nil, "text 5a: companion real bold + fake slant"),
                        c(3, M.mathit_sibling_fakeslant_fam, "bold", "text 5b: companion bold codepoint + fake slant"),
                        c(4, R.c_fsfb, nil, "text 6: companion fake slant + fake bold"))
      return own, reg_bfit(M.bfit_l2, true), fin_bfit()
    end)
    if run_steps(mc, steps, base, nil, "mathbfit text") then return end
  else
    -- sym：层 0 = 公式字体的粗斜码位。踢出层 0 的：大写希腊（同裸打，不依赖公式字体给的样式码位）、
    -- digamma / 希伯来（同裸打）、数字（unicode-math 的粗斜字母表没有数字，原生只给普通字重正体）、
    -- A1（ı/ȷ U+1D6A4/5 只是普通字重斜体）、A4（无专属粗斜码位且字面不粗斜的普通字母，如 ð/Ƶ/Å）。
    -- 字符来自用户显式 range=bfit 的字体时不踢大写希腊、且字体本身已是粗斜时不踢普通字母。
    if BFIT_TO_BASE[ch] then
      local tgt = styled_range_fam(ch, "bfit", entry_fam)
      if tgt and tgt ~= entry_fam then
        dbg("U+%04X \\mathbfit: routed to range fam %d covering this codepoint", ch, tgt)
        mc.fam, entry_fam = tgt, tgt
      end
    elseif force_sym or entry_fam <= 1 or not fam_has(entry_fam, ch) then
      -- 表外码位（批 1/2a）；表内非粗斜字母码位写在 bfit/{…} 里的（如 bfit/{"2202} 的 ∂）同样换进 X 的族
      -- （2026-11-16 批 2a 第二轮讨论第 5 条，用户定补：\mathrm / \mathit / \mathbf 都有这个入口，只差 \mathbfit）
      local tgt = out_of_table_range_fam(ch, "bfit", entry_fam) or prefixed_range_fam(ch, "bfit", entry_fam)
      if tgt and tgt ~= entry_fam then
        dbg("U+%04X \\mathbfit: out-of-table / prefixed range -> fam %d", ch, tgt)
        mc.fam, entry_fam = tgt, tgt
      end
    end
    local forced = false
    local r = M.range_anchors[entry_fam]
    if GREEK_UPPER_BASE[base] and BFIT_TO_BASE[ch] and not (r and r.classes.bfit) then
      forced = true
    end
    if FORCE_ITALIC_LETTERS[base] or DOTLESS_IJ[ch] then forced = true end
    if base >= 0x30 and base <= 0x39 then forced = true end
    if not forced and not BFIT_TO_BASE[ch] and is_plain_stylable_letter(base)
        and (not BASE_TO_BFIT[ch] or (r and range_class(r, "bfit")))
        and not (is_cmsy_fam(entry_fam) and ch >= 0x41 and ch <= 0x5A) then
      -- A4（无专属粗斜码位的普通字母）+ 批 3b（2026-11-18，用户定）：字落在 **range 族的普通码位**上时
      -- 同样踢——整条样式（range=bfit）与码位写法交给正文字体时，unicode-math 把粗斜字母表 remap 到
      -- X 的普通码位，不踢就是 X 的正体。判据只看"落在 range 族、普通码位、字面不粗斜"；只对 range 族
      -- 放开（range_class(r,"bfit") 跟粗斜链换锚同一判据），公式主字体 family 0 的普通码位照旧不踢
      -- （有自己码位的样子按码位归属）；数学粗斜码位（BFIT_TO_BASE 命中）不在本条内——字面本身就是粗斜。
      local info = M.fam_face_info(entry_fam)
      if not (info.bold and info.italic) then forced = true end
    end
    if not forced and fam_has(entry_fam, ch) then return end
    dbg("U+%04X \\mathbfit (sym)%s, base U+%04X", ch, forced and " forced out of layer 0" or " missing in layer 0", base)
    if bfit_sym_chain(mc, base, entry_fam) then return end
  end
  dbg("U+%04X \\mathbfit: no rescue found (left missing; no family-0 fallback, principle 1)", base)
end

-- 第 2 级（2026-10-06，design-principles §5"四轮"）：用户注册的后备字体按**质量**分轮扫全链，
-- 不是按注册顺序逐个字体耗尽——① 有真粗斜的 ② 有真斜的（+合成粗）③ 有真粗的（+合成斜）
-- ④ 都合成；最后 final-fallback（默认 New Computer Modern）自己也按这四轮查一遍。每个字体一条记录
-- （.sty 的 \pn@addnf 建族后调 register_bfit_font）：
--   tiers[1..4] = 四档的族（真粗斜 / 真斜 + 合成粗 / 真粗 + 合成斜 / 合成斜 + 合成粗），没有的档
--   为 nil。2026-10-08（Phase 4a 条目 1b-3）起四档能建的都建（以前只建最好那一档 + ④）：一个
--   字体真粗斜缺某字、真斜有时，第②轮就能用到它自己的"真斜 + 合成粗"。
--   码位版（注册的是数学字体时才可能命中）：plain = 正体族，第①轮查粗斜码位；fb = 合成粗族
--   （仅当该字体粗体是合成的），第②轮查斜体码位；fs = 合成斜族，第③轮查粗体码位。
M.bfit_l2 = {}
M.final_bfit = nil
local function famnum(x) return (type(x) == "number" and x >= 0) and x or nil end
function M.register_bfit_font(t)
  local tiers = {}
  for i = 1, 4 do tiers[i] = famnum(t.tiers and t.tiers[i]) end
  local rec = {tiers = tiers, plain = famnum(t.plain), fb = famnum(t.fb), fs = famnum(t.fs)}
  -- 按 M.reg_sides 进衬线链 / sans 链（同一份族，两边共用，2026-11-02）
  if M.reg_sides.serif then
    if t.final then M.final_bfit = rec else M.bfit_l2[#M.bfit_l2 + 1] = rec end
  end
  if M.reg_sides.sans then
    if t.final then M.sans.final.bfit = rec else M.sans.bfit_l2[#M.sans.bfit_l2 + 1] = rec end
  end
  dbg("mathbfit level-2 font: tiers=%s,%s,%s,%s%s", tostring(tiers[1]), tostring(tiers[2]),
      tostring(tiers[3]), tostring(tiers[4]), t.final and " (final-fallback)" or "")
end
-- （2026-11-09 条目 5）第 2 级四轮（bfit_level2 / bfit_l2_round）并进步骤表：每个字体一组（bfit_rec_group），按
-- fallback-priority 跟第 1 级一起排；default 下跟以前一样是"第 1 级六步 → 注册字体按档四轮 → 兜底按档"。

-- ===== sans 四件套（2026-11-02 起，Phase 4a 条目 2，design-principles §6）=====
-- 码位表：SANS_CP[样式][基础字符] = 该 sans 样式的数学字母码位；Unicode 没有的格子（sans 正 / 斜的
-- 希腊、sans 斜体数字、粗斜 sans 数字）就没有条目。SANS_TO_BASE 反查。粗 sans 希腊 = 粗体希腊 + 0xAE，
-- 粗斜 sans 希腊 = 粗体希腊 + 0xE8（三个区块排布相同）。
local SANS_CP = {up = {}, it = {}, bfup = {}, bfit = {}}
local SANS_TO_BASE = {}
local function sans_set(style, base, cp)
  SANS_CP[style][base] = cp; SANS_TO_BASE[cp] = base
end
for i = 0, 25 do
  sans_set("up", 0x41 + i, 0x1D5A0 + i);   sans_set("up", 0x61 + i, 0x1D5BA + i)
  sans_set("it", 0x41 + i, 0x1D608 + i);   sans_set("it", 0x61 + i, 0x1D622 + i)
  sans_set("bfup", 0x41 + i, 0x1D5D4 + i); sans_set("bfup", 0x61 + i, 0x1D5EE + i)
  sans_set("bfit", 0x41 + i, 0x1D63C + i); sans_set("bfit", 0x61 + i, 0x1D656 + i)
end
for i = 0, 9 do
  sans_set("up", 0x30 + i, 0x1D7E2 + i); sans_set("bfup", 0x30 + i, 0x1D7EC + i)
end
for it_cp, base in pairs(GREEK_ITALIC_TO_UPRIGHT) do
  local bold = it_cp - 0x3A
  sans_set("bfup", base, bold + 0xAE); sans_set("bfit", base, bold + 0xE8)
end

-- range 的 sans 字母表（2026-11-10 Phase 4b 批 3c）：四个 sans 样式 ↔ unicode-math 的 range 字母表名。
-- `range=sfup|sfit|bfsfup|bfsfit` 声明的字体是这条样式的锚（unicode-math 不许写 sf / bfsf，会报 range-not-bf-sf）。
-- 只在**声明**时算（子集写法 sfup/{latin} 也算，同 bf_upright_fam 的取舍：只给部分字母时不细分）；
-- 按码位 / 类别交出去的 range（3b）不算 sans——那些字母表里 sans 只有一个样式，码位不表达"这是 sans"。
local SANS_RANGE_CLASS = {up = "sf_up", it = "sf_it", bfup = "sf_bfup", bfit = "sf_bfit"}

-- sans 四种样式的 range 单样式前缀（2026-11-16 Phase 4c 批 2b）：名字跟 unicode-math 的 sans 字母表名一致。
-- 组前缀 sf/（= 四种一起）在 .sty 的 \__um_setmathfont:nn 钩子里先拆成这四个再交给 unicode-math。
-- 等宽的前缀是 tt（同字母表名）。
local SANS_STYLE_PFX = {up = "sfup", it = "sfit", bfup = "bfsfup", bfit = "bfsfit"}

-- 三个本包补的开关（mathsfit= / mathbfsf= / mathbfsfit=，.sty 的 \unimathsetup 包装层设）；mathsf= 是
-- unicode-math 自己的，现场读它的布尔。\mathsfup 跟 \mathsf 共用开关、\mathbfsfup 跟 \mathbfsf 共用。
M.sans_mode = {sfit = "sym", bfsf = "sym", bfsfit = "sym"}
function M.set_sans_mode(which, mode)
  M.sans_mode[which] = mode
  dbg("sans switch %s -> %s", which, mode)
end
local function um_bool(name)
  local t = token.create(name)
  return t and t.cmdname == "char_given" and t.mode == 1
end

-- 标记 -> (样式 up/it/bfup/bfit, 路线 sym/text)。命令名就是样式（2026-11-03 用户定"严格贴合语义"）：
-- \mathsf = sans 正、\mathbfsf = 粗 sans 正，sym / text 都不看 sans-style=（上游 sym 下按它给 sans 斜码位，
-- fix_sans 纠回正码位）；要斜用 \mathsfit / \mathbfsfit。上游原样留给"一键回原生"（plan 条目 3）。
local function sans_style_of(attr)
  local mathsf_text = um_bool("g__um_mathsf_text_bool")
  if attr == STYLE_SFUP then return "up", mathsf_text and "text" or "sym"
  elseif attr == STYLE_SFIT then return "it", M.sans_mode.sfit
  elseif attr == STYLE_BFSFUP then return "bfup", M.sans_mode.bfsf
  elseif attr == STYLE_BFSFIT then return "bfit", M.sans_mode.bfsfit
  elseif attr == STYLE_SF then return "up", "sym"
  elseif attr == STYLE_BFSF then return "bfup", M.sans_mode.bfsf
  elseif attr == STYLE_SF_TEXT then return "up", "text"
  elseif attr == STYLE_SFUP_SYM then return "up", "sym"
  elseif attr == STYLE_SFIT_SYM then return "it", "sym"
  elseif attr == STYLE_BFSF_SYM then return "bfup", "sym"
  elseif attr == STYLE_BFSFUP_SYM then return "bfup", "sym"
  elseif attr == STYLE_BFSFIT_SYM then return "bfit", "sym"
  end
end

-- sans / 等宽目标判定（is_sans_target）已统一在文件前部用 unicode_cat 的 L* + N* 实现（2026-11-15 批 5b C）。

-- 第 1 / 2 级（sym：2-3 / 2-5，text：2-4）。返回 true = 已补上。
local sans_rescue

-- 查完仍没有 = 缺字（2026-11-09 Phase 4b 批 2，用户定：sans 一路都没有就缺字，照等宽 mono_missing）。
-- 字原来所在的族可能有它（sym 下上游把 ℵ 当裸打放在公式字体里），留着就印出公式字体的衬线字形冒充 sans，
-- 所以指到一个 sans 族上、让 TeX 报缺字（Missing character）。挑族：sans 最终兜底的正体 → 第一个注册的
-- sans 正体 → 这条路线的 sans 搭档正体；都没有就不动。字原来的族里没有它时 TeX 本来就会报缺字，不用动
-- （text 路线通常就是这样：字已经落在正文 sans 族里）。
local function sans_missing(mc, base, route)
  local fam = M.sans.final.upright or M.sans.upright[1]
    or (M.sans_roles[route or "sym"] or {}).c_up
  if fam and fam_has(mc.fam, mc.char) then
    dbg("  !! sans: no font has U+%04X; left missing (fam %d)", base, fam)
    mc.fam = fam; mc.char = base
  else
    dbg("  !! sans: no font has U+%04X", base)
  end
end

-- sans 命令的字符：先按命令要的样式算出应该落在哪个 sans 码位，**落在那个码位上、字体也有才算第 0 级
-- 命中**；Unicode 没有那一格、或者字符根本不在 sans 字母表里（西里尔等），一律当第 0 级缺字，按命令
-- 要的样式补——不再落进裸打的衬线斜体链。返回 true = 这个字归 sans 管（fix() 不再往下走）。
local function fix_sans(mc, attr)
  local ch = mc.char
  local base = SANS_TO_BASE[ch] or GREEK_ITALIC_TO_UPRIGHT[ch] or BOLD_STYLED_TO_BASE[ch]
    or BFIT_TO_BASE[ch] or DOTLESS_IJ[ch] or ch
  local style, route = sans_style_of(attr)
  local want = SANS_CP[style][base]
  if not is_sans_target(base) then
    -- A6 + B3（2026-11-15）：∂(2202) / ∇(2207) 不归 sans 链，但在 \mathbfsf / \symbfsf 等下用
    -- unicode-math 自带的粗 sans 码位（纠正 \mathbfsf{∂} 的粗斜 U+1D7C3 → 粗正 U+1D789），留在公式字体。
    if (base == 0x2202 or base == 0x2207) and (style == "bfup" or style == "bfit") then
      if route == "text" and mc.fam ~= 0 and not fam_has(mc.fam, ch) then
        local m = tex.getmathcode(ch)
        if type(m) == "table" and m[1] <= 7 and m[3] > 0 then mc.fam, mc.char = m[2], m[3]; ch = mc.char end
      end
      if want and ch ~= want and fam_has(mc.fam, want) then
        dbg("U+%04X sans %s (%s): partial/nabla corrected to U+%04X", ch, style, route, want)
        mc.char = want
      end
      return true
    end
    -- A6 + B4（2026-11-15）：text 路线 sans 命令遇到 sans 链不管的字（∂ / ∇ / ℏ 等）不许掉进衬线斜体链，
    -- 还原回公式字体原样（同 sym）。
    if route == "text" or base == 0x2202 or base == 0x2207 or base == 0x210F then
      if mc.fam ~= 0 and (base == 0x2202 or base == 0x2207 or base == 0x210F or not fam_has(mc.fam, ch)) then
        local m = tex.getmathcode(ch)
        if type(m) == "table" and m[1] <= 7 and m[3] > 0 and (m[2] ~= mc.fam or m[3] ~= mc.char) then
          dbg("U+%04X sans %s (%s): non-sans symbol restored to formula fam %d U+%04X", ch, style, route, m[2], m[3])
          mc.fam, mc.char = m[2], m[3]
        end
      end
      if fam_has(mc.fam, mc.char) or base == 0x2202 or base == 0x2207 or base == 0x210F then return true end
    end
    return false
  end
  -- sans 单样式前缀（2026-11-16 Phase 4c 批 2b）：sfup/ sfit/ bfsfup/ bfsfit/ 覆盖的字以 X 为锚，**含第 0 级**
  -- （同 2a 决定 ①）。先换进 X 的族：X 有那个 sans 码位 / 字面就直接用（第 0 级），缺了照常回退——X 一家 →
  -- sans 注册链 → sans 兜底（sans_rescue 按同一套比先后找锚）。表内 / 表外码位都认，基础码位与 sans 码位互认。
  -- 不带前缀项不管 sans（决定 4），这里只看这个样式自己的前缀。
  -- 2026-11-17 第二轮 bug 2：只写码位的前缀若被一个**更晚**的整条样式声明（range=sfup、sfup/{latin}）盖住，
  -- 就不换族，交给 unicode-math 自己的分族 + 后面的找锚（同 2a「后写的不带前缀项也覆盖时让 unicode-math 说了算」）。
  -- 只管 sym 路线：text 路线走正文字体，跟 range 无关（决定 5 / 9），不在这里换族。
  if route == "sym" then
    local pfx = SANS_STYLE_PFX[style]
    local pfx_fam = pfx and (pfx_range_fam(mc.char, pfx)
      or (base ~= mc.char and pfx_range_fam(base, pfx)))
    local winner = pfx_fam and M.style_anchor_fam(SANS_RANGE_CLASS[style], pfx, mc.char, base)
    if pfx_fam and winner == pfx_fam and pfx_fam ~= mc.fam then
      dbg("U+%04X sans %s: style prefix %s -> fam %d", ch, style, pfx, pfx_fam)
      mc.fam = pfx_fam
    end
  end
  -- unicode-math 给的 sans 码位跟命令样式不符（sans-style=italic 时 \mathsf 拿到 sans 斜码位，或直接输入了
  -- 别的样式的 sans 字母）：同一字体有对的码位就换过去，仍算第 0 级
  if route == "sym" and want and ch ~= want and fam_has(mc.fam, want) then
    dbg("U+%04X sans %s: codepoint corrected to U+%04X (same font)", ch, style, want)
    mc.char = want; ch = want
  end
  if route == "sym" and want and ch == want and fam_has(mc.fam, ch) then return true end   -- 第 0 级
  -- 2026-11-10 Phase 4b 批 3c：range 交给**正文 sans 字体**时上游给的是普通码位（那款字体没有 sans 数学码位，
  -- unicode-math 退回 up 字母表，实测 .dev/tests/range-sf-tt/p1-c2），族里有就算第 0 级。以前这里只认 sans
  -- 码位，Fira Sans 的 a 被当缺字、换成公式主字体的 sans 搭档（现有 bug）。
  -- 2026-11-10 批 3c 审查修复：四种样式都认，但要求 X 的字面跟这个样式**相符**（up 不要求，it 斜、bfup 粗、
  -- bfit 又斜又粗）——range=sfit 给 FiraSans-Italic 时上游给的普通码位本来就是对的，以前落到 c_fs 又合成一次
  -- 斜（slant=0.2，实测 .dev/tests/range-sf-tt/p5-text-faces）。字面不符时照旧走第 1 级（.sty 按 X 的字面
  -- 建角色，不符的那档才合成）。跟 .sty 建角色时的判断是同一套规矩（X 已斜 / 已粗就用它原样）。
  if route == "sym" then
    local r = M.range_anchors[mc.fam]
    if r and r.classes[SANS_RANGE_CLASS[style]] and fam_has(mc.fam, ch) then
      local info = M.fam_face_info(mc.fam)
      local face_ok = style == "up" or style == "it" and info.italic
        or style == "bfup" and info.bold or style == "bfit" and info.italic and info.bold
      if not info.math and face_ok then
        dbg("U+%04X sans %s: plain codepoint from text range font (fam %d), layer 0", ch, style, mc.fam)
        return true
      end
    end
  end
  dbg("U+%04X sans %s (%s): layer 0 %s, base U+%04X", ch, style, route,
      want and string.format("wants U+%04X", want) or "has no such sans cell", base)
  if sans_rescue and sans_rescue(mc, style, route, base, want) then return true end
  -- 2026-11-09 Phase 4b 批 2：sans 链查完都没有 = 缺字（以前只打调试信息，字原样留在公式字体印衬线字形）
  sans_missing(mc, base, route)
  return true
end

-- ===== 等宽 \mathtt / \symtt（2026-11-08，Phase 4a 条目 2b，design-principles §7）=====
-- "等宽"跟 sans 一样是语义：\mathtt 永远等宽正体（Unicode 没有斜 / 粗等宽码位，只有一种样式）。结构照 sans：
--   第 0 级 sym = 落在数学等宽码位、族里有（上游给的 α 斜体码位等当缺字）；另认 range=tt 的字体（正文等宽字体时
--             上游给它的普通码位）。text = 正文等宽字体 Y（\mathtexttt 的族）有这个字。
--   第 1 级（只 sym）= 公式字体家族的等宽成员（M.mono_companions，实测 .dev/tests/mathtt-companion/），表外没有
--             第 1 级（档位后备只补样式，等宽只有一种样式、补不出东西）。text 路线也没有：Y 的数学搭档只有拉丁 + 数字
--             的等宽码位，Y 自己都有。
--   第 2 级 = 注册进等宽链的字体（M.mono.upright）→ 等宽最终兜底（M.mono.final.upright，默认 NewCM Mono）→ 缺字。
--             不借衬线 / sans（原则 1）。
-- 码位表：TT_CP[基础字符] = 数学等宽码位（大小写拉丁 + 数字）；TT_TO_BASE 反查。
local TT_CP, TT_TO_BASE = {}, {}
for i = 0, 25 do
  TT_CP[0x41 + i] = 0x1D670 + i; TT_CP[0x61 + i] = 0x1D68A + i
end
for i = 0, 9 do TT_CP[0x30 + i] = 0x1D7F6 + i end
for base, cp in pairs(TT_CP) do TT_TO_BASE[cp] = base end

M.mono = {upright = {}, final = {}}   -- 第 2 级：注册进等宽链的正体族（按注册顺序）、等宽最终兜底
M.mono_roles = {}                     -- 第 1 级：c_up = 公式字体的等宽搭档正体族（.sty 在 \begin{document} 建）

local function mono_try(mc, fam, cp, label)
  if fam and cp and fam_has(fam, cp) then
    mc.fam = fam; mc.char = cp
    dbg("  -> U+%04X re-pointed to fam %d (mono %s)", cp, fam, label)
    return true
  end
  return false
end
-- 第 1 / 2 级。route = sym / text；base = 基础字符。返回 true = 已补上。
local function mono_rescue(mc, route, base)
  if route == "sym" then
    -- 2026-11-10 Phase 4b 批 3c：range=tt 的字体当锚（按样式找，多个取最后声明的）：锚是数学字体 → 它的等宽
    -- 搭档（.sty 建 anchor.mono_c_up）；锚是正文等宽字体 → 它自己，查基础字母。锚在但角色没建成（表外搭档）
    -- = 没有第 1 级，不退回 family 0 的搭档（同 family 0 表外时的做法）。
    -- 2026-11-16 Phase 4c 批 2b：tt/ 只写了码位时不算声明整条样式（决定 5），锚改为覆盖这个字那个前缀字体。
    -- 2026-11-17 第二轮 bug 2：整条声明与只写码位的前缀都比时**按族号**取后写的。
    local fam = M.style_anchor_fam("tt", "tt", mc.char, base)
    local anchor = fam and M.range_anchors[fam]
    if anchor then
      -- 锚是数学字体只用它的等宽搭档；没建成 = 没有第 1 级（2026-11-21 task-021：以前 `a and b or c` 在搭档为 nil 时
      -- 退回锚字体本身，查到的是它的衬线字）
      local afam
      if M.fam_face_info(anchor.fam).math then afam = anchor.mono_c_up else afam = anchor.fam end
      if mono_try(mc, afam, base, "sym 1: range anchor") then return true end
    elseif mono_try(mc, M.mono_roles.c_up, base, "sym 1: companion") then
      return true
    end
  end
  for _, fam in ipairs(M.mono.upright) do
    if mono_try(mc, fam, base, "level 2") then return true end
  end
  return mono_try(mc, M.mono.final.upright, base, "level 2 final")
end
-- 查完仍没有 = 缺字。字原来所在的族可能有它（sym 下上游把 ℵ 当裸打放在公式字体里），留着就印出非等宽字形冒充，
-- 所以指到一个等宽族上、让 TeX 报缺字（Missing character）。
local function mono_missing(mc, base)
  local fam = M.mono.final.upright or M.mono.upright[1] or M.mono_roles.c_up
  if fam and fam_has(mc.fam, mc.char) then
    dbg("  !! mono: no font has U+%04X; left missing (fam %d)", base, fam)
    mc.fam = fam; mc.char = base
  else
    dbg("  !! mono: no font has U+%04X", base)
  end
end

-- \mathtt 的字：字母和数字归这里管（判断同 sans 四件套）；运算符、标点返回 false，交回 fix() 当裸打。
local function fix_mono(mc, route)
  local ch = mc.char
  local base = TT_TO_BASE[ch] or GREEK_ITALIC_TO_UPRIGHT[ch] or DOTLESS_IJ[ch] or ch
  if not is_sans_target(base) then
    -- B3 / B4（2026-11-15）：∂ / ∇ / ℏ 在正文等宽下即使等宽字体有，也留在公式字体原样
    if route == "text" and (base == 0x2202 or base == 0x2207 or base == 0x210F) and mc.fam ~= 0 then
      local m = tex.getmathcode(ch)
      if type(m) == "table" and m[1] <= 7 and m[3] > 0 then mc.fam, mc.char = m[2], m[3] end
      return true
    end
    return false
  end
  if route == "sym" then
    -- 等宽前缀 tt/（2026-11-16 Phase 4c 批 2b，同 sans）：覆盖的字以 X 为锚，含第 0 级；缺了照常回退
    -- （X → 等宽注册链 → 等宽兜底，mono_rescue 按同一套比先后找锚）。不带前缀项不管等宽（决定 4）。
    -- 第二轮 bug 2：被更晚的整条 range=tt 盖住时不换族（同 sans）。
    local pfx_fam = pfx_range_fam(mc.char, "tt") or (base ~= mc.char and pfx_range_fam(base, "tt"))
    local winner = pfx_fam and M.style_anchor_fam("tt", "tt", mc.char, base)
    if pfx_fam and winner == pfx_fam and pfx_fam ~= mc.fam then
      dbg("U+%04X mono: style prefix tt -> fam %d", ch, pfx_fam)
      mc.fam = pfx_fam
    end
    local want = TT_CP[base]
    if want and ch == want and fam_has(mc.fam, ch) then return true end          -- 第 0 级
    -- range=tt 给的字体：正文等宽字体时上游给它的普通码位（实测 .dev/tests/mathtt-impl/p1-names），X 有就算第 0 级。
    -- 只限正文字体（2026-11-21 task-021）：数学字体收的普通码位 / 斜体码位是它的衬线字（\mathtt{\alpha} 成了数学斜体 α），
    -- 只有上面那条数学等宽码位才算，其余走第 1 级（它的等宽搭档）
    local r = M.range_anchors[mc.fam]
    if r and r.classes.tt and not M.fam_face_info(mc.fam).math and fam_has(mc.fam, ch) then return true end
  elseif DOTLESS_IJ[ch] or GREEK_ITALIC_TO_UPRIGHT[ch] then
    -- A1：text 路线 L0 先还原普通码位再查 Y。\mathtt{\alpha} 进来是数学斜体码位 U+1D6FC，同样还原成 α 再查
    -- （2026-11-22 task-024 冷审第六轮；以前直接查 U+1D6FC，\setmonofont 的字体没有就跳过它落兜底，跟 rm / sf 文字路线不一致）
    if fam_has(mc.fam, base) then mc.char = base; return true end
  elseif fam_has(mc.fam, ch) then
    return true                                                                    -- 第 0 级：Y 有
  end
  dbg("U+%04X mono (%s): layer 0 lacks it, base U+%04X", ch, route, base)
  if not mono_rescue(mc, route, base) then mono_missing(mc, base) end
  return true
end

-- sym 下 \mathbf 粗正码位该放的族（2026-11-03）：有 range=bfup 的字体就是它，否则公式字体 family 0。
-- 上游按"粗斜字母表"给 \mathbf 的粗斜码位分族（bold-style=TeX 下连 U+1D6C2 的数学码都指向粗斜码位，探针
-- .dev/tests/mathbf-greek-range/），本包换成粗正码位后不能沿用那个族：range=bfit 的字体会抢到 \mathbf、range=bfup
-- 的反而管不到。range=bfup 只给了部分字母（如只给拉丁）时这里不细分，一律算它的（极少见）。
-- bold_cp（2026-11-10 Phase 4b 批 3b）：range 按码位 / 类别交出去的字体也算——**粗正码位本身交给了谁就用谁**
-- （用户定：有自己码位的样子按码位归属，跟 unicode-math 一致；只有没有自己码位的样子才在 range 字体一家里合成）。
-- 所以 range="03B1 只交正体 α 时，`\mathbf{α}`（U+1D6C2 没交）留在 family 0，跟 `\mathit{α}`、`\mathbfit{α}` 一样；
-- range={"0391-"03FF,"1D6A8-"1D7C9} 或 range=\mathalpha 交了 U+1D6C2 才进 X（探针 .dev/tests/deferred-audit/q6*）。
-- 【2026-11-19 Phase 4c 批 3b 第二轮，用户定 ④ 推翻上面两句】只写正体码位（range="03B1）时样式码位也算交给 X：
-- \mathbf{α} 进 X（range_covers 的 PLAIN_STYLE_BASE 别名），\mathit / \mathbfit 同理；native-style 仍照上面。
-- 几个 range 都交了同一个码位时取最后声明的（族号最大）：unicode-math 后设的数学码覆盖先设的。
-- 2026-11-16 Phase 4c 批 2a：range=bfup/{码位}（如 bfup/{"0400-"04FF} 或 bfup/{"1D6C3}）同样会让 unicode-math 把
-- bfup 放进 t.classes.bf，因此有 prefixed_ranges.bfup 项时不能当全字母表通配，只按 range_covers(t, bold_cp, "bfup") 匹配。
local function bf_upright_fam(bold_cp)
  local best = 0
  for fam, t in pairs(M.range_anchors) do
    if fam > best then
      -- "声明了整条 bfup"的捷径（2026-11-17 第二轮收紧）：只在 um 那份里**真的声明了 `bfup` 整条样式**
      -- （range=bfup）时才算 X 是粗正字母表的 owner；`bfup/{子集}` 与纯码位写法（含文字名翻译出来的码位）
      -- 都只按码位覆盖匹配——否则 range=GREEK（只大写）会因为继承来的 t.classes.bf 把 \mathbf{α} 也抢走。
      local whole = t.classes.bf
        and not spec_has_items(t.prefixed_ranges and t.prefixed_ranges.bfup)
        and t.um_styles and t.um_styles.bfup == "whole"
      if whole or range_covers(t, bold_cp, "bfup") then best = fam end
    end
  end
  return best
end

-- ===== 各命令的补字链（2026-11-04 从 fix() 原样抽成函数，Phase 4a 条目 3：native-style 也要按样式调用它们）=====
-- 都只在第 0 级失败后调用；返回 true = 已补上（mc.fam / mc.char 已改），false = 这条链全查完仍没有。

-- \mathrm 专属三级链：首选字体（层0/1-a）→ 首选字体的配对搭档（层1-b，双向查配对表）→ 注册正体链（层2，
-- M.fams_upright）→ final-fallback → NewCM Math。is_math = 公式字体那套（sym）还是正文路线那套（text）；
-- rm_primary / rm_companion = 该套的首选 / 搭档族。
local function rm_chain(mc, entry_fam, is_math, rm_primary, rm_companion)
  -- sym 下字符来自 range=up 的字体：首选 = 那个 range 族本身、搭档 = 它自己的搭档；
  -- 它的某个角色没建成（字体没装）就跳过那一步，不借 family 0 的（不混家族）。
  local rm_backup = M.anchor_is_backup[is_math and "sym_companion" or "text_rm_companion"]
  local r = is_math and M.range_anchors[entry_fam]
  if r and range_class(r, "rm") then
    rm_primary, rm_companion = entry_fam, r.companion
    rm_backup = r.companion_is_backup
    dbg("  (range anchor fam %d for \\mathrm)", entry_fam)
  end
  -- 表外档位后备只补样式：\mathrm 要的是正体，首选字体有这个字就在下面第一步用掉了，所以后备
  -- 在这里实际永远用不上（门禁按同一规则写，不特判）
  if not backup_gate(rm_backup, table.pack(rm_primary), table.pack(mc.char), "mathrm") then
    rm_companion = nil
  end
  if rm_primary and fam_has(rm_primary, mc.char) then
    mc.fam = rm_primary
    dbg("  -> U+%04X re-pointed to fam %d (mathrm primary font)", mc.char, rm_primary)
    return true
  end
  if rm_companion and fam_has(rm_companion, mc.char) then
    mc.fam = rm_companion
    dbg("  -> U+%04X re-pointed to fam %d (mathrm companion font)", mc.char, rm_companion)
    return true
  end
  for _, fam in ipairs(M.fams_upright) do
    if fam_has(fam, mc.char) then
      mc.fam = fam
      dbg("  -> U+%04X re-pointed to fam %d (mathrm registered chain)", mc.char, fam)
      return true
    end
  end
  if M.final_upright_fam and fam_has(M.final_upright_fam, mc.char) then
    mc.fam = M.final_upright_fam
    dbg("  -> U+%04X re-pointed to fam %d (mathrm final-fallback)", mc.char, M.final_upright_fam)
    return true
  end
  if final_math_try(mc, "up", "mathrm") then return true end
  return false
end

-- \mathbf 专属四级链：首选字体真Bold → 配对搭档真Bold → 首选字体假Bold(FakeBold) → 配对搭档假Bold(FakeBold)，
-- 真的不分是谁的都优先于假的（不是"耗尽首选字体真假再试搭档"）；再落到注册粗体链（M.fams_bold）和
-- final-fallback（M.final_bold_fam）、NewCM Math。bf_math = 公式字体那套（sym）还是正文路线那套（text）。
bf_chain = function(mc, entry_fam, bf_math, bf_p_real, bf_c_real, bf_p_fake, bf_c_fake)
  -- sym 下字符来自 range=bfup 的字体：首选真粗 = 那个 range 族本身（层 0 已试过，不再查）、
  -- 搭档真粗 → 自身合成粗 → 搭档合成粗；缺的角色跳过、不借 family 0 的。
  local bf_backup = M.anchor_is_backup[bf_math and "sym_companion" or "text_bf_companion"]
  -- 首选字体的正体族（门禁用）：sym = 公式字体 family 0；text = 正文路线字体 X 的几个族
  local bf_own = bf_math and table.pack(0, bf_p_real, bf_p_fake) or text_route_fams()
  local r = bf_math and M.range_anchors[entry_fam]
  -- range 字体是正文字体时，同家族真粗（bf_own_realbold，2026-11-14 Phase 4b 批 3d，排在搭档之前）+
  -- 搭档是数学字体时它的粗体码位那一步（2026-11-09 Phase 4b 批 3a，同 text 路线的搭档粗正码位）
  local range_c_plain = nil
  if r and range_class(r, "bf") then
    bf_p_real, bf_c_real = r.bf_own_realbold, r.bf_companion_realbold
    bf_p_fake, bf_c_fake = r.bf_own_fakebold, r.bf_companion_fakebold
    range_c_plain = r.bf_companion_plain
    bf_backup, bf_own = r.companion_is_backup, table.pack(entry_fam, bf_p_fake)
    dbg("  (range anchor fam %d for \\mathbf)", entry_fam)
  end
  -- 表外档位后备只给首选字体自己有的字补样式（真粗排在首选合成粗前面）；首选没有就跳过搭档几步
  if not backup_gate(bf_backup, bf_own, table.pack(mc.char), "mathbf") then
    bf_c_real, bf_c_fake, range_c_plain = nil, nil, nil
  end
  -- 公式字体一家（顺序同以前）：首选真粗 → 搭档真粗 → [text] 搭档是数学字体时它的粗正码位（如 U+1D6C2，算真粗；
  -- 2026-11-03 同 sym 用公式字体粗正码位的修法）→ 首选合成粗 → 搭档合成粗。门禁关掉的搭档步骤不出现。
  -- 注册字体每个一个粗体族、按实际是真粗还是合成粗定档（2026-11-09 起：default 下先所有注册字体的真粗、再合成粗，
  -- 以前按注册顺序谁先有用谁；原则 3 的"同系列合成粗优于跨系列真粗"只管公式字体一家对外人）；兜底 + NewCM Math 粗。
  local bf_c_plain = range_c_plain or (not bf_math and (bf_c_real or bf_c_fake) and M.mathrm_profiles.text
    and M.mathrm_profiles.text.companion or nil)
  local key = table.concat({"bf", tostring(bf_math), tostring(bf_p_real), tostring(bf_c_real), tostring(bf_c_plain),
                            tostring(bf_p_fake), tostring(bf_c_fake)}, ":")
  local steps = cached_steps(key, 2, function()
    local own = group(S(1, bf_p_real, nil, "primary real bold"), S(1, bf_c_real, nil, "companion real bold"),
                      S(1, bf_c_plain, "bold", "companion math font bold codepoint"),
                      S(2, bf_p_fake, nil, "primary fake bold"), S(2, bf_c_fake, nil, "companion fake bold"))
    return own, reg_bold(M.fams_bold), fin_bold()
  end)
  return run_steps(mc, steps, mc.char, nil, "mathbf")
end

-- \mathit=text 模式专属四级链（2026-11-04 从 fix() 原样抽出；说明见 fix() 里调用处上方的注释）。
-- it_greek_dedicated = 希腊字母对应的专属数学斜体码位（fix() 开头双码位那段算好的），不是希腊字母为 nil。
local function it_text_chain(mc, it_greek_dedicated)
  -- 大部分字符（拉丁/西里尔/生僻字符）在这里就是普通字符，走①姐妹真斜体 → ①.5 数学
  -- 姐妹专属斜体 → ②主字体假斜切 → ③姐妹假斜切这套链。希腊字母额外带着 it_greek_
  -- dedicated（专属斜体码位，见函数最上方双码位那段）：正文字体姐妹用普通码位命中①，
  -- 数学字体姐妹用专属码位命中①.5。
  --
  -- 表外档位后备（Arial 这类没有数学搭档的正文字体，姐妹 = 默认 NewCM）只给 X 自己有的字补
  -- 样式：X 没有这个字就跳过①、①.5、③三步姐妹，直接去注册链（2026-11-02）。
  local sib_ok = backup_gate(M.anchor_is_backup.text_it_sibling, text_route_fams(),
                             table.pack(mc.char), "mathit text")
  -- 正文路线一家四步（顺序同以前；2026-11-09 起改成带档号的步骤，按 fallback-priority 跟第 2 级一起排）：
  -- ① 姐妹真斜体（正文字体姐妹有独立斜体字重；数学字体姐妹没有，这个族是 nil）；
  -- ①.5 数学字体姐妹的专属斜体码位（仅希腊；用姐妹的**正体**族查，假斜族查会双重倾斜），算真斜；
  -- ② 正文路线字体自己合成斜；③ 姐妹合成斜。
  local steps = cached_steps("ittext" .. (sib_ok and "" or ":nosibling"), 2, function()
    local own = group(sib_ok and S(1, M.mathit_sibling_realitalic_fam, nil, "sibling real italic") or nil,
                      sib_ok and S(1, M.mathit_sibling_plain_fam, "ded", "sibling math dedicated italic") or nil,
                      S(2, M.mathit_primary_fakeslant_fam, nil, "primary fake slant"),
                      sib_ok and S(2, M.mathit_sibling_fakeslant_fam, nil, "sibling fake slant") or nil)
    return own, reg_italic(M.default_paired), fin_italic()
  end)
  return run_steps(mc, steps, mc.char, it_greek_dedicated, "mathit text")
end

-- 裸打 / sym 下 \mathit 的斜体链：层 1 三步 + 第 2 级两轮（含 fallback-priority 三种模式）。2026-11-04 从 fix()
-- 原样抽出（说明见 fix() 里调用处上方的注释）；entry_fam = 字进来时的族（range=it 字体当锚用）。
local function italic_chain(mc, entry_fam)
  -- B4（2026-11-15）：ℏ（U+210F）本身已斜，若锚字体缺它只找正体数学 / 搭档，不加合成斜
  if mc.char == 0x210F then
    local P = M.mathrm_profiles.math
    return rm_chain(mc, entry_fam, true, P.primary, P.companion)
  end
  local base = IT_TO_BASE[mc.char] or mc.char
  local is_default = true   -- 原代码按这个变量分支，搬出来后恒为真
  -- 斜体链三步用哪个锚：默认是 family 0（公式字体）那套；字符来自 range=it 的字体时改用
  -- 那个字体自己的（姐妹真斜 / 自身合成斜 / 姐妹合成斜），缺的角色跳过、不借 family 0 的。
  local it_sib_real, it_own_fs, it_sib_fs =
    M.sibling_realitalic_fam, M.layer1_fakeslant_fam, M.sibling_fakeslant_fam
  -- range 字体是正文字体时，同家族真斜（it_own_real，2026-11-14 Phase 4b 批 3d，排在搭档码位之前）+
  -- 姐妹是数学字体时它的数学斜体码位那一步（2026-11-09 Phase 4b 批 3a），其余锚没有这两步
  local it_own_real, it_sib_plain = nil, nil
  local it_anchor = 0
  local pool_key = 0   -- 步骤表缓存键：锚族号；表外后备被门禁拦下时另用一份不带姐妹的
  if is_default then
    local it_backup = M.anchor_is_backup.sym_sibling
    local r = M.range_anchors[entry_fam]
    if r and range_class(r, "it") then
      it_sib_real, it_own_fs, it_sib_fs = r.it_sibling_real, r.it_own_fakeslant, r.it_sibling_fakeslant
      it_own_real, it_sib_plain = r.it_own_real, r.it_sibling_plain
      it_anchor, it_backup = entry_fam, r.companion_is_backup
      dbg("  (range anchor fam %d for italic chain)", entry_fam)
    end
    pool_key = it_anchor
    -- 表外档位后备只给锚字体（公式字体 / range 字体）自己有的字补样式；锚字体没有就跳过姐妹两步
    -- （三种 fallback-priority 模式一致：池子里也不放姐妹；it_own_real 属锚字体自家，不受门禁影响）
    if not backup_gate(it_backup, table.pack(it_anchor, it_own_fs), table.pack(base), "italic chain") then
      it_sib_real, it_sib_fs, it_sib_plain = nil, nil, nil
      pool_key = it_anchor .. ":nosibling"
    end
  end
  -- 公式字体一家三步（+ range 正文字体时同家族真斜与姐妹数学码位）：① 同家族真斜 / 姐妹真斜 / 姐妹数学斜体码位（真斜档）
  -- ② 锚字体自己合成斜 ③ 姐妹合成斜（合成档）；注册字体每个 {真斜, 合成斜 / 正体}；
  -- 兜底 {真斜, 合成斜} + NewCM Math 合成斜。按 fallback-priority 排（order_steps；2026-11-09 起，以前三个分支 + 候选池）。
  local steps = cached_steps("it:" .. pool_key, 2, function()
    local own = group(S(1, it_own_real, nil, "range font own real italic"),
                      S(1, it_sib_real, nil, "sibling real italic"),
                      S(1, it_sib_plain, "it", "sibling math italic codepoint"),
                      S(2, it_own_fs, nil, "anchor font fake slant"), S(2, it_sib_fs, nil, "sibling fake slant"))
    return own, reg_italic(M.default_paired), fin_italic()
  end)
  return run_steps(mc, steps, base, nil, "italic chain")
end

local function fix(mc)
  -- sans 四件套（2026-11-02）：凭样式标记分流；运算符、标点 fix_sans 不管，照旧往下走
  local sans_attr = node.get_attribute(mc, M.style_attr_id)
  if is_sans_attr(sans_attr) and fix_sans(mc, sans_attr) then return end
  -- \mathtt（2026-11-08，条目 2b）：sym 凭标记、正文路线凭族；字母和数字 fix_mono 管，别的照旧往下走
  if sans_attr == STYLE_TT then
    if fix_mono(mc, "sym") then return end
  elseif sans_attr == nil and M.mathtt_text_fam and mc.fam == M.mathtt_text_fam then
    if fix_mono(mc, "text") then return end
  end
  -- \mathbfit 内容整个交给 fix_bfit（凭样式标记分流；STYLE_BFIT_SYM 一律走 sym 路线）
  if sans_attr == STYLE_BFIT or sans_attr == STYLE_BFIT_SYM then
    return fix_bfit(mc, sans_attr == STYLE_BFIT_SYM)
  end
  -- "styled" 统一判定：这是不是已经被 \mathrm/\mathbf/attribute 样式命令接管的内容。
  -- M.mathrm_text_fam/M.mathbf_text_fam 探测目标是模式无关的 \mathtextrm/\mathtextbf
  -- （不是 \mathrm/\mathbf 本身），永远稳定、永远非零，不会跟裸字符原生落到的
  -- family 0 撞在一起，不需要像旧版那样额外判断"是否恰好是 0"。FORCE_ITALIC_LETTERS
  -- （digamma/希伯来字母）和下面大写希腊字母的裸打分支共用同一个判定，都只在真裸
  -- 字符时生效——跟具体是 \mathrm/\mathbf/\mathbfit 无关，这是本包"字母就该斜体"
  -- 原则统一适用的共用基础设施，见 conversationlog 的设计讨论。
  local style_attr = node.get_attribute(mc, M.style_attr_id)
  local raw_attr = style_attr
  -- \mathbfup 当 \mathbf 的标记、正文路线 \mathrm 当 \mathrm 的标记走；up_sym / bf_sym = 来自 sym 切换，补字链固定用
  -- 公式字体那一套（见 STYLE_BFUP / STYLE_UP_TEXT 定义处；字已被分到正文路线族时仍按正文路线，见下面调用处）
  local up_sym = style_attr == STYLE_UP
  local bf_sym = style_attr == STYLE_BF or style_attr == STYLE_BFUP
  if style_attr == STYLE_BFUP then style_attr = STYLE_BF
  elseif style_attr == STYLE_UP_TEXT then style_attr = STYLE_UP
  elseif style_attr == STYLE_BF_TEXT then style_attr = STYLE_BF   -- 正文路线 \mathbf（bf_sym 上面已算成 false）
  elseif style_attr == STYLE_TT then style_attr = nil end   -- \symtt 里 fix_mono 不管的字（运算符等）照裸打（标记加入前就是这样）
  -- STYLE_IT_SYM（sym 下 \mathit）不算"已加样式"：\mathit 内容跟裸打同等对待，只有数字例外
  local styled = (style_attr ~= nil and style_attr ~= STYLE_IT_SYM)
    or (M.mathbf_text_fam and mc.fam == M.mathbf_text_fam)
    or (M.mathrm_text_fam and mc.fam == M.mathrm_text_fam)
  -- 经典字母表不收的字 = 裸打（2026-11-08，原 deferred §14，用户选方案 A）：\mathcal（cmsy）、正文路线 \mathtt（正文等宽）这类
  -- 不打样式标记的经典字母表，上游把字放进字母表自己的族、给普通码位（\mathcal{α} = cmsy 族里的 U+03B1）。那个
  -- 字体没有这个字时，先换成裸打时上游会给的族和码位，再照裸打的全部规则走。读全局 mathcode 即可：pre_mlist 回调时
  -- 字母表切换的组已经结束，读到的就是裸打值，normal-style= / range= 都包含在内。以前直接拿普通码位走斜体链，
  -- \mathcal{α} 落成公式字体对普通 α 的合成斜，裸打 α 却是公式字体真斜体码位 U+1D6FC。带样式标记的内容、正文路线
  -- \mathrm / \mathbf 的族（styled 已算进去）不动；字体里有这个字的不动（第 0 级照旧信上游）。类别 8 = 数学活动字符。
  -- 例外（2026-11-09）：经典 \mathcal 的 cmsy 只有 A–Z 算"有"（别的位置是符号，见 cal_classic_lacks），\mathcal{1} / {a} 也按裸打。
  if style_attr == nil and not styled and (not fam_has(mc.fam, mc.char) or cal_classic_lacks(mc.fam, mc.char)) then
    local m = tex.getmathcode(mc.char)
    if type(m) == "table" and m[1] <= 7 and m[3] > 0 and (m[2] ~= mc.fam or m[3] ~= mc.char) then
      dbg("U+%04X: alphabet fam %d lacks it, treated as bare -> fam %d U+%04X", mc.char, mc.fam, m[2], m[3])
      mc.fam, mc.char = m[2], m[3]
    end
  end
  -- 被 range 覆盖的表外码位（2026-11-16 Phase 4c 批 1/2a）：
  -- 只管衬线 sym 路线（裸打 / \mathit / \mathrm / \mathbf / \sym*，不含 sans / \mathtt / 正文路线 2、14、22 及 text 族）；
  -- 批 2a 起合并不带前缀与衬线单样式前缀（up/ it/ bfup/）：裸打字母按 it/、裸打非字母按 up/，后写的赢（族号最大）。
  local is_text_route = raw_attr == STYLE_IT or raw_attr == STYLE_UP_TEXT or raw_attr == STYLE_BF_TEXT
    or (M.mathrm_text_fam and mc.fam == M.mathrm_text_fam)
    or (M.mathbf_text_fam and mc.fam == M.mathbf_text_fam)
  local is_other_cmd = is_sans_attr(sans_attr) or raw_attr == STYLE_TT
    or (M.mathtt_text_fam and mc.fam == M.mathtt_text_fam)
  if not is_text_route and not is_other_cmd
      and (raw_attr ~= nil or mc.fam <= 1 or not fam_has(mc.fam, mc.char)) then
    local pfx
    if style_attr == STYLE_UP then pfx = "up"
    elseif style_attr == STYLE_BF then pfx = "bfup"
    elseif style_attr == STYLE_IT_SYM then pfx = "it"
    else
      -- 裸打的字母按 it/，math-style 让它保持正体时按 up/（task-027）
      local cat = unicode_cat(mc.char)
      pfx = (cat and cat:sub(1, 1) == "L" and not bare_letter_upright(mc.char)) and "it" or "up"
    end
    local tgt = out_of_table_range_fam(mc.char, pfx, mc.fam)
    if tgt and tgt ~= mc.fam then
      dbg("U+%04X: out-of-table range (%s) -> fam %d", mc.char, pfx, tgt)
      mc.fam = tgt
    end
  end
  -- 带样式的数学斜体码位按码位 / 类别交给正文字体时（2026-11-15 Phase 4b 批 3d 补，跟 bf_upright_fam 对称）：
  -- unicode-math 因正文字体没有该数学斜体码位而把裸打 / \mathit（sym）留在 family 0；换到覆盖该码位的 range 族，
  -- 第 0 级自然缺字，进入以该 range 族为锚的 italic_chain（还原成基础字母查同家族真斜体）。
  if not styled and IT_TO_BASE[mc.char] then
    local tgt = styled_range_fam(mc.char, "it", mc.fam)
    if tgt and tgt ~= mc.fam then
      dbg("U+%04X italic: routed to range fam %d covering this codepoint", mc.char, tgt)
      mc.fam = tgt
    end
  end
  -- 裸打 / \mathit（sym）的字母落在 range 族的普通码位上、X 自己有这个字母的数学斜体码位时（X 是数学字体，
  -- 如 range={"03B2} 交 Cambria Math），换成那个码位、第 0 级直接用 X 自己的数学斜体（2026-11-19 Phase 4c 批 3b
  -- 第二轮，用户定 ⑤：跟 range=greek 交数学字体一致）；X 没有（正文字体）才由下面 A4 踢出走 X 的斜体链。
  -- 大写希腊不换：本包裸打大写希腊一律走斜体链（family 0 也不用数学斜体码位，见 serif/sym/lm 的 Ω 行）。
  -- math-style 让裸打的这个字母保持正体时不换（task-027；\mathit 照换）
  if not styled and BASE_TO_IT[mc.char] and not GREEK_UPPER_BASE[mc.char]
      and not (style_attr == nil and bare_letter_upright(mc.char)) then
    local r = M.range_anchors[mc.fam]
    local it_cp = BASE_TO_IT[mc.char]
    if r and range_class(r, "it") and fam_has(mc.fam, it_cp) then
      dbg("U+%04X: range fam %d has math italic U+%04X, used at layer 0", mc.char, mc.fam, it_cp)
      mc.char = it_cp
    end
  end
  -- 带前缀的表内码位按前缀对应的样式生效（2026-11-16 Phase 4c 批 2a 第二轮，用户定 ③+①）：
  -- 纯 unicode-math 对"前缀 + 码位"整条忽略（no configuration settings for alphabet），本包在**前缀对应的样式里**
  -- 把它算作 X 的，**包括第 0 级**（up/{"2135} 下 \mathrm / \symup 的 ℵ 用 X；其余样式不受 up/ 影响）。
  -- 前缀按命令定（决定 ③，跟 native-style 同口径）：\mathrm / \symup → up/，\mathit / \symit → it/；
  -- \mathbf 的 bfup/ 由上面的 bf_upright_fam 查、\mathbfit 的 bfit/ 在 fix_bfit 里查，这里都不碰。
  -- 裸打的内容按本包实际给它的样子（决定 ① 第三条）：会被斜体化的字母 → it/，保持正体的字 / 符号 → up/。
  -- 只看带前缀项：不带前缀的码位 unicode-math 自己按 mathcode 分族（表外码位另有批 1 的入口）。
  if not is_text_route and not is_other_cmd and style_attr ~= STYLE_BF then
    local pfx
    if style_attr == STYLE_UP then pfx = "up"
    elseif style_attr == STYLE_IT_SYM then pfx = "it"
    elseif style_attr == nil and not styled then
      -- math-style 让它保持正体的字母按 up/（task-027：upright 下 range=up/{Greek,greek} 以前不生效）
      local cat = unicode_cat(mc.char)
      pfx = (cat and cat:sub(1, 1) == "L" and not bare_letter_upright(mc.char)) and "it" or "up"
    end
    if pfx then
      local tgt = prefixed_range_fam(mc.char, pfx, mc.fam)
      if tgt and tgt ~= mc.fam then
        dbg("U+%04X: prefixed range (%s) -> fam %d", mc.char, pfx, tgt)
        mc.fam = tgt
      end
    end
  end
  -- \mathrm（sym）的字被不带前缀的码位项覆盖、unicode-math 却没把它分进那个族时换过去（2026-11-20 Phase 4c 批 4，
  -- 探针 b3b 模式 24 / 27）：unicode-math 的 up 字母表把希腊变体 ϕ ϑ ϵ ϰ ϱ ϖ 固定指回公式主字体、不看 range，
  -- range="03D5 后裸打 / \mathit / \mathbf / \mathbfit 的 ϕ 都在 X，只有 \mathrm{ϕ} 留在公式字体（主字母 α 等
  -- unicode-math 自己会换）。"只写正体码位 = 五样都归 X"（批 3b 第二轮 ④），这里补上 \mathrm。比先后同上（cur_fam）。
  if style_attr == STYLE_UP and not is_text_route and not is_other_cmd then
    local tgt = styled_range_fam(mc.char, "up", mc.fam)
    if tgt and tgt ~= mc.fam then
      dbg("U+%04X \\mathrm: range fam %d covers this codepoint", mc.char, tgt)
      mc.fam = tgt
    end
  end
  -- `mathit=text` 下希腊字母的双码位处理（2026-07-23）：同一个希腊字母，查正文字体
  -- 要「普通码位」（U+03xx，正文字体的斜体希腊在斜体字重上），查数学字体要「专属斜体
  -- 码位」（U+1D6xx，数学字体的真斜体希腊在这个码位、字形本身就斜）。两个码位都留着，
  -- 让链上每个候选字体各查各的——规则："先看有没有专属码位、有就用（真斜体），没有才
  -- 退普通码位"。这里做两件事：① 把 mc.char 统一归一化成普通码位（三种打法——\alpha
  -- 宏 / 直接打专属码位 U+1D6FC / 直接打普通码位 U+03B1——从此同码位，且层0/正文姊妹
  -- 这条主线能查到，正文字体的斜体就是真斜体，没有"意图斜体结果正体"的风险）；② 记住
  -- 对应的专属斜体码位存进 it_greek_dedicated，供下面 is_it_text 分支里"数学字体姊妹"
  -- 那一步优先拿真斜体（LM Roman 这类正文字体缺小写希腊，alpha 掉到数学搭档 LM Math，
  -- 那边真斜体在专属码位 U+1D6FC 上，不是普通码位）。只对希腊字母做——数字没有斜体
  -- 码位、digamma/希伯来只有粗体码位、拉丁在层0必中不会走到姊妹这一级（见 conversationlog
  -- 的范围讨论）。只在 text 模式（STYLE_IT）做，sym/裸打模式完全不受影响。
  local it_greek_dedicated = nil
  if node.get_attribute(mc, M.style_attr_id) == STYLE_IT then
    if DOTLESS_IJ[mc.char] then
      mc.char = DOTLESS_IJ[mc.char]
    else
      local plain = GREEK_ITALIC_TO_UPRIGHT[mc.char]
      if plain then
        it_greek_dedicated = mc.char   -- 输入本来就是专属斜体码位（\alpha 宏 / 直接打专属码位）
        mc.char = plain                -- 归一化到普通码位
      elseif GREEK_UPRIGHT_TO_ITALIC[mc.char] then
        it_greek_dedicated = GREEK_UPRIGHT_TO_ITALIC[mc.char]  -- 输入是普通码位，记住对应专属码位
        -- mc.char 已经是普通码位，不改
      end
    end
  end
  local force_italic = false
  -- math-style 让裸打的这个字母保持正体时不强制斜体（task-027：upright 下裸打 ж / ϝ / range 交出去的 α 保持正体；\mathit 照斜）
  local keep_upright = style_attr == nil and bare_letter_upright(mc.char)
  if FORCE_ITALIC_LETTERS[mc.char] then
    force_italic = not styled and not keep_upright
  elseif not styled and not keep_upright and not IT_TO_BASE[mc.char]
      and is_plain_stylable_letter(mc.char)
      and not (is_cmsy_fam(mc.fam) and mc.char >= 0x41 and mc.char <= 0x5A) then
    -- A4 + B1（2026-11-15）：裸打 / \mathit(sym) 下非斜体码位的普通字母若字面本身不斜，踢出第 0 级走斜体链。
    -- 批 3b（2026-11-18，用户定）：字落在 **range 族的普通码位**上时同样踢——整条样式（range=it）与
    -- 只写码位（range={"0370-"03FF}）交给正文字体时，unicode-math 把字母映射到 X 的普通码位，不踢
    -- 就是 X 的正体。判据只看"落在 range 族、普通码位、字面不斜"：只对 range 族放开（range_class(r,"it")
    -- 跟斜体链换锚同一判据，有字母的 range 才算），公式主字体 family 0 的普通码位照旧不踢（有自己
    -- 码位的样子按码位归属）；数学斜体码位（IT_TO_BASE 命中）不在本条内——字面本身就是斜体。
    local r = M.range_anchors[mc.fam]
    if (not BASE_TO_IT[mc.char] and not GREEK_UPPER_ITALIC_TO_UPRIGHT[mc.char])
        or (r and range_class(r, "it")) then
      if not M.fam_face_info(mc.fam).italic then
        force_italic = true
      end
    end
  end
  -- \mathit 数字例外（2026-10-06，design-principles §2 方案 A）：Unicode 没有数学斜体数字码位，
  -- unicode-math 的斜体字母表也不含数字，sym 下 \mathit{1} 原生只能给公式字体的正体 1；
  -- \mathit 明确要斜体，所以数字踢出层 0、走跟 digamma 同一条斜体链（搭档真斜 → 公式字体
  -- 合成斜 → 搭档合成斜 → 第 2 级）。裸打数字没有这个标记，保持正体。不受
  -- native-upright-letters 影响（那个只管裸打）。
  if style_attr == STYLE_IT_SYM and mc.char >= 0x30 and mc.char <= 0x39 then
    force_italic = true
  end
  -- \mathit 不再在这里强制跳过层0——`mathit=sym` 现在是默认值（.sty 包加载时强制
  -- 覆盖 unicode-math 自己的 text 持久默认），`\mathit` 内容天然跟裸字符走同一套
  -- 层0检查，命中就用（可能是数学字体自己的官方数学斜体码位，比如 x/α 这类 Unicode
  -- 给了专属斜体变体的常见字母，这种情况下层0本来就应该成功，不需要绕过）。用户
  -- 显式 `\unimathsetup{mathit=text}` 之后，`\mathit` 内容改走经典 NFSS `\mathtextit`
  -- 路径（.sty 侧手动包一层，打 STYLE_IT attribute），层0对这部分内容检查的是
  -- M.mathit_text_fam（主字体斜体）这个族——原生检查，不拦截，失败了才凭 attribute
  -- 送进下面新建的 is_it_text 专属四级链（sym 模式下 \mathit 不会有这个 attribute，
  -- 天然不会走到这个分支，见 .sty 的 attribute 插桩改造）。
  -- \mathbf 强制跳过层0：unicode-math 原生把 \mathbf 表外字符路由到"主
  -- 字体的 Bold 字重"，主字体这次凑巧有这个字的 Bold 就会在层0直接成功——但风格上
  -- 应该忠于"首选字体/配对搭档"（跟 \mathrm 新链一致的设计意图），不该因为主字体
  -- 凑巧覆盖到就用主字体的 Bold。即使层0本来会成功也强制跳过，直接进下面新建的
  -- is_bf 专属链。`mc.fam == M.mathbf_text_fam` 时 styled（上面已算）恒为真，
  -- FORCE_ITALIC_LETTERS/大写希腊字母的 force_italic 分支因而恒不触发，这里天然跟
  -- force_italic 互斥，不需要额外判断。
  local is_mathbf_native = (not force_italic) and M.mathbf_text_fam and mc.fam == M.mathbf_text_fam
  -- \mathbf = 粗正，不看 bold-style=（2026-11-03 用户定"严格贴合语义"，design-principles §4）：sym 下
  -- bold-style=ISO / literal 时 unicode-math 给拉丁字母粗斜码位，换成同一字母的粗正码位（下面一段，希腊一起）。
  -- text 路线上游本来就是粗正，不用动。要斜用 \mathbfit；上游原样留给"一键回原生"（plan 条目 3）。
  -- 希腊同理（2026-11-03）：默认 bold-style=TeX 下小写希腊（ISO 下全部希腊）上游给粗斜码位；有对应的粗正码位
  -- 就换过去，算第 0 级真粗——以前一律换回普通码位走下面的 \mathbf 链，LM Math 自带的粗正 α 用不上，成了合成粗。
  -- 换的同时族也按"粗正"重挑（bf_upright_fam：range=bfup 的字体，否则 family 0），不沿用上游给粗斜码位分的族。
  -- 拉丁粗正码位各数学字体都有，照旧直接换；希腊那个族没有粗正码位时只换族，照旧交给下面 BOLD_STYLED_TO_BASE
  -- 换回普通码位走 \mathbf 链（链以新族为锚）。粗体 digamma（U+1D7CA / 1D7CB，本身就是粗正）字体有就留着。
  -- 只管 sym：text 路线上游给的本来就是粗正普通码位，也不能被拉到公式字体上。
  local bf_keep = false
  -- not is_text_route（2026-11-23 task-028）：mathbf=text 下经典字母表不改族的符号（\mathbf{\infty}，mathord）也带正文路线标记，
  -- 以前漏了这个条件，被 range=bfup/{"221E} 拉进 range 字体（README：正文路线不受 range 影响，同 \mathrm / \mathit 那几处）
  if style_attr == STYLE_BF and not is_mathbf_native and not is_text_route then
    local bfit_base = BFIT_TO_BASE[mc.char]
    if not bfit_base then
      -- range=bfit 给的是正文字体（如 LM Roman 粗斜字面）时，上游把粗斜字母表的字换成该字面里的普通码位
      local r = M.range_anchors[mc.fam]
      if r and r.classes.bfit and not r.classes.bf then bfit_base = mc.char end
    end
    local bold = bfit_base and BASE_TO_BOLD[bfit_base]
    if bold then
      local tgt = bf_upright_fam(bold)
      if mc.char <= 0x1D49B or fam_has(tgt, bold) then
        dbg("U+%04X \\mathbf: bold-italic codepoint corrected to bold upright U+%04X in fam %d", mc.char, bold, tgt)
        mc.char, mc.fam = bold, tgt
        bf_keep = true
      else
        dbg("U+%04X \\mathbf: fam %d has no bold upright U+%04X, chain anchored there", mc.char, tgt, bold)
        mc.fam = tgt
      end
    elseif (mc.char == 0x1D7CA or mc.char == 0x1D7CB) and fam_has(mc.fam, mc.char) then
      bf_keep = true
    else
      local tgt = styled_range_fam(mc.char, "bfup", mc.fam)
      if tgt and tgt ~= mc.fam then
        dbg("U+%04X \\mathbf: routed to range fam %d covering this codepoint", mc.char, tgt)
        mc.fam = tgt
      end
    end
  end
  -- \mathrm 强制跳过层0：跟上面 is_mathbf_native 同一类判断，之前一直
  -- 缺失——`is_rm` 虽然检查同一个 fam 条件，但只在层0**之后**才生效，层0本身不会
  -- 因为这个信号被否决。后果：裸打字符走 \mathrm 专属链（首选/搭档）反而比套一层
  -- `\mathrm{}` 更"安全"——`\mathrm{}` 包裹的表外字符如果凑巧被 unicode-math 转投
  -- 主字体、主字体又凑巧有这个字，就会在层0直接用主字体字形，绕开配对搭档，风格
  -- 不受控（跟 is_mathbf_native 要防的是同一类问题）。
  local is_mathrm_native = (not force_italic) and M.mathrm_text_fam and mc.fam == M.mathrm_text_fam
  -- 希腊字母码位纠错，按上下文分两条路，都在层0之前处理；**两条路的字母范围不同**
  -- （\mathrm/\mathbf 那条大小写都纠，裸打那条只对大写生效，理由见各条内部说明）：
  --   · \mathrm/\mathbf 内容（rm_signal 命中）：这个字符编号本身是 unicode-math 给错的
  --     （真 bug，不是风格选择），纠正后让层0正常查一次即可——\mathrm 专属链层1a
  --     "首选字体"查的字体，跟层0本来就查的是同一个（sym 都是数学字体本身或该字符的
  --     range 字体，text 都是正文路线字体），纠正完不需要专门"进入层1a"
  --     这套框架，层0直接成功即可（原实现是"层0失败→纠正→层1a重查"，绕了一圈查
  --     同一个字体两次）。\mathbf 同理复用这条纠错：unicode-math 对希腊小写字母的
  --     默认约定是"即使 \mathbf 也保持斜体样式码位"（语义上跟 \boldsymbol 一致），
  --     但这跟本包"\mathbf 就该是粗体正体，斜体交给以后的 \mathbfit"的设计前提矛盾
  --     ——之前 rm_signal 只认 mathrm_text_fam，\mathbf 内容的希腊码位从没被纠正过，
  --     一直卡在斜体样式码位上，纠正后交给下面已有的 \mathbf 四级链去合成粗体正体
  --     即可，不需要额外机制（is_mathbf_native 已经无条件强制跳过层0，纠错跟它不
  --     冲突）。
  --   · 真裸字符（未被任何样式命令接管，`styled` 为假）、且是**大写**：编号本身
  --     没错（`normal-style=ISO` 已经让它天然是斜体样式码位），但不该依赖"数学
  --     字体本身凑巧也有这个斜体样式码位"——跟 FORCE_ITALIC_LETTERS 同一套"字母
  --     就该斜体"统一基础设施：纠正回基础码位（姐妹字体走的是基础希腊码位 +
  --     itshape 选中，不是 Unicode 数学斜体专属码位），强制跳过层0，直接走默认
  --     斜体链（优先姐妹字体，跟数学字体本身共享设计基因、观感一致；就算姐妹
  --     字体缺字，链条也会自然降级到数学字体自己的假斜/原生兜底，不会真的丢
  --     字符）。**小写不适用这一条**：小写希腊字母的官方专属斜体码位本来就是
  --     真斜体设计、数学字体原生正确收录，层0直接信任放行即可，不需要强制跳过
  --     （2026-07-23 修正：早期实现让大小写共用同一个判断，误把小写也拉了进来，
  --     见上方表声明处的说明）。
  local rm_signal = (M.mathrm_text_fam and mc.fam == M.mathrm_text_fam)
    or (M.mathbf_text_fam and mc.fam == M.mathbf_text_fam)
    or style_attr == STYLE_UP   -- 含正文路线 \mathrm（已归成 STYLE_UP）
  if (rm_signal or style_attr == STYLE_BF) and DOTLESS_IJ[mc.char] then
    mc.char = DOTLESS_IJ[mc.char]
  end
  local greek_upright = GREEK_ITALIC_TO_UPRIGHT[mc.char]
  if greek_upright then
    if rm_signal then
      mc.char = greek_upright
    elseif GREEK_UPPER_ITALIC_TO_UPRIGHT[mc.char] and not styled then
      mc.char = greek_upright
      force_italic = true
    end
  end
  -- 数学粗体专属码位纠错：命中 BOLD_STYLED_TO_BASE 就换回原始码位 + 强制跳过层0
  -- （见上方表注释）。换码位不能不排除层0——数学字体如果凑巧有这个字符的非粗体
  -- 版本，层0会直接用非粗体字形"成功"渲染，字符对了但粗细错了，比缺字更隐蔽。
  local bold_base = not bf_keep and BOLD_STYLED_TO_BASE[mc.char]
  local force_bf = false
  if bold_base then
    mc.char = bold_base
    force_bf = true
  elseif style_attr == STYLE_BF and not is_mathbf_native and not fam_has(mc.fam, mc.char) and BOLD_TO_BASE[mc.char] then
    mc.char = BOLD_TO_BASE[mc.char]
    force_bf = true
  end
  -- \mathbf 的第 0 级只认粗体码位（2026-11-03，跟 sans 第 0 级对称）：公式字体里没有粗体码位的字母
  -- （ℵ、西里尔、Å 等，2026-11-15 批 5b A4/A5/C 改用 Unicode 类别判并含 ℏ）只有普通字重，
  -- 以前第 0 级直接放行，\mathbf{ℵ} / \mathbf{ℏ} 根本没加粗；现在当第 0 级缺字，走下面 \mathbf 链。
  -- 2026-11-10 Phase 4b 批 3b：range 按码位交出去的字体同理——字在 X 里、X 只有普通字重时当第 0 级缺字，
  -- 走以 X 为锚的 \mathbf 链（X 的搭档真粗 → X 自己合成粗）。X 本身是粗字面、或上游已经给到真粗体码位
  -- （bf_keep）时不踢：那种情况第 0 级就是对的。
  local bf_unbolded = false
  if style_attr == STYLE_BF and not force_bf
      and (mc.char == 0x210F or is_letter_or_digit(mc.char)) then
    if mc.fam == 0 then
      force_bf = true
      bf_unbolded = true
    elseif not bf_keep and range_class(M.range_anchors[mc.fam], "bf")
        and not M.fam_face_info(mc.fam).bold then
      force_bf = true
      bf_unbolded = true
    end
  end
  -- 层 0 的族（进来时 unicode-math 给的，之前只改过 mc.char、没动 mc.fam）。sym 下若它是记录过
  -- 的 range 字体族，层 1 改用那个字体自己的搭档（缺口 2，见 M.range_anchors）。
  local entry_fam = mc.fam
  if not force_italic and not is_mathbf_native and not force_bf and not is_mathrm_native and fam_has(mc.fam, mc.char) then return end     -- 层0：能渲染，放行
  if is_mathbf_native then
    dbg("U+%04X forced into mathbf primary/companion chain (\\mathbf routed to main font natively), bypassing fam %d",
        mc.char, mc.fam)
  elseif is_mathrm_native then
    dbg("U+%04X forced into mathrm primary/companion chain (\\mathrm routed to main font natively), bypassing fam %d",
        mc.char, mc.fam)
  elseif bf_unbolded then
    dbg("U+%04X forced into mathbf primary/companion chain (letter has no bold codepoint, fam %d only has regular weight)",
        mc.char, mc.fam)
  elseif force_bf then
    dbg("U+%04X forced into mathbf primary/companion chain (bold-styled codepoint, native math font lacks it), bypassing fam %d",
        mc.char, mc.fam)
  elseif force_italic then
    dbg("U+%04X forced into default italic chain (digamma/hebrew/uppercase-greek letter), bypassing native fam %d",
        mc.char, mc.fam)
  else
    dbg("fam %d lacks U+%04X", mc.fam, mc.char)
  end
  local is_rm = is_mathrm_native   -- 跟上面已经算好的判断保持完全一致，不重复计算
  local is_bf = is_mathbf_native or force_bf   -- force_bf: digamma 等粗体专属码位纠错后强制走 \mathbf 链
  local is_default = true    -- 裸字符/\mathit(sym) 自身失败后的默认路径，未被下面任何分支改判
  local via_attr = false
  local is_it_text = false  -- \mathit=text 模式专属：只有走经典 NFSS \mathtextit 路径的内容
                             -- 才会被打上 STYLE_IT（.sty 侧手动包一层，见 attribute 插桩改造），
                             -- sym 模式下 \mathit 不会带任何标记，天然不会命中这里
  if is_rm then
    is_default = false   -- \mathrm 走专属三级链（见下），不经过这里的 chain 机制
  elseif is_bf then
    is_default = false   -- \mathbf 走专属四级链（见下，primary/companion real/fake），同样
                          -- 不经过 chain 机制；M.fams_bold 由新链自己在第五级查（不变）
  else
    -- fam 没给信号：查 attribute（\mathbfit/\sym... 系列的唯一信号来源；STYLE_UP 是
    -- \mathrm 在 unicode-math 不认识该字符时的信号来源，见 .sty 的 g__um_switchto_up_tl
    -- 插桩——fam 信号覆盖不到的字符，靠这个 attribute 兜底识别"这是 \mathrm 内容"）。
    local style = style_attr   -- 已把 STYLE_BFUP 归成 STYLE_BF、STYLE_UP_TEXT 归成 STYLE_UP
    if style == STYLE_UP then
      is_rm = true; via_attr = true; is_default = false
    elseif style == STYLE_BF then
      is_bf = true; via_attr = true; is_default = false
    -- （STYLE_BFIT 不会到这里：fix() 开头已整个交给 fix_bfit，2026-10-06）
    elseif style == STYLE_IT then
      -- 不设 via_attr：is_it_text 有自己完整的四级链+注册链兜底（见下方 is_it_text
      -- 分支），不需要也不应该搭上文件末尾那个给 \mathrm/\mathbf/\mathbfit 准备的
      -- "直接查 family 0"通用兜底——那个兜底对没有专属斜体码位的字符（digamma/
      -- 希伯来字母这类）不安全，会悄悄退回正体、没有警告，是这次实测发现的一个
      -- 真实缺口，修法是把这里跟那个兜底断开，改成只对希腊字母这类"确实有专属
      -- 斜体码位"的字符单独处理（见下方 is_it_text 分支最前面那一步）。
      is_it_text = true; is_default = false
    end
    -- 无标记：留在默认路径（裸字符，或 sym 模式下的 \mathit——两者现在完全同等
    -- 待遇，本来就该走默认路径，不需要区分）。
  end

  -- 希腊字母码位纠错已经提前到函数最开头（层0之前）完成，这里不需要再做一次。

  -- \mathrm 专属三级链：首选字体（层0/1-a，unicode-math 认识的部分已在最上面的层0
  -- fam_has 检查里放行，这里只处理 unicode-math 不认识、走到这里的部分）→ 首选字体的
  -- 配对搭档（层1-b，双向查配对表）→ 现有注册正体链（层2，M.fams_upright，不变）。
  if is_rm then
    local ok
    if up_sym and not is_mathrm_native then
      local P = M.mathrm_profiles.math
      ok = rm_chain(mc, entry_fam, true, P.primary, P.companion)
    else
      ok = rm_chain(mc, entry_fam, M.active_mathrm_profile == "math", M.mathrm_primary_fam, M.mathrm_companion_fam)
    end
    if ok then return end
    -- 三级都失败，落到文件底部的通用符号兜底（fam_has(0, ...) 那步），不在此处重复。
  end
  -- \mathbf 专属四级链：首选字体真Bold → 配对搭档真Bold → 首选字体假Bold(FakeBold) →
  -- 配对搭档假Bold(FakeBold)，真的不分是谁的都优先于假的（不是"耗尽首选字体真假再试
  -- 搭档"）；再落到现有、不改动的注册粗体链（M.fams_bold）和 final-fallback（M.final_bold_fam）。
  if is_bf then
    local ok
    if bf_sym and not is_mathbf_native then
      local P = M.mathrm_profiles.math
      ok = bf_chain(mc, entry_fam, true, P.bf_primary_realbold, P.bf_companion_realbold,
                    P.bf_primary_fakebold, P.bf_companion_fakebold)
    else
      ok = bf_chain(mc, entry_fam, M.active_mathbf_profile == "math",
                    M.mathbf_primary_realbold_fam, M.mathbf_companion_realbold_fam,
                    M.mathbf_primary_fakebold_fam, M.mathbf_companion_fakebold_fam)
    end
    if ok then return end
    -- 四级+注册链+final-fallback 都失败，落到文件底部的通用符号兜底，不在此处重复。
  end
  -- \mathit=text 模式专属四级链（真的排在假的前面，跟上面 \mathbf 四级链同构，只是
  -- 目标换成斜体）：主字体真斜体（层0，已经在函数最上方原生检查过，这里失败了才
  -- 会走到）→ ①姐妹字体真斜体（resolve_mathit_sibling 反查主字体的官方数学搭档：
  -- LM Roman->LM Math、Cambria->Cambria Math，主字体无搭档如 Arial 才给表外档位后备（只补 Arial 自己有的字，见 backup_gate），
  -- 见 .sty 的 \pn@buildmathitsiblingrealitalic）→ ②主字体假斜切 → ③姐妹字体假斜切；
  -- 四级都失败落到跟 sym 模式共用的两轮注册链（M.default_realitalic/M.default_fakeslant，
  -- 语义上是同一份"用户注册的斜体后备字体"，不新建独立的注册链类别）+ 兜底槽位。
  -- 这里的数学搭档是主字体自己的官方配对方，跟本文 \setmathfont 设的公式字体是两回事
  -- （主字体=LM Roman、\setmathfont=Cambria Math 时，姐妹是 LM Math，不是 Cambria Math）。
  if is_it_text then
    -- B4（2026-11-15）：ℏ（U+210F）本身已斜，\mathit=text 走正文/搭档/兜底正体链，不再加合成斜
    if mc.char == 0x210F then
      local P = M.mathrm_profiles.text
      if rm_chain(mc, entry_fam, false, P.primary, P.companion) then return end
    elseif it_text_chain(mc, it_greek_dedicated) then
      return
    end
    -- 四级+注册链+final-fallback 都失败，落到文件底部的通用符号兜底，不在此处重复。
  end
  -- 层1：仅默认路径（裸字符/\mathit）才查，三步各自独立查询、不设前提（见文件头
  -- 注释）。这一整套"候选0 完全优先于候选1-N"的特判只属于 chain_mode == "default"
  -- （现状）；true-design/registry-chain 把候选0 并入统一池子/配对表，不再单独
  -- 特判，见下面第二个 is_default 分支的 chain_mode 三选一。
  -- \mathrm/\mathbf 已经各自命中主字体正体/粗体字重（见上方文件头注释），不需要走这步。
  -- 三步都是各自独立查询"某个具体字体族有没有这个字形"，互不设前提——不是"family 0
  -- 有这个字形才谈得上假斜"这种按字体整体判断，是逐字符判断每个候选各自能不能用
  -- （同一类教训见 \pn@buildmathbfbold 真Bold/假Bold 备胎，conversationlog 有记录）。
  -- 三步都失败，直接落进下面的两轮默认链（level 2）——**不在这里退回 family 0 本身
  -- 不假斜**：force_italic 触发的场景（digamma/希伯来字母/裸打大写希腊字母）family 0
  -- 原生就有这个字形（这正是当初要强制绕开它的原因），如果三步失败后退回 family 0
  -- 本身，会安静地把 force_italic 千辛万苦绕开的正体字形送回去，用户想要斜体却拿到
  -- 正体，没有任何警告——这是重构前的旧实现藏着的一个正确性问题，conversationlog
  -- 有讨论。
  if is_default then
    if keep_upright then
      -- math-style 让裸打的这个字母保持正体（task-027）：缺字按正体补，走 \mathrm（sym）同一条链
      local P = M.mathrm_profiles.math
      if rm_chain(mc, entry_fam, true, P.primary, P.companion) then return end
    elseif italic_chain(mc, entry_fam) then
      return
    end
  end
  -- （原 `elseif chain` 通用分支只服务旧 \mathbfit，2026-10-06 随 fix_bfit 删除）
  -- 【故意不做 family-0 退化兜底】（2026-07-24 删除，见 design-principles「不要莫名其妙
  -- 加兜底」）：曾经这里对 is_rm/is_bf/via_attr 做过 `fam_has(0, mc.char)` → 把字符原样
  -- 丢回数学字体 family 0（不管什么风格），图个"能看见、别出豆腐块"。但那等于用户要正/
  -- 粗/粗斜、却拿数学字体的原样字形（往往是错的样式）无声无警地顶上，跟 force_italic 一直
  -- 防的是同一类病——is_it_text 早就 opt-out 了。现在**所有命令一视同仁**：Level 0/1/2
  -- 全查完仍没有合适字形，就老实"缺字"，不再拿 family 0 蒙混。三级 fallback 就是全部。
  dbg("  !! no fallback family has U+%04X", mc.char)
end

-- ===== native-style（2026-11-05，Phase 4a 条目 3；计划 .dev/plans/implementing/phase4a-3-native-style.md）=====
-- 包选项 native-style 打开时 walk() 对每个字改调 fix_native，fix() 一行不走（默认模式不受影响）。规则（plan §1）：
--   · unicode-math 能出的字（它给的族里有它给的码位）一律放行，不纠正样式（第 0 级信上游）；
--   · 出不了的字照样补，样子按"unicode-math 假如认识它"：① 它换了样式码位、字体缺这个码位 → 补成该码位代表的
--     样式；② 它认识、没有样式码位（ϝ ℵ 等）或不认识的非字母 → 正体普通字重；③ 它不认识的字母（西里尔、切罗基……）
--     → 当拉丁字母：拉丁字母在这个命令里拿到什么样式（跟 normal-style= / bold-style= / sans-style= 走）就补什么；
--     别的文字的数字同理当拉丁数字。补到哪个字体仍是本包三级——直接调用上面抽出来的各条补字链。
--   · 正文路线（mathrm / mathit / mathbf / mathsf / mathtt = text，开关打开时上游默认就是 text）照默认模式的正文
--     补救链，只是第 0 级信上游（不再强制绕开正文字体）；\mathbf 例外，先查首选字体的真粗体（plan Q7，Cambria）。
M.native = false

-- 码位 -> {基础字符, 样式}：unicode-math 换过去的数学字母码位代表的样式（up 不进表 = 普通码位）。
-- 样式名 it / bfup / bfit / sfup / sfit / bfsfup / bfsfit / tt（等宽，2026-11-08 起，见下）。花体、尖角体、双线体等
-- 码位不进表：缺字时按原码位走正体链（这些样式合成不出来，只能找收了这个码位的字体，如 NewCM Math）。
local NATIVE_CP = {}
for it_cp, base in pairs(GREEK_ITALIC_TO_UPRIGHT) do
  NATIVE_CP[it_cp] = {base, "it"}
  NATIVE_CP[it_cp - 0x3A] = {base, "bfup"}
end
for base, cp in pairs(BASE_TO_IT) do NATIVE_CP[cp] = NATIVE_CP[cp] or {base, "it"} end
for base, cp in pairs(BASE_TO_BOLD) do NATIVE_CP[cp] = NATIVE_CP[cp] or {base, "bfup"} end
for cp, base in pairs(BFIT_TO_BASE) do NATIVE_CP[cp] = {base, "bfit"} end
local NATIVE_SANS_NAME = {up = "sfup", it = "sfit", bfup = "bfsfup", bfit = "bfsfit"}
local NATIVE_SANS = {sfup = "up", sfit = "it", bfsfup = "bfup", bfsfit = "bfit"}
for st, name in pairs(NATIVE_SANS_NAME) do
  for base, cp in pairs(SANS_CP[st]) do NATIVE_CP[cp] = {base, name} end
end
-- 等宽码位（2026-11-08，条目 2b）：缺字时按等宽正体走等宽链（Fira Math 没有等宽数字）；\symtt 里上游不认识的字母
-- 按"拉丁字母在 \symtt 里拿到等宽"也补等宽（native_latin.tt 读出来就是 "tt"）
for cp, base in pairs(TT_TO_BASE) do NATIVE_CP[cp] = {base, "tt"} end

-- "拉丁字母在各命令里拿到什么样式"：.sty 在 \begin{document} 逐个执行 unicode-math 的样式切换后调用，
-- 读 a / A / 1 的 mathcode 码位（normal = 裸打，不切换）。M.native_latin[切换名] = {lower, upper, digit}。
M.native_latin = {}
function M.native_note_latin(name)
  local function at(c)
    local m = tex.getmathcode(c)
    local cp = type(m) == "table" and m[3] or c
    local t = NATIVE_CP[cp]
    return t and t[2] or "up"
  end
  M.native_latin[name] = {lower = at(0x61), upper = at(0x41), digit = at(0x31)}
  dbg("native-style: Latin in '%s' -> lower %s, upper %s, digit %s", name,
      M.native_latin[name].lower, M.native_latin[name].upper, M.native_latin[name].digit)
end

-- unicode-math 不认识的字母：全局 mathcode 还是 LaTeX 给字母的默认值（变量类、族 1 = cmmi10）——unicode-math
-- 认识的字都被它改到自己的族（实测 .dev/tests/native-style/mathcode.tex，2026-11-05）。不认识的非字母（𝄞、٣）
-- 是普通类、族 0，不算。range= 字体接管的字也已不在族 1。pre_mlist 回调时样式切换的组已经结束，读到的是全局值。
local function um_unknown_letter(cp)
  local m = tex.getmathcode(cp)
  return type(m) == "table" and m[1] == 7 and m[2] == 1
end
-- unicode_cat / is_upper / is_other_digit 已上移至文件前部共用（2026-11-15 Phase 4b 批 5b C）。

-- 按样式调用补字链（sym 路线：以公式字体那一套为锚，字来自 range 字体时各链自己换锚）。返回 true = 已补上。
local function native_dispatch(mc, style, base, entry_fam)
  local P = M.mathrm_profiles.math
  local s = NATIVE_SANS[style]
  if s then
    return sans_rescue(mc, s, "sym", base, SANS_CP[s][base])
  elseif style == "tt" then
    return mono_rescue(mc, "sym", base)
  elseif style == "bfit" then
    local info = M.fam_face_info(entry_fam)
    if info.bold and info.italic and fam_has(entry_fam, base) then
      mc.fam, mc.char = entry_fam, base; return true
    end
    return bfit_sym_chain(mc, base, entry_fam)   -- 含第 2 级（2026-11-09 起并进步骤表）
  end
  mc.char = base
  if style == "it" then
    if M.fam_face_info(entry_fam).italic and fam_has(entry_fam, base) then
      mc.fam = entry_fam; return true
    end
    return italic_chain(mc, entry_fam)
  elseif style == "bfup" then
    if M.fam_face_info(entry_fam).bold and fam_has(entry_fam, base) then
      mc.fam = entry_fam; return true
    end
    return bf_chain(mc, entry_fam, true, P.bf_primary_realbold, P.bf_companion_realbold,
                    P.bf_primary_fakebold, P.bf_companion_fakebold)
  end
  return rm_chain(mc, entry_fam, true, P.primary, P.companion)
end

-- 样式标记 -> unicode-math 样式切换名（native_latin 的键）；没有标记 = 裸打 normal（\mathscr 等不打标记的
-- 字母表命令里字母表不收的字也在这里，上游等同裸打，plan Q1 细节二）
local NATIVE_PROBE = {
  [STYLE_UP] = "up", [STYLE_IT_SYM] = "it", [STYLE_BF] = "bf", [STYLE_BFIT] = "bfit",
  [STYLE_SFUP] = "sfup", [STYLE_SFIT] = "sfit", [STYLE_BFSFUP] = "bfsfup", [STYLE_BFSFIT] = "bfsfit",
  [STYLE_SF] = "sf", [STYLE_BFSF] = "bfsf", [STYLE_BFUP] = "bfup", [STYLE_UP_TEXT] = "up",
  [STYLE_TT] = "tt", [STYLE_BF_TEXT] = "bf",
  [STYLE_BFIT_SYM] = "bfit", [STYLE_SFIT_SYM] = "sfit", [STYLE_BFSF_SYM] = "bfsf",
  [STYLE_BFSFUP_SYM] = "bfsfup", [STYLE_BFSFIT_SYM] = "bfsfit", [STYLE_SFUP_SYM] = "sfup",
}

-- 显式样式命令里的**非字母**按命令定 range 前缀（2026-11-16 Phase 4c 批 2a 第二轮决定 ③）：
-- \mathit / \symit 配 it/、\mathrm / \symup 配 up/、\mathbf 配 bfup/、\mathbfit 配 bfit/；默认模式与
-- native-style 同口径（样子仍照 native 规矩：非字母没有样式码位，native 补成正体 = up 那条链）。
-- 字母仍按 native 样式（native_latin / 样式码位）匹配，不在这里。
local NATIVE_CMD_PFX = {
  [STYLE_UP] = "up", [STYLE_IT_SYM] = "it", [STYLE_BF] = "bfup", [STYLE_BFUP] = "bfup",
  [STYLE_BFIT] = "bfit", [STYLE_BFIT_SYM] = "bfit",
}

-- sym 路线第 0 级缺字（或表外 range 换锚）：按 plan §1 三种情形定样式，再交给对应的补字链
local function native_sym_style(ch, attr)
  local L = M.native_latin[NATIVE_PROBE[attr] or "normal"] or M.native_latin.normal
  local t = NATIVE_CP[ch]
  if t then return t[1], t[2], "styled codepoint" end
  if um_unknown_letter(ch) then
    return ch, L and (is_upper(ch) and L.upper or L.lower) or "it", "letter unknown to unicode-math, styled as Latin"
  end
  if ch > 0x7F and is_other_digit(ch) then
    return ch, L and L.digit or "up", "non-Latin digit, styled as Latin digit"
  end
  return ch, "up", "no style codepoint / not a letter"
end
local function native_sym_missing(mc, attr, entry_fam)
  local ch = mc.char
  entry_fam = entry_fam or mc.fam
  local base, style, why = native_sym_style(ch, attr)
  dbg("U+%04X native-style: fam %d -> %s (%s)", ch, entry_fam, style, why)
  if native_dispatch(mc, style, base, entry_fam) then return end
  dbg("  !! native-style: no fallback family has U+%04X", base)
end

local function fix_native(mc)
  local attr = node.get_attribute(mc, M.style_attr_id)
  local ch, fam = mc.char, mc.fam
  -- \mathit 正文路线：照默认模式（双码位、第 0 级信正文斜体、正文斜体补救链；plan B3 保留）
  if attr == STYLE_IT then return fix(mc) end
  -- 本包补的 mathbfit= 开关设成 text：照默认模式（plan E4，开关本身保留）；STYLE_BFIT_SYM 永远走 sym
  if attr == STYLE_BFIT and M.active_mathbfit_mode == "text" then return fix_bfit(mc, false) end
  if is_sans_attr(attr) then
    local style, route = sans_style_of(attr)
    -- \mathsfup 在上游永远是 \symsfup（mathsf= 只管 \mathsf），默认模式让它跟 mathsf= 是本包的扩展，这里不跟
    if attr == STYLE_SFUP then route = "sym" end
    -- 本包补的 mathsfit= / mathbfsf= / mathbfsfit= 设成 text：照默认模式（plan F4，开关本身保留）
    if route == "text" and attr ~= STYLE_SF_TEXT then return fix(mc) end
    if route == "text" then
      if fam_has(fam, ch) then return end
      local base = SANS_TO_BASE[ch] or GREEK_ITALIC_TO_UPRIGHT[ch] or DOTLESS_IJ[ch] or ch
      if is_sans_target(base) or um_unknown_letter(base) then
        -- 字母 / 数字走 sans 正文补救链（衬线、sans 两链不互借：补不上就缺字）
        if not sans_rescue(mc, style, "text", base, SANS_CP[style][base]) then
          dbg("  !! native-style: sans text route found no font for U+%04X", base)
        end
      elseif not native_dispatch(mc, "up", ch, fam) then
        dbg("  !! native-style: no fallback family has U+%04X", ch)
      end
      return
    end
    -- sym 路线：跟下面裸打 / \symxx 一样处理
  end
  -- 正文路线 \mathrm / \mathbf / \mathtt：字被上游的经典字母表分到正文路线族
  local P = M.mathrm_profiles.text
  if M.mathrm_text_fam and fam == M.mathrm_text_fam then
    if fam_has(fam, ch) then return end           -- plan C2：不再强制绕开正文字体
    mc.char = GREEK_ITALIC_TO_UPRIGHT[ch] or DOTLESS_IJ[ch] or ch
    if not rm_chain(mc, fam, false, P.primary, P.companion) then
      dbg("  !! native-style: no fallback family has U+%04X (mathrm text)", mc.char)
    end
    return
  end
  if M.mathbf_text_fam and fam == M.mathbf_text_fam then
    -- plan Q7：第 0 级看首选字体（正文字体）的真粗体——Cambria 当正文时上游按家族找不到 Cambria Bold、族里装的是
    -- 普通字重。本包找到了真粗体文件就只认它（真粗体没有这个字就走 \mathbf 链，不退回上游那个找错的族，否则
    -- Cambria 的 ℵ 会印成普通字重）；找不到才信上游的族。正常字体两者是同一个文件，结果不变。
    local real = P.bf_primary_realbold
    if real then
      if fam_has(real, ch) then mc.fam = real; return end
    elseif fam_has(fam, ch) then
      return
    end
    mc.char = BOLD_STYLED_TO_BASE[ch] or GREEK_ITALIC_TO_UPRIGHT[ch] or DOTLESS_IJ[ch] or ch
    if not bf_chain(mc, fam, false, real, P.bf_companion_realbold, P.bf_primary_fakebold, P.bf_companion_fakebold) then
      dbg("  !! native-style: no fallback family has U+%04X (mathbf text)", mc.char)
    end
    return
  end
  if M.mathtt_text_fam and fam == M.mathtt_text_fam then
    -- 上游默认 mathtt=text（正文等宽字体 Y）：第 0 级信 Y；缺的字母 / 数字走等宽链（2026-11-08 条目 2b，以前按正文路线
    -- 补衬线正体），别的字符照旧按正文路线补正体（plan Q1 细节二的 \mathtt 一条）
    -- \mathtt{\alpha} 进来是数学斜体码位 U+1D6FC：同默认模式 fix_mono，先还原成 α 再查 Y、再走等宽链
    -- （2026-11-22 task-025 冷审第七轮；以前落进 rm_chain，印成公式字体的衬线斜体 α）
    local base = GREEK_ITALIC_TO_UPRIGHT[ch] or DOTLESS_IJ[ch] or ch
    if base ~= ch then
      if fam_has(fam, base) then mc.char = base; return end
    elseif fam_has(fam, ch) then
      return
    end
    if is_sans_target(base) or um_unknown_letter(base) then
      if not mono_rescue(mc, "text", base) then
        dbg("  !! native-style: mono text route found no font for U+%04X", base)
      end
    elseif not rm_chain(mc, fam, false, P.primary, P.companion) then
      dbg("  !! native-style: no fallback family has U+%04X (mathtt text)", ch)
    end
    return
  end
  -- 被 range 覆盖的表外码位（2026-11-16 Phase 4c 批 1/2a）：
  -- 只管衬线 sym 路线；按 native_latin 样式匹配不带前缀与衬线单样式前缀，换进 range 族后走回退链。
  -- 第二轮（决定 ③）：显式样式命令里的**非字母**改按命令定前缀（\mathit / \symit → it/、\mathbf → bfup/、
  -- \mathbfit → bfit/），默认模式与 native 同口径；字母与裸打仍按 native 样式（样子照 native 规矩）。
  if not is_sans_attr(attr) and attr ~= STYLE_TT and attr ~= STYLE_UP_TEXT and attr ~= STYLE_BF_TEXT
      and (attr ~= nil or fam <= 1 or not fam_has(fam, ch)) then
    local base, nstyle = native_sym_style(ch, attr)
    local pfx = NATIVE_CMD_PFX[attr]
    if not pfx or is_letter_or_digit(base) then pfx = nstyle end
    local tgt = out_of_table_range_fam(ch, pfx, fam)
    if not tgt and not is_letter_or_digit(base) then
      -- 带前缀的表内非字母码位（决定 ①/③）：按命令前缀（显式样式命令）或 up/（裸打）匹配；字母仍信上游。
      tgt = prefixed_range_fam(ch, pfx, fam)
    end
    if tgt then
      mc.fam = tgt
      -- 非字母的样子照 native 规矩（正体）：X 的基准字面有这个字就直接用它，不再进正体回退链——
      -- 否则 rm_chain 会按 family 0 找回公式字体，range 前缀等于没写（第二轮决定 ③，与默认模式一致）。
      if not is_letter_or_digit(base) and fam_has(tgt, ch) then return end
      return native_sym_missing(mc, attr, tgt)
    end
  end
  if fam_has(fam, ch) then return end             -- 第 0 级：信上游
  native_sym_missing(mc, attr)
end

-- RADICAL 独有 degree 字段（\sqrt[n]{...} 的根指数 n，实测字段名，见 B4 测试踩坑）：
-- node.fields("radical") = id,subtype,attr,nucleus,sub,sup,left,degree,width,options。
-- nucleus/sub/sup 三字段通用于 NOAD/ACCENT/RADICAL，degree 只有 RADICAL 有——用同一循环
-- 顺手带上，对 NOAD/ACCENT 该字段本就是 nil，被下面的 `if v then` 挡住，无副作用。
local NUCLEUS_FIELDS = { "nucleus", "sub", "sup", "degree" }

local function walk(head)
  if M.__probing then return head end
  for n in node.traverse(head) do
    local id = n.id
    if id == NOAD or id == ACCENT or id == RADICAL then
      for _, fld in ipairs(NUCLEUS_FIELDS) do
        local v = n[fld]
        if v then
          if v.id == MATH_CHAR then
            if M.native then fix_native(v) else fix(v) end
          elseif v.head then                       -- sub_mlist 递归
            walk(v.head)
          end
        end
      end
    elseif id == FRACTION then
      for _, fld in ipairs { "num", "denom" } do
        local v = n[fld]
        if v and v.head then walk(v.head) end
      end
    elseif id == CHOICE then
      -- \mathchoice 的四个分支（LuaTeX 字段直接是子列表的头节点）在这一步还没选定，四个都处理
      for _, fld in ipairs { "display", "text", "script", "scriptscript" } do
        local v = n[fld]
        if v then walk(v) end
      end
    end
  end
  return head
end

-- 以下登记函数都按 M.reg_sides 分发：衬线链 = 下面这些老字段，sans 链 = M.sans 里同名字段
-- （2026-11-02，Phase 4a 条目 2-1）。.sty 只在 \registerfont 建族前后调 M.set_reg_sides。
-- sides = 逗号列表，元素 serif / sans / mono（2026-11-08 条目 2b 加等宽链）；both = serif,sans，all = 三条都要。
local function parse_sides(sides)
  local t = {}
  for s in tostring(sides or ""):gmatch("[^,%s]+") do
    if s == "both" then t.serif, t.sans = true, true
    elseif s == "all" then t.serif, t.sans, t.mono = true, true, true
    else t[s] = true end
  end
  return t
end
function M.set_reg_sides(sides)
  M.reg_sides = parse_sides(sides)
  M.step_cache = {}   -- 注册字体变了（正文里 \registerfont），排好的步骤表作废
  dbg("registration side(s): %s", sides)
end
-- 等宽链只要正体（2026-11-08 条目 2b）：跟衬线 / sans 合写时借 \pn@addnf 建好的正体族（register_family_upright /
-- set_final_upright_fam 里顺带登记）；只进等宽链时 .sty 只建一个正体族，走下面两个。
function M.register_mono(fam)
  M.mono.upright[#M.mono.upright + 1] = fam
  dbg("mono chain: registered fam %d", fam)
end
function M.set_final_mono(fam)
  M.mono.final.upright = fam
  dbg("mono final fallback -> fam %d", fam)
end

function M.register_default_realitalic(fam)
  if M.reg_sides.serif then M.default_realitalic[#M.default_realitalic + 1] = fam end
  if M.reg_sides.sans then M.sans.realitalic[#M.sans.realitalic + 1] = fam end
end

function M.register_default_fakeslant(fam)
  if M.reg_sides.serif then M.default_fakeslant[#M.default_fakeslant + 1] = fam end
  if M.reg_sides.sans then M.sans.fakeslant[#M.sans.fakeslant + 1] = fam end
end

-- registry-chain 用：realitalic_fam 传字面 false（无真斜体，见 .sty 侧 \ifpn@fs@hasrealit
-- 判据）时规范化成 nil，跟 fakeslant 字段统一用 "有值/nil" 判断，不需要额外区分 false/nil。
function M.register_default_paired(realitalic_fam, fakeslant_fam)
  local rec = { realitalic = realitalic_fam or nil, fakeslant = fakeslant_fam }
  if M.reg_sides.serif then M.default_paired[#M.default_paired + 1] = rec end
  if M.reg_sides.sans then M.sans.paired[#M.sans.paired + 1] = rec end
end

function M.set_chain_mode(mode)
  M.chain_mode = mode
  dbg("chain mode set to: %s", mode)
end

function M.register_family_upright(fam)
  if M.reg_sides.serif then M.fams_upright[#M.fams_upright + 1] = fam end
  if M.reg_sides.sans then M.sans.upright[#M.sans.upright + 1] = fam end
  if M.reg_sides.mono then M.register_mono(fam) end
end

function M.register_family_bold(fam)
  if M.reg_sides.serif then M.fams_bold[#M.fams_bold + 1] = fam end
  if M.reg_sides.sans then M.sans.bold[#M.sans.bold + 1] = fam end
end

-- \registerfont[final-fallback]{...} 专用 setter：写入即替换（不追加），旧族号
-- 变成孤儿但无害（LuaTeX 没有释放族号的机制，见 .sty 侧 \pn@registerfinalfallback
-- 的设计说明）。每边一个槽（衬线 = 老字段，sans = M.sans.final）。
local function set_final(field, sans_field, fam)
  if M.reg_sides.serif then M[field] = fam end
  if M.reg_sides.sans then M.sans.final[sans_field] = fam end
end
function M.set_final_realitalic_fam(fam) set_final("final_realitalic_fam", "realitalic", fam) end
function M.set_final_fakeslant_fam(fam)  set_final("final_fakeslant_fam", "fakeslant", fam) end
function M.set_final_upright_fam(fam)
  set_final("final_upright_fam", "upright", fam)
  if M.reg_sides.mono then M.set_final_mono(fam) end
end
function M.set_final_bold_fam(fam)       set_final("final_bold_fam", "bold", fam) end

-- 清空最终兜底：side = 逗号列表（serif / sans / mono，both = serif,sans，all = 三条；不给 = both，兼容旧调用）。
-- .sty 不写键的 None 传 all（2026-11-08 条目 2b："不要任何兜底"）。
function M.clear_final_fallback(side)
  side = side or "both"
  local s = parse_sides(side)
  if s.serif then
    M.final_realitalic_fam = nil
    M.final_fakeslant_fam = nil
    M.final_upright_fam = nil
    M.final_bold_fam = nil
    M.final_bfit = nil      -- \mathbfit 第 2 级的 final-fallback 记录（见 register_bfit_font）
  end
  if s.sans then M.sans.final = {} end
  if s.mono then M.mono.final = {} end
  M.step_cache = {}
  dbg("final fallback cleared: %s", side)
end
-- \registerfont 的边是不是只有等宽（.sty 走"只建一个正体族"那条路）。输出 1 / 0。
function M.sides_mono_only(sides)
  local s = parse_sides(sides)
  tex.sprint((s.mono and not s.serif and not s.sans) and "1" or "0")
end
-- 这次碰没碰衬线那边（2026-11-21 task-021）：NewCM Math 第二档只属衬线链，只清 / 换 sans、等宽兜底时要留着
function M.sides_has_serif(sides)
  tex.sprint(parse_sides(sides).serif and "1" or "0")
end

-- ===== \registerfont 不写键时判断字体是哪一边（2026-11-02，design-principles §6"判断顺序"）=====
-- 依次：双向表 → 单等宽表 → 字体自报等宽（2026-11-08 条目 2b 加，见 classify_current）→ 命名规律（Noto / Source Han）
-- → 单衬线表 / 单 sans 表 → 字体自报（OS/2）→ 判断不出（.sty 报错请用户写 [serif] / [sans] / [mono]）。名字比较忽略大小写、空格、连字符（NewCM 字体里自报的是
-- "NewComputerModern"，用户写 "New Computer Modern"）。按字体自己的家族名和用户写的名字各查一次。
local function norm(s) return s and (s:lower():gsub("[%s%-_]", "")) or nil end

-- 双向表：serif / sans 是**加载用的名字**；umbrella = 家族总称；opts = 该成员被注册时默认带的键
-- （用户自己写的键排在后面、会覆盖）——NewCM / NewCM Sans 按名字加载斜体会落 8 pt，钉 10 pt。
M.side_pairs = {
  {serif = "Latin Modern Roman", sans = "Latin Modern Sans", umbrella = "Latin Modern"},
  {serif = "New Computer Modern", sans = "New Computer Modern Sans",
   opts = {serif = "italicfont=NewCM10-BookItalic", sans = "italicfont=NewCMSans10-BookOblique"}},
  {serif = "DejaVu Serif", sans = "DejaVu Sans", umbrella = "DejaVu"},
  {serif = "Libertinus Serif", sans = "Libertinus Sans", umbrella = "Libertinus"},
  {serif = "Aptos Serif", sans = "Aptos"},
  {serif = "Liberation Serif", sans = "Liberation Sans", umbrella = "Liberation"},
  {serif = "PT Serif", sans = "PT Sans", umbrella = "PT"},
  {serif = "Source Serif 4", sans = "Source Sans 3"},
  {serif = "IBM Plex Serif", sans = "IBM Plex Sans", umbrella = "IBM Plex"},
  {serif = "FreeSerif", sans = "FreeSans"},
  {serif = "CMU Serif", sans = "CMU Sans Serif", umbrella = "CMU"},
  {serif = "Lucida Bright", sans = "Lucida Sans"},
  {serif = "BIZ UDMincho", sans = "BIZ UDGothic"},
}
-- 命名规律：同一个项目、同一套命名，"X Serif Y" ↔ "X Sans Y"（搭档装没装另查）
local SIDE_PATTERNS = {"Noto", "Source Han"}
M.single_serif = {"STIX Two Text", "STIX", "XITS", "TeX Gyre Termes", "TeX Gyre Bonum", "TeX Gyre Pagella",
  "TeX Gyre Schola", "Latin Modern Roman Caps", "Latin Modern Roman Demi", "Latin Modern Roman Slanted",
  "Latin Modern Roman Unslanted", "Latin Modern Roman Dunhill"}
M.single_sans = {"TeX Gyre Heros", "TeX Gyre Heros Cn", "TeX Gyre Adventor", "Latin Modern Sans Demi Cond",
  "Latin Modern Sans Quotation", "Segoe UI Variable", "Century Gothic"}

-- 单等宽表（2026-11-08 条目 2b）：没标固定宽度、PANOSE 也没写等宽的等宽字体（实测 .dev/tests/mathtt-companion/scan.py）。
-- 跟衬线 / sans 一样"先查我们的表、再信字体自报"。
M.single_mono = {"New Computer Modern Mono", "Libertinus Mono"}

-- stage 1 = 双向表 + 单等宽表；stage 2 = 命名规律 + 单衬线 / 单 sans 表。两段中间夹字体自报等宽（见 classify_current）。
local function lookup_pair(name, stage)
  local n = norm(name)
  if not n then return nil end
  if stage == 1 then
    for _, p in ipairs(M.side_pairs) do
      if norm(p.serif) == n then return "serif", p.sans, p end
      if norm(p.sans) == n then return "sans", p.serif, p end
    end
    for _, s in ipairs(M.single_mono) do if norm(s) == n then return "mono" end end
    return nil
  end
  for _, prefix in ipairs(SIDE_PATTERNS) do
    local rest = name:match("^" .. prefix .. " Serif(.*)$")
    if rest then return "serif", prefix .. " Sans" .. rest end
    rest = name:match("^" .. prefix .. " Sans(.*)$")
    if rest then return "sans", prefix .. " Serif" .. rest end
  end
  for _, s in ipairs(M.single_serif) do if norm(s) == n then return "serif" end end
  for _, s in ipairs(M.single_sans) do if norm(s) == n then return "sans" end end
  return nil
end

-- 打开字体文件、读表目录（.ttc 按子字体序号）：返回 fh 和 {表名 = 偏移}；读不到返回 nil。调用方关 fh。
-- （2026-11-08 从 os2_side 抽出，等宽自报也要读 post 表）
local function open_sfnt(path, sub)
  local fh = path and io.open(path, "rb")
  if not fh then return nil end
  local ok, dir = pcall(function()
    local base = 0
    if fh:read(4) == "ttcf" then
      fh:seek("set", 8)
      local num = string.unpack(">I4", fh:read(4))
      sub = sub or 0
      if sub >= num then return nil end
      fh:seek("set", 12 + 4 * sub)
      base = string.unpack(">I4", fh:read(4))
    end
    fh:seek("set", base + 4)
    local ntab = string.unpack(">I2", fh:read(2))
    local t = {}
    for i = 0, ntab - 1 do
      fh:seek("set", base + 12 + 16 * i)
      local tag, _, o = string.unpack(">c4I4I4", fh:read(16))
      t[tag] = o
    end
    return t
  end)
  if not ok or not dir then fh:close() return nil end
  return fh, dir
end
-- 字体文件 OS/2 表的自报分类（sFamilyClass 高字节：1-7 衬线、8 sans；PANOSE：bFamilyType = 2 时
-- bSerifStyle 2-10 衬线、11-15 sans）。两项都填了却矛盾（实测 Century Gothic）→ 当没填。luaotfload
-- 的字体数据里没有这两项（只有 panoseweight / panosewidth），所以自己读文件；.ttc 按子字体序号取。
-- 实测见 .dev/tests/mathsf-impl/o1-os2.tex。读不到任何一步都返回 nil（= 没填）。
local function os2_side(path, sub)
  local fh, dir = open_sfnt(path, sub)
  if not fh then return nil end
  local ok, side = pcall(function()
    local off = dir["OS/2"]
    if not off then return nil end
    fh:seek("set", off + 30)
    local cls = string.unpack(">i2", fh:read(2))
    local pfam, pserif = string.unpack(">BB", fh:read(2))
    local hi = (cls >> 8) & 0xFF
    local by_class = (hi >= 1 and hi <= 7) and "serif" or (hi == 8 and "sans") or nil
    local by_panose = nil
    if pfam == 2 then
      if pserif >= 2 and pserif <= 10 then by_panose = "serif"
      elseif pserif >= 11 and pserif <= 15 then by_panose = "sans" end
    end
    if by_class and by_panose and by_class ~= by_panose then return nil end
    return by_class or by_panose
  end)
  fh:close()
  return ok and side or nil
end
-- 字体自报等宽（2026-11-08 条目 2b）：post 表固定宽度标记非 0，或 PANOSE 比例 = 9（等宽；家族类别 2 拉丁文字体，
-- 或 0"任意"——LM Mono、Cursor、NewCM Mono 都是 0 类配 9，非等宽字体实测 0 类配 0）。实测 .dev/tests/mathtt-companion/scan.py：
-- 按字宽量不可靠（宋体半角 + 全角像等宽），不量。
local function mono_selfreport(path, sub)
  local fh, dir = open_sfnt(path, sub)
  if not fh then return false end
  local ok, res = pcall(function()
    if dir.post then
      fh:seek("set", dir.post + 12)
      if string.unpack(">I4", fh:read(4)) ~= 0 then return true end
    end
    if dir["OS/2"] then
      fh:seek("set", dir["OS/2"] + 32)
      local ftype, _, _, prop = string.unpack(">BBBB", fh:read(4))
      if (ftype == 2 or ftype == 0) and prop == 9 then return true end
    end
    return false
  end)
  fh:close()
  return ok and res or false
end

-- .sty 在一个临时组里选中刚 \newfontfamily 的探针字体后调用：判断边、找搭档。结果存 M.cls，
-- 用 M.cls_field(key) 取（side = serif / sans / mono / 空串；cp = 搭档加载名；famname = 字体自报家族名）。
-- 判断顺序（2026-11-08 加等宽）：双向表 → 单等宽表 → 字体自报等宽 → 命名规律 → 单衬线 / 单 sans 表 → 自报衬线 / sans。
-- 自报等宽排在命名规律前面，否则 Noto Sans Mono 会被"Noto Sans …"判成 sans。等宽不找搭档。
M.cls = {}
function M.classify_current(rawname)
  local f = font.getfont(font.current())
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata or {}
  local famname = md.familyname
  local spec = f and f.specification or {}
  local sub = spec.sub
  local path, subidx = f and (f.filename or spec.filename), type(sub) == "number" and sub > 0 and sub - 1 or nil
  local side, cp, how
  if famname then side, cp = lookup_pair(famname, 1) end
  if not side and rawname then side, cp = lookup_pair(rawname, 1) end
  if side then
    how = "table"
  elseif mono_selfreport(path, subidx) then
    side, how = "mono", "font's own fixed-pitch / PANOSE flag"
  else
    if famname then side, cp = lookup_pair(famname, 2) end
    if not side and rawname then side, cp = lookup_pair(rawname, 2) end
  end
  if side then
    how = how or "table / naming rule"
  else
    side = os2_side(path, subidx)
    how = side and "font's own OS/2 classification" or "unknown"
  end
  M.cls = {side = side or "", cp = cp or "", famname = famname or "",
           other = side == "serif" and "sans" or "serif"}
  dbg("registerfont classify '%s' (family '%s'): side=%s counterpart=%s via %s",
      tostring(rawname), tostring(famname), tostring(side), tostring(cp), how)
end
function M.cls_field(key) tex.sprint(-2, M.cls[key] or "") end

-- 家族总称（双向表里的 umbrella）：\registerfont{DejaVu} = 两个成员。查不到 → 空串。
function M.umbrella_member(rawname, side)
  local n = norm(rawname)
  for _, p in ipairs(M.side_pairs) do
    if p.umbrella and norm(p.umbrella) == n then tex.sprint(-2, p[side]) return end
  end
end
-- 双向表成员被注册时默认带的键（如 NewCM 的 italicfont=）；不是成员 → 空串。
function M.member_opts(name)
  local n = norm(name)
  for _, p in ipairs(M.side_pairs) do
    for _, side in ipairs({"serif", "sans"}) do
      if norm(p[side]) == n and p.opts and p.opts[side] then tex.sprint(-2, p.opts[side]) return end
    end
  end
end
-- 报错时列出名字相近的表成员（"你是不是想写 …"）：跟某成员有包含关系，或开头至少 5 个字符相同
-- （忽略大小写 / 空格，"DejaVuu Serif" → DejaVu Serif、DejaVu Sans）
function M.near_names(rawname)
  local n, out = norm(rawname), {}
  local function common_prefix(a, b)
    local k = 0
    while k < #a and k < #b and a:byte(k + 1) == b:byte(k + 1) do k = k + 1 end
    return k
  end
  for _, p in ipairs(M.side_pairs) do
    for _, s in ipairs({p.serif, p.sans}) do
      local ns = norm(s)
      if n and #n >= 3 and (ns:find(n, 1, true) or n:find(ns, 1, true) or common_prefix(n, ns) >= 5) then
        out[#out + 1] = s
      end
    end
  end
  tex.sprint(-2, table.concat(out, ", "))
end

-- ===== sans 第 1 级（2026-11-02，Phase 4a 条目 2-3，design-principles §6"sans 搭档"/"各指令"§0）=====
-- 公式字体 -> 它官方配套的 sans 正文字体（只收无争议的 9 对，实测 .dev/tests/sans-companion/）。
-- scale：公式字体的 sans 字母是从这个字体缩 0.92 摘来的（Termes / Bonum / Pagella Math 的 README 写明），
-- 借字时同样缩放。DejaVu Math / Schola Math 是摘录后横向拉宽过的，没法用一个比例还原，不缩放。
-- 顺序有讲究：text 反查（sans 字体 -> 数学搭档）取第一条匹配，同一个 sans 有几条时同家族那条放前面——
-- DejaVu Sans 要反查到 DejaVu Math（同家、借字不缩），不能是 Pagella Math（它的 sans 字母是 DejaVu Sans 缩
-- 0.92，借来会比正文 sans 小一圈；2026-11-03 实测曾反查成它）。sym 正查按公式字体名，跟顺序无关。
M.sans_companions = {
  {math = "Latin Modern Math", sans = "Latin Modern Sans"},
  {math = "New Computer Modern Math", sans = "New Computer Modern Sans"},
  {math = "Libertinus Math", sans = "Libertinus Sans"},
  {math = "TeX Gyre Termes Math", sans = "TeX Gyre Heros", scale = "0.92"},
  {math = "TeX Gyre Bonum Math", sans = "TeX Gyre Heros", scale = "0.92"},
  {math = "TeX Gyre DejaVu Math", sans = "DejaVu Sans"},
  {math = "TeX Gyre Pagella Math", sans = "DejaVu Sans", scale = "0.92"},
  {math = "TeX Gyre Schola Math", sans = "Lato"},
  {math = "Fira Math", sans = "Fira Sans"},
}
-- 表外档位后备（sans 版，同 M.companion_backup）：\setcompanion[fallback, target=sf]{X|None}
M.sans_companion_backup = "New Computer Modern Sans"
function M.set_sans_companion_backup(name)
  M.sans_companion_backup = name or ""
  dbg("sans companion backup (off-table) set to '%s'", M.sans_companion_backup)
end
-- sym 锚 = family 0（公式字体）实际字体的家族名，查不到再按原始名字；都查不到 = 表外后备
function M.resolve_sans_anchor(mathraw)
  local u = M.user_companions.sf_sym   -- \setcompanion[target=sf]{X|None}（2026-11-08 条目 4）
  if u then
    M.anchor_names.sf_sym, M.anchor_names.sf_sym_scale, M.anchor_is_backup.sf_sym = u.name, u.scale or "", false
    dbg("sans companion (sym): user \\setcompanion -> '%s'", u.name)
    return
  end
  local famname = M.fam_familyname(0)
  local hit
  for _, key in ipairs({famname or "", mathraw or ""}) do
    for _, p in ipairs(M.sans_companions) do
      if not hit and key ~= "" and norm(p.math) == norm(key) then hit = p end
    end
  end
  M.anchor_names.sf_sym = hit and hit.sans or M.sans_companion_backup
  M.anchor_names.sf_sym_scale = hit and hit.scale or ""
  M.anchor_is_backup.sf_sym = hit == nil
  dbg("sans companion (sym): math font family=%s raw=%s -> %s%s", tostring(famname), tostring(mathraw),
      M.anchor_names.sf_sym, hit and "" or " (off-table backup)")
end
-- text 锚（2026-11-02，Phase 4a 条目 2-4）= 公式里的 sans 正文家族 Y（\setmathsf 的字体，不写 = 文档的 sans
-- 正文字体）。.sty 选中 Y 的正体后调用：按 Y 的家族名反查它的官方数学搭档（只当 sans 码位供应商）；查不到 =
-- 表外档位后备 NewCM Sans（正文字体，只给 Y 自己有的字补样式）。Heros 反查到 Termes / Bonum 两家都行（两家
-- 的 sans 字母都摘自 Heros），取表里第一个；DejaVu Sans 取 DejaVu Math（见上面表的顺序说明）。
-- 借字缩放（2026-11-15 Phase 4b 批 4 + 第二轮）：用户 \setcompanion[target=sf, route=text, scale=...] 优先，
-- 先返回、不乘 Y 缩放（用户写的就是最终值）。否则量出正文 sans 字体 Y 正体的实际缩放比
-- yscale = f.size / tex.sp(nominal_pt)（覆盖 Scale=0.95 / MatchLowercase 等）；再乘配对缩放
-- （表里 scale 是 sym 路线借 sans 时的缩小比例，命中带 scale 的配对时乘 1/scale，否则乘 1），
-- 使借来的数学搭档或表外后备 NewCM Sans 跟 Y 自己的字一样大。结果在 1 附近保持空串。
function M.resolve_sans_text_anchor(nominal_pt)
  M.anchor_names.sf_text_scale = ""
  local u = M.user_companions.sf_text  -- \setcompanion[target=sf, route=text]{X|None}（2026-11-08 条目 4）
  if u then
    M.anchor_names.sf_text, M.anchor_names.sf_text_scale, M.anchor_is_backup.sf_text = u.name, u.scale or "", false
    dbg("sans companion (text): user \\setcompanion[route=text] -> '%s'", u.name)
    return
  end
  local f = font.getfont(font.current())
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata or {}
  local famname = md.familyname
  local hit
  for _, p in ipairs(M.sans_companions) do
    if not hit and famname and norm(p.sans) == norm(famname) then hit = p end
  end
  M.anchor_names.sf_text = hit and hit.math or M.sans_companion_backup
  local nom_str = (type(nominal_pt) == "string" and nominal_pt ~= "") and nominal_pt or "10pt"
  if tonumber(nom_str) then nom_str = nom_str .. "pt" end
  local nom = tex.sp(nom_str)
  local yscale = (f and f.size and f.size > 0 and nom and nom > 0) and (f.size / nom) or 1
  local pair_scale = (hit and hit.scale) and (1 / tonumber(hit.scale)) or 1
  local total_scale = yscale * pair_scale
  if math.abs(total_scale - 1) >= 1e-4 then
    M.anchor_names.sf_text_scale = string.format("%.6f", total_scale)
  end
  M.anchor_is_backup.sf_text = hit == nil
  dbg("sans companion (text): Y family=%s (yscale=%.6f) -> %s%s%s", tostring(famname), yscale, M.anchor_names.sf_text,
      M.anchor_names.sf_text_scale ~= "" and (" (scale=" .. M.anchor_names.sf_text_scale .. ")") or "",
      hit and "" or " (off-table backup)")
end
-- text 路线 Y 自己的字面族（.sty 借 fontspec 已建好的 NFSS 家族）：y_up / y_it / y_bf / y_bi（真字面）、
-- y_fs / y_fb / y_bfs / y_fsfb（按文件重载加合成）
M.sans_y = {}
function M.set_sans_y(role, fam)
  M.sans_y[role] = fam
  dbg("sans text Y role %s -> fam %d", role, fam)
end
-- 角色族（.sty \pn@buildsansroles 建）：c_up / c_it / c_fs / c_bf / c_fb / c_bi / c_itfb / c_bfs / c_fsfb
-- = sans 搭档的 正 / 真斜 / 合成斜 / 真粗 / 合成粗 / 真粗斜 / 真斜 + 合成粗 / 真粗 + 合成斜 / 双合成
M.sans_roles = {sym = {}, text = {}}
function M.set_sans_role(mode, role, fam)
  M.sans_roles[mode][role] = fam
  dbg("sans %s role %s -> fam %d", mode, role, fam)
end

local function sans_try(mc, fam, cp, label)
  if fam and cp and fam_has(fam, cp) then
    mc.fam = fam; mc.char = cp
    dbg("  -> U+%04X re-pointed to fam %d (sans %s)", cp, fam, label)
    return true
  end
  return false
end

-- 第 2 级（2026-11-02，Phase 4a 条目 2-5，design-principles §6"Level 2"）：sans 链 = 注册到 sans 的字体 →
-- sans 最终兜底（默认 NewCM Sans）；**跟衬线链互不借用**，查完就缺字。分轮照对应的 serif 命令：斜体先真斜后
-- 合成斜，粗斜按质量四轮（每轮先扫注册的、最终兜底最后也按四轮查）。注册到 sans 的字体都按基础字母查
-- （不用衬线的数学码位版）。
local function sans_list(mc, list, base, label)
  for _, fam in ipairs(list) do
    if sans_try(mc, fam, base, label) then return true end
  end
  return false
end
local function sans_level2(mc, style, base)
  local S, F = M.sans, M.sans.final
  if style == "up" then
    return sans_list(mc, S.upright, base, "level 2 upright") or sans_try(mc, F.upright, base, "level 2 final upright")
  elseif style == "it" then
    return sans_list(mc, S.realitalic, base, "level 2 real italic")
      or sans_list(mc, S.fakeslant, base, "level 2 fake slant")
      or sans_try(mc, F.realitalic, base, "level 2 final real italic")
      or sans_try(mc, F.fakeslant, base, "level 2 final fake slant")
  elseif style == "bfup" then
    return sans_list(mc, S.bold, base, "level 2 bold") or sans_try(mc, F.bold, base, "level 2 final bold")
  end
  for round = 1, 4 do
    for _, rec in ipairs(S.bfit_l2) do
      if sans_try(mc, rec.tiers[round], base, "level 2 bold italic round " .. round) then return true end
    end
  end
  if F.bfit then
    for round = 1, 4 do
      if sans_try(mc, F.bfit.tiers[round], base, "level 2 final bold italic round " .. round) then return true end
    end
  end
  return false
end

-- 第 2 级（注册 sans 链 → sans 兜底）的分组：sans_rescue 与 sans_rescue_range 共用的后半段（2026-11-10 批 3c 抽出）
local function sans_l2_groups(style)
  local SS, F = M.sans, M.sans.final
  if style == "it" then
    return reg_italic(SS.paired),
      {group(S(1, F.realitalic, nil, "final real italic"), S(2, F.fakeslant, nil, "final fake slant"))}
  elseif style == "bfup" then
    return reg_bold(SS.bold), {group(F.bold and S(bold_tier(F.bold), F.bold, nil, "final bold") or nil)}
  end
  return reg_bfit(SS.bfit_l2, false), {bfit_rec_group(F.bfit, "final", false)}
end

-- range 字体当 sans 第 1 级的锚（2026-11-10 Phase 4b 批 3c，用户 2026-11-09"照 serif 已有做法修"）。
-- 锚按**样式**找（range_style_anchor）：sans 字母表在 Unicode 里只有拉丁 + 数字（粗 sans 另有希腊），
-- `\mathsf{α}` 的 α 不在 sfup 字母表里、unicode-math 按裸打放在 family 0 进来，所以看"字进来时的族"找不到锚。
-- 两种形状：
--   锚是数学字体（有 MATH 表）：自家 = 锚自己的 sans 码位（+ 它自己的合成斜 / 粗斜克隆，.sty 建 sf_own_fs /
--     sf_own_fsfb），搭档 = 锚的 sans 搭档（按锚的家族名查 M.sans_companions，带 scale；表外 = 档位后备 NewCM
--     Sans + 门禁，门禁的 own = 锚自己）。跟 family 0 那条形状一样，只换锚。
--   锚是正文字体（range=sfup 给 Fira Sans 之类）：自家 = 锚自己的九个字面（基础字母，.sty 建 sf_c_up …），
--     没有搭档那几步（锚反查到的数学搭档只当 sans 码位供应商，收益小，先不做，见 changes.md）。
-- 第 2 级（注册 sans → 兜底 NewCM Sans → 缺字）照旧跟 family 0 共用，两条链互不借用。
local function sans_rescue_range(mc, style, base, t)
  local fam = t.fam
  local math_anchor = M.fam_face_info(fam).math
  -- 角色族记在 range 记录上：sf_c_up / sf_c_it / … / sf_c_fsfb（搭档或锚自己的字面）
  local function role(name) return t["sf_" .. name] end
  local key, own_fn
  if math_anchor then
    local up_cp, bf_cp = SANS_CP.up[base], SANS_CP.bfup[base]
    local own_cps = style == "up" and table.pack(up_cp)
      or style == "it" and table.pack(SANS_CP.it[base], up_cp)
      or style == "bfup" and table.pack(bf_cp)
      or table.pack(SANS_CP.bfit[base], bf_cp, up_cp)
    local cok = backup_gate(t.sf_companion_is_backup, table.pack(fam), own_cps, "sans range " .. style)
    local own_fs, own_fsfb = t.sf_own_fs, t.sf_own_fsfb
    if style == "up" then
      if cok and sans_try(mc, role("c_up"), base, "range 1: sans companion of range font (upright)") then
        return true
      end
      return sans_level2(mc, style, base)
    end
    key = "sf:range:" .. style .. "@" .. fam .. (cok and "" or ":nosibling")
    own_fn = function()
      local function c(tier, f, label) return cok and S(tier, f, nil, label) or nil end
      if style == "it" then
        return group(c(1, role("c_it"), "range 1: sans companion real italic"),
                     S(2, own_fs, SANS_CP.up, "range 2: range font sans upright codepoint + fake slant"),
                     c(2, role("c_fs"), "range 3: sans companion fake slant"))
      elseif style == "bfup" then
        return group(c(1, role("c_bf"), "range 1: sans companion real bold"),
                     c(2, role("c_fb"), "range 2: sans companion fake bold"))
      end
      return group(c(1, role("c_bi"), "range 1: sans companion real bold italic"),
                   c(2, role("c_itfb"), "range 2: sans companion real italic + fake bold"),
                   S(3, own_fs, SANS_CP.bfup, "range 3: range font bold sans codepoint + fake slant"),
                   S(4, own_fsfb, SANS_CP.up, "range 4: range font sans upright codepoint + fake slant + fake bold"),
                   c(3, role("c_bfs"), "range 5: sans companion real bold + fake slant"),
                   c(4, role("c_fsfb"), "range 6: sans companion fake slant + fake bold"))
    end
  else
    -- 锚是正文字体：字多半在 family 0 进来（sans 字母表里没有这种样式的码位），改用锚自己的字面 + 基础字母
    if style == "up" then
      if sans_try(mc, role("c_up"), base, "range 1: the range text font itself (upright)") then return true end
      return sans_level2(mc, style, base)
    end
    key = "sf:rangetext:" .. style .. "@" .. fam
    own_fn = function()
      if style == "it" then
        return group(S(1, role("c_it"), nil, "range 1: the range text font real italic"),
                     S(2, role("c_fs"), nil, "range 2: the range text font fake slant"))
      elseif style == "bfup" then
        return group(S(1, role("c_bf"), nil, "range 1: the range text font real bold"),
                     S(2, role("c_fb"), nil, "range 2: the range text font fake bold"))
      end
      return group(S(1, role("c_bi"), nil, "range 1: the range text font real bold italic"),
                   S(2, role("c_itfb"), nil, "range 2: the range text font real italic + fake bold"),
                   S(3, role("c_bfs"), nil, "range 3: the range text font real bold + fake slant"),
                   S(4, role("c_fsfb"), nil, "range 4: the range text font fake slant + fake bold"))
    end
  end
  local steps = cached_steps(key, style == "bfit" and 4 or 2, function()
    local reg, fin = sans_l2_groups(style)
    return own_fn(), reg, fin
  end)
  return run_steps(mc, steps, base, nil, "sans range " .. style)
end
-- 第 1 级 sym，四个命令各照对应的 serif 命令（§6）。"自家" = 公式字体，只用它的 sans 码位；"搭档" = 它的
-- sans 搭档（表外 = 档位后备，只给公式字体自己有 sans 码位的字补样式，backup_gate）。搭档是正文字体，
-- 用基础字母查。
-- 2026-11-09（条目 5）：斜 / 粗 / 粗斜三种样式的第 1 级（顺序同以前）跟第 2 级、兜底一起按 fallback-priority 排
-- （步骤表，order_steps）；sans 正只有一档，照旧（第 1 级 → sans_level2）。
sans_rescue = function(mc, style, route, base, want)
  local key, own_fn
  if route == "sym" then
    -- 2026-11-10 Phase 4b 批 3c：有 range 字体声明了这个样式的 sans 字母表就以它一家为锚（按样式找，多个取
    -- 最后声明的）。没有就照旧以 family 0（公式主字体）为锚。
    -- 2026-11-16 Phase 4c 批 2b：前缀子集里只写了码位（sfup/{"0400-"04FF}）时不算声明整条样式（决定 5），
    -- 这时锚改为"覆盖这个字那个前缀 range 字体"——只管它覆盖的码位，其余字仍以 family 0 为锚。
    -- 2026-11-17 第二轮 bug 2：两种候选（整条样式的、只写码位前缀的）都覆盖这个字时**比族号**，谁后写谁赢。
    local pfx = SANS_STYLE_PFX[style]
    local fam = M.style_anchor_fam(SANS_RANGE_CLASS[style], pfx, mc.char, base)
    if fam then return sans_rescue_range(mc, style, base, M.range_anchors[fam]) end
    local R = M.sans_roles.sym
    local up_cp, bf_cp = SANS_CP.up[base], SANS_CP.bfup[base]
    -- 门禁只看这个命令自家那几步会用到的码位（Cambria Math 有粗 sans α、没有 sans 正体 α：\mathsf{α}
    -- 不该被后备补，\mathbfsfit{α} 可以）
    local own_cps = style == "up" and table.pack(up_cp)
      or style == "it" and table.pack(SANS_CP.it[base], up_cp)
      or style == "bfup" and table.pack(bf_cp)
      or table.pack(SANS_CP.bfit[base], bf_cp, up_cp)
    local cok = backup_gate(M.anchor_is_backup.sf_sym, table.pack(0), own_cps, "sans sym " .. style)
    local own_fs, own_fsfb = M.layer1_fakeslant_fam, M.bfit_roles.sym.own_fsfb
    if style == "up" then
      if cok and sans_try(mc, R.c_up, base, "sym 1: companion upright") then return true end
      return sans_level2(mc, style, base)
    end
    key = "sf:sym:" .. style .. (cok and "" or ":nosibling")
    own_fn = function()
      local function c(tier, fam, kind, label) return cok and S(tier, fam, kind, label) or nil end
      if style == "it" then
        return group(c(1, R.c_it, nil, "sym 1: companion real italic"),
                     S(2, own_fs, SANS_CP.up, "sym 2: formula font sans upright codepoint + fake slant"),
                     c(2, R.c_fs, nil, "sym 3: companion fake slant"))
      elseif style == "bfup" then
        return group(c(1, R.c_bf, nil, "sym 1: companion real bold"), c(2, R.c_fb, nil, "sym 2: companion fake bold"))
      end
      return group(c(1, R.c_bi, nil, "sym 1: companion real bold italic"),
                   c(2, R.c_itfb, nil, "sym 2: companion real italic + fake bold"),
                   S(3, own_fs, SANS_CP.bfup, "sym 3: formula font bold sans codepoint + fake slant"),
                   S(4, own_fsfb, SANS_CP.up, "sym 4: formula font sans upright codepoint + fake slant + fake bold"),
                   c(3, R.c_bfs, nil, "sym 5: companion real bold + fake slant"),
                   c(4, R.c_fsfb, nil, "sym 6: companion fake slant + fake bold"))
    end
  else
    -- text（§6"text"，2026-11-02 条目 2-4）：层 0 = Y 自己的对应字面（本包接管：字母、数字交给 Y）；搭档 =
    -- Y 的数学搭档时查它的 sans 码位（用它的正体 / 合成族），是正文字体（表外后备）时查它的字面 + 基础字母
    local Y, R = M.sans_y, M.sans_roles.text
    local cmath = R.c_up and M.fam_face_info(R.c_up).math
    local cok = backup_gate(M.anchor_is_backup.sf_text, table.pack(Y.y_up, Y.y_it, Y.y_bf, Y.y_bi, Y.y_fs),
      table.pack(base), "sans text " .. style)
    local L0 = {up = "y_up", it = "y_it", bfup = "y_bf", bfit = "y_bi"}
    if sans_try(mc, Y[L0[style]], base, "text L0: Y's own face") then return true end
    if style == "up" then
      if cok then
        if cmath then
          if sans_try(mc, R.c_up, SANS_CP.up[base], "text 1: companion upright (math companion codepoint)") then return true end
        elseif sans_try(mc, R.c_up, base, "text 1: companion upright") then
          return true
        end
      end
      return sans_level2(mc, style, base)
    end
    key = "sf:text:" .. style .. (cok and "" or ":nosibling")
    own_fn = function()
      -- 搭档的一步：数学搭档 = 族 math_role 上查 cp_style 那套 sans 码位；正文搭档 = 族 text_role 上查基础字母
      local function C(tier, math_role, cp_style, text_role, label)
        if not cok then return nil end
        if cmath then return S(tier, R[math_role], SANS_CP[cp_style], label .. " (math companion codepoint)") end
        return S(tier, R[text_role], nil, label)
      end
      if style == "it" then
        return group(C(1, "c_up", "it", "c_it", "text 1: companion italic"), S(2, Y.y_fs, nil, "text 2: Y fake slant"),
                     C(2, "c_fs", "up", "c_fs", "text 3: companion upright + fake slant"))
      elseif style == "bfup" then
        return group(C(1, "c_up", "bfup", "c_bf", "text 1: companion bold"), S(2, Y.y_fb, nil, "text 2: Y fake bold"),
                     C(2, "c_fb", "up", "c_fb", "text 3: companion upright + fake bold"))
      end
      return group(C(1, "c_up", "bfit", "c_bi", "text 1: companion bold italic"),
                   C(2, "c_fb", "it", "c_itfb", "text 2: companion italic + fake bold"),
                   S(3, Y.y_bfs, nil, "text 3: Y real bold + fake slant"), S(4, Y.y_fsfb, nil, "text 4: Y fake slant + fake bold"),
                   C(3, "c_fs", "bfup", "c_bfs", "text 5: companion bold + fake slant"),
                   C(4, "c_fsfb", "up", "c_fsfb", "text 6: companion upright + fake slant + fake bold"))
    end
  end
  -- 第 2 级（sans 链，不借衬线）+ sans 兜底；注册到 sans 的字体都按基础字母查（不用衬线的数学码位版）
  local steps = cached_steps(key, style == "bfit" and 4 or 2, function()
    local reg, fin = sans_l2_groups(style)
    return own_fn(), reg, fin
  end)
  return run_steps(mc, steps, base, nil, "sans " .. route .. " " .. style)
end

-- ===== 等宽第 1 级（2026-11-08，Phase 4a 条目 2b，design-principles §7）=====
-- 公式字体 -> 它的数学等宽码位取自的等宽正文字体（只收 8 对来源确定的，实测 .dev/tests/mathtt-companion/：字宽 + 外框
-- 偏差 0.00–0.02%，TeX Gyre 五款 README 写明来源）。scale：Schola Math 摘录时整体放大 1.125，借字时同样放大。
-- book：公式字体是 Book 字重时改用的加载名（NewCM Math 按名字加载落 Book，NewCM Mono 按名字落 Regular；两字重外框
-- 一样，笔画粗细不同，跟着公式字体走）。Libertinus / XITS / Asana / STIX Two / Cambria 不收（来源不明或不一致）→
-- 没有第 1 级，直接第 2 级。
M.mono_companions = {
  {math = "Latin Modern Math", mono = "Latin Modern Mono"},
  {math = "New Computer Modern Math", mono = "New Computer Modern Mono", book = "NewCMMono10-Book.otf"},
  {math = "TeX Gyre DejaVu Math", mono = "DejaVu Sans Mono"},
  {math = "TeX Gyre Termes Math", mono = "TeX Gyre Cursor"},
  {math = "TeX Gyre Bonum Math", mono = "TeX Gyre Cursor"},
  {math = "TeX Gyre Schola Math", mono = "TeX Gyre Cursor", scale = "1.125"},
  {math = "TeX Gyre Pagella Math", mono = "Latin Modern Mono Light Cond"},
  {math = "Fira Math", mono = "Fira Mono"},
}
-- 族 fam 里装的字体是不是 Book 字重（NewCM Math / NewCM Mono 的 book 加载名切换用；2026-11-10 批 3c 从
-- resolve_mono_anchor 抽出来，range 版复用）。
local function family_is_book(fam)
  local id = node.family_font(fam, 0)
  local f = id and font.getfont(id)
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata or {}
  return tostring(md.subfamilyname or md.weight or ""):lower():find("book", 1, true) ~= nil
end
-- sym 锚 = family 0（公式字体）实际字体的家族名，查不到再按原始名字；表外 = 空串（不建第 1 级）
function M.resolve_mono_anchor(mathraw)
  local u = M.user_companions.tt_sym   -- \setcompanion[target=tt]{X|None}（2026-11-08 条目 4）；None = 空串 = 不建
  if u then
    M.anchor_names.tt_sym, M.anchor_names.tt_sym_scale = u.name, u.scale or ""
    dbg("mono companion (sym): user \\setcompanion -> '%s'", u.name)
    return
  end
  local famname = M.fam_familyname(0)
  local hit
  for _, key in ipairs({famname or "", mathraw or ""}) do
    for _, p in ipairs(M.mono_companions) do
      if not hit and key ~= "" and norm(p.math) == norm(key) then hit = p end
    end
  end
  local name = hit and hit.mono or ""
  if hit and hit.book and family_is_book(0) then name = hit.book end
  M.anchor_names.tt_sym = name
  M.anchor_names.tt_sym_scale = hit and hit.scale or ""
  dbg("mono companion (sym): math font family=%s raw=%s -> %s", tostring(famname), tostring(mathraw),
      hit and name or "(off-table: no layer 1)")
end
function M.set_mono_role(role, fam)
  M.mono_roles[role] = fam
  dbg("mono role %s -> fam %d", role, fam)
end

function M.set_alphabet_fam(which, fam)
  if which == "rm" then M.mathrm_text_fam = fam
  elseif which == "bf" then M.mathbf_text_fam = fam
  elseif which == "it" then M.mathit_text_fam = fam
  elseif which == "tt" then M.mathtt_text_fam = fam   -- 正文路线 \mathtt（两种模式都探测，2026-11-08 条目 2b 起）
  end
  dbg("alphabet text-route fam registered: %s -> %d", which, fam)
end

function M.set_layer1_fakeslant_fam(fam)
  M.layer1_fakeslant_fam = fam
  dbg("layer1 fakeslant fam registered: %d", fam)
end

function M.set_sibling_realitalic_fam(fam)
  M.sibling_realitalic_fam = fam
  dbg("sibling real italic fam registered: %d", fam)
end

function M.set_sibling_fakeslant_fam(fam)
  M.sibling_fakeslant_fam = fam
  dbg("sibling fakeslant fam registered: %d", fam)
end

function M.set_mathit_sibling_realitalic_fam(fam)
  M.mathit_sibling_realitalic_fam = fam
  dbg("mathit text profile: sibling real italic fam registered: %d", fam)
end

function M.set_mathit_sibling_plain_fam(fam)
  M.mathit_sibling_plain_fam = fam
  dbg("mathit text profile: sibling plain fam registered: %d", fam)
end

function M.set_mathit_primary_fakeslant_fam(fam)
  M.mathit_primary_fakeslant_fam = fam
  dbg("mathit text profile: primary fakeslant fam registered: %d", fam)
end

function M.set_mathit_sibling_fakeslant_fam(fam)
  M.mathit_sibling_fakeslant_fam = fam
  dbg("mathit text profile: sibling fakeslant fam registered: %d", fam)
end

-- \mathrm/\mathbf 响应式 profile：下面 6 个 setter 都是两参数（profile, fam），
-- 只写各自 profile 表里的字段，不碰 M.mathrm_primary_fam 等扁平"当前生效视图"
-- 字段——那几个字段只由 activate_mathrm_profile 写，两条路径解耦，fix() 永远
-- 只读扁平字段，不需要关心 profile 概念。
function M.set_mathrm_profile_primary(profile, fam)
  M.mathrm_profiles[profile].primary = fam
  dbg("mathrm profile %s: primary fam registered: %d", profile, fam)
end

function M.set_mathrm_companion_fam(profile, fam)
  M.mathrm_profiles[profile].companion = fam
  dbg("mathrm profile %s: companion fam registered: %d", profile, fam)
end

function M.set_mathbf_primary_realbold_fam(profile, fam)
  M.mathrm_profiles[profile].bf_primary_realbold = fam
  dbg("mathrm profile %s: mathbf primary fam registered (real bold): %d", profile, fam)
end

function M.set_mathbf_primary_fakebold_fam(profile, fam)
  M.mathrm_profiles[profile].bf_primary_fakebold = fam
  dbg("mathrm profile %s: mathbf primary fam registered (fake bold): %d", profile, fam)
end

function M.set_mathbf_companion_realbold_fam(profile, fam)
  M.mathrm_profiles[profile].bf_companion_realbold = fam
  dbg("mathrm profile %s: mathbf companion fam registered (real bold): %d", profile, fam)
end

function M.set_mathbf_companion_fakebold_fam(profile, fam)
  M.mathrm_profiles[profile].bf_companion_fakebold = fam
  dbg("mathrm profile %s: mathbf companion fam registered (fake bold): %d", profile, fam)
end

-- 激活指定 profile：把 profile 表的内容复制进 fix() 实际读取的扁平字段。这是
-- \unimathsetup{mathrm|mathup=sym|text} 响应式重建的核心——不现造字体，只切换
-- 哪套已经建好的字体对象生效，开销可忽略。
--
-- \mathrm 和 \mathbf 各自独立激活（互不联动）：\mathrm/\mathup 共用同一个
-- unicode-math bool，只驱动 activate_mathrm_profile（只写 rm 的首选/搭档
-- 两个字段）；\mathbf 有自己独立的 bool，只驱动 activate_mathbf_profile
-- （只写 bf 的四个 Bold 字段）。默认情况下本包会把两个 bool 都拨到 sym（见
-- .sty 的包加载期初始化），"\mathbf 默认跟随 \mathrm"只是两者默认值恰好
-- 相同的结果，不是耦合——用户之后单独 \unimathsetup{mathbf=text}，只有
-- \mathbf 会切换，\mathrm 不受影响，反之亦然。
function M.activate_mathrm_profile(profile)
  local p = M.mathrm_profiles[profile]
  if not p then return end
  M.active_mathrm_profile = profile
  M.mathrm_primary_fam = p.primary
  M.mathrm_companion_fam = p.companion
  dbg("mathrm profile activated: %s", profile)
end

function M.activate_mathbf_profile(profile)
  local p = M.mathrm_profiles[profile]
  if not p then return end
  M.active_mathbf_profile = profile
  M.mathbf_primary_realbold_fam = p.bf_primary_realbold
  M.mathbf_primary_fakebold_fam = p.bf_primary_fakebold
  M.mathbf_companion_realbold_fam = p.bf_companion_realbold
  M.mathbf_companion_fakebold_fam = p.bf_companion_fakebold
  dbg("mathbf profile activated: %s", profile)
end

function M.mark_profiles_ready()
  M.profiles_ready = true
end

-- 直接从 Lua 端读取 unicode-math 内部 bool 的实时值（expl3 bool 底层是
-- \chardef 0/1 的等价控制序列，不是宏，token.get_macro 读不到，要用
-- token.create 读 eqtb token 本身）：mode=1 表示 text，mode=0 表示 sym。
-- mathrm/mathup 共享同一个 bool（g__um_mathrm_text_bool）；mathbf 是完全
-- 独立的另一个 bool（g__um_mathbf_text_bool），两条读取路径分开、互不影响。
local function live_bool_is_text(name)
  local t = token.create(name)
  if t.cmdname ~= "char_given" then return nil end
  return t.mode == 1
end

-- \unimathsetup 观察器每次看到 mathrm=/mathup= 被调用（不管导言区还是正文，
-- 不管调用几次、什么顺序）都会调这个函数——读当前实时状态，激活对应 profile。
-- 两套 profile 必须已经建好（M.profiles_ready）才会真正生效，建之前的调用
-- （比如 unicode-math 自己包加载期间的内部调用）安全地什么都不做。
function M.sync_mathrm_profile_from_live()
  if not M.profiles_ready then return end
  local live = live_bool_is_text("g__um_mathrm_text_bool")
  if live == nil then return end
  M.activate_mathrm_profile(live and "text" or "math")
end

-- 同上，但读 \mathbf 自己独立的 bool、只激活 \mathbf 的 profile，
-- 观察器看到 mathbf= 被调用时触发，跟 sync_mathrm_profile_from_live 互不干扰。
function M.sync_mathbf_profile_from_live()
  if not M.profiles_ready then return end
  local live = live_bool_is_text("g__um_mathbf_text_bool")
  if live == nil then return end
  M.activate_mathbf_profile(live and "text" or "math")
end

-- \unimathsetup{mathbfit=sym|text}（2026-10-06，本包补的开关，见 .sty）：模式只是一个字符串，
-- fix_bfit 逐个公式读，所以正文中途切换天然生效，不需要 profile 就绪门禁。
M.active_mathbfit_mode = "sym"
function M.set_mathbfit_mode(mode)
  if mode ~= "sym" and mode ~= "text" then return end
  M.active_mathbfit_mode = mode
  dbg("mathbfit mode -> %s", mode)
end
-- 只在 unicode-math 将来自己定义了 mathbfit 键时有用：读它的 bool（名字按 mathbf 的惯例猜，
-- 不存在就什么都不做）。
function M.sync_mathbfit_mode_from_live()
  local live = live_bool_is_text("g__um_mathbfit_text_bool")
  if live == nil then return end
  M.set_mathbfit_mode(live and "text" or "sym")
end

-- （2026-11-08 条目 4 删除）M.add_math_font_companion：\addmathrmcompanion / \registerfont[register-companion] 写"用户
-- 配对表"（按字体名配对，还会改内建表）。两个入口删掉，改由 \setcompanion 按位置指定（M.user_companions，见下）。

-- ===== 层 1 以层 0 实际字体为锚（2026-10-05，Phase 4a 条目 0）=====
-- 层 1"搭档"原本按捕获到的字体**名字**（\setmathfont / \setmainfont / \setmathrm 的原始参数）
-- 去配对表查，跟 unicode-math 实际用的字体（层 0）可能对不上：按文件名加载（unicode-math 自己
-- 默认的 `latinmodern-math.otf`、`cambria.ttc` 等）查不到表 → 退成 Noto Serif；`\setmathrm{X}`
-- 改了正文路线字体但 \mathit=text 仍按 \setmainfont 建；range= 换了某个字母表的字体、层 1 却
-- 只认公式主字体。这里改为读**层 0 那个族里实际装的字体**的家族名（跟字重无关：Cambria
-- Italic/Bold 都读出 "Cambria"）去查表，查不到再退回原始名字。

-- 用户指定的第 1 级搭档（\setcompanion，2026-11-08 Phase 4a 条目 4，design-principles"各指令"§0）：按**位置**存，
-- 不按字体名配对——第 1 级本来就以 \begin{document} 时层 0 实际字体为锚，"这个位置的搭档是 X"就够了。
--   rm_sym  衬线 sym：公式字体 → X（斜体链的姐妹、\mathrm / \mathbf / \mathbfit 的搭档）
--   rm_text 衬线 text：正文路线字体 → X（text 路线 \mathrm / \mathbf 的搭档、\mathit / \mathbfit text 的姐妹）
--   sf_sym / sf_text  sans 两个位置；tt_sym 等宽（等宽 text 没有第 1 级）
-- 值 {name =, scale =}：name "" = None（这个位置不要任何搭档，连表外后备也不用）；scale 只有 sf / tt 有。
-- 用户指定的一律不算表外后备（backup_gate 不拦）。range 字体的搭档不开放（只查内建表，用户 2026-11-08 定）。
M.user_companions = {}
-- scale= 是不是正数（.sty 的 \setcompanion 校验用；写在 expl3 区的 \directlua 里空格会被吞，放这里）。输出 1 / 0。
function M.is_positive_number(s)
  tex.sprint(((tonumber(s) or 0) > 0) and "1" or "0")
end
function M.set_user_companion(slot, name, scale)
  M.user_companions[slot] = {name = name or "", scale = (scale and scale ~= "") and scale or nil}
  dbg("user companion %s -> '%s'%s", slot, name or "", (scale and scale ~= "") and (" scale " .. scale) or "")
end

-- 族 fam 当前装的字体的家族名（TFM 字体没有 OpenType 元数据 → nil）。
function M.fam_familyname(fam)
  if type(fam) ~= "number" then return nil end
  local id = node.family_font(fam, 0)
  local f = id and font.getfont(id)
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
  return md and md.familyname or nil
end

-- 族 fam 当前字体本身是不是斜体 / 粗体字重（给 range 字体建"自身合成斜/粗"前判断，避免
-- 对本来就斜/粗的字重再合成一次）。
function M.fam_face_info(fam)
  local info = {italic = false, bold = false}
  if type(fam) ~= "number" then return info end
  local id = node.family_font(fam, 0)
  local f = id and font.getfont(id)
  local md = f and f.shared and f.shared.rawdata and f.shared.rawdata.metadata
  if md then
    info.italic = metadata_slanted(md)
    info.bold = (md.pfmweight or 0) >= 600
  end
  -- OpenType 数学字体（有 MATH 表）。luaotfload 记在 rawdata.resources.mathconstants（顶层是
  -- 大写的 MathConstants，小写 mathconstants 不存在；实测 .dev/tests/range-bfit/p2-mathkey.tex）
  local rd = f and f.shared and f.shared.rawdata
  info.math = rd ~= nil and rd.resources ~= nil and rd.resources.mathconstants ~= nil
  return info
end

-- 在内建配对表里查 key 的搭档，不带默认值（查不到 → nil）。dir = "forward"（数学字体 → 正文搭档）
-- / "reverse"（正文字体 → 数学搭档）/ "bidir"（先正向再反向）。
-- 比较用 norm()（忽略大小写、空格、连字符、下划线），跟 sans / 等宽配对表一致（2026-11-22 task-024 冷审第六轮）：
-- 按文件名加载 New Computer Modern 时字体自报家族名是 "NewComputerModern"（无空格），精确比较会查不到、误当表外字体。
local function companion_lookup(key, dir)
  if not key or key == "" then return nil end
  local n = norm(key)
  for mathname, textname in pairs(M.math_font_companions) do
    if dir ~= "reverse" and norm(mathname) == n then return textname end
  end
  if dir ~= "forward" then
    for mathname, textname in pairs(M.math_font_companions) do
      if norm(textname) == n then return mathname end
    end
  end
  return nil
end

-- \setcompanion[fallback]{X} / {None}（.sty）：换掉 / 去掉表外档位后备（见文件前部 M.companion_backup）。
-- 要在 \begin{document} 之前（锚点在 \AtBeginDocument 解析），.sty 负责拦。
function M.set_companion_backup(name)
  M.companion_backup = name or ""
  dbg("companion backup (off-table) set to '%s'", M.companion_backup)
end

-- 以族 fam（层 0 实际用的字体）为锚解析搭档名。查找顺序：内建表（按家族名、再按原始名）→ 表外档位后备
-- M.companion_backup（2026-11-02 前是 "Noto Serif"）。用户 \setcompanion 指定的在调用方（resolve_anchors）先看。
-- 返回 搭档名, 是否表外后备（第二个值供 fix() 的 backup_gate：后备只给层 0 字体自己有的字补样式）。
function M.resolve_anchor_companion(fam, rawname, dir)
  local famname = M.fam_familyname(fam)
  local result
  for _, key in ipairs({famname, rawname}) do
    result = result or companion_lookup(key, dir)
  end
  local is_backup = result == nil
  result = result or M.companion_backup
  dbg("anchor companion: fam %s family=%s raw=%s dir=%s -> %s%s",
      tostring(fam), tostring(famname), tostring(rawname), dir, result,
      is_backup and " (off-table backup)" or "")
  return result, is_backup
end

-- \AtBeginDocument 时（字母表探测之后，各族字体已装好）一次性解析各锚点的搭档名。
--   sym：锚 = family 0（公式字体本身）；text：锚 = 探测到的正文路线族（\mathtextrm/bf/it，
--   即 \setmathrm 的字体，不写时 = 正文字体）。M.anchor_is_backup[key] = 该锚的搭档是表外档位后备。
M.anchor_names = {}
M.anchor_is_backup = {}
function M.resolve_anchors(mathraw, textraw)
  local A, B, U = M.anchor_names, M.anchor_is_backup, M.user_companions
  -- 用户 \setcompanion 指定的位置直接用（不算后备，None = 空名字，各建族宏按空名字不建族）
  if U.rm_sym then
    A.sym_sibling, B.sym_sibling     = U.rm_sym.name, false
    A.sym_companion, B.sym_companion = U.rm_sym.name, false
    dbg("anchor companion (sym): user \\setcompanion -> '%s'", U.rm_sym.name)
  else
    A.sym_sibling, B.sym_sibling             = M.resolve_anchor_companion(0, mathraw, "forward")
    A.sym_companion, B.sym_companion         = M.resolve_anchor_companion(0, mathraw, "bidir")
  end
  if U.rm_text then
    for _, k in ipairs({"text_rm_companion", "text_bf_companion", "text_it_sibling"}) do
      A[k], B[k] = U.rm_text.name, false
    end
    dbg("anchor companion (text): user \\setcompanion[route=text] -> '%s'", U.rm_text.name)
  else
    A.text_rm_companion, B.text_rm_companion = M.resolve_anchor_companion(M.mathrm_text_fam, textraw, "bidir")
    A.text_bf_companion, B.text_bf_companion = M.resolve_anchor_companion(M.mathbf_text_fam, textraw, "bidir")
    A.text_it_sibling, B.text_it_sibling     = M.resolve_anchor_companion(M.mathit_text_fam, textraw, "reverse")
  end
  -- 正文路线字体的加载名退路：捕获不到原始名字时用它的家族名（.sty 只在原始名字为空时用）
  A.text_load         = M.fam_familyname(M.mathrm_text_fam)
end
-- 供 .sty 取解析结果（tex.sprint；未解析过 → 空串）。
function M.anchor_name(key)
  tex.sprint(M.anchor_names[key] or "")
end

-- ----- range 字体的层 1 锚（缺口 2）-----
-- `\setmathfont[range=up]{X}` 等把某个字母表交给另一个字体，unicode-math 给它单独的族；层 0
-- 在那个族里找不到字时，层 1 应该找 X 自己的搭档，而不是公式主字体的。.sty 的 hook 在每次
-- range 调用后记下它的族号和它声明的字母表（unicode-math 自己解析好的列表）；只有 up / it /
-- bfup / bfit 四类会建层 1 角色（\mathrm / 斜体链 / \mathbf / \mathbfit），其余字母表（scr/cal/bb/frak/sf/tt…，
-- 含本包默认的 STIX \mathscr）不建、维持现行为。
-- 每个 range 族一张表，同时登记成 M.mathrm_profiles["r"..fam]，这样现有的
-- set_mathrm_companion_fam / set_mathbf_companion_*_fam（按 profile 名写）可以直接复用：
--   companion            \mathrm 搭档正体
--   bf_own_realbold      range 正文字体同家族真粗（2026-11-14 批 3d；已是粗字重或数学字体时不建）
--   bf_companion_realbold / bf_companion_fakebold   \mathbf 搭档真粗 / 合成粗
--   bf_own_fakebold      range 字体自身合成粗（自身已是粗字重时不建）
--   it_own_real          range 正文字体同家族真斜（2026-11-14 批 3d；已是斜体或数学字体时不建）
--   it_sibling_real / it_own_fakeslant / it_sibling_fakeslant   斜体链三步
--   bfit_own_bi / bfit_own_itfb / bfit_own_bfs   range 正文字体同家族真粗斜 / 真斜+合成粗 / 真粗+合成斜
--                        （2026-11-14 批 3d；按字面斜/粗状态只建不会重复合成的档，排在搭档码位版之前）
--   bfit_sib_bi / bfit_sib_itfb / bfit_own_fs / bfit_own_fsfb / bfit_sib_bfs / bfit_sib_fsfb
--                        \mathbfit sym 六步（2026-10-08；range 字体已斜/已粗时不建 own 两个）
--   bfit_sib_plain / bfit_sib_fb / bfit_sib_fs   同上 ①②⑤ 的码位版，只在 range 字体不是数学字体
--                        （搭档是数学字体）时建：姐妹的粗斜码位 / 斜体码位+合成粗 / 粗体码位+合成斜
-- bfit 另有一条：\mathbfit sym 下来自用户显式 range=bfit 字体的大写希腊不踢出层 0。
M.range_anchors = {}
-- tt（2026-11-08 条目 2b）：只给 fix_mono 第 0 级认"range=tt 的正文等宽字体给的普通码位"；
-- 3c 起还建等宽角色（等宽搭档 / 正文等宽字体自己），fix_mono 第 1 级换锚。
-- sans 四个字母表（2026-11-10 批 3c）：`range=sfup|sfit|bfsfup|bfsfit` 声明的字体是那条 sans 样式的锚；
-- unicode-math 不许写 sf / bfsf（range-not-bf-sf），所以四种样式各一个字母表名。
local RANGE_ALPHABET_CLASS = {up = "rm", it = "it", bfup = "bf", bfit = "bfit", tt = "tt",
  sfup = "sf_up", sfit = "sf_it", bfsfup = "sf_bfup", bfsfit = "sf_bfit"}

-- ===================== range 按码位 / 符号命令 / 类别交出去（2026-11-10，Phase 4b 批 3b）=====================
-- unicode-math 只在 range 写**字母表名**（up / it / bfup / bfit / scr…）时填 \g__um_mathalph_seq；写码位
-- （"2135）、符号命令（\aleph）、数学类别（\mathalpha / \mathop）时那个列表是空的，本包以前因此一个角色都不建，
-- 用户的字体被本包的样式命令换成公式主字体（实测 .dev/tests/deferred-audit/q2-range）。
-- 这里自己解析 range= 的原文（.sty 的 hook 把 \setmathfont 的选项串一起传进来），得到它实际覆盖了哪些码位：
--   码位 / 区间（"2135、"1D400-"1D433，也可写十进制）、符号命令（\aleph，查表得码位）、
--   数学类别（\mathop 等，= unicode-math 符号表里该类的全部表项）。字母表名 / 箭头（bfit->bfup）/ 子集
--   （up/{greek,Greek}）里的子集名照旧跳过（字母表已由 \g__um_mathalph_seq 管）；子集里写的码位也算覆盖。
-- 用户定（2026-11-09）：**range 覆盖的表项里有 \mathalpha 的才算"含字母"**，只交运算符 / 符号的字体的不建角色
-- （样式命令对符号不起作用，建了白占族、拖慢编译）。表外的码位（西里尔等）不管——unicode-math 本身也不生效。
-- 符号表读 unicode-math-table.tex（\UnicodeMathSymbol{"02135}{\aleph}{\mathalpha}{...}），第一次遇到非字母表的
-- range 时读一次、缓存；类别名以表里出现的为准（跟 \g__um_mathclasses_seq 同一份）。
local unicodemath_table
local function symbol_table()
  if unicodemath_table then return unicodemath_table end
  local t = {by_cp = {}, by_cmd = {}, classes = {}, mclasses = {}}
  unicodemath_table = t
  local path = kpse.find_file("unicode-math-table.tex")
  if not path then return t end
  local fh = io.open(path, "r")
  if not fh then return t end
  for line in fh:lines() do
    local cp, name, cls = line:match('^\\UnicodeMathSymbol{"([0-9A-Fa-f]+)}{(\\[^}]-)%s*}{(\\[^}]-)}')
    if cp then
      cp = tonumber(cp, 16)
      t.by_cp[cp] = cls
      t.by_cmd[name] = cp                 -- 表里名字带对齐空格，模式里的 %s* 已吃掉
      t.classes[cls] = t.classes[cls] or {}
      t.classes[cls][#t.classes[cls] + 1] = cp
      t.mclasses[cls] = true
    end
  end
  fh:close()
  return t
end

local function range_trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- 按顶层（花括号深度 0）的 sep 切串：range={a,b} 里的逗号不切
local function range_split(s, sep)
  local out, depth, start = {}, 0, 1
  for i = 1, #s do
    local c = s:sub(i, i)
    if c == "{" then depth = depth + 1
    elseif c == "}" then depth = depth - 1
    elseif c == sep and depth == 0 then
      out[#out + 1] = s:sub(start, i - 1); start = i + 1
    end
  end
  out[#out + 1] = s:sub(start)
  return out
end

-- 剥掉最外层包住整串的花括号（{a,b} → a,b；只剥真的包住整体的那一层）
local function range_strip_braces(s)
  s = range_trim(s)
  while #s >= 2 and s:sub(1, 1) == "{" and s:sub(-1) == "}" do
    local depth, closes_early = 0, false
    for i = 1, #s do
      local c = s:sub(i, i)
      if c == "{" then depth = depth + 1
      elseif c == "}" then
        depth = depth - 1
        if depth == 0 and i < #s then closes_early = true; break end
      end
    end
    if closes_early then break end
    s = range_trim(s:sub(2, -2))
  end
  return s
end

-- 单个数值：unicode-math 用 TeX 的整数写法，"2135 = 十六进制、其余按十进制
local function range_num(s)
  s = range_trim(s)
  if s == "" then return nil end
  local hex = s:match('^"(.*)$')
  if hex then return tonumber(hex, 16) end
  return tonumber(s)
end

-- 码位 / 区间规格 → lo, hi（闭区间）；不是数字规格返回 nil。同 unicode-math：两边都可以空（开区间）
local function range_char_spec(s)
  s = range_trim(range_strip_braces(s))
  if s == "" then return nil end
  local a, b = s:match("^(.-)%-(.-)$")
  if a then
    local lo, hi = range_num(a), range_num(b)
    if lo or hi then return lo or 0, hi or 0x10FFFF end
    return nil
  end
  local cp = range_num(s)
  if cp then return cp, cp end
  return nil
end

-- 把 range 的一项按样式前缀记下：不带前缀记进 t.range_cps / t.range_classes（批 1 生效）；
-- 带前缀（it/{"0400-"04FF}、sfup/{…}）按前缀名记进 t.prefixed_ranges[prefix]（批 2 用，本批不混入无前缀表）。
local function range_parse_item(t, item, prefix)
  item = range_strip_braces(item)
  if item == "" then return end
  -- 箭头（bfit->bfup）：右边只是目标字母表名
  local lhs = item:match("^(.-)%-%>(.*)$")
  if lhs then item = lhs end
  -- 子集（up/{greek,Greek,"2135} 或 it/{"0400-"04FF}）：左边是样式前缀，右边子集记在该前缀下
  if not prefix then
    local left, subset = item:match("^(.-)/(.*)$")
    if left then
      local pfx = range_strip_braces(left)
      if pfx ~= "" and subset ~= "" then
        for _, sub in ipairs(range_split(range_strip_braces(subset), ",")) do
          range_parse_item(t, sub, pfx)
        end
      end
      return
    end
  end
  local function target_spec()
    if not prefix then return t end
    local p = t.prefixed_ranges[prefix]
    if not p then p = {cps = {}, classes = {}, names = false}; t.prefixed_ranges[prefix] = p end
    return p
  end
  local function target_lists()
    if not prefix then return t.range_cps, t.range_classes end
    local p = target_spec()
    return p.cps, p.classes
  end
  local lo, hi = range_char_spec(item)
  if lo then
    local cps = target_lists()
    cps[#cps + 1] = {lo, hi}
    return
  end
  local cmd = item:match("^(\\[%a@]+)$")
  if cmd then
    local tbl = symbol_table()
    if tbl.mclasses[cmd] then
      local _, classes = target_lists()
      classes[cmd] = true                          -- 数学类别：该类全部表项
    elseif tbl.by_cmd[cmd] then
      local cps = target_lists()
      local cp = tbl.by_cmd[cmd]
      cps[#cps + 1] = {cp, cp}                     -- 符号命令：查表得码位
    end
    return
  end
  -- 其余（字母表名、子集名 greek/latin…）忽略：字母表由 \g__um_mathalph_seq 管。带前缀时只记"写过名字"：
  -- 用来区分"这个前缀声明了整条样式"（range=sfup/{latin}）与"只写了码位"（range=sfup/{"0400-"04FF}）——
  -- 后者不让 X 成为这条样式所有缺字的锚（2026-11-16 Phase 4c 批 2b 决定 5）。
  if prefix then target_spec().names = true end
end

-- 从 \setmathfont 的整串选项里取 range= 的值（可能写多次、带花括号、逗号分隔）
local function range_parse_options(t, opts)
  if type(opts) ~= "string" or opts == "" then return end
  for _, pair in ipairs(range_split(opts, ",")) do
    local key, value = pair:match("^%s*([%w%-_]+)%s*=(.*)$")
    if key == "range" and value then
      for _, item in ipairs(range_split(range_strip_braces(value), ",")) do
        range_parse_item(t, item, nil)
      end
    end
  end
end

spec_has_items = function(spec)
  return spec ~= nil and (#spec.cps > 0 or next(spec.classes) ~= nil)
end
local function spec_covers(cps, classes, cp)
  if cps then
    for _, iv in ipairs(cps) do
      if cp >= iv[1] and cp <= iv[2] then return true end
    end
  end
  if classes and next(classes) then
    local cls = symbol_table().by_cp[cp]
    if cls and classes[cls] then return true end
  end
  return false
end

-- 这个 range 覆盖码位 cp 吗（不带样式前缀的区间，或给定衬线前缀 pfx 下对应的区间/数学类别）
-- 决定 ②（2026-11-16 批 2a 第二轮）：带前缀项里写**基础码位**或**该样式的数学码位**都算命中——
-- bfup/{"03B1} 与 bfup/{"1D6C2}、it/{"03B3} 与 it/{"1D6FE}、bfit/{"03B4} 与 bfit/{"1D739} 等价
-- （up/ 没有自己的样式码位，只按原码位）。查前缀表时把码位本身、它的基础码位、它的样式码位都试一遍；
-- 不带前缀项不在这里别名（unicode-math 对 range="03B1 只换那个码位的 mathcode）；2026-11-19 批 3b 第二轮起
-- 不带前缀项另有"基础码位 → 衬线样式码位"的单向别名，见下面 range_covers 的 PLAIN_STYLE_BASE。
local RANGE_PFX_ALIAS = {
  it   = {BASE_TO_IT, IT_TO_BASE},
  bfup = {BASE_TO_BOLD, BOLD_TO_BASE},
  bfit = {BASE_TO_BFIT, BFIT_TO_BASE},
  -- sans / 等宽（2026-11-16 Phase 4c 批 2b，决定 4）：基础码位 ↔ 该样式的 sans / 等宽码位；
  -- 反查用 SANS_TO_BASE / TT_TO_BASE（它们收全部样式的码位），所以 sfup/{"0041} ≡ sfup/{"1D5A0}、
  -- bfsfup/{"03B1} ≡ bfsfup/{"1D770}；SANS_TO_BASE 也认别的样式的 sans 码位，同一字母的各种码位互认。
  sfup   = {SANS_CP.up, SANS_TO_BASE},
  sfit   = {SANS_CP.it, SANS_TO_BASE},
  bfsfup = {SANS_CP.bfup, SANS_TO_BASE},
  bfsfit = {SANS_CP.bfit, SANS_TO_BASE},
  tt     = {TT_CP, TT_TO_BASE},
}
local function spec_covers_aliased(spec, cp, pfx)
  if spec_covers(spec.cps, spec.classes, cp) then return true end
  local a = pfx and RANGE_PFX_ALIAS[pfx]
  if a then
    local style_cp = a[1][cp]
    if style_cp and spec_covers(spec.cps, spec.classes, style_cp) then return true end
    local base_cp = a[2][cp]
    if base_cp then
      if spec_covers(spec.cps, spec.classes, base_cp) then return true end
      -- 反查出来的基础码位再正查一次：cp 是别的样式的样式码位时（如 bfup/{"1D5BA} 里的 sans 正 a）
      -- 也能认到这一样式的码位（2026-11-16 Phase 4c 批 2b）
      local style_cp2 = a[1][base_cp]
      if style_cp2 and spec_covers(spec.cps, spec.classes, style_cp2) then return true end
    end
  end
  return false
end

-- 不带前缀的码位项 → 衬线样式码位（2026-11-19 Phase 4c 批 3b 第二轮，用户定 ④，推翻上面"不带前缀项不别名"
-- 与 4b 批 3b "有自己码位的样子按码位归属"的样式那半句）：range={"0370-"03FF} 只写了正体码位时，
-- 这些字母的数学斜体 / 粗体 / 粗斜码位也算交给了 X——`\mathit{α}` / `\mathbf{α}` / `\mathbfit{α}`（及 \sym…）跟
-- 裸打一样用 X 一家，效果同 range=Greek。只管衬线三种样式（sans / 等宽不归不带前缀项管，决定 4）；
-- 只认写明的码位（range_cps），不认数学类别；native-style 不认（照 unicode-math 原样）。
local PLAIN_STYLE_BASE = {it = IT_TO_BASE, bfup = BOLD_TO_BASE, bfit = BFIT_TO_BASE}
range_covers = function(t, cp, pfx)
  if not t then return false end
  if spec_covers(t.range_cps, t.range_classes, cp) then return true end
  local to_base = pfx and not M.native and PLAIN_STYLE_BASE[pfx]
  if to_base and to_base[cp] and #t.range_cps > 0 and spec_covers(t.range_cps, nil, to_base[cp]) then
    return true
  end
  if pfx and t.prefixed_ranges and t.prefixed_ranges[pfx] then
    if spec_covers_aliased(t.prefixed_ranges[pfx], cp, pfx) then return true end
  end
  return false
end

-- 后写的整条样式声明赢（2026-11-20 task-019，Antigravity 报）：先 range=up/{"0061} 交 Y、后 range=up 交 X 时
-- \mathrm{a} 该归 X。判据同 styled_range_fam 的比先后：unicode-math 已经把这个字分进 cur_fam，而 cur_fam 是声明了
-- 这一样式字母表的 range 族、又比找到的前缀 / 码位声明 best 后写——交给它（返回 true = 不再抢回 best）。
-- 只看 unicode-math 实际的分族：整条 up 管不到的字（∑、Ж 这类）留在 family 0，先写的 Y 照样生效。
local function later_whole_style(best, pfx, cur_fam)
  local cls = pfx and PFX_ALPHA_CLASS[pfx]
  local cur = cur_fam and M.range_anchors[cur_fam]
  return (best and cls and cur and cur.classes and cur.classes[cls] and cur_fam > best) and true or false
end

-- 只看带前缀项：这个前缀覆盖表内码位 cp 吗 → 族号（多个取族号最大 = 最后声明的）。批 1 的
-- out_of_table_range_fam 管表外码位、且合并不带前缀项；这里专给"带前缀的表内码位"补第 0 级入口
-- （2026-11-16 批 2a 第二轮决定 ①），不带前缀项由 unicode-math 自己分族，不在这里重复。
-- 委托方修（2026-11-16 审查第二轮）：① 表外码位一律交给 out_of_table_range_fam（它已合并不带前缀项比先后），
-- 这里不管——否则"先 it/{"0401} 交 Y、后 "0401 交 X"时，带前缀的 Y 会把已判给后写者 X 的 Ё 抢回来
-- （serif/sym/range-script-prefix 的 Ё 两格）；② 表内码位同样比先后：后写的不带前缀项也覆盖它时，
-- 让 unicode-math 的分族说了算，带前缀的先写者不再生效。
prefixed_range_fam = function(cp, pfx, cur_fam)
  if not symbol_table().by_cp[cp] then return nil end
  local best, best_plain = nil, nil
  for fam, t in pairs(M.range_anchors) do
    local p = t.prefixed_ranges and t.prefixed_ranges[pfx]
    if p and (not best or fam > best) and spec_covers_aliased(p, cp, pfx) then best = fam end
    if (not best_plain or fam > best_plain) and spec_covers(t.range_cps, t.range_classes, cp) then best_plain = fam end
  end
  if best and best_plain and best_plain > best then return nil end
  if later_whole_style(best, pfx, cur_fam) then return nil end
  return best
end

-- 某个样式前缀（sfup / sfit / bfsfup / bfsfit / tt）自己覆盖了这个字吗 → 族号（多个取族号最大 = 最后
-- 声明的）。sans / 等宽链路用（2026-11-16 Phase 4c 批 2b）：**只看这个前缀**——不带前缀项不管 sans / 等宽
-- （决定 4，衬线四种样式才算它的），表内 / 表外码位都认（带前缀的表内码位本包也生效，同 2a 决定 ①）。
pfx_range_fam = function(cp, pfx)
  if not pfx then return nil end
  local best = nil
  for fam, t in pairs(M.range_anchors) do
    local p = t.prefixed_ranges and t.prefixed_ranges[pfx]
    if p and (not best or fam > best) and spec_covers_aliased(p, cp, pfx) then best = fam end
  end
  return best
end

-- sans / 等宽：「整条样式」声明（range=sfup、sfup/{latin}）与「只写码位的前缀」（sfup/{"0416}）谁后写谁赢
-- （2026-11-17 第二轮 bug 2，规则同 2a 的比先后）。两条候选各取族号，谁大返回谁；两个都没有 = nil。
-- cls = 样式类（sf_up / tt …）；pfx = 前缀名（sfup / tt …）；后面可以跟多个码位（mc.char 与归一化后的 base），
-- 哪个码位被前缀覆盖都算。内部用（第 0 级换族与第 1 级找锚共用这一处比较）。
function M.style_anchor_fam(cls, pfx, ...)
  local whole = range_style_anchor(cls)
  local best = whole and whole.fam or nil
  for _, cp in ipairs({...}) do
    local p = cp and pfx and pfx_range_fam(cp, pfx)
    if p and (not best or p > best) then best = p end
  end
  return best
end

-- 被 range 覆盖的表外码位 → 族号（多个取族号最大 = 最后声明的；pfx 为衬线单样式前缀，nil 仅查无前缀；表内码位返回 nil）
local SERIF_RANGE_PFX = {up = true, it = true, bfup = true, bfit = true}
out_of_table_range_fam = function(cp, pfx, cur_fam)
  if symbol_table().by_cp[cp] then return nil end
  if pfx and not SERIF_RANGE_PFX[pfx] then return nil end
  local best = nil
  for fam, t in pairs(M.range_anchors) do
    if (not best or fam > best) and range_covers(t, cp, pfx) then best = fam end
  end
  if later_whole_style(best, pfx, cur_fam) then return nil end
  return best
end

-- range 覆盖的表项里有 \mathalpha，或覆盖的表外码位里有 Unicode 字母（L*）吗（= 含字母；算一次缓存）。
-- 只交运算符 / 符号的 range 为 false，\pn@buildrangeroles 因此一个角色都不建。
local function range_has_letters(t)
  if t.range_letters ~= nil then return t.range_letters end
  local ok = false
  local tbl = symbol_table()
  if t.range_classes and t.range_classes["\\mathalpha"] then
    ok = true                                      -- 整个 \mathalpha 类别交出去：全是字母
  elseif t.range_cps and #t.range_cps > 0 then
    for _, cp in ipairs(tbl.classes["\\mathalpha"] or {}) do
      if range_covers(t, cp) then ok = true; break end
    end
    if not ok then
      for _, iv in ipairs(t.range_cps) do
        if interval_has_out_letter(iv[1], iv[2], tbl) then ok = true; break end
      end
    end
  end
  t.range_letters = ok
  return ok
end

-- "这个 range 字体有没有这一类角色"：字母表名写明的（t.classes，来自 \g__um_mathalph_seq），或按码位 / 类别
-- 交出去而覆盖了字母的（t.range_letters，四类都算：样式命令对它们都起作用）。.sty 建角色、各补字链换锚都用它。
local RANGE_CODEPOINT_CLASSES = {rm = true, it = true, bf = true, bfit = true}
range_class = function(t, cls)
  if not t then return false end
  if t.classes and t.classes[cls] then return true end
  return (RANGE_CODEPOINT_CLASSES[cls] and range_has_letters(t)) or false
end

-- "这个 sans / 等宽样式被哪个 range 字体声明了"（2026-11-10 Phase 4b 批 3c）：返回那个 range 记录（族号在
-- t.fam），没有声明过返回 nil。sans / 等宽的字母表在 Unicode 里只有拉丁 + 数字（粗 sans 另有希腊），
-- `\mathsf{α}`、`\mathtt{α}` 的 α 不在那些字母表里、unicode-math 按裸打放在 family 0 进来，所以锚只能按
-- **样式**找、不能看"字进来时的族"（衬线的 range 锚 M.range_anchors[mc.fam] 是那样找的）。
-- 多个 range 字体声明了同一个字母表时取族号最大的 = 最后声明的（unicode-math 后设的数学码覆盖先设的）。
-- 跟 bf_upright_fam 的取舍一样：只看声明，不管这个字体实际有没有那个字的样子（只给部分字母的子集写法也算）。
-- 2026-11-16 Phase 4c 批 2b（决定 5）：前缀子集里**只写了码位**（range=sfup/{"0400-"04FF}、tt/{"0400-"04FF}）时
-- unicode-math 照样把 sfup / tt 放进字母表列表，但那不是"声明整条样式"——这种字体只当它覆盖的那些码位的锚
-- （pfx_range_fam），不接管其余缺字。写了字母表名（sfup/{latin}）或整个 range=sfup 的照旧。
local RANGE_CLASS_PFX = {rm = "up", it = "it", bf = "bfup", bfit = "bfit",
  sf_up = "sfup", sf_it = "sfit", sf_bfup = "bfsfup", sf_bfit = "bfsfit", tt = "tt"}
local function prefix_codepoints_only(t, cls)
  local pfx = RANGE_CLASS_PFX[cls]
  local p = pfx and t.prefixed_ranges and t.prefixed_ranges[pfx]
  return p ~= nil and not p.names and #p.cps > 0
end
range_style_anchor = function(cls)
  local best
  for fam, t in pairs(M.range_anchors) do
    if t.classes and t.classes[cls] and not prefix_codepoints_only(t, cls)
        and (not best or fam > best.fam) then best = t end
  end
  return best
end

-- 从"交给 unicode-math 的那份 options"（um 写法）记下它实际声明了哪些样式前缀（up / it / bfup / …）。
-- unicode-math 处理 bfup / bfit 的希腊字母表时会因继承机制把 bfsfup / bfsfit 也塞进
-- \g__um_mathalph_seq，那些不是用户写的样式；照单全收会让裸 range=Greek 抢走 sans 的锚
-- （决定 4：三条链不互相借用）。只有 um 写法里写了至少一个样式才启用过滤（不用文字名的文档不受影响）。
local function collect_um_styles(t, opts)
  if type(opts) ~= "string" or opts == "" then return end
  local styles = {}
  local function note(s, kind)
    s = range_trim(s)
    if RANGE_ALPHABET_CLASS[s] and styles[s] ~= "whole" then styles[s] = kind end
  end
  local function one(s)
    s = range_trim(range_strip_braces(s))
    if s == "" then return end
    local left = s:match("^(.-)/(.*)$")
    if left then note(left, "subset") else note(s, "whole") end
  end
  for _, pair in ipairs(range_split(opts, ",")) do
    local key, value = pair:match("^%s*([%w%-_]+)%s*=(.*)$")
    if key == "range" and value then
      for _, sub in ipairs(range_split(range_strip_braces(value), ",")) do one(sub) end
    end
  end
  if next(styles) then t.um_styles = styles end
end

-- \setmathfont 选项串（.sty 传 detokenize 过的）里 range= 键的值（2026-11-20 task-019）。以前 .sty 只看字符串里
-- 有没有 "range" / "mathscr" / "mathcal"：Path=./orange/ 这类路径被当成 range 调用（主公式字体没记下）；
-- range=scr、range=\symscr、range=cal 这些 unicode-math 认的写法又认不出是覆盖了花体（本包默认值把用户的盖掉）。
local function options_range_values(opts)
  local vals = {}
  for _, pair in ipairs(range_split(opts or "", ",")) do
    local key, value = pair:match("^%s*([%w%-_]+)%s*=(.*)$")
    if key == "range" and value then vals[#vals + 1] = value end
  end
  return vals
end
function M.options_have_range(opts)
  tex.sprint(#options_range_values(opts) > 0 and "1" or "0")
end
-- range= 有没有点名字母表 a（"scr" / "cal"）：整条或带前缀子集都算，写法 scr、\mathscr、\symscr 等价；
-- `\mathscr->\mathup` 这种映射看左边（被设的那个字母表）。
function M.range_names_alphabet(opts, a)
  local hit = false
  for _, value in ipairs(options_range_values(opts)) do
    for _, sub in ipairs(range_split(range_strip_braces(value), ",")) do
      local s = range_trim(range_strip_braces(sub))
      s = s:match("^(.-)%->") or s
      s = s:match("^(.-)/") or s
      s = range_trim(s)
      s = s:gsub("^\\math", "")
      s = s:gsub("^\\sym", "")
      if range_trim(s) == a then hit = true end
    end
  end
  tex.sprint(hit and "1" or "0")
end

-- 用户字体选项里带 Scale= 时，本包另建的上下标档（2026-11-20 task-020，opencode 报）：以前在用户选项后面再写一个
-- Scale=0.7 / 0.5，fontspec 后写的赢，用户的缩放被顶掉（\setmathfont[Scale=0.5] 时上标 ℵ 7 pt，比正文还大）；
-- \mathbf 那档干脆不带选项（10 pt 对 5 pt）。做法：.sty 先按原样选项建正文档（Scale=MatchLowercase 之类由 fontspec
-- 自己算），选中它量实际缩放比 r（当前字面字号 / 名义字号），再把选项里的 Scale= 去掉、三档各写 Scale=r、0.7r、0.5r。
-- 输出四个宏：\pn@so@opts（去掉 Scale= 的选项，非空时末尾带逗号）、\pn@so@t（"Scale=r," 或空）、\pn@so@s、\pn@so@ss。
local function scale_num(x)
  local s = string.format("%.6f", x):gsub("0+$", ""):gsub("%.$", "")
  return s
end
function M.emit_scaled_opts(feat, nominal_pt)
  local f = font.getfont(font.current())
  local nom_str = (type(nominal_pt) == "string" and nominal_pt ~= "") and nominal_pt or "10pt"
  if tonumber(nom_str) then nom_str = nom_str .. "pt" end
  local nom = tex.sp(nom_str)
  local r = 1
  if f and f.size and f.size > 0 and nom and nom > 0 then r = f.size / nom end
  if math.abs(r - 1) < 1e-4 then r = 1 end
  local kept = {}
  for _, item in ipairs(range_split(feat or "", ",")) do
    local it = range_trim(item)
    if it ~= "" and it:match("^([%a]+)%s*=") ~= "Scale" then kept[#kept + 1] = it end
  end
  local opts = #kept > 0 and (table.concat(kept, ",") .. ",") or ""
  dbg("scaled opts: ratio %.6f, opts=%s", r, opts)
  local function def(name, val)
    return "\\expandafter\\gdef\\csname " .. name .. "\\endcsname{" .. val .. "}"
  end
  tex.sprint(def("pn@so@opts", opts) .. def("pn@so@t", r == 1 and "" or ("Scale=" .. scale_num(r) .. ","))
    .. def("pn@so@s", scale_num(0.7 * r)) .. def("pn@so@ss", scale_num(0.5 * r)))
end

function M.note_range_font(fam, raw, opts, umopts)
  local t = {fam = fam, raw = raw, opts = opts, classes = {}, range_cps = {}, range_classes = {},
    prefixed_ranges = {}}
  range_parse_options(t, opts)
  collect_um_styles(t, umopts)
  M.range_anchors[fam] = t
  M.mathrm_profiles["r" .. fam] = t
  dbg("range font recorded: fam %d raw=%s opts=%s um=%s", fam, tostring(raw), tostring(opts), tostring(umopts))
end
function M.note_range_alphabet(fam, alpha)
  local t = M.range_anchors[fam]
  local cls = RANGE_ALPHABET_CLASS[alpha]
  -- 文字名写法（批 3）时只认"给 unicode-math 的那份"里真的声明了的样式：unicode-math 在声明
  -- bfup / bfit 的希腊字母表时会顺手把 bfsfup / bfsfits 塞进字母表列表（继承机制），照收会让
  -- 裸 range=Greek 抢走 sans 的锚 —— 决定 4：三条链不互相借用。
  if t and cls and (not t.um_styles or t.um_styles[alpha]) then t.classes[cls] = true end
end
function M.range_has_class(fam, cls)
  local t = M.range_anchors[fam]
  tex.sprint(range_class(t, cls) and "1" or "0")
end
-- 解析 range 字体的搭档（双向：range 字体可能是数学字体也可能是正文字体），存表并输出给 .sty。
function M.resolve_range_companion(fam)
  local t = M.range_anchors[fam]
  if not t then tex.sprint("") return end
  t.companion_name, t.companion_is_backup = M.resolve_anchor_companion(fam, t.raw, "bidir")
  tex.sprint(t.companion_name)
end
-- range 字体的 sans 搭档（2026-11-10 Phase 4b 批 3c）：照 M.resolve_sans_anchor 写，锚换成 range 族 X 的家族名
-- （X 是数学字体时它的 sans 搭档；表外 = 档位后备 M.sans_companion_backup + 门禁，门禁的 own = X 自己）。
-- 用户 \setcompanion[target=sf] 只管 family 0，range 字体用内建表（README：range 字体保留它的内建搭档）。
-- 输出搭档名（.sty 照名字建九档角色族）；没建成 / 空串 = 不建。
function M.resolve_range_sans_anchor(fam)
  local t = M.range_anchors[fam]
  if not t then tex.sprint("") return end
  local famname = M.fam_familyname(fam)
  local hit
  for _, p in ipairs(M.sans_companions) do
    if not hit and famname and norm(p.math) == norm(famname) then hit = p end
  end
  t.sf_companion = hit and hit.sans or M.sans_companion_backup
  t.sf_companion_scale = (hit and hit.scale) or ""
  t.sf_companion_is_backup = hit == nil
  dbg("range sans companion: fam %d family=%s -> %s%s", fam, tostring(famname), t.sf_companion,
      hit and "" or " (off-table backup)")
  tex.sprint(t.sf_companion)
end
-- range 字体的等宽搭档（2026-11-10 Phase 4b 批 3c）：照 M.resolve_mono_anchor，锚换成 range 族 X 的家族名；
-- 表外 = 空串（没有第 1 级，同 family 0）。book = 公式字体是 Book 字重时改用的加载名。
function M.resolve_range_mono_anchor(fam)
  local t = M.range_anchors[fam]
  if not t then tex.sprint("") return end
  local famname = M.fam_familyname(fam)
  local hit
  for _, p in ipairs(M.mono_companions) do
    if not hit and famname and norm(p.math) == norm(famname) then hit = p end
  end
  local name = (hit and hit.mono) or ""
  if name ~= "" and hit.book and family_is_book(fam) then name = hit.book end
  t.mono_companion = name
  t.mono_companion_scale = (hit and hit.scale) or ""
  dbg("range mono companion: fam %d family=%s -> %s", fam, tostring(famname),
      name ~= "" and name or "(off-table: no layer 1)")
  tex.sprint(name)
end
-- 借字缩放（scale=，.sty 建角色族前取，乘进 \pn@bf@scale）：which = "sf" / "tt"；没有 = 空串。
function M.range_anchor_scale(fam, which)
  local t = M.range_anchors[fam]
  tex.sprint((t and t[which .. "_companion_scale"]) or "")
end
-- range 字体本身是不是已经斜 / 粗（是就不再合成，免得双重倾斜 / 加粗）。输出 1/0。
function M.range_face_is(fam, what)
  tex.sprint(M.fam_face_info(fam)[what] and "1" or "0")
end
function M.set_range_role(fam, role, rolefam)
  local t = M.range_anchors[fam]
  if t then t[role] = rolefam end
  dbg("range font fam %d role %s -> fam %d", fam, role, rolefam)
end

function M.set_debug(b)
  M.debug = not not b
end

-- native-style 包选项（2026-11-05，取代 set_native_upright_letters）：.sty 在包加载时调
function M.set_native_style(b)
  M.native = not not b
  dbg("native-style: %s", tostring(M.native))
end

-- 组前缀 sf/ 在 native-style 下被降成 sfup/（2026-11-16 Phase 4c 批 2b，计划决定 8）：.sty 每降一次记一下，
-- 对照表据此断言"降级发生了"（警告本身在 log 里）。
M.sf_group_native = false
function M.note_sf_group_native()
  M.sf_group_native = true
  dbg("range=sf/...: degraded to sfup/... under native-style")
end

-- ===================== 文字名简写（2026-11-17 Phase 4c 批 3）=====================
-- range= 里的文字名：latin / greek / coptic / cyrillic / armenian / georgian / hebrew / cherokee /
-- vai / lineara，三种写法（计划第三节 + 用户 2026-11-17 定）：
--   全小写（greek）= 这种文字的小写字母（Ll）；
--   全大写（GREEK）= 大写字母（Lu）+ 首字母大写形（Lt）；
--   首字母大写（Greek）= 这种文字的全部字母（Lu / Ll / Lt / Lm / Lo 都算）。
--   不分大小写的文字（hebrew / vai / lineara）三种写法都等于全部，不算降级。
-- 范围（2026-11-17 第二轮，用户定）：**Scripts.txt 标这种文字、类别 L* 的全部字母**，不用区块表
-- （拉丁的语音扩展、连字、全角拉丁，希腊的 1D26 这类小体与 2126 欧姆符号，西里尔的 1D2B、1E030 起……都算）；
-- 数学字母区（1D400 等，Scripts.txt 里是 Common）按类别另加（latin / greek）。找不到 Scripts.txt 直接报错
-- （Fail Fast：没有归属数据就没有依据），不静默退化。核对结果见 task-017 的 changes-r2.md。
--
-- 两个用途，都由 .sty 在 \__um_setmathfont:nn 里调：
--   ① unicode-math 0.8r 不认裸文字名（range=Greek 直接报 Missing number，b3 探针），调原函数之前要换掉：
--      · **默认模式**（2026-11-17 第二轮改动一）：裸名字 = **只一条** up/{字母表名} + 符号表内、up/ 名字
--        管不到的码位（intab_extra：Ϝ ϝ ð Ƶ …）+ 衬线四种的数学字母区；带前缀只给一个区间（unicode-math
--        对带前缀的码位整条忽略，多写只多警告，完整覆盖在 rt 那份）。
--        不给 it/ bfup/ bfit/ 的字母表名：字母表声明会让 unicode-math 把缺码位的字母表 remap 成 up（正体
--        普通码位），层 0 直接成功、本包的斜 / 粗斜链轮不到（\mathbfit{a} 连粗都不粗）。也不给主字母的
--        普通码位：码位写进 range 时 unicode-math 把输入字符的 mathcode 直接指到 (X, 同码位)，裸打 α 就成了
--        正体（b3 探针模式 25）。up/ 那条让 \mathrm 拿 X 的正体（模式 29 / 30）。
--      · **native-style** 保持字母表名写法（要和纯 unicode-math 逐格一致）：裸名字 = up/ it/ bfup/ bfit/
--        四条字母表声明 + 表内区块码位 + 衬线数学字母区，带前缀只给字母表名。
--   ② 同一张表也能把名字换成"全部码位"（mode = "rt"）：那份串交给 note_range_font 记 →
--      带前缀的名字按"只写码位"记（批 3 决定：文字名不再算整条样式声明，方案 A）。
-- 表按名字懒建一次（读 Scripts.txt + UnicodeData.txt，第一次用文字名时才付这个钱）。

local SCRIPT_DEFS = {
  latin = {script = "Latin", names = {lower = "latin", upper = "Latin"},
    -- 十种文字都按 Scripts.txt 的归属全收（2026-11-17 第二轮）：数学字母区另加，见下
    math = {{0x1D400, 0x1D49B}, {0x1D5A0, 0x1D66F}, {0x210E, 0x210E}, {0x1D6A4, 0x1D6A5}},
    -- 交给 unicode-math 的那份只含**衬线四种样式**的数学字母区（sans 的 1D5A0–1D66F 不进：
    -- 裸名字只管衬线四种，写进去会让 \mathsf 的字直接落到 range 字体上，违反决定 4）
    math_um = {{0x1D400, 0x1D49B}, {0x210E, 0x210E}, {0x1D6A4, 0x1D6A5}},
    -- up/{latin,Latin} 这类字母表名已经管到的主字母：um 那份不再给它们的普通码位（给了会被
    -- unicode-math 的"降成 up"重映射抢走裸打的斜体码位，见 changes-r2.md）
    name_covers = {{0x0041, 0x005A}, {0x0061, 0x007A}}},
  greek = {script = "Greek", names = {lower = "greek", upper = "Greek"},
    math = {{0x1D6A8, 0x1D7CB}},
    -- 同上：1D756–1D7C9 是粗 sans 希腊，不进 um 那份；1D7CA/B 是粗 digamma（衬线）
    math_um = {{0x1D6A8, 0x1D755}, {0x1D7CA, 0x1D7CB}},
    name_covers = {{0x0391, 0x03A9}, {0x03B1, 0x03C9}, {0x03D0, 0x03D1}, {0x03D5, 0x03D6},
      {0x03F0, 0x03F1}, {0x03F4, 0x03F5}}},
  coptic = {script = "Coptic"},
  cyrillic = {script = "Cyrillic"},
  armenian = {script = "Armenian"},
  georgian = {script = "Georgian"},
  hebrew = {script = "Hebrew"},
  cherokee = {script = "Cherokee"},
  vai = {script = "Vai"},
  lineara = {script = "Linear_A"},
}

-- Scripts.txt 的区间表（第一次用文字名时读一次）。**找不到就报错**（Fail Fast）：文字名的范围就是
-- Scripts.txt 的归属，没有这份数据就没有依据（unicode-data 包），不静默退化。
local script_range_list
local function script_ranges()
  if script_range_list then return script_range_list end
  script_range_list = {}
  local path = kpse.find_file("Scripts.txt")
  if not path then
    error("xenomath: range= 的文字名需要 Unicode 的 Scripts.txt（unicode-data 包）："
      .. "kpse.find_file 没找到，无法确定字母归属")
  end
  local fh = io.open(path, "r")
  if not fh then
    error("xenomath: 打不开 Scripts.txt（" .. tostring(path) .. "），range= 的文字名需要它确定字母归属")
  end
  for line in fh:lines() do
    local body = line:gsub("#.*", "")
    local a, b, s = body:match("^%s*(%x+)%.%.(%x+)%s*;%s*([%a_]+)")
    if a then
      script_range_list[#script_range_list + 1] = {tonumber(a, 16), tonumber(b, 16), s}
    else
      local one, s1 = body:match("^%s*(%x+)%s*;%s*([%a_]+)")
      if one then
        script_range_list[#script_range_list + 1] = {tonumber(one, 16), tonumber(one, 16), s1}
      end
    end
  end
  fh:close()
  table.sort(script_range_list, function(x, y) return x[1] < y[1] end)
  return script_range_list
end

-- 这种文字的全部字母（Scripts.txt 归属 + UnicodeData 类别 L*），升序码位表（懒建）
local SCRIPT_LETTERS = {}
local function script_letters(key)
  if SCRIPT_LETTERS[key] then return SCRIPT_LETTERS[key] end
  local d = SCRIPT_DEFS[key]
  if not d then return nil end
  local acc = {all = {}, upper = {}, lower = {}}
  for _, r in ipairs(script_ranges()) do
    if r[3] == d.script then
      for cp = r[1], r[2] do
        local cat = unicode_cat(cp)
        if cat and cat:sub(1, 1) == "L" then
          acc.all[#acc.all + 1] = cp
          if cat == "Lu" or cat == "Lt" then acc.upper[#acc.upper + 1] = cp
          elseif cat == "Ll" then acc.lower[#acc.lower + 1] = cp end
        end
      end
    end
  end
  for _, k in ipairs({"all", "upper", "lower"}) do table.sort(acc[k]) end
  SCRIPT_LETTERS[key] = acc
  return acc
end

-- 升序码位表 → (区间串, 区间表)：'"0391-"03A9,"03B1' 这种，unicode-math 的 range 写法
local function iv_one_spec(iv)
  if iv[1] == iv[2] then return string.format('"%04X', iv[1]) end
  return string.format('"%04X-"%04X', iv[1], iv[2])
end

local function iv_spec(cps)
  local out = {}
  for _, cp in ipairs(cps) do
    local last = out[#out]
    if last and cp == last[2] + 1 then last[2] = cp else out[#out + 1] = {cp, cp} end
  end
  local parts = {}
  for _, iv in ipairs(out) do parts[#parts + 1] = iv_one_spec(iv) end
  return table.concat(parts, ","), out
end

local function sorted_keys(t)
  local out = {}
  for cp in pairs(t) do out[#out + 1] = cp end
  table.sort(out)
  return out
end

local SCRIPT_ENTRIES = {}

local function script_entry(key)
  if SCRIPT_ENTRIES[key] then return SCRIPT_ENTRIES[key] end
  local d = SCRIPT_DEFS[key]
  if not d then return nil end
  -- 字母（Scripts.txt 归属 + 类别 L*）+ 数学字母区（Common，按类别）；用集合避免相邻来源的重复码位
  local set = {all = {}, upper = {}, lower = {}}
  local function put(t, cp) t[cp] = true end
  local function put_class(cp, cat)
    put(set.all, cp)
    if cat == "Lu" or cat == "Lt" then put(set.upper, cp)
    elseif cat == "Ll" then put(set.lower, cp) end
  end
  for _, cp in ipairs(script_letters(key).all) do put_class(cp, unicode_cat(cp)) end
  -- 交给 unicode-math 的"表内码位"只从这种文字自己的字母里取（2026-11-20 task-019，Antigravity 报）：下面并进来的
  -- d.math 含 sans 数学字母区（1D5A0–1D66F、粗 sans 希腊），以前一起交出去，range=Latin 交数学字体后 \mathsf{a}
  -- 落到 X（违反决定 4：裸名字只管衬线四种）。衬线数学字母区另由 math_um（e.math）交，不靠这里。
  local letters = {}
  for _, k in ipairs({"all", "upper", "lower"}) do letters[k] = sorted_keys(set[k]) end
  local function collect(blk_list)
    for _, blk in ipairs(blk_list or {}) do
      for cp = blk[1], blk[2] do
        local cat = unicode_cat(cp)
        if cat and cat:sub(1, 1) == "L" then put_class(cp, cat) end
      end
    end
  end
  collect(d.math)                                        -- 覆盖范围（rt）：含 sans / 等宽的数学字母区
  local acc = {}
  for _, k in ipairs({"all", "upper", "lower"}) do
    acc[k] = {}
    for cp in pairs(set[k]) do acc[k][#acc[k] + 1] = cp end
    table.sort(acc[k])
  end
  local um_set = {all = {}, upper = {}, lower = {}}
  local function collect_um(blk_list)
    for _, blk in ipairs(blk_list or {}) do
      for cp = blk[1], blk[2] do
        local cat = unicode_cat(cp)
        if cat and cat:sub(1, 1) == "L" then
          put(um_set.all, cp)
          if cat == "Lu" or cat == "Lt" then put(um_set.upper, cp)
          elseif cat == "Ll" then put(um_set.lower, cp) end
        end
      end
    end
  end
  collect_um(d.math_um)                                  -- 给 unicode-math 的：只含衬线四种样式的数学字母区
  local e = {cased = #acc.upper > 0 and #acc.lower > 0, names = d.names,
    spec = {}, math = {}, first = {}, intab = {}, intab_first = {}}
  local ivs, ivs_um, ivs_in = {}, {}, {}
  e.spec.all, ivs.all = iv_spec(acc.all)
  e.spec.upper, ivs.upper = iv_spec(acc.upper)
  e.spec.lower, ivs.lower = iv_spec(acc.lower)
  e.math.all, ivs_um.all = iv_spec(sorted_keys(um_set.all))
  e.math.upper, ivs_um.upper = iv_spec(sorted_keys(um_set.upper))
  e.math.lower, ivs_um.lower = iv_spec(sorted_keys(um_set.lower))
  if not e.cased then
    -- 不分大小写的文字：三种写法都等于全部
    e.spec.upper, e.spec.lower = e.spec.all, e.spec.all
    e.math.upper, e.math.lower = e.math.all, e.math.all
    ivs.upper, ivs.lower = ivs.all, ivs.all
  end
  -- 带前缀写法只交给 unicode-math 一个区间（它对带前缀的码位整条忽略，写全只多几条警告）
  for _, form in ipairs({"all", "upper", "lower"}) do
    local iv = ivs[form] and ivs[form][1]
    e.first[form] = iv and iv_one_spec(iv) or ""
  end
  -- "符号表内的区块码位"（2026-11-17 批 3）：表内字母（希腊的 digamma Ϝ ϝ、变体字母、2126 这类……）
  -- 不在 unicode-math 的字母表行里，必须写成码位才会像"手写码位区间"一样生效；默认模式的裸名字就交给它
  -- （带前缀时取第一个当占位），native 的字母表名写法也拿它补。
  do
    local tbl = symbol_table()
    local in_all, in_up, in_low = {}, {}, {}
    local ex_all, ex_up, ex_low = {}, {}, {}
    local function name_covers(cp)
      for _, iv in ipairs(d.name_covers or {}) do
        if cp >= iv[1] and cp <= iv[2] then return true end
      end
      return false
    end
    for _, cp in ipairs(letters.all) do
      if tbl.by_cp[cp] then
        in_all[#in_all + 1] = cp
        if not name_covers(cp) then ex_all[#ex_all + 1] = cp end
      end
    end
    for _, cp in ipairs(letters.upper) do
      if tbl.by_cp[cp] then
        in_up[#in_up + 1] = cp
        if not name_covers(cp) then ex_up[#ex_up + 1] = cp end
      end
    end
    for _, cp in ipairs(letters.lower) do
      if tbl.by_cp[cp] then
        in_low[#in_low + 1] = cp
        if not name_covers(cp) then ex_low[#ex_low + 1] = cp end
      end
    end
    e.intab.all, ivs_in.all = iv_spec(in_all)
    e.intab.upper, ivs_in.upper = iv_spec(in_up)
    e.intab.lower, ivs_in.lower = iv_spec(in_low)
    e.intab_extra = {all = iv_spec(ex_all), upper = iv_spec(ex_up), lower = iv_spec(ex_low)}
    if not e.cased then
      e.intab.upper, e.intab.lower = e.intab.all, e.intab.all
      e.intab_extra.upper, e.intab_extra.lower = e.intab_extra.all, e.intab_extra.all
      ivs_in.upper, ivs_in.lower = ivs_in.all, ivs_in.all
    end
    for _, form in ipairs({"all", "upper", "lower"}) do
      local iv = ivs_in[form] and ivs_in[form][1]
      e.intab_first[form] = iv and iv_one_spec(iv) or ""
    end
  end
  if e.names then
    e.names.both = e.names.lower .. "," .. e.names.upper
  end
  SCRIPT_ENTRIES[key] = e
  dbg("script %s: %d letters (%d upper / %d lower), %s", key, #acc.all, #acc.upper, #acc.lower,
      e.cased and "cased" or "uncased")
  return e
end

-- 三种写法的名字 → {key, form}；全小写 = lower、首字母大写 = cap、全大写 = upper
local SCRIPT_FORMS
local function script_forms()
  if SCRIPT_FORMS then return SCRIPT_FORMS end
  SCRIPT_FORMS = {}
  for key in pairs(SCRIPT_DEFS) do
    SCRIPT_FORMS[key] = {key = key, form = "lower"}
    SCRIPT_FORMS[key:sub(1, 1):upper() .. key:sub(2)] = {key = key, form = "cap"}
    SCRIPT_FORMS[key:upper()] = {key = key, form = "upper"}
  end
  return SCRIPT_FORMS
end

-- 名字 → 改写结果。prefix == ""：裸写法，返回完整的替换串（可以是逗号分隔的多项）；
-- prefix ~= ""：带前缀写法，返回**子集**的替换（"{greek,Greek}" / "{"0400-"052F,...}"）。
-- mode = "rt"：不论在不在符号表里都给全部码位（给 note_range_font 记的用）。
-- 返回 nil = 不是文字名；第二个返回值 = native-style 下要警告（全大写名降成大写）。
local function script_rewrite(name, prefix, native, mode)
  local f = script_forms()[name]
  if not f then return nil end
  local e = script_entry(f.key)
  if not e then return nil end
  -- 首字母大写 = 全部字母（默认模式）；native-style 下回 unicode-math 原义 = 只管大写（决定 8，不警告）
  local form = f.form
  if form == "cap" then form = native and "upper" or "all" end
  if not e.cased then form = "all" end
  local degrade = native and e.cased and f.form == "upper"
  if mode == "rt" then
    return e.spec[form], false
  end
  local names = e.names
    and (form == "upper" and e.names.upper or form == "lower" and e.names.lower or e.names.both)
  if prefix == "" then
    if native and names then
      -- native-style：字母表名（回 unicode-math 原义），补表内区块码位 + 衬线数学字母区
      local parts = {}
      for _, st in ipairs({"up", "it", "bfup", "bfit"}) do
        parts[#parts + 1] = st .. "/{" .. names .. "}"
      end
      if e.intab[form] ~= "" then parts[#parts + 1] = e.intab[form] end
      if e.math[form] ~= "" then parts[#parts + 1] = e.math[form] end
      return table.concat(parts, ","), degrade
    end
    if names then
      -- 默认模式（2026-11-17 第二轮改动一）：给码位 + **一条 up/ 字母表名**，不给 it/ bfup/ bfit/ 的名字。
      -- 为什么还要 up/ 那条：正文字体缺数学码位时 unicode-math 会把字母表 remap 成 up（正体普通码位），
      -- 裸打的斜体码位就被抢走（\mathbfit{a} 连粗都不粗）；只给 up/ 时斜 / 粗 / 粗斜走本包的
      -- styled_range_fam + X 自己的真字面，\mathrm 仍拿 X 的正体（两条都要，见 b3 探针模式 29/30）。
      -- 码位部分只给"符号表内、且 up/ 名字管不到的"（Ϝ ϝ ð Ƶ …）：主字母（a-z/A-Z、希腊主字母 + ϑ ϴ ϕ 等变体）
      -- 由 up/ 那条管，再给普通码位会把裸打的斜体码位换成正体。
      local parts = {}
      parts[#parts + 1] = "up/{" .. names .. "}"
      if e.intab_extra[form] ~= "" then parts[#parts + 1] = e.intab_extra[form] end
      if e.math[form] ~= "" then parts[#parts + 1] = e.math[form] end
      return table.concat(parts, ","), degrade
    end
    -- 表外文字：全部码位区间（unicode-math 只负责分族，字进本包的换族逻辑）
    return e.spec[form], degrade
  end
  -- 带前缀：只回**子集内容**（不带花括号，.sty 会整体包一层）
  if native and names then return names, degrade end
  -- 默认模式：unicode-math 对带前缀的码位整条忽略，给一个区间占位即可（有表内码位就给那个）
  if e.intab_first[form] ~= "" then return e.intab_first[form], degrade end
  return e.first[form], degrade
end

-- .sty 侧接口：把改写结果和"要不要警告"写回两个 TeX 宏（用 \csname 免得名字里的 _ 受 catcode 影响）。
function M.emit_script_rewrite(name, prefix, native, mode)
  local out, degrade = script_rewrite(name, prefix, native == true, mode)
  tex.sprint("\\expandafter\\gdef\\csname g_pn_scrres_tl\\endcsname{" .. (out or "") .. "}"
    .. "\\expandafter\\gdef\\csname g_pn_scrdeg_tl\\endcsname{" .. (degrade and "1" or "") .. "}")
end

-- range 里的希腊字母命令 → 码位（2026-11-20 Phase 4c 批 4，用户定：\alpha 跟写码位 "03B1 一样，大写同理）。
-- s = \detokenize 过的整串 features（控制词后面带一个空格）。命令不在 unicode-math 符号表里、而表里有
-- \mup<名> 或 \up<名> 时换成**那个表项的码位**（"03B1）；其余原样。一个都没换时回空串，.sty 就不动原 features。
-- 换码位、不换成 \mupalpha 表名：带前缀子集（it/{\alpha}）里 unicode-math 把内容当字母表名展开，表名在导言区
-- 还没定义（Undefined control sequence，探针模式 25 / 26）；码位在所有位置都认。
-- 2026-11-20 task-020：字母表名的命令写法 \mathbfup / \symbfup / \symit/{…} 换成裸名 bfup / it/{…}。unicode-math 自己
-- 解析 range 时就剥掉 \math / \sym（两种写法对它等价），本包后面几处解析（样式前缀、整条样式、文字名、sf/ 拆写）
-- 只认裸名——以前 range=\mathbfup 时 \mathbf{\alpha} 留在公式字体、range=\symit/{"0416} 整条不生效。
-- 只换字母表名：\mathalpha / \mathbin 这类数学类别原样留着。
local UM_ALPHABET_NAMES = {}
for _, a in ipairs({"up", "it", "bb", "bbit", "scr", "cal", "bfcal", "frak", "tt", "sfup", "sfit",
    "bfup", "bfit", "bfscr", "bffrak", "bfsfup", "bfsfit", "sf", "bf", "bfsf"}) do
  UM_ALPHABET_NAMES[a] = true
end
function M.emit_range_cmd_alias(s)
  local tbl = symbol_table()
  local changed = false
  local out = s:gsub("\\(%a+) ?", function(name)
    local alpha = name:match("^math(%a+)$") or name:match("^sym(%a+)$")
    if alpha and UM_ALPHABET_NAMES[alpha] then
      changed = true
      dbg("range: \\%s -> %s", name, alpha)
      return alpha
    end
    if tbl.by_cmd["\\" .. name] then return nil end
    for _, pre in ipairs({"mup", "up"}) do
      local cs = "\\" .. pre .. name
      local cp = tbl.by_cmd[cs]
      if cp then
        changed = true
        dbg("range: \\%s -> %s = U+%04X", name, cs, cp)
        return string.format('"%04X', cp)
      end
    end
    return nil
  end)
  -- 带前缀子集里的符号命令（it/{\partial}、up/{Latin,\partial}、sf/\sqrt）也换成码位（2026-11-23 task-027 冷审第九轮，用户定）：
  -- unicode-math 把前缀后面的内容当字母表名 / 码位解析，写命令它自己就报错（Missing \endcsname；\sqrt 致命停机）。
  -- 不带前缀的命令 unicode-math 认（range={Greek,\sqrt}），上面原样留着；这里只动"前缀/"后面紧跟的花括号组或单个命令。
  local function cmds_to_cp(body)
    return (body:gsub("\\(%a+) ?", function(name)
      local cp = tbl.by_cmd["\\" .. name]
      if cp then
        changed = true
        dbg("range: \\%s in a style prefix -> U+%04X", name, cp)
        return string.format('"%04X', cp)
      end
      return nil
    end))
  end
  out = out:gsub("(%a+/)(%b{})", function(pfx, body) return pfx .. cmds_to_cp(body) end)
  out = out:gsub("(%a+/)(\\%a+ ?)", function(pfx, cmd) return pfx .. cmds_to_cp(cmd) end)
  tex.sprint("\\expandafter\\gdef\\csname g_pn_cmdres_tl\\endcsname{" .. (changed and out or "") .. "}")
end

-- native-style 下全大写文字名降级的标记（对照表据此断言，警告本身在 log 里）
M.script_native = false
function M.note_script_native()
  M.script_native = true
  dbg("script name: all-uppercase form degraded to uppercase-only under native-style")
end

local enabled = false
function M.enable()
  if enabled then return end
  enabled = true
  luatexbase.add_to_callback("pre_mlist_to_hlist_filter",
    function(head) return walk(head) end,
    "xenomath.mathfallback")
end

-- 一次性探针用：找出丢弃公式里第一个 math_char 的 fam，供 .sty 侧的
-- \pn@probealphabetfam 探测 \mathrm/\mathit/\mathbf 各自专属族号（运行时探测，不硬编码，
-- 见 .sty 内 \pn@probealphabetfam 的完整说明与 known_pits.md）。与 M.enable() 注册的真正
-- 重指回调（"xenomath.mathfallback"）在同一个 pre_mlist_to_hlist_filter 事件上共存，
-- 互不影响——探针用的字符是原生字符（有真实覆盖），重指回调对它是层0直接放行。
M.__captured_fam = nil
function M.__capture_next_fam(head)
  for n in node.traverse(head) do
    local id = n.id
    if id == NOAD or id == ACCENT or id == RADICAL then
      local v = n.nucleus
      if v and v.id == MATH_CHAR then
        M.__captured_fam = v.fam
        return head
      end
    end
  end
  return head
end
