thirddata                            = thirddata or {}
thirddata.zhpunc                     = thirddata.zhpunc or {}
thirddata.zhpunc.pangu_enabled       = thirddata.zhpunc.pangu_enabled ~= false
thirddata.zhpunc.shift_enabled       = thirddata.zhpunc.shift_enabled ~= false
thirddata.zhpunc.penalty_enabled     = thirddata.zhpunc.penalty_enabled ~= false
thirddata.zhpunc.punctuation_enabled = thirddata.zhpunc.punctuation_enabled ~= false
thirddata.zhpunc.debug               = thirddata.zhpunc.debug or false
thirddata.zhpunc.hangjian            = false
thirddata.zhpunc.model               = thirddata.zhpunc.model or "kaiming"   -- 默认开明
thirddata.zhpunc.space_quad          = thirddata.zhpunc.space_quad or 0.5
thirddata.zhpunc.ybaselineshift      = thirddata.zhpunc.ybaselineshift or 0
thirddata.zhpunc.hangjian_shift      = thirddata.zhpunc.hangjian_shift or 0.4
thirddata.zhpunc.debug_pangu         = thirddata.zhpunc.debug_pangu or false
thirddata.zhpunc.debug_shift         = thirddata.zhpunc.debug_shift or false
thirddata.zhpunc.debug_penalty       = thirddata.zhpunc.debug_penalty or false
thirddata.zhpunc.debug_punctuation   = thirddata.zhpunc.debug_punctuation or false
thirddata.zhpunc.latinpunct_default  = thirddata.zhpunc.latinpunct_default or "auto"
thirddata.vtypeset                   = thirddata.vtypeset or {}
thirddata.vtypeset.appended          = thirddata.vtypeset.appended or false

local zhpunc = thirddata.zhpunc
local debug_flags = {
    pangu       = "debug_pangu",
    shift       = "debug_shift",
    penalty     = "debug_penalty",
    punctuation = "debug_punctuation",
}

-- 所有分类调试信息统一从这里输出，保持开关、前缀和格式一致。
local function debug_log(category, format, ...)
    local flag = debug_flags[category]
    if not flag or not zhpunc[flag] then return end
    print(string.format("[zhpunc:%s] " .. format, category, ...))
end

function thirddata.zhpunc.setdebugpangu(flag)
    thirddata.zhpunc.debug_pangu = flag and true or false
end

function thirddata.zhpunc.setdebugshift(flag)
    thirddata.zhpunc.debug_shift = flag and true or false
end

function thirddata.zhpunc.setdebugpenalty(flag)
    thirddata.zhpunc.debug_penalty = flag and true or false
end

function thirddata.zhpunc.setdebugpunctuation(flag)
    thirddata.zhpunc.debug_punctuation = flag and true or false
end

function thirddata.zhpunc.setpangu(flag)
    thirddata.zhpunc.pangu_enabled = flag and true or false
end

function thirddata.zhpunc.setshift(flag)
    thirddata.zhpunc.shift_enabled = flag and true or false
end

function thirddata.zhpunc.setpenalty(flag)
    thirddata.zhpunc.penalty_enabled = flag and true or false
end

function thirddata.zhpunc.setpunctuation(flag)
    thirddata.zhpunc.punctuation_enabled = flag and true or false
end

-- 设置共享引号的全局策略：auto / cjk / latin
function thirddata.zhpunc.set_latinpunct_default(v)
    v = tostring(v or ""):lower()
    if v == "auto" or v == "" then
        thirddata.zhpunc.latinpunct_default = "auto"
    elseif v == "cjk" or v == "no" or v == "false" or v == "0" then
        thirddata.zhpunc.latinpunct_default = false
    elseif v == "latin" or v == "yes" or v == "true" or v == "1" then
        thirddata.zhpunc.latinpunct_default = true
    else
        thirddata.zhpunc.latinpunct_default = "auto"
    end
end

-- 用户扩展符号类别存储
thirddata.zhpunc.user_classes          = {}  -- 用户定义的类别
thirddata.zhpunc.user_char_class       = {}  -- 字符类别映射：{char=class_name}
thirddata.zhpunc.user_kern             = {}  -- 字符级 kern 覆盖：{char=boolean}
thirddata.zhpunc.user_hangjian         = {}  -- 用户定义的行间标点：{char=true}
thirddata.zhpunc.user_rotate           = {}  -- 用户定义的旋转标点：{char=true}
thirddata.zhpunc.user_protrude_left    = {}  -- 用户定义的行首凸排符号：{char=true}
thirddata.zhpunc.user_protrude_right   = {}  -- 用户定义的行尾凸排符号：{char=true}
thirddata.zhpunc.user_prebreakpenalty  = {}  -- 用户定义的前断行罚值：{char=number}
thirddata.zhpunc.user_postbreakpenalty = {}  -- 用户定义的后断行罚值：{char=number}
thirddata.zhpunc.user_quad             = {}  -- 用户定义的占位角数：{char=1/0.5/2}
thirddata.zhpunc.user_space            = {}  -- 用户定义的前、后加空角数：{char={before=,after=}}

local user_space_ref        = zhpunc.user_space
local user_quad_ref         = zhpunc.user_quad
local user_char_class       = zhpunc.user_char_class
local user_kern             = zhpunc.user_kern
local user_hangjian         = zhpunc.user_hangjian
local user_rotate           = zhpunc.user_rotate
local user_protrude_left    = zhpunc.user_protrude_left
local user_protrude_right   = zhpunc.user_protrude_right
local user_prebreakpenalty  = zhpunc.user_prebreakpenalty
local user_postbreakpenalty = zhpunc.user_postbreakpenalty

local _

-- 标点模式配置
local quanjiao, kaiming, banjiao, yuanyang, japanese =
    "quanjiao", "kaiming", "banjiao", "yuanyang", "japanese"

local hlist_id   = nodes.nodecodes.hlist
local vlist_id   = nodes.nodecodes.vlist
local penalty_id = nodes.nodecodes.penalty
local rule_id    = nodes.nodecodes.rule
local glyph_id   = nodes.nodecodes.glyph --node.id ('glyph')
local glue_id    = nodes.nodecodes.glue
local kern_id    = nodes.nodecodes.kern

local node_traverse     = node.traverse
local node_tail         = node.tail
local node_hpack        = node.hpack
local node_insertbefore = node.insertbefore
local node_insertafter  = node.insertafter
local nodes_pool_kern   = nodes.pool.kern
local node_new          = node.new
local node_copy         = node.copy
local node_copylist     = node.copylist
local node_remove       = node.remove
local node_free         = node.free

local disc_id            = nodes.nodecodes.disc
local tonode             = nodes.tonode
local nodes_setfont      = nodes.setfont
local nodes_getattribute = nodes.getattribute
local nodes_setattribute = nodes.setattribute
local nuts_getprop       = nodes.nuts.getprop
local nuts_setprop       = nodes.nuts.setprop
local nuts_getdisc       = nodes.nuts.getdisc

local function nuts_getattribute(n, a)
    return nodes_getattribute(tonode(n), a)
end
local function nuts_setattribute(n, a, v)
    return nodes_setattribute(tonode(n), a, v)
end
local function nuts_setfont(n, f)
    return nodes_setfont(tonode(n), f)
end

local nodes_tasks_appendaction = nodes.tasks.appendaction

-- =========================================================
-- 字体与盘古配置
-- =========================================================
local fonthashes = fonts.hashes
local fontdata   = fonthashes.identifiers --字体身份表
local quads      = fonts.hashes.quads

local TYPE_NONE  = 0   -- 结构性哨兵（字体切换标记 char=0 等），不参与分类
local TYPE_CJK   = 1
local TYPE_WEST  = 2   -- 西文 / 数字（盘古之白的西文侧）
local TYPE_PUNCT = 3
local TYPE_OTHER = 4   -- 兜底：不参与盘古（ZWJ、emoji、韩文、★…）

local KANJISKIP_SUBTYPE  = 999
local XKANJISKIP_SUBTYPE = 998
local INTERCHAR_SUBTYPE  = 17  -- scrp-cjk 的 intercharacter glue

-- 插入规则表：[prev_type][cur_type] → glue 类型
-- 五态：cjk（汉字）、west（西文/数字）、punct（标点）、other（兜底，不插胶）、none（哨兵）
--   cjk  - cjk  → kanji   汉字之间（k_em = 0 时实际不插）
--   cjk  - west → xkanji  汉字与西文/数字之间（盘古之白）
--   west - cjk  → xkanji  西文/数字与汉字之间（盘古之白）
--   *    - punct → false  标点边界不插，归 zhpunc
--   other        → 无键，查表返回 nil → 不插（ZWJ、emoji、韩文等）
local insert_rules = {
    [TYPE_CJK]   = { [TYPE_CJK] = "kanji",  [TYPE_WEST] = "xkanji", [TYPE_PUNCT] = false },
    [TYPE_WEST]  = { [TYPE_CJK] = "xkanji", [TYPE_PUNCT] = false },
    [TYPE_PUNCT] = { [TYPE_PUNCT] = false },
}

local kanji_glue_template, xkanji_glue_template
local lastfont, kanji_glue, xkanji_glue, templates_dirty = false

-- 标点缓存数据
-- 改进：使用字体名称+字号作为key，避免font ID动态变化导致的缓存无限增长
-- 结构：{cache_key={char={l_kern=, r_kern=, one_side_space=}}, quad=}
thirddata.zhpunc.puncs_font = {}

-- 获取符号的类别（优先用户定义，其次默认）
-- 检查符号是否为行间标点（优先用户定义）
-- 检查符号是否需要旋转（优先用户定义）
-- 检查符号是否需要行首凸排（优先用户定义）
-- 检查符号是否需要行尾凸排（优先用户定义）
-- 检查符号是否行首禁排（优先用户定义）
-- 检查符号是否行尾禁排（优先用户定义）
-- 字符级类别缓存：char -> 类别名 | false（false 表示"无类别"）
-- 所有修改 user_char_class 的接口都调用 clear_punc_cache()
-- font_id_to_key: font_id → cache_key 直查缓存；字体注册后参数不变，可安全长期缓存
local char_type_cache  = {}
local char_shift_cache = {}
local char_class_cache = {}
local char_info_cache  = {}
local font_id_to_key   = {}

-- 标点分类（按 LuaTeX-ja 的字符类别划分）
local puncs_open        = 'open'        -- 始め括弧類，如《
local puncs_close       = 'close'       -- 終わり括弧類，如》
local puncs_hyphen      = 'hyphen'      -- ハイフン類
local puncs_separator   = 'separator'   -- 区切り約物，如！？
local puncs_middle      = 'middle'      -- 中点類，如・：；
local puncs_fullstop    = 'fullstop'    -- 句点類，如。．
local puncs_comma       = 'comma'       -- 読点類，如、，
local puncs_inseparable = 'inseparable' -- 分離禁止文字，如—…‥
local puncs_iteration   = 'iteration'   -- 繰返し記号，kern=no
local puncs_longvowel   = 'longvowel'   -- 長音記号，  kern=no
local puncs_smallkana   = 'smallkana'   -- 小書きの仮名，kern=no
local puncs_prefix      = 'prefix'      -- 前置省略記号，kern=no
local puncs_postfix     = 'postfix'     -- 後置省略記号，kern=no
local puncs_dakuten     = 'dakuten'     -- 浊点（额外保留）
local puncs_no          = 'puncs_no'    -- 非标点的可视结点

-- 各类别的默认断行罚值与是否参与标点字形处理
local class_defaults = {
    [puncs_open]        = { pre = 0,     post = 10000, kern = true  },
    [puncs_close]       = { pre = 10000, post = 0,     kern = true  },
    [puncs_hyphen]      = { pre = 10000, post = 0,     kern = true  },
    [puncs_separator]   = { pre = 10000, post = 0,     kern = true  },
    [puncs_middle]      = { pre = 10000, post = 0,     kern = true  },
    [puncs_fullstop]    = { pre = 10000, post = 0,     kern = true  },
    [puncs_comma]       = { pre = 10000, post = 0,     kern = true  },
    [puncs_inseparable] = { pre = 10000, post = 10000, kern = true  },
    [puncs_iteration]   = { pre = 10000, post = 0,     kern = false },
    [puncs_longvowel]   = { pre = 10000, post = 0,     kern = false },
    [puncs_smallkana]   = { pre = 10000, post = 0,     kern = false },
    [puncs_prefix]      = { pre = 0,     post = 10000, kern = false },
    [puncs_postfix]     = { pre = 10000, post = 0,     kern = false },
    [puncs_dakuten]     = { pre = 10000, post = 0,     kern = true  },
}

