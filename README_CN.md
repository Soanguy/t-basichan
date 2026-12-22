# basichan

> [English Version](README.md)

## 模块概览

| 模块 | 类型 | 描述 |
|------|------|------|
| **t-basichan** | 文档排版 | 多主题、多样式文档排版方案，内置中文标点（zhpunc），并提供可选的 pinyin、bihua、zhnumber、zhindex 扩展 |

---

## t-basichan - 文档排版模块

内置 `zhpunc`（中文标点），并提供可选的 `pinyin`（拼音标注）、`bihua`（笔顺显示）、`zhnumber`（中文数字）和 `zhindex`（中文索引）扩展。

<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/6Owk/260502200601.png">
<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/g4fD/260502200410.png">
<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/el4P/260502200631.png">
<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/7Twl/260502200523.png">

### 功能特性

- **中文标点（zhpunc）**：支持 kaiming、quanjiao、banjiao、yuanyang、japanese 模式，以及盘古之白、断行罚值、行间标点与行边凸排
- **多种模式**：print、kindle、draft、moresize
- **配色主题**：red、blue、yellow、green、black、cyan、orange、purple、pink、gray、white
- **章节样式**：default、simple、classics、classicnovel、colorful、line、rocket、hexa、madsen、kaolike、publish、artical
- **目录样式**：default、simple、classics、classicnovel、colorful、line、rocket、hexa、madsen
- **页眉样式**：book、novel、colorful、hctext、fctext、foemargin、foemarginalt、hoemargin
- **字号系统**：完整字号，从 42pt 到 3pt
- **多语言支持**：简体中文（hans）、繁体中文（hant）、日文、英文

### 加载模块与扩展

`zhpunc` 内置在 `memos` 中，默认启用。其他功能作为扩展加载：

```tex
% 内置标点支持
\usemodule[memos]

% 加载指定扩展
\usemodule[memos][extra=pinyin]
\usemodule[memos][extra=bihua]
\usemodule[memos][extra=zhnumber]
\usemodule[memos][extra=index]

% 或加载全部扩展
\usemodule[memos][extra=all]
```

### zhpunc - 中文标点处理

**用途**：处理中文标点压缩/字距调整、盘古之白、断行罚值、行间标点和行边凸排。随 memos 模块自动加载。

