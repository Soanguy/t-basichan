if not modules then modules = { } end modules ['m-pinyin'] = {
    version   = 1.2,
    comment   = "Pinyin support for ConTeXt (node based annotations)",
    author    = "Based on xpinyin for LaTeX",
}

local insert, concat = table.insert, table.concat
local gmatch, gsub, sub = string.gmatch, string.gsub, string.sub
local tonumber, type = tonumber, type
local utfbyte = utf.byte
local utfvalues = utf.values

-- ---------------------------------------------------------------------------
-- UTF-8 helpers
-- ---------------------------------------------------------------------------

-- 返回逐 UTF-8 字符迭代器。
local function utf8chars(s)
    local i, len = 1, #s
    return function()
        if i > len then return nil end
        local b = s:byte(i)
        if not b then return nil end
        local n = b < 0x80 and 1 or b < 0xE0 and 2 or b < 0xF0 and 3 or 4
        if i + n - 1 > len then n = 1 end
        local c = sub(s, i, i + n - 1)
        i = i + n
        return c
    end
end

-- 判断码位是否属于汉字区。
local function is_hanzi(code)
    if not code then return false end
    return (code >= 0x4E00  and code <= 0x9FFF)
        or (code >= 0x3400  and code <= 0x4DBF)
        or (code >= 0xF900  and code <= 0xFAFF)
        or (code >= 0x20000 and code <= 0x2EBEF)
        or (code >= 0x30000 and code <= 0x323AF)
end

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------

local pinyin_data = { }
local data_loaded = false
local load_attempted = false

-- 当前注音作用域解析后的字体与颜色状态。
local resolved = {
    style           = 0,
    bodystyle       = 0,
    color           = false,
    bodycolor       = false,
}


-- ---------------------------------------------------------------------------
-- Tone conversion
-- ---------------------------------------------------------------------------

local tone_marks = {
    a = { "\u{0101}", "\u{00E1}", "\u{01CE}", "\u{00E0}" },
    e = { "\u{0113}", "\u{00E9}", "\u{011B}", "\u{00E8}" },
    i = { "\u{012B}", "\u{00ED}", "\u{01D0}", "\u{00EC}" },
    o = { "\u{014D}", "\u{00F3}", "\u{01D2}", "\u{00F2}" },
    u = { "\u{016B}", "\u{00FA}", "\u{01D4}", "\u{00F9}" },
    ü = { "\u{01D6}", "\u{01D8}", "\u{01DA}", "\u{01DC}" },
    v = { "\u{01D6}", "\u{01D8}", "\u{01DA}", "\u{01DC}" },
}