-- 所有字符的类别映射
local puncs = {
    -- 始め括弧類
    [0x2018] = puncs_open, -- ‘
    [0x201C] = puncs_open, -- “
    [0x00AB] = puncs_open, -- «
    [0x2985] = puncs_open, -- ｟
    [0x3008] = puncs_open, -- 〈
    [0x300A] = puncs_open, -- 《
    [0x300C] = puncs_open, -- 「
    [0x300E] = puncs_open, -- 『
    [0x3010] = puncs_open, -- 【
    [0x3014] = puncs_open, -- 〔
    [0x3016] = puncs_open, -- 〖
    [0x3018] = puncs_open, -- 〘
    [0x301A] = puncs_open, -- 〚
    [0x301D] = puncs_open, -- 〝
    [0xFF08] = puncs_open, -- （
    [0xFF3B] = puncs_open, -- ［
    [0xFF5B] = puncs_open, -- ｛
    [0x0028] = puncs_open, -- ( 半角
    [0x005B] = puncs_open, -- [ 半角
    [0x007B] = puncs_open, -- { 半角
    [0xFF62] = puncs_open, -- ｢ 半角
--  [0x2039] = puncs_open, -- ‹  [补 非全半]
--  [0xFE17] = puncs_open, -- ︗  [补 全角宽]
--  [0xFE35] = puncs_open, -- ︵  [补 全角宽]
--  [0xFE37] = puncs_open, -- ︷  [补 全角宽]
--  [0xFE39] = puncs_open, -- ︹  [补 全角宽]
--  [0xFE3B] = puncs_open, -- ︻  [补 全角宽]
--  [0xFE3D] = puncs_open, -- ︽  [补 全角宽]
--  [0xFE3F] = puncs_open, -- ︿  [补 全角宽]
--  [0xFE41] = puncs_open, -- ﹁  [补 全角宽]
--  [0xFE43] = puncs_open, -- ﹃  [补 全角宽]

    -- 終わり括弧類
    [0x2019] = puncs_close, -- ’
    [0x201D] = puncs_close, -- ”
    [0x00BB] = puncs_close, -- »
    [0x2986] = puncs_close, -- ｠
    [0x3009] = puncs_close, -- 〉
    [0x300B] = puncs_close, -- 》
    [0x300D] = puncs_close, -- 」
    [0x300F] = puncs_close, -- 』
    [0x3011] = puncs_close, -- 】
    [0x3015] = puncs_close, -- 〕
    [0x3017] = puncs_close, -- 〗
    [0x3019] = puncs_close, -- 〙
    [0x301B] = puncs_close, -- 〛
    [0x301E] = puncs_close, -- 〞
    [0x301F] = puncs_close, -- 〟
    [0xFF09] = puncs_close, -- ）
    [0xFF3D] = puncs_close, -- ］
    [0xFF5D] = puncs_close, -- ｝
    [0x0029] = puncs_close, -- ) 半角
    [0x005D] = puncs_close, -- ] 半角
    [0x007D] = puncs_close, -- } 半角
    [0xFF63] = puncs_close, -- ｣ 半角
--  [0x203A] = puncs_close, -- ›  [补 非全半]
--  [0xFE18] = puncs_close, -- ︘  [补 全角宽]
--  [0xFE36] = puncs_close, -- ︶  [补 全角宽]
--  [0xFE38] = puncs_close, -- ︸  [补 全角宽]
--  [0xFE3A] = puncs_close, -- ︺  [补 全角宽]
--  [0xFE3C] = puncs_close, -- ︼  [补 全角宽]
--  [0xFE3E] = puncs_close, -- ︾  [补 全角宽]
--  [0xFE40] = puncs_close, -- ﹀  [补 全角宽]
--  [0xFE42] = puncs_close, -- ﹂  [补 全角宽]
--  [0xFE44] = puncs_close, -- ﹄  [补 全角宽]

    -- ハイフン類
    [0x2010] = puncs_hyphen, -- ‐
    [0x2013] = puncs_hyphen, -- –
    [0xFF5E] = puncs_hyphen, -- ～
    [0x301C] = puncs_hyphen, -- 〜
    [0x3030] = puncs_hyphen, -- 〰
    [0x30A0] = puncs_hyphen, -- ゠
    [0xFF0F] = puncs_hyphen, -- ／
    [0xFF3C] = puncs_hyphen, -- ＼
    [0xFF5C] = puncs_hyphen, -- ｜
    [0x002D] = puncs_hyphen, -- - 半角
    [0x002F] = puncs_hyphen, -- / 半角
    [0x005C] = puncs_hyphen, -- \ 半角
    [0x007C] = puncs_hyphen, -- | 半角
    [0x007E] = puncs_hyphen, -- ~ 半角
    [0xFF70] = puncs_hyphen, -- ｰ 半角
--  [0x2011] = puncs_hyphen, -- ‑  [补 非全半]
--  [0x2212] = puncs_hyphen, -- −  [补 非全半]

    -- 区切り約物
    [0xFF01] = puncs_separator, -- ！
    [0xFF1F] = puncs_separator, -- ？
    [0x203C] = puncs_separator, -- ‼
    [0x2047] = puncs_separator, -- ⁇
    [0x2048] = puncs_separator, -- ⁈
    [0x2049] = puncs_separator, -- ⁉
    [0x0021] = puncs_separator, -- ! 半角
    [0x003F] = puncs_separator, -- ? 半角

    -- 中点類
    [0x30FB] = puncs_middle, -- ・
    [0xFF1A] = puncs_middle, -- ：
    [0xFF1B] = puncs_middle, -- ；
    [0xFE13] = puncs_middle, -- ︓
    [0xFE14] = puncs_middle, -- ︔
    [0x003A] = puncs_middle, -- : 半角
    [0x003B] = puncs_middle, -- ; 半角
    [0x00B7] = puncs_middle, -- · 半角
    [0xFF65] = puncs_middle, -- ･ 半角
--  [0x2027] = puncs_middle, -- ‧  [补 非全半]

    -- 句点類
    [0x3002] = puncs_fullstop, -- 。
    [0xFF0E] = puncs_fullstop, -- ．
    [0x002E] = puncs_fullstop, -- . 半角
    [0xFF61] = puncs_fullstop, -- ｡ 半角
--  [0xFE12] = puncs_fullstop, -- ︒  [补 全角宽]
--  [0xFE15] = puncs_fullstop, -- ︕  [补 全角宽]
--  [0xFE16] = puncs_fullstop, -- ︖  [补 全角宽]

    -- 読点類
    [0x3001] = puncs_comma, -- 、
    [0xFF0C] = puncs_comma, -- ，
    [0xFE10] = puncs_comma, -- ︐
    [0xFE11] = puncs_comma, -- ︑
    [0x002C] = puncs_comma, -- , 半角
    [0xFF64] = puncs_comma, -- ､ 半角

    -- 分離禁止文字
    [0x2014] = puncs_inseparable, -- —
    [0x2015] = puncs_inseparable, -- ―
    [0x2500] = puncs_inseparable, -- ─
    [0xFE31] = puncs_inseparable, -- ︱
    [0xFE32] = puncs_inseparable, -- ︲
    [0xFF0D] = puncs_inseparable, -- －
    [0x2026] = puncs_inseparable, -- …
    [0x2025] = puncs_inseparable, -- ‥
    [0x3033] = puncs_inseparable, -- 〳
    [0x3034] = puncs_inseparable, -- 〴
    [0x3035] = puncs_inseparable, -- 〵
--  [0xFE19] = puncs_inseparable, -- ︙  [补 全角宽]
--  [0x22EF] = puncs_inseparable, -- ⋯  [补 非全半]
--  [0x22EE] = puncs_inseparable, -- ⋮  [补 非全半]
--  [0x22F1] = puncs_inseparable, -- ⋱  [补 非全半]

    -- 繰返し記号（kern=no）
    [0x3005] = puncs_iteration, -- 々
    [0x3006] = puncs_iteration, -- 〆
    [0x303B] = puncs_iteration, -- 〻
    [0x309D] = puncs_iteration, -- ゝ
    [0x309E] = puncs_iteration, -- ゞ
    [0x30FD] = puncs_iteration, -- ヽ
    [0x30FE] = puncs_iteration, -- ヾ

    -- 長音記号（kern=no）
    [0x30FC] = puncs_longvowel, -- ー

    -- 小書きの仮名（kern=no）
    [0x3041] = puncs_smallkana, -- ぁ
    [0x3043] = puncs_smallkana, -- ぃ
    [0x3045] = puncs_smallkana, -- ぅ
    [0x3047] = puncs_smallkana, -- ぇ
    [0x3049] = puncs_smallkana, -- ぉ
    [0x3063] = puncs_smallkana, -- っ
    [0x3083] = puncs_smallkana, -- ゃ
    [0x3085] = puncs_smallkana, -- ゅ
    [0x3087] = puncs_smallkana, -- ょ
    [0x308E] = puncs_smallkana, -- ゎ
    [0x3095] = puncs_smallkana, -- ゕ
    [0x3096] = puncs_smallkana, -- ゖ
    [0x30A1] = puncs_smallkana, -- ァ
    [0x30A3] = puncs_smallkana, -- ィ
    [0x30A5] = puncs_smallkana, -- ゥ
    [0x30A7] = puncs_smallkana, -- ェ
    [0x30A9] = puncs_smallkana, -- ォ
    [0x30C3] = puncs_smallkana, -- ッ
    [0x30E3] = puncs_smallkana, -- ャ
    [0x30E5] = puncs_smallkana, -- ュ
    [0x30E7] = puncs_smallkana, -- ョ
    [0x30EE] = puncs_smallkana, -- ヮ
    [0x30F5] = puncs_smallkana, -- ヵ
    [0x30F6] = puncs_smallkana, -- ヶ

    -- 前置省略記号（kern=no）
    [0xFFE5] = puncs_prefix, -- ￥
    [0xFFE1] = puncs_prefix, -- ￡
    [0xFF04] = puncs_prefix, -- ＄
    [0xFF03] = puncs_prefix, -- ＃
    [0x20AC] = puncs_prefix, -- €
    [0x2116] = puncs_prefix, -- №

    -- 後置省略記号（kern=no）
    [0x00B0] = puncs_postfix, -- °
    [0x2032] = puncs_postfix, -- ′
    [0x2033] = puncs_postfix, -- ″
    [0x2103] = puncs_postfix, -- ℃
    [0x00A2] = puncs_postfix, -- ¢
    [0x2030] = puncs_postfix, -- ‰
    [0x2113] = puncs_postfix, -- ℓ
    [0x33CB] = puncs_postfix, -- ㏋
    [0x3303] = puncs_postfix, -- ㌃
    [0x330D] = puncs_postfix, -- ㌍
    [0x3314] = puncs_postfix, -- ㌔
    [0x3318] = puncs_postfix, -- ㌘
    [0x3322] = puncs_postfix, -- ㌢
    [0x3323] = puncs_postfix, -- ㌣
    [0x3326] = puncs_postfix, -- ㌦
    [0x3327] = puncs_postfix, -- ㌧
    [0x332B] = puncs_postfix, -- ㌫
    [0x3336] = puncs_postfix, -- ㌶
    [0x333B] = puncs_postfix, -- ㌻
    [0x3349] = puncs_postfix, -- ㍉
    [0x334A] = puncs_postfix, -- ㍊
    [0x334D] = puncs_postfix, -- ㍍
    [0x3351] = puncs_postfix, -- ㍑
    [0x3357] = puncs_postfix, -- ㍗
    [0x338E] = puncs_postfix, -- ㎎
    [0x338F] = puncs_postfix, -- ㎏
    [0x339C] = puncs_postfix, -- ㎜
    [0x339D] = puncs_postfix, -- ㎝
    [0x339E] = puncs_postfix, -- ㎞
    [0x33A1] = puncs_postfix, -- ㎡
    [0x33C4] = puncs_postfix, -- ㏄

    -- 浊点（额外保留）
    [0x309B] = puncs_dakuten, -- ゛
    [0x309C] = puncs_dakuten, -- ゜
    [0xFF9E] = puncs_dakuten, -- ﾞ 半角
    [0xFF9F] = puncs_dakuten, -- ﾟ 半角
--  [0x3099] = puncs_dakuten, -- 组合浊点  [补 组合]
--  [0x309A] = puncs_dakuten, -- 组合半浊点  [补 组合]
}

-- 小片假名扩展 ㇰ–ㇿ (U+31F0–U+31FF)
for cp = 0x31F0, 0x31FF do
    puncs[cp] = puncs_smallkana
end

-- 加空的组合与数量
local inserting_space = {
    -- 开明
    [kaiming] = {
        [puncs_separator] = { [puncs_open] = 1,   --！《
                              [puncs_no]   = 1 }, --！囗
        [puncs_fullstop]  = { [puncs_open] = 1,   --。《
                              [puncs_no]   = 1 }, --。囗
    },
    -- 全角
    [quanjiao] = {
        [puncs_no]        = { [puncs_open] = 1 }, --囗《
        [puncs_close]     = { [puncs_open] = 1,   --》《
                              [puncs_no]   = 1 }, --》囗
        [puncs_middle]    = { [puncs_open] = 1,   --・《
                              [puncs_no]   = 1 }, --・囗
        [puncs_comma]     = { [puncs_open] = 1,   --、《
                              [puncs_no]   = 1 }, --、囗
        [puncs_separator] = { [puncs_open] = 1,   --！《
                              [puncs_no]   = 1 }, --！囗
        [puncs_fullstop]  = { [puncs_open] = 1,   --。《
                              [puncs_no]   = 1 }, --。囗
    },
}

-- japanese 沿用 quanjiao，仅把 middle 的加空改为前后各 0.25em：
-- 压缩后的半角字形占 0.5em，左右各补 0.25em，总占位仍为 1em。
do
    local src = inserting_space[quanjiao]
    local dst = {}
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = {}
            for k2, v2 in pairs(v) do
                dst[k][k2] = v2
            end
        else
            dst[k] = v
        end
    end
    dst[puncs_no][puncs_middle] = 0.5
    dst[puncs_middle] = {
        [puncs_open] = 0.5, -- ・《
        [puncs_no]   = 0.5, -- ・囗
    }
    inserting_space[japanese] = dst
end

-- quanjiao 下仅此字符改为前后均分加空（其他 middle 仍只在后面加空）
local centered_quanjiao_chars = {
    [0x30FB] = true, -- ・
    [0x00B7] = true, -- · 半角
    [0xFF65] = true, -- ･ 半角
}

-- 竖排时要旋转的标点/竖排标点（装在hlist中）
local puncs_to_rotate = {
    [0x3001] = true,   -- 、
    [0xFF0C] = true,   -- ，
    [0x3002] = true,   -- 。
    [0xFF0E] = true,   -- ．
    [0xFF1A] = true,   -- ：
    -- 以下，后两位压缩值与前两位相乘后相等，即与竖排模块的“居中”一致
    [0xFF01] = true,   -- ！
    [0xFF1B] = true,   -- ；
    [0xFF1F] = true,   -- ？
}

