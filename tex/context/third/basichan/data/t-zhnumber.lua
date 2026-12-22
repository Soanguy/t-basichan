if not modules then modules = { } end modules ['zhnumber'] = {
    version   = 1.0,
    comment   = "Chinese Number Conversion for ConTeXt",
    author    = "Based on zhnumber package by Qing Lee",
}

local gmatch, concat, tonumber, floor, abs =
      string.gmatch, table.concat, tonumber, math.floor, math.abs

local context = context

thirddata          = thirddata or { }
local zhnumber     = thirddata.zhnumber or { }
thirddata.zhnumber = zhnumber

zhnumber.settings = {
    zero = "〇",  -- 编号类逐位读法（\zhdigit 普通风格）的零
}

-- 整数读法映射：0 固定用"零"
local digits_base = {
    normal = {
        [0] = "零",
        [1] = "一", [2] = "二", [3] = "三", [4] = "四",
        [5] = "五", [6] = "六", [7] = "七", [8] = "八", [9] = "九",
        [10] = "十", [100] = "百", [1000] = "千", [10000] = "万", [100000000] = "亿"
    },
    cap = {
        [0] = "零",
        [1] = "壹", [2] = "贰", [3] = "叁", [4] = "肆",
        [5] = "伍", [6] = "陆", [7] = "柒", [8] = "捌", [9] = "玖",
        [10] = "拾", [100] = "佰", [1000] = "仟", [10000] = "萬", [100000000] = "亿"
    },
    all = {
        [0] = "零",
        [1] = "一", [2] = "二", [3] = "三", [4] = "四",
        [5] = "五", [6] = "六", [7] = "七", [8] = "八", [9] = "九",
        [10] = "十", [20] = "廿", [30] = "卅", [40] = "卌",
        [100] = "百", [1000] = "千", [10000] = "万", [100000000] = "亿"
    }
}

-- 逐位读法映射：normal 的零可由 setzero 切换；cap、phone 固定
local digit_chars = {
    normal = { [0]="〇", [1]="一", [2]="二", [3]="三", [4]="四",
               [5]="五", [6]="六", [7]="七", [8]="八", [9]="九" },
    cap    = { [0]="零", [1]="壹", [2]="贰", [3]="叁", [4]="肆",
               [5]="伍", [6]="陆", [7]="柒", [8]="捌", [9]="玖" },
    phone  = { [0]="洞", [1]="幺", [2]="两", [3]="三", [4]="四",
               [5]="五", [6]="六", [7]="拐", [8]="八", [9]="勾" },
}

-- 年份逐位读法固定用"〇"
local year_digit_chars = {
    [0] = "〇", [1] = "一", [2] = "二", [3] = "三", [4] = "四",
    [5] = "五", [6] = "六", [7] = "七", [8] = "八", [9] = "九"
}

-- 天干地支
local tiangan = { "甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸" }
local dizhi   = { "子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥" }

local function getdigits(style)
    return digits_base[style] or digits_base.normal
end

-- 仅接受整数值，否则返回 nil
local function integer_value(v)
    local n = tonumber(v)
    if n and n == n and n ~= math.huge and n ~= -math.huge and floor(n) == n then
        return n
    end
end

-- 统一处理 "-" 与 Unicode 减号 "−"
local UNICODE_MINUS = "−"
local function strip_sign(s)
    if s:sub(1, 1) == "-" then
        return true, s:sub(2)
    elseif s:sub(1, 3) == UNICODE_MINUS then
        return true, s:sub(4)
    end
    return false, s
end

local function all_zero_digits(s)
    return s ~= "" and not s:find("[^0]")
end

local function to_uint(s)
    s = tostring(s)
    if s:match("^%d+$") then
        return tonumber(s)
    end
end

