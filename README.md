# basichan

> [中文版](README_CN.md)

## Modules Overview

| Module | Type | Description |
|--------|------|-------------|
| **t-basichan** | Document Layout | Multi-theme, multi-style document layout with built-in Chinese punctuation (zhpunc) and optional pinyin, bihua, zhnumber, zhindex extensions |

---

## t-basichan - Document Layout Module

Built-in `zhpunc` (Chinese punctuation) plus optional `pinyin` (Pinyin annotation), `bihua` (stroke display), `zhnumber` (Chinese numerals), and `zhindex` (Chinese index) extensions.

<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/6Owk/260502200601.png">
<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/g4fD/260502200410.png">
<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/el4P/260502200631.png">
<img style="box-shadow: 0 0 10px rgba(0, 0, 0, 0.5);" src="https://files.seeusercontent.com/2026/05/02/7Twl/260502200523.png">

### Features

- **Chinese Punctuation (zhpunc)**: kaiming, quanjiao, banjiao, yuanyang and japanese models, with pangu spacing, break penalties, hanging punctuation and margin protrusion
- **Multiple Modes**: print, kindle, draft, moresize
- **Color Themes**: red, blue, yellow, green, black, cyan, orange, purple, pink, gray, white
- **Chapter Styles**: default, simple, classics, classicnovel, colorful, line, rocket, hexa, madsen, kaolike, publish, artical
- **TOC Styles**: default, simple, classics, classicnovel, colorful, line, rocket, hexa, madsen
- **Header Styles**: book, novel, colorful, hctext, fctext, foemargin, foemarginalt, hoemargin
- **Font Size System**: Complete font sizes from 42pt to 3pt
- **Multi-language Support**: Chinese Simplified (hans), Traditional (hant), Japanese, English

### Loading Modules and Extensions

`zhpunc` is built into `memos` and enabled by default. Other features are loaded as extensions:

```tex
% Built-in punctuation support
\usemodule[memos]

% Load specific extension
\usemodule[memos][extra=pinyin]
\usemodule[memos][extra=bihua]
\usemodule[memos][extra=zhnumber]
\usemodule[memos][extra=index]

% Or load all extensions
\usemodule[memos][extra=all]
```

### zhpunc - Chinese Punctuation Processing

**Purpose**: Handles Chinese punctuation compression/kerning, pangu spacing, line-breaking penalties, hanging punctuation, and line-edge protrusion. Loaded automatically with the memos module.