-- 把数字声调转换为带调拼音。
local function convert_tone(syllable, tone)
    tone = tonumber(tone) or 0
    if tone < 1 or tone > 4 then
        return syllable
    end
    local first_char = sub(syllable, 1, 1)
    local omit_dots = (first_char == "j" or first_char == "q" or first_char == "x")
    syllable = gsub(syllable, "v", "ü")
    if omit_dots then
        syllable = gsub(syllable, "ü", "u")
    end
    local vowels = { }
    local byte_pos = 1
    for uchar in utf8chars(syllable) do
        if tone_marks[uchar] then
            insert(vowels, { char = uchar, byte = byte_pos, len = #uchar })
        end
        byte_pos = byte_pos + #uchar
    end
    if #vowels == 0 then
        return syllable
    end
    local priority = { a = 1, o = 2, e = 3 }
    local target, bestp = nil, math.huge
    for i = 1, #vowels do
        local v = vowels[i]
        local p = priority[v.char] or (4 + (#vowels - i))
        if p < bestp then
            target, bestp = v, p
        end
    end
    local before = sub(syllable, 1, target.byte - 1)
    local after  = sub(syllable, target.byte + target.len)
    return before .. tone_marks[target.char][tone] .. after
end

-- 格式化单个拼音字符串，例如 chong2 -> chóng。
local function format_pinyin(pinyin_str)
    if not pinyin_str then
        return ""
    end
    for char in gmatch(pinyin_str, "([%z\1-\127\194-\244][\128-\191]*)") do
        local code = utfbyte(char)
        if code and code ~= 0x00FC and (
            (code >= 0x00C0 and code <= 0x00FF) or
            (code >= 0x0100 and code <= 0x024F) or
            (code >= 0x1E00 and code <= 0x1EFF)
        ) then
            return pinyin_str
        end
    end
    local base, tone = pinyin_str:match("([a-zA-Zü]+)([1-5]?)")
    if not base then
        return pinyin_str
    end
    tone = tonumber(tone) or 0
    if tone == 0 or tone == 5 then
        return base
    end
    return convert_tone(base, tone)
end

-- ---------------------------------------------------------------------------
-- Data loading
-- ---------------------------------------------------------------------------

-- 从 pinyin-data.lua 读取汉字拼音表。
local function load_pinyin_data()
    local filename = resolvers and resolvers.findfile("pinyin-data.lua")
                     or "data-index/pinyin-data.lua"
    if not filename then
        return false
    end
    local chunk, err = loadfile(filename)
    if not chunk then
        return false
    end
    local ok, data = pcall(chunk)
    if not ok or type(data) ~= "table" then
        return false
    end
    pinyin_data = data
    return true
end

-- 确保拼音表只尝试加载一次。
local function ensure_data()
    if data_loaded then return end
    if load_attempted then return end
    load_attempted = true
    if load_pinyin_data() then
        data_loaded = true
    end
end

-- ---------------------------------------------------------------------------
-- User API
-- ---------------------------------------------------------------------------

-- 设置单个汉字的拼音；replace_all 为真时覆盖全部读音。
local function set_pinyin(char, pinyin, replace_all)
    ensure_data()
    local code = type(char) == "number" and char or utfbyte(char)
    if not code then
        return false
    end
    if not pinyin_data[code] then
        pinyin_data[code] = { }
    end
    if type(pinyin) == "table" then
        pinyin_data[code] = pinyin
    elseif replace_all then
        pinyin_data[code] = { pinyin }
    else
        pinyin_data[code][1] = pinyin
    end
    return true
end

-- 格式化整串拼音并写入 TeX 输出。
local function format_pinyin_string(pinyin_str)
    if not pinyin_str or pinyin_str == "" then
        return ""
    end
    local result = { }
    local current = ""
    for uchar in utf8chars(pinyin_str) do
        local byte = utfbyte(uchar)
        if (byte >= 0x0041 and byte <= 0x005A) or
           (byte >= 0x0061 and byte <= 0x007A) or
           byte == 0x00FC or byte == 0x0076 then
            current = current .. uchar
        elseif byte >= 0x0031 and byte <= 0x0035 then
            if current ~= "" then
                insert(result, format_pinyin(current .. uchar))
                current = ""
            end
        else
            if current ~= "" then
                insert(result, current)
                current = ""
            end
        end
    end
    if current ~= "" then
        insert(result, current)
    end
    context(concat(result, " "))
end

-- ---------------------------------------------------------------------------
-- Node based annotations
-- ---------------------------------------------------------------------------

local nuts            = nodes.nuts
local nodepool        = nuts.pool

local getid           = nuts.getid
local getnext         = nuts.getnext
local getprev         = nuts.getprev
local setnext         = nuts.setnext
local setprev         = nuts.setprev
local setlink         = nuts.setlink
local getattr         = nuts.getattr
local setattr         = nuts.setattr
local unsetattribute  = nuts.unsetattribute
local getchar         = nuts.getchar
local getfont         = nuts.getfont
local setfont         = nuts.setfont
local getwidth        = nuts.getwidth
local getheight       = nuts.getheight
local getdepth        = nuts.getdepth
local setheight       = nuts.setheight
local setdepth        = nuts.setdepth
local getscales       = nuts.getscales
local setscales       = nuts.setscales
local copy_node       = nuts.copy
local getattrlist     = nuts.getattrlist
local setattrlist     = nuts.setattrlist
local copylist        = nuts.copylist
local new_glyph       = nodepool.glyph
local new_kern        = nodepool.kern
local new_glue        = nodepool.glue
local hpack           = nuts.hpack
local vpack           = nuts.vpack

local registervalue   = attributes.registervalue
local getvalue        = attributes.getvalue
local texsetattribute = tex.setattribute
local texgetattribute = tex.getattribute

local nodecodes       = nodes.nodecodes
local glyph_code      = nodecodes.glyph

local a_pinyin        <const> = attributes.private("pinyin")
local a_color         <const> = attributes.private("color")
local a_colormodel    <const> = attributes.private("colormodel")

thirddata = thirddata or { }
languages = languages or { }
local pinyin = thirddata.pinyin or { }
thirddata.pinyin = pinyin
languages.pinyin = pinyin

local enabled = false
local annotboxnum, markedboxnum

-- 记录 TeX 侧注音盒与 marked 盒的寄存器编号。
function pinyin.setboxes(annotnum, markednum)
    annotboxnum = annotnum
    markedboxnum = markednum
end

-- 挂载注音节点处理器（必须在 zhpunc 之后）。
function pinyin.enable()
    if not enabled then
        -- This has to be appended after zhpunc's "processors/after" actions,
        -- otherwise the annotation boxes hide the Hanzi glyphs from Pangu.
        nodes.tasks.appendaction("processors", "after",
            "languages.pinyin.handler", nil, "nut", "enabled")
        enabled = true
    end
end

-- 保存当前解析出的字体与颜色状态。
function pinyin.storestate(stylekey, colorkey, hasstyle, hascolor)
    resolved[stylekey] = (hasstyle ~= 0 and font.current()) or 0
    if hascolor == 0 or texgetattribute(a_color) == nil then
        resolved[colorkey] = false
    else
        resolved[colorkey] = {
            color      = texgetattribute(a_color),
            colormodel = texgetattribute(a_colormodel),
        }
    end
end

local metric_chars <const> = { 0x6C49, 0x56FD, 0x91CD, 0x6C38, 0x9F99 }
local referenceheight_cache = { }

-- 用样本汉字测量参考高度，并按字体和缩放缓存。
local function measure_referenceheight(fontid, sx, sy, sz)
    local key = fontid .. ":" .. tostring(sx) .. ":" .. tostring(sy) .. ":" .. tostring(sz)
    local cached = referenceheight_cache[key]
    if cached then
        return cached
    end
    local head, tail
    for _, cp in ipairs(metric_chars) do
        local g = new_glyph(fontid, cp)
        if sx then
            setscales(g, sx, sy, sz)
        end
        if tail then
            setlink(tail, g)
        else
            head = g
        end
        tail = g
    end
    local height = head and getheight(hpack(head)) or 0
    referenceheight_cache[key] = height
    return height
end

-- 把逗号或空白分隔的手动拼音列表拆成数组。
local function split_manual(s)
    if not s or s == "" then
        return nil
    end
    local t = { }
    for p in gmatch(s, "[^,%s]+") do
        insert(t, p)
    end
    return #t > 0 and t or nil
end

-- 把当前注音配置登记到私有属性，供节点处理器读取。
function pinyin.setattr(opts)
    ensure_data()
    local manual = split_manual(opts.manual)
    local spec = {
        manual         = manual,
        multiple       = opts.multiple == "yes",
        markpolyphone  = opts.markpolyphone == "yes",
        ratio          = tonumber(opts.ratio) or 1,
        vsep           = tonumber(opts.vsep) or 0,
        hsep           = tonumber(opts.hsep) or 0,
        pysep          = tonumber(opts.pysep) or 0,
        stylefont      = resolved.style ~= 0 and resolved.style or nil,
        bodyfont       = resolved.bodystyle ~= 0 and resolved.bodystyle or nil,
        color          = resolved.color,
        bodycolor      = resolved.bodycolor,
        markid         = tonumber(opts.markid),
    }
    local value = registervalue(a_pinyin, spec)
    texsetattribute(a_pinyin, value)
end

-- 读取汉字拼音，并判断是否为多音字。
local function get_pinyin_info(code, multiple)
    local all = pinyin_data[code]
    local ispolyphone = all and #all > 1
    local py
    if multiple then
        if all and #all > 0 then
            py = concat(all, " ")
        end
    elseif all then
        py = all[1]
    end
    return py, ispolyphone
end

-- 给节点应用已解析的颜色属性。
local function apply_color(node, c)
    if c then
        setattr(node, a_color, c.color)
        if c.colormodel ~= nil then
            setattr(node, a_colormodel, c.colormodel)
        end
    end
end

-- 创建拼音 glyph 节点，继承基字符属性并应用样式。
local function make_pinyin_node(base, cp, font, spec)
    local g = new_glyph(font, cp)
    local attrs = getattrlist(base)
    if attrs then
        setattrlist(g, attrs)
    end
    unsetattribute(g, a_pinyin)
    apply_color(g, spec.color)
    if spec.ratio and spec.ratio ~= 1 then
        setscales(g, spec.ratio * 1000, 1000, 1000)
    end
    return g
end

-- 用 TeX 侧保存的 mark 宏包裹整个注音盒子。
local function apply_mark(annotation, spec)
    local markid = spec.markid
    if not markid or not annotboxnum then
        return nil
    end
    local name = "pinyin@mark@" .. markid
    tex.box[annotboxnum] = nodes.tonode(annotation)
    tex.runlocal(name)
    local box = tex.box[markedboxnum]
    if not box then
        return nil
    end
    local marked = copylist(nodes.tonut(box))
    tex.box[annotboxnum] = nil
    tex.box[markedboxnum] = nil
    return marked
end

local descender_cache = { }
local descender_chars <const> = { 0x67, 0x6A, 0x70, 0x71, 0x79 }

-- 计算拼音下行字符的最大深度，并按字体和比例缓存。
local function pinyin_descender(font, ratio)
    ratio = ratio or 1
    local key = font .. ":" .. tostring(ratio)
    local cached = descender_cache[key]
    if cached then
        return cached
    end
    local maxdepth = 0
    for _, cp in ipairs(descender_chars) do
        local g = new_glyph(font, cp)
        if ratio ~= 1 then
            setscales(g, ratio * 1000, 1000, 1000)
        end
        local h = hpack(g)
        local d = getdepth(h)
        if d > maxdepth then
            maxdepth = d
        end
    end
    descender_cache[key] = maxdepth
    return maxdepth
end

-- 把内容盒子居中到指定总宽度。
local function centered_line(content, total)
    local width = getwidth(content)
    local left  = (total - width) / 2
    local head  = new_kern(left)
    setlink(head, content)
    local last = new_kern(total - left - width)
    setlink(content, last)
    return hpack(head)
end

-- 构建“上拼音、下汉字”的注音盒子。
local function build_annotation(base, cp, py, spec, ispolyphone)
    local original_font = getfont(base)
    local pyfont = spec.stylefont or original_font
    local phead, ptail = nil, nil
    local pysep = spec.pysep or 0
    for charcp in utfvalues(py) do
        local g
        if charcp == 32 then
            g = new_kern(pysep)
        else
            g = make_pinyin_node(base, charcp, pyfont, spec)
        end
        if ptail then
            setlink(ptail, g)
        else
            phead = g
        end
        ptail = g
    end
    if not phead then
        return nil
    end

    local h = copy_node(base)
    if spec.bodyfont then
        setfont(h, spec.bodyfont)
    end
    unsetattribute(h, a_pinyin)
    apply_color(h, spec.bodycolor)
    local contentbox = hpack(h)

    local hw = getwidth(contentbox)
    local pbox = hpack(phead)
    setdepth(pbox, 0)
    local pw = getwidth(pbox)
    local total = hw > pw and hw or pw

    local descender = pinyin_descender(pyfont, spec.ratio)
    local upper = centered_line(pbox, total)
    setdepth(upper, (spec.vsep or 0) + descender)

    local lower = centered_line(contentbox, total)
    local sx, sy, sz = getscales(base)
    local metricfont = spec.bodyfont or original_font
    local referenceheight = metricfont and metricfont ~= 0
        and measure_referenceheight(metricfont, sx, sy, sz) or 0
    if referenceheight > 0 then
        setheight(lower, referenceheight)
    end

    setlink(upper, lower)
    local vbox = vpack(upper)

    if spec.markpolyphone and ispolyphone and spec.markid then
        local marked = apply_mark(vbox, spec)
        if marked then
            vbox = marked
        end
    end

    local tail = new_glue(spec.hsep or 0, 65536, 65536)
    setlink(vbox, tail)
    return vbox, tail
end

-- 用新节点链表替换原节点位置。
local function replace_node(head, current, nodehead, nodetail)
    local prev = getprev(current)
    local next = getnext(current)
    setprev(nodehead, nil)
    setnext(nodetail, nil)
    if prev then
        setlink(prev, nodehead)
    else
        head = nodehead
    end
    if next then
        setprev(next, nil)
        setlink(nodetail, next)
    end
    return head
end

-- 遍历节点链表，把带 pinyin 属性的汉字替换为注音盒子。
function pinyin.handler(head)
    local current = head
    while current do
        local next = getnext(current)
        if getid(current) == glyph_code then
            local a = getattr(current, a_pinyin)
            if a and a ~= 0 then
                local spec = getvalue(a_pinyin, a)
                if spec then
                    local cp = getchar(current)
                    if is_hanzi(cp) then
                        local py, ispolyphone
                        if spec.manual then
                            spec.counter = (spec.counter or 0) + 1
                            local mp = spec.manual[spec.counter] or spec.manual[1]
                            py = mp and format_pinyin(mp) or nil
                            local all = pinyin_data[cp]
                            ispolyphone = all and #all > 1
                        else
                            py, ispolyphone = get_pinyin_info(cp, spec.multiple)
                        end
                        if py and py ~= "" then
                            local box, tail = build_annotation(current, cp, py, spec, ispolyphone)
                            if box then
                                head = replace_node(head, current, box, tail)
                            end
                        end
                    end
                end
            end
        end
        current = next
    end
    return head
end

-- ---------------------------------------------------------------------------
-- Module registration
-- ---------------------------------------------------------------------------

pinyin.set                  = set_pinyin
pinyin.format_pinyin_string = format_pinyin_string
pinyin.resolved             = resolved

return pinyin