-- 行间符号
local puncs_to_hangjian = {
    [0x3001] = true,   -- 、
    [0xFF0C] = true,   -- ，
    [0x3002] = true,   -- 。
    [0xFF0E] = true,   -- ．
    [0xFF1A] = true,   -- ：

    [0xFF01] = true,   -- ！
    [0xFF1B] = true,   -- ；
    [0xFF1F] = true,   -- ？

    -- [0x2018] = true,  -- ‘
    -- [0x2019] = true,  -- ’
    -- [0x201C] = true,  -- “
    -- [0x201D] = true,  -- ”
}

-- 全角标点
local full_quad_puncs = {
    [0x2026] = true, -- …
    [0x2014] = true, -- — 半字线
    [0xff5e] = true, -- ～ 半字线
    [0xff0f] = true, -- ／   Solidus
}

-- 竖排全角标点
local v_full_quad_puncs = {
    [0xFF01] = true,   -- ！
    [0xFF1B] = true,   -- ；
    [0xFF1F] = true,   -- ？
}

-- 行尾可凸排/压缩的默认类别：
--   右标号、中点/逗号类、区切り約物、句点类
local protrude_right_classes = {
    [puncs_close]     = true,
    [puncs_separator] = true,
    [puncs_middle]    = true,
    [puncs_fullstop]  = true,
    [puncs_comma]     = true,
}

-- 合并在 inseparable 中但需要单独保留行尾凸排的字符
local protrude_right_chars = {
    [0x2026] = true, -- …
}

-- 缓存统计
thirddata.zhpunc._cache_stats = {
    access_count = 0,
    last_cleanup = 0,
        interval = 10000   -- 每 10000 次访问清理一次，可配置
}

-- =========================================================
-- 基础工具函数
-- =========================================================
-- 解析字符串中的 Unicode 字符，返回码点数组
local function parse_chars(str)
    local chars = {}
    for _, code in utf8.codes(str) do
        table.insert(chars, code)
    end
    return chars
end

-- 把参数值解析为布尔（兼容 yes/no/on/off/true/false/1/0，以及字面 true/false）
local function bool_val(val)
    if type(val) == "string" then
        local v = val:lower()
        if v=="yes" or v=="true" or v=="on" or v=="t" or v=="1" then return true end
        if v=="no" or v=="false" or v=="off" or v=="f" or v=="0" then return false end
        return false
    end
    return val == true
end

-- 三态布尔：nil 表示"用户未设置"；否则按 bool_val 解析
local function opt_bool(val)
    if val == nil then return nil end
    return bool_val(val)
end

-- 占位角数必须是正数；0 不再作为“跳过 kerning”的哨兵
local function positive_quad(val)
    if val == nil or val == "" then return nil end
    local n = tonumber(val)
    if n and n > 0 then return n end
    print("[zhpunc] warning: quad must be a positive number, ignored: " .. tostring(val))
    return nil
end

local subtype_names = {
    [KANJISKIP_SUBTYPE]  = "kanjiskip",
    [XKANJISKIP_SUBTYPE] = "xkanjiskip",
    [INTERCHAR_SUBTYPE]  = "interchar(scrp-cjk)",
}

local function glue_name(g)
    return subtype_names[g.subtype]
        or (nodes.gluecodes and nodes.gluecodes[g.subtype])
        or ("subtype=" .. tostring(g.subtype))
end