**Source**: Modified from the [zhpunc](https://github.com/Fusyong/zhpunc) module by 黄复雄 (Huang Fusyong).

**Models**: `kaiming` (default), `quanjiao`, `banjiao`, `yuanyang`, `japanese`.

**Main Commands**:

| Command | Description | Example |
|---------|-------------|---------|
| `\setupzhpunc[...]` | Configure model and feature switches | `\setupzhpunc[pattern=quanjiao, hangjian=yes]` |
| `\setuppunc[options]{chars}` | Override punctuation behavior per character | `\setuppunc[kern=yes, protrudeleft=yes]{“”}` |
| `\addtopuncs[class]{chars}` | Add characters to a punctuation class | `\addtopuncs[middle]{・}` |
| `\removefrompuncs{chars}` | Remove characters from all punctuation classes | `\removefrompuncs{…}` |

**Usage**:

Defaults: `pattern=kaiming`, `pangu=yes`, `penalty=yes`, `punctuation=yes`, `hangjian=no`.

```tex
\usemodule[memos]

% Optional: change model or enable hanging punctuation
\setupzhpunc[
  pattern=quanjiao,
  hangjian=yes,
]

\setuppunc[protrudeleft=yes, protruderight=yes]{“”}
```

### pinyin - Pinyin Annotation

**Purpose**: Automatically or manually adds pinyin (romanization) to Chinese characters for educational materials and language learning.

**Main Commands**:

| Command | Description | Example |
|---------|-------------|---------|
| `\startpinyinscope ... \stoppinyinscope` | Automatic pinyin annotation environment | See example below |
| `\xpinyin{text}` | Manual pinyin annotation | `\xpinyin{汉字}` → hànzì |
| `\xpinyin[pinyin]{char}` | Specify pinyin for polyphonic characters | `\xpinyin[chong2]{重}` |
| `\setuppinyin[...]` | Configure pinyin parameters | Set vsep, hsep, ratio, etc. |

**Usage**:
```tex
\usemodule[memos][extra=pinyin]

% Automatic annotation
\startpinyinscope
汉语拼音自动注音测试。
\stoppinyinscope

% Manual annotation
汉字：\xpinyin{手动注音测试}

% Polyphonic character
\xpinyin[chong2]{重}庆是一座美丽的城市。
```

### bihua - Stroke Display

**Purpose**: Shows the stroke order and structure of Chinese characters for character teaching and calligraphy practice.

**Main Commands**:

| Command | Description | Example |
|---------|-------------|---------|
| `\bihuaload{chars}` | Load character data | `\bihuaload{好学习}` |
| `\bihuashow{char}{n}` | Display the nth stroke | `\bihuashow{好}{3}` |
| `\bihuashowall{char}` | Display all strokes | `\bihuashowall{好}` |
| `\definebihua[style][...]` | Define custom stroke style | Configure colors, frame, etc. |

**Frame Types**:
- **outer**: Outer frame only
- **tian**: Tian character grid (cross lines)
- **mi**: Mi character grid (cross + diagonal lines)
- **x**: Diagonal lines only
- **none**: No frame

**Usage**:
```tex
\usemodule[memos][extra=bihua]

\bihuaload{好学习}

% Display specific stroke
\bihuashow{好}{3}

% Display with frame
\bihuashow[frame=tian]{好}{3}

% Display all strokes
\bihuashowall{好学习}
```

### zhnumber - Chinese Numeral Conversion

**Purpose**: Converts Arabic numerals to Chinese numeral expressions, supporting integers, decimals, fractions, dates, and Ganzhi (sexagenary cycle).

**Main Commands**:

| Command | Description | Example |
|---------|-------------|---------|
| `\zhnumber{num}` | Integer conversion | `\zhnumber{12345}` → 一万二千三百四十五 |
| `\zhnumber{decimal}` | Decimal conversion | `\zhnumber{3.14}` → 三点一四 |
| `\zhnumber{fraction}` | Fraction conversion | `\zhnumber{1/2}` → 二分之一 |
| `\zhdate{date}` | Date conversion | `\zhdate{2024/1/1}` → 二〇二四年一月一日 |
| `\zhtime{time}` | Time conversion | `\zhtime{14:30}` → 十四点三十分 |
| `\zhtiangan{n}` | Heavenly Stems | `\zhtiangan{1}` → 甲 |
| `\zhdizhi{n}` | Earthly Branches | `\zhdizhi{1}` → 子 |
| `\zhganzhinian{year}` | Ganzhi Year | `\zhganzhinian{2024}` → 甲辰年 |

### zhindex - Chinese Index Sorting

**Purpose**: Provides intelligent Chinese index sorting with three sorting methods.

**Sorting Methods**:
- **zh-pinyin**: Sort by Pinyin pronunciation
- **zh-alpha**: Sort by alphabetical order
- **zh-stroke**: Sort by stroke count

**Usage**:
```tex
\usemodule[memos][extra=index]

\index{Peking University}
\index{Tsinghua University}

\setupregister[index][language=zh-pinyin]
\placeindex
```

---

## Documentation and Examples

Manuals and test files are located under `doc/context/third/basichan/`:

| Topic | Document |
|-------|----------|
| Manual (Chinese) | [memos-manual.tex](doc/context/third/basichan/memos-manual.tex) |
| Manual (English) | [memos-manual-en.tex](doc/context/third/basichan/memos-manual-en.tex) |
| zhpunc test | [test-latinpunct.tex](doc/context/third/basichan/test-latinpunct.tex) |
| pinyin examples | [test-pinyin.tex](doc/context/third/basichan/test-pinyin.tex), [test-pinyin-all.tex](doc/context/third/basichan/test-pinyin-all.tex) |
| bihua example | [test-bihua.tex](doc/context/third/basichan/test-bihua.tex) |
| zhnumber example | [test-zhnumber.tex](doc/context/third/basichan/test-zhnumber.tex) |
| zhindex example | [test-zhindex.tex](doc/context/third/basichan/test-zhindex.tex) |
| Layout components | [test-frame.tex](doc/context/third/basichan/test-frame.tex), [test-framemg.tex](doc/context/third/basichan/test-framemg.tex), [test-framemp.tex](doc/context/third/basichan/test-framemp.tex), [test-xruby.tex](doc/context/third/basichan/test-xruby.tex), [test-badge.tex](doc/context/third/basichan/test-badge.tex) |

---

## Installation

1. Download the project files
2. Copy the whole `tex/context/third/basichan/` directory (including `t-basichan.mkxl`, and `data/`) into the ConTeXt module tree, e.g. `tex/texmf-modules/tex/context/third/basichan/`
3. Run `mtxrun --generate` to refresh the file index
4. Use modules in your TeX files:
   - `\usemodule[memos]`