-- 逐字符读取：非数字字符原样保留；zero_override 用于小数部分强制读"零"
local function read_digits(str, map, zero_override)
    local out = {}
    for c in gmatch(str, ".") do
        local d = tonumber(c)
        out[#out + 1] = d and ((d == 0 and zero_override) or map[d]) or c
    end
    return concat(out)
end

local function with_sign(out, negative)
    return negative and ("负" .. out) or out
end

-- 设置编号类逐位读法的零；年份固定"〇"，整数/小数/时间固定"零"
function zhnumber.setzero(char)
    if char == "零" or char == "〇" then
        zhnumber.settings.zero = char
        digit_chars.normal[0] = char
    end
end

-- 公历闰年（公元前按前推格里高利历换算为天文纪年）
local function isleap(year)
    local y = year > 0 and year or year + 1
    return (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
end

-- 整数读法
local function tochinese(n, style)
    style = style or "normal"
    local vector = getdigits(style)
    local result, r = {}, 0
    local negative = false

    if n == 0 then
        return vector[0]
    end
    if n < 0 then
        negative = true
        n = abs(n)
    end

    while n > 0 do
        if n >= 100000000 then
            local m = floor(n / 100000000)
            r = r + 1; result[r] = tochinese(m, style)
            r = r + 1; result[r] = vector[100000000]
            n = n % 100000000
            if n > 0 and n < 10000000 then
                r = r + 1; result[r] = vector[0]
            end
        elseif n >= 10000 then
            local m = floor(n / 10000)
            r = r + 1; result[r] = tochinese(m, style)
            r = r + 1; result[r] = vector[10000]
            n = n % 10000
            if n > 0 and n < 1000 then
                r = r + 1; result[r] = vector[0]
            end
        elseif n >= 1000 then
            local m = floor(n / 1000)
            r = r + 1; result[r] = vector[m]
            r = r + 1; result[r] = vector[1000]
            n = n % 1000
            if n > 0 and n < 100 then
                r = r + 1; result[r] = vector[0]
            end
        elseif n >= 100 then
            local m = floor(n / 100)
            r = r + 1; result[r] = vector[m]
            r = r + 1; result[r] = vector[100]
            n = n % 100
            if n > 0 and n < 10 then
                r = r + 1; result[r] = vector[0]
            end
        elseif n >= 10 then
            local m = floor(n / 10)
            if style == "all" and m > 1 and vector[m * 10] then
                r = r + 1; result[r] = vector[m * 10]
            else
                if m > 1 or r > 0 then
                    r = r + 1; result[r] = vector[m]
                end
                r = r + 1; result[r] = vector[10]
            end
            n = n % 10
        else
            r = r + 1; result[r] = vector[n]
            break
        end
    end

    if result[1] == vector[1] and result[2] == vector[10] then
        result[1] = ""
    end

    return with_sign(concat(result), negative)
end

-- 小数部分逐位读法：0 固定读"零"，保留末尾的零
local function todecimal(str, style)
    return read_digits(str, getdigits(style or "normal"), "零")
end

-- 分数：不处理带分数，不化简；分母为 0 无输出
local function tofraction(num, den, style)
    if den == 0 then
        return ""
    end
    if num == 0 then
        return "零"
    end
    return tochinese(den, style) .. "分之" .. tochinese(num, style)
end

-- 解析日期参数，返回 year, month, day；year < 0 表示公元前
-- 公元前日期必须写全年/月/日，可写作 -221/1/1 或 公元前221年1月1日
local BC = "公元前"
local function parsedate(...)
    local args = { ... }
    local parts = {}
    for i = 1, #args do
        parts[i] = tostring(args[i])
    end
    local raw = concat(parts, #args == 1 and "" or "/")
    raw = raw:match("^%s*(.-)%s*$") or raw

    local bc = false
    local sign, rest = strip_sign(raw)
    if raw:sub(1, #BC) == BC then
        bc, raw = true, raw:sub(#BC + 1)
    elseif sign then
        bc, raw = true, rest
    end

    local nums = {}
    for num in gmatch(raw, "%d+") do
        nums[#nums + 1] = tonumber(num)
    end
    local n = #nums
    if n == 0 or n > 3 or (bc and n ~= 3) then
        return nil
    end

    local year, month, day
    if n == 3 then
        year, month, day = nums[1], nums[2], nums[3]
    else
        local now = os.date("*t")
        if n == 2 then
            if nums[1] > 12 then
                year, month, day = nums[1], nums[2], 1
            else
                year, month, day = now.year, nums[1], nums[2]
            end
        else
            year, month, day = now.year, now.month, nums[1]
        end
    end
    if bc then
        year = -year
    end

    -- 公历无 0 年；1582-10-05 至 1582-10-14 不存在
    if year == 0 or month < 1 or month > 12 then
        return nil
    end
    if year == 1582 and month == 10 and day >= 5 and day <= 14 then
        return nil
    end

    local mdays = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
    local maxday = mdays[month]
    if month == 2 and isleap(year) then
        maxday = 29
    end
    if day < 1 or day > maxday then
        return nil
    end
    return year, month, day
end

-- 数字转换：整数、小数、分数（不含带分数）
function zhnumber.convert(str, style)
    style = style or "normal"
    str = tostring(str or "")
    if str == "" then
        return ""
    end

    local negative, body = strip_sign(str)
    if body == "" then
        return str
    end

    -- 分数（分母也可带负号）
    local ns, ds = body:match("^(%d+)/(.+)$")
    if ns then
        local densign, ddigits = strip_sign(ds)
        if ddigits:match("^%d+$") then
            local num, den = tonumber(ns), tonumber(ddigits)
            if den == 0 then
                return ""
            end
            if num == 0 then
                return "零"
            end
            return with_sign(tofraction(num, den, style), negative ~= densign)
        end
    end

    -- 小数（负零归一化为"零"，正零保留逐位读法）
    local ip, dp = body:match("^(%d*)%.(%d+)$")
    if ip then
        local intzero = ip == "" or all_zero_digits(ip)
        if negative and intzero and all_zero_digits(dp) then
            return "零"
        end
        local int = intzero and "零" or tochinese(tonumber(ip), style)
        return with_sign(int .. "点" .. todecimal(dp, style), negative)
    end

    -- 整数
    if body:match("^%d+$") then
        local n = tonumber(body)
        if n == 0 then
            return "零"
        end
        return with_sign(tochinese(n, style), negative)
    end

    return str
end

-- 逐位读法（负零归一化为"零"）
function zhnumber.digits(str, style)
    style = style or "normal"
    local negative, body = strip_sign(tostring(str or ""))
    if negative and all_zero_digits(body) then
        return "零"
    end
    local out = read_digits(body, digit_chars[style] or digit_chars.normal)
    if negative and out ~= "" then
        out = "负" .. out
    end
    return out
end

-- 日期
function zhnumber.date(...)
    local year, month, day = parsedate(...)
    if not year then
        return ""
    end
    return (year < 0 and "公元前" or "")
        .. read_digits(tostring(abs(year)), year_digit_chars)
        .. "年" .. tochinese(month, "normal") .. "月"
        .. tochinese(day, "normal") .. "日"
end

-- 时间（24 小时制：0–23 点，或 24:00；分钟不足 10 补"零"）
function zhnumber.time(hour, minute)
    local h, m
    if minute ~= nil then
        h = to_uint(hour)
        m = tostring(minute) == "" and 0 or to_uint(minute)
    else
        local hs, ms = tostring(hour):match("^(%d+):(%d*)$")
        if hs then
            h = tonumber(hs)
            m = ms ~= "" and tonumber(ms) or 0
        else
            h, m = to_uint(hour), 0
        end
    end

    if not h or not m or h > 24 or m > 59 or (h == 24 and m ~= 0) then
        return ""
    end

    local out = tochinese(h, "normal") .. "点"
    if m > 0 then
        out = out .. (m < 10 and "零" or "") .. tochinese(m, "normal") .. "分"
    end
    return out
end

-- 星期（Zeller 公式，仅适用于格里高利历 1582-10-15 起）
local zeller_weekdays = { [0] = "六", "日", "一", "二", "三", "四", "五" }
function zhnumber.weekday(...)
    local year, month, day = parsedate(...)
    if not year
        or year < 1582
        or (year == 1582 and (month < 10 or (month == 10 and day < 15))) then
        return ""
    end

    local y, m = year, month
    if m < 3 then
        y, m = y - 1, m + 12
    end
    local c = floor(y / 100)
    local yy = y % 100
    local h = (day + floor(13 * (m + 1) / 5) + yy + floor(yy / 4)
               + floor(c / 4) + 5 * c) % 7
    return "星期" .. zeller_weekdays[h]
end

local function pick(list, n)
    n = integer_value(n)
    if n and n >= 1 and n <= #list then
        return list[n]
    end
    return ""
end

function zhnumber.tiangan(n)
    return pick(tiangan, n)
end

function zhnumber.dizhi(n)
    return pick(dizhi, n)
end

function zhnumber.ganzhi(n)
    n = integer_value(n)
    if not n or n < 1 or n > 60 then
        return ""
    end
    return tiangan[(n - 1) % 10 + 1] .. dizhi[(n - 1) % 12 + 1]
end

-- 年份干支：负数表示公元前，无 0 年
function zhnumber.ganzhinian(year)
    year = integer_value(year)
    if not year or year == 0 then
        return ""
    end
    local astro = year > 0 and year or (year + 1)
    return zhnumber.ganzhi(((astro - 4) % 60) + 1)
end

-- ConTeXt 命令注册
local function command(name, actions, arguments)
    interfaces.implement {
        name      = name,
        actions   = actions,
        arguments = arguments,
    }
end

command("zhnumber",    { zhnumber.convert,    context }, { "string", "string" })
command("zhdigits",    { zhnumber.digits,     context }, { "string", "string" })
command("zhdate",      { zhnumber.date,       context }, { "string" })
command("zhtime",      { zhnumber.time,       context }, { "string" })
command("zhweekday",   { zhnumber.weekday,    context }, { "string" })
command("zhtiangan",   { zhnumber.tiangan,    context }, { "integer" })
command("zhdizhi",     { zhnumber.dizhi,      context }, { "integer" })
command("zhganzhi",    { zhnumber.ganzhi,     context }, { "integer" })
command("zhganzhinian", { zhnumber.ganzhinian, context }, { "integer" })

interfaces.implement {
    name      = "zhsetzero",
    actions   = zhnumber.setzero,
    arguments = { "string" },
}

-- 供 \defineconversion 使用的单参数接口
local function style_command(name, fn, style)
    interfaces.implement {
        name      = name,
        actions   = function(s) context(fn(s, style)) end,
        arguments = "string",
    }
end

style_command("zhnumber_normal", zhnumber.convert, "normal")
style_command("zhnumber_cap",    zhnumber.convert, "cap")
style_command("zhnumber_all",    zhnumber.convert, "all")
style_command("zhdigits_normal", zhnumber.digits,  "normal")
style_command("zhdigits_cap",    zhnumber.digits,  "cap")
style_command("zhdigits_phone",  zhnumber.digits,  "phone")