local function glue_metrics(g)
    local parts = {}
    if g.width   ~= 0 then parts[#parts+1] = "w=" .. g.width   end
    if g.stretch ~= 0 then parts[#parts+1] = "s=" .. g.stretch end
    if g.shrink  ~= 0 then parts[#parts+1] = "h=" .. g.shrink  end
    return (#parts > 0) and table.concat(parts, " ") or "0"
end

-- 节点流调试工具
local my_glue_names = {
    [KANJISKIP_SUBTYPE]  = "kanjiskip",
    [XKANJISKIP_SUBTYPE] = "xkanjiskip",
    [INTERCHAR_SUBTYPE]  = "interchar",
}

local function debug_glue_name(n)
    return my_glue_names[n.subtype]
        or (nodes.gluecodes and nodes.gluecodes[n.subtype])
        or ("subtype=" .. tostring(n.subtype))
end

local function short(n)
    local id = n.id
    if id == node.id"glyph" then
        if n.components then
            local s = {}
            for comp in node.traverse(n.components) do
                if comp.id == node.id"glyph" then s[#s+1] = utf.char(comp.char) end
            end
            return "【" .. table.concat(s) .. "】"
        end
        return "【" .. (utf.char(n.char) or "?") .. "】"
    elseif id == node.id"glue" then
        local gc = debug_glue_name(n) or "?"
        local parts = {}
        if n.width   ~= 0 then parts[#parts+1] = "w=" .. n.width   end
        if n.stretch ~= 0 then parts[#parts+1] = "s=" .. n.stretch end
        if n.shrink  ~= 0 then parts[#parts+1] = "h=" .. n.shrink  end
        local metrics = (#parts > 0) and table.concat(parts, " ") or "0"
        return "<" .. gc .. " " .. metrics .. ">"
    elseif id == node.id"kern" then return "<kern " .. n.kern .. ">"
    elseif id == node.id"penalty" then return "<pen " .. tostring(n.penalty or 0) .. ">"
    elseif id == node.id"disc" then return "<disc>"
    elseif id == node.id"local_par" then return "<par>"
    elseif id == node.id"hlist" then return "<hlist>"
    elseif id == node.id"vlist" then return "<vlist>"
    elseif id == node.id"whatsit" then return "<whatsit>"
    elseif id == node.id"boundary" then return "<boundary>"
    elseif id == node.id"dir" then return "<dir>"
    elseif id == node.id"adjust" then return "<adjust>"
    else return "<id=" .. tostring(id) .. ">" end
end

-- 获取字体的稳定缓存key（字体名称+字号）
-- 避免因font ID动态变化导致缓存无限增长
local function get_font_cache_key(font_id)
    local cached = font_id_to_key[font_id]
    if cached then return cached end

    local fdata = fontdata[font_id]
    if not fdata then
        -- fdata 未就绪时不做缓存，等字体注册完成后再生成正式 key
        return tostring(font_id)
    end

    local fontname = fdata.name or fdata.fontname or fdata.fullname or fdata.psname
    if not fontname then
        fontname = fdata.filename or tostring(font_id)
    end

    local size = fdata.parameters and fdata.parameters.quad or 655360
    -- quad 以 sp（scaled point）计，1pt = 65536sp。
    -- 转成"0.1pt"为单位的整数（12pt → 120）作为 key，避免浮点、保证同字号共享。
    local sp_per_tenth_pt = 6553.6       -- 65536 / 10
    local size_tenth_pt = math.floor(size / sp_per_tenth_pt + 0.5)

    local key = string.format("%s@%d", fontname, size_tenth_pt)
    font_id_to_key[font_id] = key
    return key
end

local function em_to_sp(em, fontid)
    local quad = quads[fontid]
    if not quad then return 0 end
    return math.floor(em * quad + 0.5)
end

local function refresh_templates(f, cfg)
    if not f then return end
    if f == lastfont and not templates_dirty then return end
    lastfont = f
    templates_dirty = false

    -- 懒初始化（原 ensure_templates 内容）
    if not kanji_glue_template then
        kanji_glue_template = node_new("glue")
        kanji_glue_template.subtype = KANJISKIP_SUBTYPE
    end
    if not xkanji_glue_template then
        xkanji_glue_template = node_new("glue")
        xkanji_glue_template.subtype = XKANJISKIP_SUBTYPE
    end

    local k, x = cfg.k, cfg.x
    if k.width ~= 0 then
        kanji_glue_template.width   = em_to_sp(k.width,   f)
        kanji_glue_template.stretch = em_to_sp(k.stretch, f)
        kanji_glue_template.shrink  = em_to_sp(k.shrink,  f)
        kanji_glue = kanji_glue_template
    else
        kanji_glue = nil
    end
    if x.width ~= 0 then
        xkanji_glue_template.width   = em_to_sp(x.width,   f)
        xkanji_glue_template.stretch = em_to_sp(x.stretch, f)
        xkanji_glue_template.shrink  = em_to_sp(x.shrink,  f)
        xkanji_glue = xkanji_glue_template
    else
        xkanji_glue = nil
    end

end

local function is_chinesechar(c)
    return (c >= 0x04E00 and c <= 0x09FFF)    -- CJK 统一表意文字基本区
        or (c >= 0x03040 and c <= 0x0309F)    -- 平假名
        or (c >= 0x030A0 and c <= 0x030FF)    -- 片假名
        or (c >= 0x0F900 and c <= 0x0FAFF)    -- CJK 兼容表意文字
        or (c >= 0x02E80 and c <= 0x02EFF)    -- CJK 部首补充
        or (c >= 0x02F00 and c <= 0x02FDF)    -- 康熙部首
        or (c >= 0x02FF0 and c <= 0x02FFF)    -- 表意文字描述符
        or  c == 0x03007                      -- 〇（汉字零）
        or (c >= 0x03100 and c <= 0x0312F)    -- 注音符号
        or (c >= 0x03190 and c <= 0x0319F)    -- 汉文训读符号
        or (c >= 0x031A0 and c <= 0x031BF)    -- 注音符号扩展
        or (c >= 0x031C0 and c <= 0x031EF)    -- CJK 笔画
        or (c >= 0x031F0 and c <= 0x031FF)    -- 片假名语音扩展
        or (c >= 0x03200 and c <= 0x032FF)    -- 带圈 CJK 字母及月份
        or (c >= 0x03400 and c <= 0x04DBF)    -- CJK 扩展 A 区
        or (c >= 0x20000 and c <= 0x2A6DF)    -- CJK 扩展 B 区
        or (c >= 0x2A700 and c <= 0x2B73F)    -- CJK 扩展 C 区
        or (c >= 0x2B740 and c <= 0x2B81F)    -- CJK 扩展 D 区
        or (c >= 0x2B820 and c <= 0x2CEAF)    -- CJK 扩展 E 区
        or (c >= 0x2CEB0 and c <= 0x2EBEF)    -- CJK 扩展 F 区
        or (c >= 0x2F800 and c <= 0x2FA1F)    -- CJK 兼容表意文字补充
end

-- 统一的西文字符判定：返回 "letter" / "digit" / nil
local function west_script(c)
    if (c >= 0x41 and c <= 0x5A)          -- A-Z
        or (c >= 0x61 and c <= 0x7A)      -- a-z
        or (c >= 0xC0 and c <= 0x24F)     -- 拉丁扩展 A/B
        or (c >= 0x1E00 and c <= 0x1EFF)  -- 拉丁扩展附加
        or (c >= 0x0370 and c <= 0x03FF)  -- 希腊
        or (c >= 0x0400 and c <= 0x04FF)  -- 西里尔
    then
        return "letter"
    end
    if (c >= 0x30 and c <= 0x39)          -- 0-9
        or (c >= 0xF63A and c <= 0xF641)  -- PUA 映射 2-9（pnum）
        or c == 0xF6DC                    -- PUA 映射 1（pnum）
    then
        return "digit"
    end
    return nil
end

-- shift 分类（ybaselineshift 用，和插胶完全无关）
-- 返回 "letter" / "digit" / "punct" / false
-- 三类行为相同：都是 n.yoffset += amount，返回值只用于 debug 标签和统计。
--
-- 判断顺序：letter → digit → punct。ASCII 数字（0x30–0x39）不在 letter 范围内，
-- ASCII 标点（0x21–0x2F 等）也不和 letter/digit 重叠，所以顺序不影响正确性，
-- 只是按“字母最常见、数字次之、标点最后”排，读起来顺。
local function is_shift_class(c)
    -- 西文字母：A-Z、a-z、拉丁扩展 A/B、拉丁扩展附加
    -- 数字：ASCII 0-9，外加 PUA 映射（pnum 开启后数字映射到 PUA）
    local w = west_script(c)
    if w then return w end            -- "letter" / "digit"

    -- 常见西文标点：ASCII 标点区间 + 弯引号、破折号、省略号
    if (c >= 0x21 and c <= 0x2F)           -- ! " # $ % & ' ( ) * + , - . /
        or (c >= 0x3A and c <= 0x40)       -- : ; < = > ? @
        or (c >= 0x5B and c <= 0x60)       -- [ \ ] ^ _ `
        or (c >= 0x7B and c <= 0x7E)       -- { | } ~
        or c == 0x2018 or c == 0x2019       -- ‘ ’
        or c == 0x201C or c == 0x201D       -- “ ”
        or c == 0x2013 or c == 0x2014       -- – —
        or c == 0x2026 then                -- …
        return "punct"
    end

    return false
end

-- 获取 hlist 内部的单个 glyph 子节点（竖排文本中字符被包装为 hlist）
local function hlist_glyph(h)
    if h.id == hlist_id then
        local list = h.list
        if list and list.id == glyph_id and not list.next then
            return list
        end
    end
    return nil
end

-- 获取节点的字符（兼容 glyph 和 hlist 内的 glyph）
local function node_char(n)
    if n.id == glyph_id then return n.char end
    local g = hlist_glyph(n)
    return g and g.char or nil
end

-- 获取节点的字体（兼容 glyph 和 hlist 内的 glyph）
local function node_font(n)
    if n.id == glyph_id then return n.font end
    local g = hlist_glyph(n)
    return g and g.font or nil
end

-- =========================================================
-- 共享引号：中/西文字体自动选择
-- =========================================================
-- 2018 ‘  2019 ’  201C “  201D ”  0027 '
local quote_left  = { [0x2018] = true, [0x201C] = true }
local quote_right = { [0x2019] = true, [0x201D] = true }
local quote_pair  = { [0x2019] = 0x2018, [0x201D] = 0x201C }

-- 快速守卫：四个弯引号 + 直撇号，仅用于判断是否需要进入引号逻辑。
local quote_chars = {
    [0x2018] = true, [0x2019] = true,
    [0x201C] = true, [0x201D] = true,
    [0x0027] = true,
}

-- normalizers 阶段自动判定结果的持久化标记：1 = 西文，0 = 中文。
-- 使用 attribute 而非 property，因为 property 在节点复制/字体处理后会丢失。
local latinpunct_attribute = attributes.public("latinpunct")
local quote_style_attribute = attributes.public("zhpunclatin")
local probe_chars = { 0x0041, 0x0061, 0x0030, 0x00E9 }

local function quote_attribute(n, g)
    local a = nuts_getattribute(n, latinpunct_attribute)
    if a == nil and g ~= n then
        a = nuts_getattribute(g, latinpunct_attribute)
    end
    return a
end

local function fallback_font_of(mainfont, char)
    local vector = fonts.collections.vectors[mainfont]
    if not vector then return nil end
    local v = vector[char]
    if not v then
        for _, c in ipairs(probe_chars) do
            v = vector[c]
            if v then break end
        end
    end
    if not v then
        for k, vv in next, vector do
            if type(k) == "number" then v = vv; break end
        end
    end
    if not v then return nil end
    return type(v) == "table" and v[1] or v
end

-- 返回 "cjk" / "latin" / nil（数字、空格、ASCII 标点、引号本身等中性字符）
local function strong_script(c)
    if not c then return nil end
    if is_chinesechar(c)
        or (c >= 0x3000 and c <= 0x303F)   -- CJK 标点
        or (c >= 0xFE30 and c <= 0xFE4F)   -- CJK 兼容形式
        or (c >= 0xFF00 and c <= 0xFFEF)   -- 全角
    then
        return "cjk"
    end
    if west_script(c) == "letter" then return "latin" end
    return nil
end

local function scan_script(n, field)
    local p = n[field]
    while p do
        local c = node_char(p)
        if c then
            local s = strong_script(c)
            if s then return s end
        end
        p = p[field]
    end
    return nil
end

-- 左引号看右侧，右引号看左侧；右引号优先复用未匹配左引号的决定
local function heuristic_quote_style(n, c, stack)
    if quote_left[c] then
        local s = scan_script(n, "next")
        if s == "latin" then return true end
        if s == "cjk"   then return false end
        s = scan_script(n, "prev")
        if s == "latin" then return true end
        if s == "cjk"   then return false end
    elseif quote_right[c] then
        local open = quote_pair[c]
        if open and stack then
            for i = #stack, 1, -1 do
                if stack[i].char == open then
                    return stack[i].style
                end
            end
        end
        local s = scan_script(n, "prev")
        if s == "latin" then return true end
        if s == "cjk"   then return false end
        s = scan_script(n, "next")
        if s == "latin" then return true end
        if s == "cjk"   then return false end
    end
    return nil
end

-- 读取引号节点的策略：true = 西文，false = 中文，nil = 未处理
-- normalizers 阶段把结果写进 zhpunc:latin 属性；若未经过该阶段则退回 attribute。
local function node_quote_style(n)
    local g
    if n.id == glyph_id then
        g = n
    elseif n.id == hlist_id then
        g = hlist_glyph(n)
    end
    if not g then return nil end
    local c = g.char
    if not quote_chars[c] then return nil end
    local v = nuts_getprop(g, "zhpunc:latin")
    if v ~= nil then return v end
    local s = nuts_getattribute(g, quote_style_attribute)
    if s == nil and g ~= n then
        s = nuts_getattribute(n, quote_style_attribute)
    end
    if s == 1 then return true end
    if s == 0 then return false end
    local a = quote_attribute(n, g)
    if a == 1 then return true end
    if a == 0 then return false end
    -- 自动模式兜底：normalizers 已把西文引号切到 fallback 字体。
    -- 主字体（有 fallback vector）视为中文；没有 vector 的字体视为西文。
    if g.font and fonts.collections.vectors[g.font] == nil then
        return true
    end
    return nil
end

-- 供测试/调试读取引号策略
function thirddata.zhpunc.quote_style(n)
    return node_quote_style(n)
end

local function process_quote_list(head)
    -- 惰性创建：没有左引号的列表不分配栈表。
    local stack
    local n = head
    while n do
        local id = n.id
        local g
        if id == glyph_id then
            g = n
        elseif id == hlist_id then
            g = hlist_glyph(n)
            if not g and n.list then
                process_quote_list(n.list)
            end
        elseif id == disc_id then
            local pre, post, replace = nuts_getdisc(n)
            if pre     then process_quote_list(pre)     end
            if post    then process_quote_list(post)    end
            if replace then process_quote_list(replace) end
        end
        if g then
            local c = g.char
            -- 引号仅 5 个码位：先用整数范围过滤，避免给普通 CJK/西文字形查哈希表。
            if (c == 0x0027 or (c >= 0x2018 and c <= 0x201D)) and quote_chars[c] then
                local a = quote_attribute(n, g)
                local style
                if a == 1 then
                    style = true
                elseif a == 0 then
                    style = false
                elseif a == 2 then
                    style = nil                 -- 局部 auto，跳过全局强制
                else
                    local d = thirddata.zhpunc.latinpunct_default
                    if d == true then
                        style = true
                    elseif d == false then
                        style = false
                    end
                end

                if c == 0x0027 then
                    -- 直撇号默认按西文；只有显式中文（attribute 0 / 全局 cjk）才用中文
                    if style == nil then style = true end
                else
                    if style == nil then
                        style = heuristic_quote_style(n, c, stack)
                    end
                    if style == nil then
                        style = false           -- 无法判断时回退中文
                    end
                end

                nuts_setprop(g, "zhpunc:latin", style)
                nuts_setattribute(g, quote_style_attribute, style and 1 or 0)
                -- 只切西文引号；中文引号保持主字体。ConTeXt 的 fallback 字体
                -- 是按主字号克隆的，所以这里不需要额外缩放。
                if style then
                    local fb = fallback_font_of(g.font, g.char)
                    if fb and fb ~= g.font then
                        nuts_setfont(g, fb)
                    end
                end

                if quote_left[c] then
                    if not stack then stack = {} end
                    stack[#stack + 1] = { char = c, style = style }
                elseif quote_right[c] and stack then
                    local open = quote_pair[c]
                    for i = #stack, 1, -1 do
                        if stack[i].char == open then
                            table.remove(stack, i)
                            break
                        end
                    end
                end
            end
        end
        n = n.next
    end
end

function thirddata.zhpunc.process_quotes(head)
    if not zhpunc.punctuation_enabled then
        return head, true
    end
    process_quote_list(head)
    return head, true
end

-- 缓存清理：font ID 只增不减，fonts 映射会随字体实例数无限增长。
-- 以 fontdata 为权威重建映射；同时回收不再被任何存活字体引用的标点数据。
-- （回收是安全的：若字体再次出现，punc_data 会重新计算。）
local function cleanup_cache()
    local puncs_font = thirddata.zhpunc.puncs_font

    local refcount = {}
    for font_id, fdata in next, fontdata do
        local key = get_font_cache_key(font_id)
        refcount[key] = (refcount[key] or 0) + 1
    end

    local reaped = 0
    for key, _ in next, puncs_font do
        if not refcount[key] then
            puncs_font[key] = nil
            reaped = reaped + 1
        end
    end

    return reaped
end

-- =========================================================
-- 分类判断函数
-- =========================================================
local function get_punc_class(char)
    local c = char_class_cache[char]
    if c ~= nil then
        if c == false then return nil end
        return c
    end
    c = user_char_class[char]
    if not c then c = puncs[char] end
    char_class_cache[char] = c or false
    return c
end

local function is_hangjian_punc(char)
    local v = user_hangjian[char]
    if v ~= nil then return v end
    return puncs_to_hangjian[char] or false
end

local function is_rotate_punc(char)
    local v = user_rotate[char]
    if v ~= nil then return v end
    return puncs_to_rotate[char] or false
end

local function is_protrude_left_punc(char)
    local v = user_protrude_left[char]
    if v ~= nil then return v end
    return get_punc_class(char) == puncs_open
end

local function is_protrude_right_punc(char)
    local v = user_protrude_right[char]
    if v ~= nil then return v end
    if protrude_right_chars[char] then return true end
    return protrude_right_classes[get_punc_class(char)] or false
end

local function class_prebreak_penalty(class)
    local props = zhpunc.user_classes[class]
    if props and props.prebreakpenalty ~= nil then
        return props.prebreakpenalty
    end
    local defaults = class_defaults[class]
    return defaults and defaults.pre or 0
end

local function class_postbreak_penalty(class)
    local props = zhpunc.user_classes[class]
    if props and props.postbreakpenalty ~= nil then
        return props.postbreakpenalty
    end
    local defaults = class_defaults[class]
    return defaults and defaults.post or 0
end

local function class_kern_enabled(class)
    local props = zhpunc.user_classes[class]
    if props and props.kern ~= nil then
        return props.kern
    end
    local defaults = class_defaults[class]
    if defaults and defaults.kern ~= nil then
        return defaults.kern
    end
    return true
end

-- ASCII / 半角标点默认只处理断行罚值，不做标点字形处理；
-- 可用 \setuppunc[kern=yes] 单字符覆盖。
local halfwidth_no_kern = {
    [0x0021] = true, -- !
    [0x0028] = true, -- (
    [0x0029] = true, -- )
    [0x002C] = true, -- ,
    [0x002D] = true, -- -
    [0x002E] = true, -- .
    [0x002F] = true, -- /
    [0x003A] = true, -- :
    [0x003B] = true, -- ;
    [0x003F] = true, -- ?
    [0x005B] = true, -- [
    [0x005C] = true, -- \
    [0x005D] = true, -- ]
    [0x007B] = true, -- {
    [0x007C] = true, -- |
    [0x007D] = true, -- }
    [0x007E] = true, -- ~
    [0x00B7] = true, -- ·
    [0xFF61] = true, -- ｡
    [0xFF62] = true, -- ｢
    [0xFF63] = true, -- ｣
    [0xFF64] = true, -- ､
    [0xFF65] = true, -- ･
    [0xFF70] = true, -- ｰ
    [0xFF9E] = true, -- ﾞ
    [0xFF9F] = true, -- ﾟ
}

local function char_kern_enabled(char, class)
    local v = user_kern[char]
    if v ~= nil then return v end
    if halfwidth_no_kern[char] then return false end
    if not class then return false end
    return class_kern_enabled(class)
end

local function get_prebreak_penalty(char, class)
    local v = user_prebreakpenalty[char]
    if v ~= nil then return v end
    class = class or get_punc_class(char)
    return class and class_prebreak_penalty(class) or 0
end

local function get_postbreak_penalty(char, class)
    local v = user_postbreakpenalty[char]
    if v ~= nil then return v end
    class = class or get_punc_class(char)
    return class and class_postbreak_penalty(class) or 0
end

-- 字符综合属性缓存：类别、盘古分类、字形处理开关、罚值等
-- 所有修改用户配置的接口都会调用 clear_punc_cache() 失效
local function build_char_info(char)
    local class = get_punc_class(char)

    local char_type
    if char == 0 then
        char_type = TYPE_NONE
    elseif class then
        char_type = TYPE_PUNCT
    elseif is_chinesechar(char) then
        char_type = TYPE_CJK
    elseif west_script(char) then
        char_type = TYPE_WEST
    else
        char_type = TYPE_OTHER
    end

    local kern = class and char_kern_enabled(char, class) or false
    local punc_h, punc_v = false, false
    if class and kern then
        punc_h = 1
        punc_v = is_rotate_punc(char) and 2 or 1
    end

    local pre_v = user_prebreakpenalty[char]
    local pre_explicit = pre_v ~= nil
    local pre = pre_explicit and pre_v
        or (class and class_prebreak_penalty(class) or 0)
    local post_v = user_postbreakpenalty[char]
    local post_explicit = post_v ~= nil
    local post = post_explicit and post_v
        or (class and class_postbreak_penalty(class) or 0)

    return {
        class         = class or false,
        type          = char_type,
        kern          = kern,
        punc_h        = punc_h,
        punc_v        = punc_v,
        pre           = pre,
        pre_explicit  = pre_explicit,
        post          = post,
        post_explicit = post_explicit,
    }
end

-- 字符属性缓存查询。
-- 注意：process_all 和 is_punc 的高频路径会内联这里的缓存查询以减少函数调用；
-- 若修改缓存结构、填充条件或失效方式，需同步检查这两处。
local function get_char_info(char)
    local info = char_info_cache[char]
    if info == nil then
        info = build_char_info(char)
        char_info_cache[char] = info
    end
    return info
end

-- 清空缓存（用户配置变化 / 模式切换时调用）
local function clear_punc_cache()
    for k in next, char_class_cache do char_class_cache[k] = nil end
    for k in next, char_type_cache  do char_type_cache[k]  = nil end
    for k in next, char_shift_cache do char_shift_cache[k] = nil end
    for k in next, char_info_cache  do char_info_cache[k]  = nil end
end

-- 是标点结点
-- @n: glyph | hlist
-- @return: false | 1 | 2 （不是标点/不做标点处理 | 一般标点 | 将要旋转的标点）
local function is_punc(n, info)
    local g
    if n.id == glyph_id then
        g = n
    elseif n.id == hlist_id then
        g = hlist_glyph(n)
    end
    if not g then return false end
    if not info then
        -- 内联 get_char_info 的缓存查询，避免每个被检查的字形都多一次函数调用。
        -- 缓存填充约定见 get_char_info，整体失效见 clear_punc_cache。
        info = char_info_cache[g.char]
        if info == nil then
            info = get_char_info(g.char)
        end
    end
    if not info.class then return false end
    -- 西文引号不参与中文标点处理（不 kern、不凸排、不占半角）
    if quote_chars[g.char] and node_quote_style(n) == true then return false end
    if thirddata.vtypeset.appended then
        return info.punc_v
    end
    return info.punc_h
end

-- 是占几角结点
-- @n: glyph | hlist
-- @return: boolean
-- 返回占位角数（1 全角 / 0.5 半角 / 用户自定义），非标点返回 nil
local function get_punc_quad(n)
    local char = node_char(n)
    if not char then return nil end
    if quote_chars[char] and node_quote_style(n) == true then return nil end

    -- 1. 用户显式设置最优先（仅接受正数）
    local uq = user_quad_ref[char]
    if uq and uq > 0 then return uq end

    -- 2. 内置全角表
    if full_quad_puncs[char] then return 1 end
    if thirddata.vtypeset.appended and v_full_quad_puncs[char] then return 1 end

    -- 3. 是标点则默认半角
    if is_punc(n) then return 0.5 end
    return nil
end

local right_sign_classes = {
    [puncs_close] = true,
    [puncs_separator]     = true,
    [puncs_middle]    = true,
    [puncs_fullstop]     = true,
    [puncs_comma]         = true,
}

-- 后一个可见节点是标点
local function next_punc(n)
    local next_n = n.next
    while next_n do
        local id = next_n.id
        if id == glyph_id or id == hlist_id then
            if is_punc(next_n) then
                return next_n
            else
                return false
            end
        elseif id == vlist_id or id == rule_id then
            return false
        end
        next_n = next_n.next
    end
    return nil
end

-- 前一个可见节点是标点
local function prev_punc(n)
    local prev_n = n.prev
    while prev_n do
        local id = prev_n.id
        if id == glyph_id or id == hlist_id then
            if is_punc(prev_n) then
                return prev_n
            else
                return false
            end
        elseif id == vlist_id or id == rule_id then
            return false
        end
        prev_n = prev_n.prev
    end
    return nil
end

-- 标点类别，-1：左；0：中；1：右
local function punc_class(n)
    local c = node_char(n)
    if not c then return 0 end
    if quote_chars[c] and node_quote_style(n) == true then return 0 end

    local cls = get_punc_class(c)
    if cls == puncs_open then
        return -1
    elseif right_sign_classes[cls] then
        return 1
    end
    return 0
end

-- =========================================================
-- 核心节点操作函数
-- =========================================================
local function node_remove_list(head, n, m)
    while n and n ~= m do
        local next_n = n.next
        head,_ = node_remove(head, n)
        node_free(n)
        n = next_n
    end
    return head, n
end

-- 剪切从某个起始的同类标点（左标点、右标点、其余/中标点）组
local function cut_punc_group(head, n)
    local begin = n
    local p_class = punc_class(n)
    local the_end = n.next
    n = next_punc(n)
    while n do
        local c = node_char(n)
        if c and is_hangjian_punc(c) and p_class == punc_class(n) then
            the_end = n.next
            n = next_punc(n)
        else
            break
        end
    end

    -- 覆盖前后的kern TODO 更可靠的逻辑
    local pre = begin.prev
    if pre and pre.id == kern_id then
        begin = pre
    end
    -- 取消前置胶的弹性 TODO 更可靠的逻辑
    pre = begin.prev
    if pre and pre.id == glue_id then
        pre.stretch = 0
        pre.shrink = 0
    end
    if the_end and the_end.id == kern_id then
        the_end = the_end.next
    end
    local copyed_list = node_copylist(begin, the_end)
    local current
    head, current = node_remove_list(head, begin, the_end)
    return head, current, copyed_list, p_class
end

-- 以hlist形式插入列表
local function insert_list_before(head, current, list, p_class,quad)
    -- 模拟\hss，插入列表首尾
    local hss        = node_new(glue_id)
    hss.width        = 0
    hss.stretch      = 65536
    hss.shrink       = 65536
    hss.stretchorder = 2
    hss.shrinkorder  = 2
    if p_class == 1 then
        list,_ = node_insertbefore(list, list, hss)
    elseif p_class == -1 then
        list,_ = node_insertafter(list, node_tail(list), hss)
    end

    -- 把列表装入0宽度的盒子中
    local box, _ = node_hpack(list,0,"exactly")
    box.shift = -quad * thirddata.zhpunc.hangjian_shift

    head, current = node_insertbefore(head,current, box)

    return head, current
end

-- 计算、缓存并返回标点数据
function thirddata.zhpunc.punc_data(n)

    local puncs_font = zhpunc.puncs_font
    local char, font_id
    if n.id == glyph_id then
        char, font_id = n.char, n.font
    else
        local g = hlist_glyph(n)
        if not g then return nil end
        char, font_id = g.char, g.font
    end
    if not char then return nil end

   -- 快速路径：缓存命中直接返回，避免重复的表操作和统计
    local cache_key = font_id_to_key[font_id]
    if not cache_key then
        cache_key = get_font_cache_key(font_id)
    end
    local font_cache = puncs_font[cache_key]
    if font_cache then
        local char_cache = font_cache[char]
        if char_cache and next(char_cache) then
            return char_cache
        end
    end

    -- 左右实际kern
    local l_kern
    local r_kern
    -- 单侧空白（两侧相同）
    local one_side_space

    -- 更新 font ID 到 cache_key 的映射
    -- thirddata.zhpunc._cache_stats.fonts[font_id] = cache_key
    puncs_font[cache_key] = puncs_font[cache_key] or {}

    -- 空铅
    local fd = fontdata[font_id]
    local quad_val = fd and fd.parameters and fd.parameters.quad
    puncs_font[cache_key]["quad"] =
        puncs_font[cache_key]["quad"] or (quad_val or 655360)
    -- 英文字体quad多变，稳定的是fontdata[font].parameters.units-- em的单元数，通常是1000
    local quad = puncs_font[cache_key]["quad"]

    puncs_font[cache_key][char] = puncs_font[cache_key][char] or {}

    -- 调试：打印缓存统计信息
    -- 计数无条件自增（代价极小），触发清理与 debug 打印解耦
    local stats = thirddata.zhpunc._cache_stats
    stats.access_count = stats.access_count + 1
    if stats.access_count - stats.last_cleanup >= (stats.interval or 10000) then
        stats.last_cleanup = stats.access_count
        local reaped = cleanup_cache()
        debug_log("punctuation", "cache cleanup: reaped=%d font entries, accesses=%d",
            reaped, stats.access_count)
    end

    -- 检查缓存是否已存在（使用 next 检查表是否为空）
    if not next(puncs_font[cache_key][char]) then
        local fdata = fontdata[font_id]
        local desc = fdata and fdata.descriptions and fdata.descriptions[char]
        local desc_width = desc and desc.width
        local boundingbox = desc and desc.boundingbox
        if not desc_width or desc_width == 0 or not boundingbox then
            return nil
        end
        local x1 = boundingbox[1]
        local x2 = boundingbox[3]
        
        local w_in --内框宽度
        local left_space --前空
        local right_space -- 后空
        local pt = is_punc(n)
        if pt == 1 then -- 一般标点
            left_space = x1
            right_space = desc_width - x2
            w_in = x2 - x1
        elseif pt == 2 then --旋转的标点
            left_space = x1
            -- 有些字体可能没有深度（整体在线上时）、高度（整体在线下时）数据
            local desc_depth  = desc.depth  or -desc.boundingbox[2]
            local desc_height = desc.height or 0
            right_space = desc_width - left_space - desc_depth - desc_height
            w_in =  desc_depth + desc_height
        else
            left_space = 0
            right_space = 0
            w_in = 0
        end
        puncs_font[cache_key][char]["left_space"] = left_space / desc_width * quad
        puncs_font[cache_key][char]["right_space"] = right_space / desc_width * quad

        local pquad = get_punc_quad(n) or 0.5
        local two_space
        two_space = desc_width * pquad - w_in
        -- 原本逻辑
        -- 半角/自定义：按角数比例
        -- 全角：两侧空 = 字框宽 - 墨迹宽
        -- 现在一律按照 角数比例 计算

        -- 墨迹比占位空间还宽时，不做左右 kern，避免负 kern 导致重叠
        if two_space < 0 then
            l_kern = 0
            r_kern = 0
            one_side_space = 0
        else
            -- 再居中
            l_kern = (two_space/2 - left_space) / desc_width * quad  --左kern
            r_kern = (two_space/2 - right_space) / desc_width * quad --右kern
            one_side_space = (two_space/2)  / desc_width * quad
        end

        puncs_font[cache_key][char]["l_kern"] = l_kern
        puncs_font[cache_key][char]["r_kern"] = r_kern
        puncs_font[cache_key][char]["one_side_space"] = one_side_space
        puncs_font[cache_key][char]["quad"] = quad
        
    end
    return puncs_font[cache_key][char]
end

-- 从 n 沿 field（"prev"/"next"）方向找第一个可收缩的 glue；
-- 途中只允许经过 penalty，遇到其他结点即停止（返回 nil）
local function find_shrink_glue(n, field)
    local c = n[field]
    while c do
        local id = c.id
        if id == glue_id then
            if c.shrink > 0 then return c end
        elseif id ~= penalty_id then
            return nil
        end
        c = c[field]
    end
end

-- 在 ref_node 前/后插入加空 glue（角数 × quad × space_quad）
-- label 仅用于 debug 打印
local function insert_space(head, ref_node, before, angle, quad)
    local space = node_new(glue_id)
    space.width = angle * quad * thirddata.zhpunc.space_quad
    if before then
        head, _ = node_insertbefore(head, ref_node, space)
    else
        head, _ = node_insertafter(head, ref_node, space)
    end
    return head
end

local function log_penalty_result(n, info,
        pre_updated, pre_inserted, post_updated, post_inserted)
    local char = node_char(n)
    local pre_explicit = info.pre_explicit and "explicit" or "default"
    local post_explicit = info.post_explicit and "explicit" or "default"
    debug_log("penalty",
        "[glyph=%s U+%04X] [pre:%d/%s:%d/%d] [post:%d/%s:%d/%d]",
        char and utf8.char(char) or "?", char or 0,
        info.pre, pre_explicit, pre_updated, pre_inserted,
        info.post, post_explicit, post_updated, post_inserted)
end

-- 通用断行罚值：为任何字形节点（标点或非标点）写入 pre/post 罚值。
-- 0 是有效罚值；已有 glue/penalty 断行点时直接复用，不再重复插节点。
-- pass 1 = post（向后扫描），pass 2 = pre（向前扫描），其余逻辑共用。
local function apply_break_penalty(head, n, info)
    if not info then return head end

    local is_class = info.class ~= false
    local debug_on = zhpunc.debug_penalty
    local pre_updated, pre_inserted = 0, 0
    local post_updated, post_inserted = 0, 0

    for pass = 1, 2 do
        local forward = pass == 1
        local pval, active
        if forward then
            pval = info.post
            active = is_class or info.post_explicit or pval ~= 0
        else
            pval = info.pre
            active = is_class or info.pre_explicit or pval ~= 0
        end

        if active and pval ~= nil then
            local g
            if forward then
                g = n.next
            else
                g = n.prev
            end
            local updated, inserted = 0, 0
            local anchor
            local has_gap = false

            if pval == 0 then
                -- 快速路径：只跳过开头连续的 kern，遇到第一个非 kern 即判断。
                while g and g.id == kern_id do
                    anchor = g
                    if forward then
                        g = g.next
                    else
                        g = g.prev
                    end
                end
                if g then
                    if g.id == glue_id then
                        has_gap = true
                    elseif g.id == penalty_id then
                        has_gap = true
                        if g.penalty ~= 0 then
                            g.penalty = 0
                            updated = 1
                        end
                    end
                end
            else
                while g and (g.id == glue_id or g.id == kern_id or g.id == penalty_id) do
                    local nxt
                    if forward then
                        nxt = g.next
                    else
                        nxt = g.prev
                    end
                    local id = g.id
                    if id == penalty_id then
                        if g.penalty ~= pval then
                            g.penalty = pval
                            updated = updated + 1
                        end
                        has_gap = true
                    elseif id == glue_id then
                        local pn = g.prev
                        if not (pn and pn.id == penalty_id) then
                            local p = node_new(penalty_id)
                            p.penalty = pval
                            head, _ = node_insertbefore(head, g, p)
                            inserted = inserted + 1
                        end
                        has_gap = true
                    else
                        anchor = g
                    end
                    g = nxt
                end
            end

            if not has_gap and pval < 10000 then
                local p = node_new(penalty_id)
                p.penalty = pval
                if forward then
                    head, _ = node_insertafter(head, anchor or n, p)
                else
                    head, _ = node_insertbefore(head, anchor or n, p)
                end
                inserted = inserted + 1
            end

            if forward then
                post_updated, post_inserted = updated, inserted
            else
                pre_updated, pre_inserted = updated, inserted
            end
        end
    end

    if debug_on then
        log_penalty_result(n, info,
            pre_updated, pre_inserted, post_updated, post_inserted)
    end
    return head
end

local function process_punc(head, n, char, char_class, model, space_table, centered_table)
    if not char then return head end

    local p_data = thirddata.zhpunc.punc_data(n)
    if not p_data then return head end

    local quad   = p_data["quad"]
    local l_kern = p_data["l_kern"]
    local r_kern = p_data["r_kern"]
    local one_side_space = p_data["one_side_space"]

    local prev_p = prev_punc(n)
    local next_p = next_punc(n)
    local centered_quanjiao = centered_table and centered_table[char] or false

    -- 用户定义的前加空规则（角数）。有规则时不再插入 l_kern（避免抵消前加空效果）
    local pre_space
    if prev_p == false and space_table then
        if space_table[puncs_no] and space_table[puncs_no][char_class] then
            pre_space = space_table[puncs_no][char_class]
        end
    end
    -- quanjiao 下的 ・：沿用 middle 的前加空条件，但前后均分
    if centered_quanjiao and prev_p == false then
        pre_space = 0.5
    end

    -- 用户自定义加空（角数），与 model、全/半角无关
    -- 一旦设置，则完全取代该字符的默认 model 加空（避免叠加），
    -- 但默认的半角压缩（l_kern/r_kern）仍正常进行。
    local user_space = user_space_ref[char]
    if user_space then
        if user_space.after and next_p == false then
            head = insert_space(head, n, false, user_space.after, quad)
        end
        if user_space.before and prev_p == false then
            head = insert_space(head, n, true, user_space.before, quad)
            pre_space = true
        end
    end

    -- 实际占位半角的标点可能加空（用户未显式接管时才按默认规则）
    -- 任何"不足全角"的占位都按半角逻辑参与 model 加空
    if not user_space and (model == quanjiao or model == kaiming or model == japanese) then
        -- 后加空
        local next_space
        local next_space_table = space_table[char_class]
        if next_space_table then
            if next_p then -- 后面是标点
                next_space = next_space_table[get_punc_class(node_char(next_p))]
            elseif next_p == false then -- 是非标点可见结点（不是末尾nil）
                next_space = next_space_table[puncs_no]
            end
            if next_space then
                if centered_quanjiao then
                    next_space = next_space * 0.5
                end
                head = insert_space(head, n, false, next_space, quad)
            end
        end
        
        -- 前加空
        if pre_space then
            head = insert_space(head, n, true, pre_space, quad)
        end
    end

    if model ~= yuanyang then
        local no_kern = (l_kern == 0 and r_kern == 0 and one_side_space == 0)

        if not no_kern then
            local k
            local shrink_glue
            
            -- 如果 l_kern 是正数，创建一个带收缩量的 glue 代替 ker n
            if l_kern > 0 then
                local g = node_new(glue_id)
                g.width = l_kern        -- 理想宽度（居中效果）
                g.stretch = 0           -- 不拉伸
                g.shrink = l_kern       -- 允许收缩
                head,k = node_insertbefore (head, n, g)
            elseif l_kern < 0 then -- 负数依然用 kern 或者宽度为负的 glue 都行
                head,k = node_insertbefore (head, n, nodes_pool_kern (l_kern))
            else
                k = n
            end
            shrink_glue = find_shrink_glue(k, "prev")
            if shrink_glue then --前面的收缩，考虑前面是标点的情况
                local shrink = one_side_space
                if prev_p then
                    local prev_p_data = thirddata.zhpunc.punc_data(prev_p)
                    if prev_p_data then
                        shrink = one_side_space + prev_p_data["one_side_space"]
                    end
                end
                shrink_glue.shrink = shrink
            end
            
            head,k = node_insertafter (head, n, nodes_pool_kern (r_kern))
            if not next_p then --仅处理后面不是标时
                shrink_glue = find_shrink_glue(k, "next")
                if shrink_glue then
                    shrink_glue.shrink = one_side_space
                end
            end
        end
    end

    if thirddata.zhpunc.debug_punctuation then
        debug_log("punctuation",
            "apply glyph='%s' U+%04X class=%s model=%s quad=%.2fpt l/r-kern=%.2f/%.2fpt",
            utf8.char(char), char, tostring(char_class), tostring(model),
            quad / 65536, l_kern / 65536, r_kern / 65536)
    end
    return head
end

-- 处理基线偏移
local function apply_shift(n, char, amount)
    if not amount or amount == 0 then return false end
    local st = char_shift_cache[char]
    if st == nil then
        st = is_shift_class(char)
        char_shift_cache[char] = st
    end
    if st then
        n.yoffset = (n.yoffset or 0) + amount
        if thirddata.zhpunc.debug_shift then
            debug_log("shift",
                "apply class=%s glyph='%s' U+%04X delta=%dsp (%.4fpt) yoffset=%dsp (%.4fpt)",
                st, utf8.char(char), char, amount, amount / 65536,
                n.yoffset, n.yoffset / 65536)
        end
        return st
    end
    return false
end

-- 处理盘古之白
local function apply_pangu(head, n, glue_kind, prev_char, cur_char)
    local glue_template = (glue_kind == "kanji")  and kanji_glue
                       or (glue_kind == "xkanji") and xkanji_glue
    if not glue_template then return head, false end

    local should_insert = true
    local action = "INSERT"
    local old_desc = "-"
    local p_node = n.prev

    -- 回溯：跳过 whatsit / math 边界等非文本节点
    while p_node and p_node.id ~= glue_id
          and p_node.id ~= glyph_id and p_node.id ~= hlist_id do
        p_node = p_node.prev
    end

    if p_node and p_node.id == glue_id then
        if thirddata.zhpunc.debug_pangu then
            old_desc = glue_name(p_node) .. " (" .. glue_metrics(p_node) .. ")"
        end
        local st = p_node.subtype
        if st == INTERCHAR_SUBTYPE then
            if glue_kind == "kanji" then
                p_node.width = kanji_glue_template.width   -- 只改 width
                should_insert = false; action = "UNIFY-INTERCHAR"
            else
                should_insert = false; action = "KEEP"
            end
        elseif st == KANJISKIP_SUBTYPE or st == XKANJISKIP_SUBTYPE then
            -- 无条件统一为模板值
            p_node.width   = glue_template.width
            p_node.stretch = glue_template.stretch
            p_node.shrink  = glue_template.shrink
            p_node.subtype = (glue_kind == "kanji")
                             and KANJISKIP_SUBTYPE or XKANJISKIP_SUBTYPE
            should_insert  = false
            action         = (glue_kind == "kanji") and "UNIFY-K" or "UNIFY-X"
        elseif glue_kind == "xkanji" then
            -- 普通空格 → 原地改写为 xkanjiskip
            p_node.width   = glue_template.width
            p_node.stretch = glue_template.stretch
            p_node.shrink  = glue_template.shrink
            p_node.subtype = XKANJISKIP_SUBTYPE
            should_insert  = false
            action         = "UNIFY-SP"
        else
            should_insert = false; action = "SKIP"
        end
    end

    if should_insert then
        local glue = node_copy(glue_template)
        head = node_insertbefore(head, n, glue)
    end

    if thirddata.zhpunc.debug_pangu then
        local new_desc
        if should_insert then
            new_desc = glue_name(glue_template) .. " (" .. glue_metrics(glue_template) .. ")"
        elseif p_node then
            new_desc = glue_name(p_node) .. " (" .. glue_metrics(p_node) .. ")"
        else
            new_desc = "-"
        end
        debug_log("pangu", "%s | old=%s | new=%s | '%s' U+%04X -> '%s' U+%04X",
            action, old_desc, new_desc,
            utf8.char(prev_char), prev_char,
            utf8.char(cur_char), cur_char)
    end
    
    return head, should_insert
end

-- =========================================================
-- 主控制流程
-- =========================================================

function thirddata.zhpunc.process_all(head)
    local handler = scripts.handlers and scripts.handlers.custom
    local d = handler and handler.datasets and handler.datasets.default
    local shift_em       = thirddata.zhpunc.ybaselineshift or 0
    local do_pangu       = thirddata.zhpunc.pangu_enabled and d ~= nil
    local do_shift       = thirddata.zhpunc.shift_enabled and shift_em ~= 0
    local do_punctuation = zhpunc.punctuation_enabled
    local do_penalty     = thirddata.zhpunc.penalty_enabled

    if not do_pangu and not do_shift and not do_punctuation and not do_penalty then
        return head, true
    end

    local cfg = {
        k = { width = 0, stretch = 0, shrink = 0 },
        x = { width = 0, stretch = 0, shrink = 0 },
    }
    if do_pangu then
        cfg.k.width   = d.fixed_kanji_width_em        or 0
        cfg.k.stretch = d.inter_char_stretch_factor   or 0   -- 改：从 interchar 读
        cfg.k.shrink  = d.inter_char_shrink_factor    or 0   -- 改：从 interchar 读
        cfg.x.width   = d.fixed_xkanji_width_em       or 0
        cfg.x.stretch = d.fixed_xkanji_stretch_factor or 0   -- 不变（盘古之白独立）
        cfg.x.shrink  = d.fixed_xkanji_shrink_factor  or 0   -- 不变
    end

    local prev_type = nil
    local prev_char = nil
    local n_insert, n_skip = 0, 0
    local n = head
    
    lastfont = nil
    templates_dirty = false
    local debug_pangu = do_pangu and thirddata.zhpunc.debug_pangu

    local model = zhpunc.model
    local space_table = inserting_space[model]
    local centered_table = (model == quanjiao) and centered_quanjiao_chars or nil

    while n do
        -- 当前节点处理期间只会插入 glue/kern/penalty；提前保存原始后继，
        -- 处理完后可直接跳过本次新插入的非文本节点。
        local next_n = n.next
        local cur_char, cur_font
        if n.id == glyph_id then
            cur_char = n.char
            cur_font = n.font
        elseif n.id == hlist_id then
            local g = n.list
            if g and g.id == glyph_id and not g.next then
                cur_char = g.char
                cur_font = g.font
            end
        end

        if cur_char then
            local info
            if do_pangu or do_punctuation or do_penalty then
                -- 内联 get_char_info 的缓存查询，避免对每个字形都产生函数调用。
                -- 缓存填充约定见 get_char_info，整体失效见 clear_punc_cache。
                info = char_info_cache[cur_char]
                if info == nil then
                    info = get_char_info(cur_char)
                end
            end

            -- 2. Shift
            if do_shift then
                apply_shift(n, cur_char, em_to_sp(shift_em, cur_font))
            end

            -- 3. 盘古
            local cur_type
            local cur_latin_quote = quote_chars[cur_char] and node_quote_style(n) == true or false
            if do_pangu then
                if cur_latin_quote then
                    -- 共享引号按上下文判定，不能进字符级缓存
                    cur_type = TYPE_OTHER
                else
                    cur_type = info.type
                end
                -- 模板刷新独立于插胶：只要当前字符是 CJK 就刷新一次
                -- （refresh_templates 内部有 `f == lastfont and not dirty` 早退，
                --   所以这里不需要外面再判断字体是否变化）
                if cur_type == TYPE_CJK and (cur_font ~= lastfont or templates_dirty) then
                    refresh_templates(cur_font, cfg)
                end

                -- 直接查表：只有 prev_type 这一行存在、且当前类型有键时才插
                -- OTHER→CJK（ZWJ/emoji 后跟汉字）查表得 nil，不进块
                local prev_row = prev_type and insert_rules[prev_type]
                local glue_kind = prev_row and prev_row[cur_type]

                if glue_kind then
                    local template = (glue_kind == "kanji")  and kanji_glue
                                   or (glue_kind == "xkanji") and xkanji_glue
                    if template then
                        local inserted
                        head, inserted = apply_pangu(head, n, glue_kind, prev_char, cur_char)
                        if debug_pangu then
                            if inserted then n_insert = n_insert + 1 else n_skip = n_skip + 1 end
                        end
                    end
                end
                if cur_type ~= TYPE_NONE then
                    prev_type = cur_type
                    prev_char = cur_char
                end
            end

            -- 4. 标点字形处理与断行罚值分别受独立开关控制
            if do_punctuation or do_penalty then
                if info.class or info.pre_explicit or info.post_explicit then
                    if do_punctuation and info.class and is_punc(n, info) then
                        head = process_punc(head, n, cur_char, info.class,
                                            model, space_table, centered_table)
                    end
                    if do_penalty then
                        head = apply_break_penalty(head, n, info)
                    end
                end
            end
        end

        -- =========================================================
        -- 5. 安全跳转到下一个真实文本节点（用 ID 判断，避免 node_char）
        -- =========================================================
        n = next_n
        while n and n.id ~= glyph_id and n.id ~= hlist_id do
            n = n.next
        end
    end

    if debug_pangu then
        debug_log("pangu",
            "process k_em=%.4f x_em=%.4f xs=%.4f xh=%.4f | inserted=%d skipped=%d",
            cfg.k.width, cfg.x.width, cfg.x.stretch, cfg.x.shrink,
            n_insert, n_skip)
    end

    return head, true
end

-- 实现行间标点
local function raise_punc_to_hangjian(head)
    local n = head
    while n do
        local id = n.id
        if id == glyph_id or id == hlist_id then
            local char = node_char(n)
            if char and is_hangjian_punc(char) and node_quote_style(n) ~= true then
                thirddata.zhpunc.punc_data(n) --更新标点数据
                local cache_key = get_font_cache_key(node_font(n))
                local quad = thirddata.zhpunc.puncs_font[cache_key]["quad"]

                local list, p_class
                head, n, list, p_class = cut_punc_group(head,n)
                head, n = insert_list_before(head, n, list, p_class, quad)
            else
                n = n.next
            end
        else
            n = n.next
        end
    end
    return head
end

-- 将指定 kern 节点相邻的 kern 清零，避免与正常 kern 叠加
local function zero_adjacent_kern(kern, dir)
    local adj = dir == "prev" and kern.prev or kern.next
    if adj and adj.id == kern_id then
        adj.kern = 0
    end
end

-- 两端凸排
function thirddata.zhpunc.protrude(head)
    -- show_detail(head,"before")

    -- 单 glyph 列表：原逻辑 next_punc(head)=nil、prev_punc(tail)=nil，直接返回
    if head.id == glyph_id and not head.next then
        return head, false
    end

    local is_changed = false

    -- 左侧（行首凸排）
    local head_p = next_punc(head)
    if head_p and node_quote_style(head_p) ~= true
        and is_protrude_left_punc(node_char(head_p)) then
        local n_data = thirddata.zhpunc.punc_data(head_p)
        if n_data then
            local left_space = n_data["left_space"]
            local kern = node_new(kern_id, "leftmarginkern")
            kern.kern = -left_space
            head, kern = node_insertbefore(head, head_p, kern)
            zero_adjacent_kern(kern, "prev")
            is_changed = true
        end
    end

    -- 右侧（行尾凸排）
    local tail_p = prev_punc(node_tail(head))
    if tail_p and node_quote_style(tail_p) ~= true
        and is_protrude_right_punc(node_char(tail_p)) then
        local n_data = thirddata.zhpunc.punc_data(tail_p)
        if n_data then
            local right_space = n_data["right_space"]
            local kern = node_new(kern_id, "rightmarginkern")
            kern.kern = -right_space
            head, kern = node_insertafter(head, tail_p, kern)
            zero_adjacent_kern(kern, "next")
            is_changed = true
        end
    end

    -- show_detail(head,"after")
    return head, is_changed
end
function thirddata.zhpunc.protrude_main(head)
    if not zhpunc.punctuation_enabled then
        return head, true
    end
    local n = head
    while n do
        if n.id == hlist_id then
            local new_list, is_changed = thirddata.zhpunc.protrude(n.head)
            if is_changed then
                n.head = nil                       -- 解绑，防止共享
                local new_n = node_hpack(new_list, n.width, "exactly")
                head, new_n = node_insertbefore(head, n, new_n)
                head, n = node_remove(head, n, true)
            else
                n = n.next
            end
        else
            n = n.next
        end
    end
    return head, true
end

-- 独立处理行间标点（在节点流基本稳定后）
function thirddata.zhpunc.process_hangjian(head)
    if zhpunc.punctuation_enabled and thirddata.zhpunc.hangjian then
        head = raise_punc_to_hangjian(head)
    end
    return head, true
end

-- =========================================================
-- 对外接口与配置
-- =========================================================
-- 传参设置
-- 接收键值对字符串：\setupzhpunc[pattern=..., pangu=..., shift=..., penalty=..., punctuation=..., debug_*=...]
-- 缺省键保留原值，便于部分覆盖。
function thirddata.zhpunc.set(params)
    local settings = utilities.parsers.settings_to_hash(params or "") or {}

    local pattern = settings.pattern
    if pattern == quanjiao or pattern == kaiming or pattern == japanese
    or pattern == banjiao or pattern == yuanyang then
        thirddata.zhpunc.model = pattern
    end

    if settings.hangjian ~= nil then
        thirddata.zhpunc.hangjian = bool_val(settings.hangjian)
    end

    if settings.spacequad ~= nil then
        thirddata.zhpunc.space_quad = tonumber(settings.spacequad) or thirddata.zhpunc.space_quad
    end

    if settings.hangjianshift ~= nil then
        thirddata.zhpunc.hangjian_shift = tonumber(settings.hangjianshift) or thirddata.zhpunc.hangjian_shift
    end

    if settings.pangu ~= nil and settings.pangu ~= "" then
        thirddata.zhpunc.pangu_enabled = bool_val(settings.pangu)
    end
    if settings.shift ~= nil and settings.shift ~= "" then
        thirddata.zhpunc.shift_enabled = bool_val(settings.shift)
    end
    if settings.penalty ~= nil and settings.penalty ~= "" then
        thirddata.zhpunc.penalty_enabled = bool_val(settings.penalty)
    end
    if settings.punctuation ~= nil and settings.punctuation ~= "" then
        thirddata.zhpunc.punctuation_enabled = bool_val(settings.punctuation)
    end

    -- debug 是总开关；分类开关可在同一次设置中覆盖。
    if settings.debug ~= nil and settings.debug ~= "" then
        local on = bool_val(settings.debug)
        thirddata.zhpunc.debug             = on
        thirddata.zhpunc.debug_pangu       = on
        thirddata.zhpunc.debug_shift       = on
        thirddata.zhpunc.debug_penalty     = on
        thirddata.zhpunc.debug_punctuation = on
    end
    if settings.pangudebug ~= nil and settings.pangudebug ~= "" then
        thirddata.zhpunc.debug_pangu = bool_val(settings.pangudebug)
    end
    if settings.shiftdebug ~= nil and settings.shiftdebug ~= "" then
        thirddata.zhpunc.debug_shift = bool_val(settings.shiftdebug)
    end
    if settings.penaltydebug ~= nil and settings.penaltydebug ~= "" then
        thirddata.zhpunc.debug_penalty = bool_val(settings.penaltydebug)
    end
    if settings.punctuationdebug ~= nil and settings.punctuationdebug ~= "" then
        thirddata.zhpunc.debug_punctuation = bool_val(settings.punctuationdebug)
    end
    if (settings.pangudebug ~= nil and settings.pangudebug ~= "")
        or (settings.shiftdebug ~= nil and settings.shiftdebug ~= "")
        or (settings.penaltydebug ~= nil and settings.penaltydebug ~= "")
        or (settings.punctuationdebug ~= nil and settings.punctuationdebug ~= "") then
        thirddata.zhpunc.debug = false
    end

    clear_punc_cache()
end

-- 挂载/启动任务
function thirddata.zhpunc.append()
    if thirddata.zhpunc.appended then return end
    -- 字体切换必须在 font features（trep/kern/liga）之前完成，
    -- 且要排在 fonts.collections.process 之后（fallback 已选好字体）。
    nodes_tasks_appendaction("processors", "normalizers", "thirddata.zhpunc.process_quotes")
    nodes_tasks_appendaction("processors", "after", "thirddata.zhpunc.process_all")
    nodes_tasks_appendaction("processors", "after", "thirddata.zhpunc.process_hangjian")
    nodes_tasks_appendaction("finalizers", "after", "thirddata.zhpunc.protrude_main")
    thirddata.zhpunc.appended = true
end

-- ========== 用户扩展符号类别接口 ==========
-- 定义新的符号类别
-- @class_name: 类别名（如 "ordinal", "middle"）
-- @params: 参数字符串
function thirddata.zhpunc.define_class(class_name, params)
    if not class_name or class_name == "" then
        print("[zhpunc] Error: class name is required")
        return
    end

    local resolved = class_name

    local parsed = utilities.parsers.settings_to_hash(params) or {}

    thirddata.zhpunc.user_classes[resolved] = {
        kern             = opt_bool(parsed.kern),
        protrude_left    = opt_bool(parsed.protrudeleft),
        protrude_right   = opt_bool(parsed.protruderight),
        prebreakpenalty  = tonumber(parsed.prebreakpenalty),
        postbreakpenalty = tonumber(parsed.postbreakpenalty),
        quad             = positive_quad(parsed.quad),
        space_before     = tonumber(parsed.spacebefore) or 0,
        space_after      = tonumber(parsed.spaceafter) or 0,
    }

    -- 将新类别添加到 inserting_space 表中（供默认半角压缩逻辑沿用）
    if not inserting_space[kaiming] then inserting_space[kaiming] = {} end
    if not inserting_space[quanjiao] then inserting_space[quanjiao] = {} end
    if not inserting_space[japanese] then inserting_space[japanese] = {} end

    local space_quad   = thirddata.zhpunc.space_quad or 0.5
    local space_before = thirddata.zhpunc.user_classes[resolved].space_before
    local space_after  = thirddata.zhpunc.user_classes[resolved].space_after

    if space_after > 0 then
        local insert_value = space_after / space_quad
        inserting_space[kaiming][resolved]   = {[puncs_no] = insert_value}
        inserting_space[quanjiao][resolved]  = {[puncs_no] = insert_value}
        inserting_space[japanese][resolved]  = {[puncs_no] = insert_value}
    end
    if space_before > 0 then
        local insert_value = space_before / space_quad
        inserting_space[kaiming][puncs_no]   = inserting_space[kaiming][puncs_no]   or {}
        inserting_space[quanjiao][puncs_no]  = inserting_space[quanjiao][puncs_no]  or {}
        inserting_space[japanese][puncs_no]  = inserting_space[japanese][puncs_no]  or {}
        inserting_space[kaiming][puncs_no][resolved]   = insert_value
        inserting_space[quanjiao][puncs_no][resolved]  = insert_value
        inserting_space[japanese][puncs_no][resolved]  = insert_value
    end

    clear_punc_cache()
end

-- 添加符号到类别
-- @class_name: 类别名（可以是预定义类别或用户定义类别）
-- @chars_str: 符号字符串（如 "☆★○●"）
function thirddata.zhpunc.add_to_class(class_name, chars_str)
    if not class_name or not chars_str then
        print("[zhpunc] Error: class name and chars are required")
        return
    end
    
    local chars = parse_chars(chars_str)
    
    local target_class = class_name

    local class_props = thirddata.zhpunc.user_classes[target_class] or {}

    -- 校验：未知类别发出警告（不中断），避免用户误用却无从察觉
    local is_predefined = class_defaults[class_name] ~= nil
    if not is_predefined and not thirddata.zhpunc.user_classes[target_class] then
        print("[zhpunc] warning: category \'" .. class_name
            .. "\' 尚未用 \\definepuncs 定义，字符将无默认行为")
    end
    
    for _, char in ipairs(chars) do
        thirddata.zhpunc.user_char_class[char] = target_class
        
        -- 应用类别的凸排、禁排属性
        if class_props.protrude_left ~= nil then
            thirddata.zhpunc.user_protrude_left[char] = class_props.protrude_left
        end
        if class_props.protrude_right ~= nil then
            thirddata.zhpunc.user_protrude_right[char] = class_props.protrude_right
        end
        if class_props.quad ~= nil then
            thirddata.zhpunc.user_quad[char] = class_props.quad
        end
        -- 类别的前、后加空以角数存档（C：与 model/全半角无关，始终生效）
        local us = thirddata.zhpunc.user_space[char] or {}
        if class_props.space_after and class_props.space_after > 0 then
            us.after = class_props.space_after
        end
        if class_props.space_before and class_props.space_before > 0 then
            us.before = class_props.space_before
        end
        if us.after or us.before then
            thirddata.zhpunc.user_space[char] = us
        end
    end

    clear_punc_cache()
end

-- 从类别移除符号
-- @chars_str: 符号字符串
-- 注意：用户类别映射也会被清除，这意味着符号将脱离标点处理系统
function thirddata.zhpunc.remove_from_class(chars_str)
    if not chars_str then
        print("[zhpunc] Error: chars are required")
        return
    end
    
    local chars = parse_chars(chars_str)
    local tables_to_clear = {
        thirddata.zhpunc.user_char_class,
        thirddata.zhpunc.user_kern,
        thirddata.zhpunc.user_hangjian,
        thirddata.zhpunc.user_rotate,
        thirddata.zhpunc.user_protrude_left,
        thirddata.zhpunc.user_protrude_right,
        thirddata.zhpunc.user_prebreakpenalty,
        thirddata.zhpunc.user_postbreakpenalty,
        thirddata.zhpunc.user_quad,
        thirddata.zhpunc.user_space,
        -- puncs,
        -- puncs_to_hangjian,
        -- puncs_to_rotate,
    }
    
    for _, char in ipairs(chars) do
        for _, tbl in ipairs(tables_to_clear) do
            tbl[char] = nil
        end
    end

    clear_punc_cache()
end

-- 设置符号的特殊行为
-- @chars_str: 符号字符串
-- @params: 参数字符串
function thirddata.zhpunc.setup_chars(chars_str, params)
    if not chars_str or not params then
        print("[zhpunc] Error: chars and params are required")
        return
    end

    local chars = parse_chars(chars_str)
    local parsed = utilities.parsers.settings_to_hash(params) or {}

    -- 循环外一次性解析（parsed 与 char 无关）
    local p = {
        class           = parsed.class or nil,
        kern            = opt_bool(parsed.kern),
        hangjian        = opt_bool(parsed.hangjian),
        rotate          = opt_bool(parsed.rotate),
        protrudeleft    = opt_bool(parsed.protrudeleft),
        protruderight   = opt_bool(parsed.protruderight),
        prebreakpenalty  = tonumber(parsed.prebreakpenalty),
        postbreakpenalty = tonumber(parsed.postbreakpenalty),
        quad            = positive_quad(parsed.quad),
        spacebefore     = tonumber(parsed.spacebefore),
        spaceafter      = tonumber(parsed.spaceafter),
    }

    for _, char in ipairs(chars) do
        if p.class then
            thirddata.zhpunc.user_char_class[char] = p.class
        end
        if p.kern ~= nil then
            thirddata.zhpunc.user_kern[char] = p.kern
        end
        if p.hangjian ~= nil then
            thirddata.zhpunc.user_hangjian[char] = p.hangjian
        end
        if p.rotate ~= nil then
            thirddata.zhpunc.user_rotate[char] = p.rotate
        end
        if p.protrudeleft ~= nil then
            thirddata.zhpunc.user_protrude_left[char] = p.protrudeleft
        end
        if p.protruderight ~= nil then
            thirddata.zhpunc.user_protrude_right[char] = p.protruderight
        end
        if p.prebreakpenalty ~= nil then
            thirddata.zhpunc.user_prebreakpenalty[char] = p.prebreakpenalty
        end
        if p.postbreakpenalty ~= nil then
            thirddata.zhpunc.user_postbreakpenalty[char] = p.postbreakpenalty
        end
        if p.quad ~= nil then
            thirddata.zhpunc.user_quad[char] = p.quad
            -- quad 参与 punc_data 的缓存数值，变更后使该字符的所有缓存失效
            for _, fc in next, thirddata.zhpunc.puncs_font do
                fc[char] = nil
            end
        end
        if p.spacebefore ~= nil or p.spaceafter ~= nil then
            local us = thirddata.zhpunc.user_space[char] or {}
            if p.spacebefore ~= nil then
                us.before = (p.spacebefore > 0) and p.spacebefore or nil
            end
            if p.spaceafter ~= nil then
                us.after = (p.spaceafter > 0) and p.spaceafter or nil
            end
            thirddata.zhpunc.user_space[char] =
                (us.before or us.after) and us or nil
        end
    end

    clear_punc_cache()
end

-- =========================================================
--   第一路：弹性 → scripts.handlers.custom.datasets.default 字段
--   第二路：宽度 → tex.setglue("kanjiskip"/"xkanjiskip")
-- =========================================================
local dataset_keys = {
    -- CJK–CJK 弹性：stretch/shrink 直接控制 scrp-cjk 的 interchar 因子
    stretch                 = "inter_char_stretch_factor",
    shrink                  = "inter_char_shrink_factor",
    -- 以下保留，供纯 scrp-cjk 模式（width=0）使用
    intercharstretch        = "inter_char_stretch_factor",
    intercharshrink         = "inter_char_shrink_factor",
    intercharhalfstretch    = "inter_char_half_stretch_factor",
    intercharhalfshrink     = "inter_char_half_shrink_factor",
    intercharquarterstretch = "inter_char_quarter_stretch_factor",
    intercharquartershrink  = "inter_char_quarter_shrink_factor",
    intercharhangulpenalty  = "inter_char_hangul_penalty",
}

function zhpunc.setdataset(method, name, kv)
    local handler = scripts.handlers and scripts.handlers[method]
    if not handler then
        logs.report("pangu", "method not found: %s", method)
        return
    end
    local d = handler.datasets and handler.datasets[name]
    if not d then
        logs.report("pangu", "dataset not found: %s/%s", method, name)
        return
    end

    -- 弹性：写 dataset 字段（不变）
    for short, value in next, kv do
        local field = dataset_keys[short]
        if field then
            d[field] = tonumber(value)
        end
    end

    -- 宽度：只存 em 值，不调 tex.setglue
    if kv.width ~= nil then
        d.fixed_kanji_width_em = tonumber(kv.width)
        templates_dirty = true
    end
    if kv.halfwidth ~= nil then
        d.fixed_xkanji_width_em = tonumber(kv.halfwidth)
        templates_dirty = true
    end

    -- 伸缩：作为"因子"存储
    if kv.halfstretch ~= nil then
        d.fixed_xkanji_stretch_factor = tonumber(kv.halfstretch)
        templates_dirty = true
    end
    if kv.halfshrink ~= nil then
        d.fixed_xkanji_shrink_factor = tonumber(kv.halfshrink)
        templates_dirty = true
    end
    -- 基线偏移：\setupkanjiskip[yshift=0.08] 表示 0.08em，0 关闭
    if kv.yshift ~= nil then
        local n = tonumber(kv.yshift)
        if n then
            thirddata.zhpunc.ybaselineshift = n
        else
            logs.report("pangu", "invalid yshift value (expect em factor, e.g. 0.08): %s",
                tostring(kv.yshift))
        end
    end
end

-- =========================================================
-- 自建 hanzi 注入器：只删除打字空格（spaceskip / xspaceskip），
-- 保留 \hskip、\quad、\hspace、\hfil 等显式间距（userskip / fil 等）。
-- 逻辑搬自 scrp-cjk.lmt 的 hanzi 注入器，原文件不改动。
-- =========================================================
(function()
    local zh_nuts               = nodes.nuts
    local zh_getnext            = zh_nuts.getnext
    local zh_getprev            = zh_nuts.getprev
    local zh_getid              = zh_nuts.getid
    local zh_getfont            = zh_nuts.getfont
    local zh_getsubtype         = zh_nuts.getsubtype
    local zh_remove             = zh_nuts.remove
    local zh_insertbefore       = zh_nuts.insertbefore
    local zh_setattributelist   = zh_nuts.setattributelist
    local zh_new_glue           = zh_nuts.pool.glue
    local zh_new_penalty        = zh_nuts.pool.penalty
    local zh_new_intercharglue  = zh_nuts.pool.intercharacterglue

    local zh_getscriptstatus    = scripts.getstatus
    local zh_getscriptdata      = scripts.getdata
    local zh_quaddata           = quads

    local zh_glyph_code         = nodes.nodecodes.glyph
    local zh_spaceskip_code     = nodes.gluecodes.spaceskip
    local zh_xspaceskip_code    = nodes.gluecodes.xspaceskip

    local zh_inter_char_shrink          = 0
    local zh_inter_char_stretch         = 0
    local zh_inter_char_half_shrink     = 0
    local zh_inter_char_half_stretch    = 0
    local zh_inter_char_quarter_shrink  = 0
    local zh_inter_char_quarter_stretch = 0
    local zh_inter_char_hangul_penalty  = 0

    local function zh_set_parameters(font, data)
        local quad = zh_quaddata[font]
        zh_inter_char_shrink          = data.inter_char_shrink_factor          * quad
        zh_inter_char_stretch         = data.inter_char_stretch_factor         * quad
        zh_inter_char_half_shrink     = data.inter_char_half_shrink_factor     * quad
        zh_inter_char_half_stretch    = data.inter_char_half_stretch_factor    * quad
        zh_inter_char_quarter_shrink  = data.inter_char_quarter_shrink_factor  * quad
        zh_inter_char_quarter_stretch = data.inter_char_quarter_stretch_factor * quad
        zh_inter_char_hangul_penalty  = data.inter_char_hangul_penalty
    end

    local function zh_insert_node_before(head, current, what)
        if zh_setattributelist and what and current then
            zh_setattributelist(what, current)
        end
        zh_insertbefore(head, current, what)
    end

    local function stretch_break(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, 0))
    end

    local function korean_break(head, current)
        zh_insert_node_before(head, current, zh_new_penalty(zh_inter_char_hangul_penalty))
    end

    local function nobreak_stretch(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, 0))
    end

    local function nobreak_shrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, 0, zh_inter_char_half_shrink))
    end

    local function nobreak_autoshrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, 0, zh_inter_char_half_shrink))
    end

    local function nobreak_shrink_nobreak_stretch(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, 0, zh_inter_char_half_shrink))
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, 0))
    end

    local function nobreak_autoshrink_nobreak_stretch(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, 0, zh_inter_char_half_shrink))
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, 0))
    end

    local function nobreak_shrink_break_stretch(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
    end

    local function nobreak_autoshrink_break_stretch(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
    end

    local function nobreak_shrink_break_stretch_nobreak_shrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, 0))
    end

    local function nobreak_autoshrink_break_stretch_nobreak_autoshrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, 0, zh_inter_char_half_shrink))
    end

    local function nobreak_autoshrink_break_stretch_nobreak_shrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, 0, zh_inter_char_half_shrink))
    end

    local function nobreak_shrink_break_stretch_nobreak_autoshrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, 0))
    end

    local function nobreak_stretch_break_autoshrink(head, current)
        zh_insert_node_before(head, current, zh_new_intercharglue(0, 0, zh_inter_char_stretch, zh_inter_char_half_shrink))
    end

    local chinese_0 = {}

    local chinese_1 = {
        jamo_initial     = korean_break,
        korean           = korean_break,
        chinese          = stretch_break,
        hiragana         = stretch_break,
        katakana         = stretch_break,
        half_width_open  = nobreak_stretch_break_autoshrink,
        half_width_close = nobreak_stretch,
        full_width_open  = nobreak_shrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_stretch,
        full_width_punct = nobreak_stretch,
        non_starter      = nobreak_stretch,
        other            = stretch_break,
    }

    local chinese_2 = {
        jamo_initial     = korean_break,
        korean           = stretch_break,
        chinese          = stretch_break,
        hiragana         = stretch_break,
        katakana         = stretch_break,
        half_width_open  = nobreak_stretch_break_autoshrink,
        half_width_close = nobreak_stretch,
        full_width_open  = nobreak_shrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_stretch,
        full_width_punct = nobreak_stretch,
        hyphen           = nobreak_stretch,
        non_starter      = nobreak_stretch,
        other            = stretch_break,
    }

    local chinese_3 = {
        jamo_initial     = korean_break,
        korean           = stretch_break,
        chinese          = stretch_break,
        hiragana         = stretch_break,
        katakana         = stretch_break,
        half_width_open  = nobreak_stretch_break_autoshrink,
        half_width_close = nobreak_stretch,
        full_width_open  = nobreak_shrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_stretch,
        full_width_punct = nobreak_stretch,
        non_starter      = nobreak_stretch,
        other            = stretch_break,
    }

    local chinese_4 = {
        half_width_open  = nobreak_autoshrink,
        full_width_open  = nobreak_shrink,
    }

    local chinese_5 = {
        jamo_initial     = stretch_break,
        korean           = stretch_break,
        chinese          = stretch_break,
        hiragana         = stretch_break,
        katakana         = stretch_break,
        half_width_open  = nobreak_stretch_break_autoshrink,
        half_width_close = nobreak_stretch,
        full_width_open  = nobreak_shrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_stretch,
        full_width_punct = nobreak_stretch,
        non_starter      = nobreak_stretch,
        other            = stretch_break,
    }

    local chinese_6 = {
        jamo_initial     = nobreak_stretch,
        korean           = nobreak_stretch,
        chinese          = nobreak_stretch,
        hiragana         = nobreak_stretch,
        katakana         = nobreak_stretch,
        half_width_open  = nobreak_stretch_break_autoshrink,
        half_width_close = nobreak_stretch,
        full_width_open  = nobreak_shrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_stretch,
        full_width_punct = nobreak_stretch,
        hyphen           = nobreak_stretch,
        non_starter      = nobreak_stretch,
        other            = nobreak_stretch,
    }

    local chinese_7 = {
        jami_initial     = nobreak_shrink_break_stretch,
        korean           = nobreak_shrink_break_stretch,
        chinese          = stretch_break,
        hiragana         = stretch_break,
        katakana         = stretch_break,
        half_width_open  = nobreak_shrink_break_stretch_nobreak_autoshrink,
        half_width_close = nobreak_shrink_nobreak_stretch,
        full_width_open  = nobreak_shrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_shrink_nobreak_stretch,
        full_width_punct = nobreak_shrink_nobreak_stretch,
        hyphen           = nobreak_shrink_break_stretch,
        non_starter      = nobreak_shrink_break_stretch,
        other            = nobreak_shrink_break_stretch,
    }

    local chinese_8 = {
        jami_initial     = nobreak_shrink_break_stretch,
        korean           = nobreak_autoshrink_break_stretch,
        chinese          = stretch_break,
        hiragana         = stretch_break,
        katakana         = stretch_break,
        half_width_open  = nobreak_autoshrink_break_stretch_nobreak_autoshrink,
        half_width_close = nobreak_autoshrink_nobreak_stretch,
        full_width_open  = nobreak_autoshrink_break_stretch_nobreak_shrink,
        full_width_close = nobreak_autoshrink_nobreak_stretch,
        full_width_punct = nobreak_autoshrink_nobreak_stretch,
        hyphen           = nobreak_autoshrink_break_stretch,
        non_starter      = nobreak_autoshrink_break_stretch,
        other            = nobreak_autoshrink_break_stretch,
    }

    local injectors = { -- [previous] [current]
        jamo_final       = chinese_1,
        korean           = chinese_1,
        chinese          = chinese_2,
        hiragana         = chinese_2,
        katakana         = chinese_2,
        hyphen           = chinese_3,
        start            = chinese_4,
        other            = chinese_5,
        non_starter      = chinese_5,
        full_width_open  = chinese_6,
        half_width_open  = chinese_6,
        full_width_close = chinese_7,
        full_width_punct = chinese_7,
        half_width_close = chinese_8,
    }

    local function process(head, first, last)
        if first ~= last then
            local lastfont = nil
            local previous = "start"
            while true do
                local upcoming = zh_getnext(first)
                local id       = zh_getid(first)
                if id == zh_glyph_code then
                    local current = zh_getscriptstatus(first)
                    local action  = injectors[previous]
                    if action then
                        action = action[current]
                        if action then
                            local font = zh_getfont(first)
                            if font ~= lastfont then
                                lastfont = font
                                zh_set_parameters(font, zh_getscriptdata(first))
                            end
                            action(head, first)
                        end
                    end
                    previous = current
                else -- glue
                    local p = zh_getprev(first)
                    local n = upcoming
                    if p and n then
                        local pid = zh_getid(p)
                        local nid = zh_getid(n)
                        if pid == zh_glyph_code and nid == zh_glyph_code then
                            local pcjk = zh_getscriptstatus(p)
                            local ncjk = zh_getscriptstatus(n)
                            if not pcjk                        or not ncjk
                                or pcjk == "korean"            or ncjk == "korean"
                                or pcjk == "other"             or ncjk == "other"
                                or pcjk == "jamo_final"        or ncjk == "jamo_initial"
                                or pcjk == "half_width_close"  or ncjk == "half_width_open" then
                                previous = "start"
                            else
                                local subtype = zh_getsubtype(first)
                                if subtype == zh_spaceskip_code or subtype == zh_xspaceskip_code then
                                    -- 打字空格：删除，继续视为连续汉字
                                    zh_remove(head, first, true)
                                    previous = pcjk
                                else
                                    -- \hskip / \quad / \hspace / \hfil 等显式间距：保留，不插字间胶
                                    previous = "start"
                                end
                            end
                        else
                            previous = "start"
                        end
                    else
                        previous = "start"
                    end
                end
                if first == last or not upcoming then
                    break
                else
                    first = upcoming
                end
            end
        end
    end

    scripts.installmethod {
        name     = "custom",
        injector = process,
        datasets = {
            default = {
                inter_char_shrink_factor          = 0.10,
                inter_char_stretch_factor         = 0.10,
                inter_char_half_shrink_factor     = 0.10,
                inter_char_half_stretch_factor    = 0.10,
                inter_char_quarter_shrink_factor  = 0.05,
                inter_char_quarter_stretch_factor = 0.05,
                inter_char_hangul_penalty         = 50,
            },
        },
    }
end)()

function thirddata.zhpunc.debugglues(head)
    local function dump(list, indent)
        local out = {}
        for n in node.traverse(list) do out[#out+1] = short(n) end
        print(indent .. table.concat(out, " "))
    end

    print("========== NODE STREAM ==========")
    for n in node.traverse(head) do
        if n.id == node.id"hlist" then
            print("--- hlist ---")
            if n.head then dump(n.head, "  ") end
        elseif n.id == node.id"vlist" then
            print("--- vlist ---")
            if n.head then dump(n.head, "  ") end
        else
            print("  " .. short(n))
        end
    end
    print("=================================")
    return head
end

return thirddata.zhpunc