**来源**：修改自黄复雄（Huang Fusyong）的 [zhpunc](https://github.com/Fusyong/zhpunc) 模块。

**模式**：`kaiming`（默认）、`quanjiao`、`banjiao`、`yuanyang`、`japanese`。

**主要命令**：

| 命令 | 说明 | 示例 |
|------|------|------|
| `\setupzhpunc[...]` | 配置模式与功能开关 | `\setupzhpunc[pattern=quanjiao, hangjian=yes]` |
| `\setuppunc[options]{chars}` | 按字符覆盖标点行为 | `\setuppunc[kern=yes, protrudeleft=yes]{“”}` |
| `\addtopuncs[class]{chars}` | 向标点类别添加字符 | `\addtopuncs[middle]{・}` |
| `\removefrompuncs{chars}` | 从所有标点类别移除字符 | `\removefrompuncs{…}` |

**用法**：

默认值：`pattern=kaiming`、`pangu=yes`、`penalty=yes`、`punctuation=yes`、`hangjian=no`。

```tex
\usemodule[memos]

% 可选：切换模式或开启行间标点
\setupzhpunc[
  pattern=quanjiao,
  hangjian=yes,
]

\setuppunc[protrudeleft=yes, protruderight=yes]{“”}
```

### pinyin - 拼音标注

**用途**：自动或手动为汉字添加拼音，适用于教学材料和语言学习。

**主要命令**：

| 命令 | 说明 | 示例 |
|------|------|------|
| `\startpinyinscope ... \stoppinyinscope` | 自动拼音标注环境 | 见下方示例 |
| `\xpinyin{text}` | 手动拼音标注 | `\xpinyin{汉字}` → hànzì |
| `\xpinyin[pinyin]{char}` | 为多音字指定拼音 | `\xpinyin[chong2]{重}` |
| `\setuppinyin[...]` | 配置拼音参数 | 设置 vsep、hsep、ratio 等 |

**用法**：
```tex
\usemodule[memos][extra=pinyin]

% 自动注音
\startpinyinscope
汉语拼音自动注音测试。
\stoppinyinscope

% 手动注音
汉字：\xpinyin{手动注音测试}

% 多音字
\xpinyin[chong2]{重}庆是一座美丽的城市。
```

### bihua - 笔顺显示

**用途**：显示汉字的笔画顺序与结构，用于汉字教学和书法练习。

**主要命令**：

| 命令 | 说明 | 示例 |
|------|------|------|
| `\bihuaload{chars}` | 加载汉字数据 | `\bihuaload{好学习}` |
| `\bihuashow{char}{n}` | 显示第 n 笔 | `\bihuashow{好}{3}` |
| `\bihuashowall{char}` | 显示全部笔画 | `\bihuashowall{好}` |
| `\definebihua[style][...]` | 定义自定义笔顺样式 | 配置颜色、边框等 |

**边框类型**：
- **outer**：仅外框
- **tian**：田字格（十字线）
- **mi**：米字格（十字线 + 对角线）
- **x**：仅对角线
- **none**：无边框

**用法**：
```tex
\usemodule[memos][extra=bihua]

\bihuaload{好学习}

% 显示指定笔画
\bihuashow{好}{3}

% 带边框显示
\bihuashow[frame=tian]{好}{3}

% 显示全部笔画
\bihuashowall{好学习}
```

### zhnumber - 中文数字转换

**用途**：将阿拉伯数字转换为中文数字表达，支持整数、小数、分数、日期和干支。

**主要命令**：

| 命令 | 说明 | 示例 |
|------|------|------|
| `\zhnumber{num}` | 整数转换 | `\zhnumber{12345}` → 一万二千三百四十五 |
| `\zhnumber{decimal}` | 小数转换 | `\zhnumber{3.14}` → 三点一四 |
| `\zhnumber{fraction}` | 分数转换 | `\zhnumber{1/2}` → 二分之一 |
| `\zhdate{date}` | 日期转换 | `\zhdate{2024/1/1}` → 二〇二四年一月一日 |
| `\zhtime{time}` | 时间转换 | `\zhtime{14:30}` → 十四点三十分 |
| `\zhtiangan{n}` | 天干 | `\zhtiangan{1}` → 甲 |
| `\zhdizhi{n}` | 地支 | `\zhdizhi{1}` → 子 |
| `\zhganzhinian{year}` | 干支纪年 | `\zhganzhinian{2024}` → 甲辰年 |

### zhindex - 中文索引排序

**用途**：提供智能中文索引排序，支持三种排序方式。

**排序方式**：
- **zh-pinyin**：按拼音排序
- **zh-alpha**：按字母顺序排序
- **zh-stroke**：按笔画数排序

**用法**：
```tex
\usemodule[memos][extra=index]

\index{Peking University}
\index{Tsinghua University}

\setupregister[index][language=zh-pinyin]
\placeindex
```

---

## 文档与示例

手册与测试文件位于 `doc/context/third/basichan/`：

| 主题 | 文档 |
|------|------|
| 中文手册 | [memos-manual.tex](doc/context/third/basichan/memos-manual.tex) |
| 英文手册 | [memos-manual-en.tex](doc/context/third/basichan/memos-manual-en.tex) |
| zhpunc 测试 | [test-latinpunct.tex](doc/context/third/basichan/test-latinpunct.tex) |
| pinyin 示例 | [test-pinyin.tex](doc/context/third/basichan/test-pinyin.tex)、[test-pinyin-all.tex](doc/context/third/basichan/test-pinyin-all.tex) |
| bihua 示例 | [test-bihua.tex](doc/context/third/basichan/test-bihua.tex) |
| zhnumber 示例 | [test-zhnumber.tex](doc/context/third/basichan/test-zhnumber.tex) |
| zhindex 示例 | [test-zhindex.tex](doc/context/third/basichan/test-zhindex.tex) |
| 排版组件 | [test-frame.tex](doc/context/third/basichan/test-frame.tex)、[test-framemg.tex](doc/context/third/basichan/test-framemg.tex)、[test-framemp.tex](doc/context/third/basichan/test-framemp.tex)、[test-xruby.tex](doc/context/third/basichan/test-xruby.tex)、[test-badge.tex](doc/context/third/basichan/test-badge.tex) |

---

## 安装

1. 下载项目文件
2. 将整个 `tex/context/third/basichan/` 目录（包括 `t-basichan.mkxl` 和 `data/`）复制到 ConTeXt 模块目录，例如 `tex/texmf-modules/tex/context/third/basichan/`
3. 运行 `mtxrun --generate` 刷新文件索引
4. 在 TeX 文件中使用模块：
   - `\usemodule[memos]`
