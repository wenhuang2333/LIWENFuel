# Studio 配色统合改进要求（v0.1）

本文对 LIWENFuel Studio 界面提出配色改进要求：颜色分布向 `assets/liwen.jpg` 对齐——浅黄做层次、青黑与褐做骨架、樱色做点缀、背景一律白或近白，取消当前的绿色背景。所有数字来自本轮实测，命令见 §5，改进前后的界面截图见 §2 末。

## 1. 基线：logo 实测色调分布

`assets/liwen.jpg`（357×357，127,449 像素，md5 `fac92e559e0f1a576ebc450a51fe2f4a`，与仓库根目录同一张图）按色相/饱和度/明度分族统计面积。

| 色调族 | 面积占比 | 族内均值 | 代表色 |
| --- | --- | --- | --- |
| 白 / 近白（V>0.72、S≤0.10） | 34.68% | `#F6F0E6` | 纸白底 |
| 嫩黄（H 40–75°、0.10<S≤0.45、V>0.80） | 13.20% | `#F6E9C8` | `#F9D589` `#FEDD8C` `#F3D686` |
| 明黄（H 45–70°、S>0.45） | 1.18% | `#F9D583` | `#F4C76C` `#E9C068` `#E3BB64` |
| 樱（H≥330° 或 <15°、0.15<S≤0.60） | 6.43% | `#E6B8B6` | `#EE8E90` `#F08F96` `#E78B8E` |
| 褐（H 15–45°、V 0.30–0.78） | 0.77% | `#968470` | `#8C7448` `#806F43` `#937A51` |
| 青黑（树干，最暗 0.5%） | 0.50% | `#444742` | `#3B3831` `#3A3D34` `#373D39` |
| 绿（H 75–150°、S>0.18） | 0.02% | `#96A082` | 草叶，几乎不占面积 |

白 + 嫩黄 + 明黄 = 49.1% 面积，是画面主体；樱 6.43% 只做点缀；青黑与褐合计 1.27% 面积却承担全部结构线（树干、枝条）。绿色在 logo 中占 0.02%，等于不存在——绿色背景与 logo 的色调分布直接冲突。

## 2. 现状差距

`node tools/palette-report.mjs --css styles.css` 的实测结果（1,838 行、39 个颜色 token × 两套主题、71 处 background 声明，其中容器类 11 个 token、点缀与小面积 25 个）：

- **绿色背景的来源**：本机 macOS Appearance 为 Dark；`index.html:6` 声明 `<meta name="color-scheme" content="light dark">`，`src/app.js:106` 的 `isDark()` 在无显式选择时跟随系统，页面因此走暗色分支。暗色分支的 11 个容器背景 token 全部 L\*<92：`--paper-0 #171b19`（L\*9）、`--surface #1f2421`（L\*14）、`--surface-2 #242a26`（L\*16）、`--surface-3 #2b322d`（L\*20）、`--*-soft` 系列 L\*17–20，色相 140–160°。浏览器实测（1440×900，模拟 `prefers-color-scheme: dark`）：`body` 与 `.panel` 为 `rgb(23, 27, 25)`，`.topbar` 为 `rgb(31, 36, 33)`，`.sidebar` 为 `rgb(36, 42, 38)`。
- **亮色分支的绿味**：容器背景仍有 1 个偏绿近白 `--ok-soft #edf3ee`（a\* −2.9）；绿族 token 共 4 个（`--moss`、`--moss-soft`、`--ok`、`--ok-soft`），被引用 10 处，包括 `styles.css:311` 的 `.local-chip` 背景、`:778` 的 instrument 类型点、`:1323` 的 `notice.ok` 左边框、`:1415` 的猫插画草叶描边。
- **浅黄层次不足**：fill 声明中黄色族 12/71 = 16.9%，白色族 46 处；`--yellow-bright` 全文件仅 1 处引用，明黄没有形成级差。
- **骨架未落在青黑与褐**：line 声明中青黑+褐仅 1/29 = 3.4%（白 14、其他 9）；stroke 声明 46.7%。`--ink #41514b`（L\*33）明度高于 logo 树干且偏灰，`--line-strong #dcd6cb`（L\*86）过浅撑不起结构；暗色分支还把 `--ink`/`--text` 翻成米黄（`#e9e5da`/`#e5e1d6`），青黑语义在暗色下丢失。
- **樱色文字偏多**：text 声明中樱族 14 处（15.1%），来自 `--sakura-deep #95636d`（对白 4.90:1）6 处、`--bad #985d65`（对白 5.14:1）6 处等；`--sakura #d9a8b0`（对白 2.06:1）没有直接用于文字。对比度没问题，问题在点缀比例过宽，按 R5 压缩。
- **token 化基础已具备**：117 个十六进制字面量全部在 token 定义里，规则内直写 0 处；`src/`、`index.html`、`tools/` 无颜色字面量；仅 `styles.css` 内还有 14 处 `rgba()`/`rgb()`（阴影与遮罩）。

改进前 / 改进后截图（本轮用 §4 取值做的模拟副本，原文件未改）：`temp/color-before-dark.png`、`temp/color-before-light.png`、`temp/color-after-dark.png`、`temp/color-after-light.png`。

## 3. 改进要求

**R1 背景一律白或近白，两套主题都算。** 画布、面板、卡片、表格、代码块、notice、chip、tab、空状态的背景 L\*≥92；只有面积 ≤8% 的元素可豁免（类型点、进度条、≤4px 细条、顶栏/侧栏窄条），且这些位置改用青黑、褐或明黄，不用绿色。判据 C1：容器背景违规数 0（现状：暗 11 个；亮 1 个是 `styles.css:927` 的 `.card::before` 3px 顶条，用 `color-mix(in srgb, var(--yellow-deep) 34%, var(--surface))` 混出 `#F2E2C2`（L\*90.4），属豁免清单）。审计工具按 token 取值判定，`color-mix()` 的混色结果需按混合比折算后再比 L\*。

**R2 暗色分支重定义为「白底 + 青黑骨架」。** 画布与容器取值与亮色一致，青黑只用于文字、线、图标和窄条 rail；若判断不需要两套主题，可整体删除暗色分支并同步 README 的主题描述。两条路都满足 C1，默认推荐保留开关并重定义。

**R3 用 5 级浅黄建立主层次。** `--yellow-pale #FEFBF2`、`--yellow-soft #FBF2DA`、`--yellow #F6DFA6`、`--yellow-bright #F4CE6B`、`--yellow-deep #D9A94B`（后三级取自 logo 实测 `#F3D686`/`#F4C76C`/`#CCA958` 一带）。分区背景、hover、选中态、进度条与成本条按级差分配，白色只留作最外层画布与卡片。判据 C3：黄色族 fill 声明占比 ≥35%（现状 16.9%；仅替换 token 取值可到 19.7%，其余靠引用位置重分配）。

**R4 骨架改用青黑与褐。** `--ink #2B3534`、`--text #333F3D`、`--ink-2`/`--muted #4C5856`、`--faint #5F6A68`、`--brown #8C7448`、`--brown-2 #6F5A3A`、`--line-strong #D8C9A6`；1px 发丝线保留浅黄白（`--line #F0E7D4`）以控制视觉重量。判据 C4：stroke 与结构边框中青黑+褐 ≥60%（现状 stroke 46.7%，模拟取值后 60.0%）。

**R5 樱色只做点缀，且不承载正文。** `--sakura #EE8E90`、`--sakura-deep #C4666E`、`--sakura-soft #FCEFF1`，用途限定为焦点环、选中细线、猫插画花瓣与徽标耳内、失败与告警标记、关键数字下划线。判据 C5：樱族 fill 占比 ≤8%（现状 4.2%）、樱族 text 占比由 15.1% 压到 ≤8%——`--bad` 与 `--sakura-deep` 的文字声明改 `--text` 青黑，失败状态用 `--bad-soft` 底纹或 2px 樱色左边框表达。对比度限制：`#EE8E90` 对白底 2.36:1 只用于图形；`#C4666E` 对白 3.84:1 限 ≥18px 或半粗，且不得放在嫩黄底上（对 `#F6DFA6` 仅 2.93:1）；需要樱色正文级文字时用新增的 `--sakura-text #A05A66`（对白 5.06、对 `#FCEFF1` 4.52、对 `#FBF2DA` 4.53）。

**R6 清除绿色系。** 删除 `--moss`、`--moss-soft`；`.local-chip` 背景改 `--yellow-soft` 配 `--ink` 文字；instrument 类型点改 `--yellow-deep`；`notice.ok` 左边框改 `--ink`；猫插画草叶描边改 `--brown` 或 `--yellow-deep`；`--ok` 改 `#4C5856`（青黑），`--ok-soft` 改 `#F7F5EE`。判据 C2：绿族 token 数 0——色度 C\*≥10 且 Lab 色相角 120–175° 判为绿，近白背景 a\*≤−2 且 b\*<8 判为偏绿；青黑允许（C\*<10 或 L\*<45）。现状 4 个绿族 token、10 处引用。

**R7 不再无条件跟随系统暗色。** 首屏默认白底主题，用户显式选择后才写 `localStorage`；`index.html` 的 `color-scheme` meta 相应收紧。判据：模拟 `prefers-color-scheme: dark` 时 `getComputedStyle(document.body).backgroundColor` 为 `rgb(255, 255, 255)`（现状 `rgb(23, 27, 25)`；模拟副本已达 `rgb(255, 255, 255)`）。

**R8 颜色继续只走 token。** `styles.css` 内 14 处 `rgba()`/`rgb()` 改 `color-mix(in srgb, var(--ink) N%, transparent)`，阴影基色改青黑。判据 C6：规则内直写十六进制 0 处（现状已达）且 `rgba()`/`rgb()` 调用 0 处。

**R9 可读性与文档同步。** 判据 C7：正文与次要文字对白底/嫩黄底 ≥4.5:1——`#333F3D` 对 `#FFFFFF` 10.94、对 `#FBF8F1` 10.32、对 `#FEFBF2` 10.58、对 `#FBF2DA` 9.80、对 `#F6DFA6` 8.35；`#4C5856` 对白 7.40；`#5F6A68` 对白 5.60、对 `#FBF8F1` 5.28（现 `--faint #8b9490` 对白仅 3.12、对 `#FBF8F1` 2.94，必须替换）；`#6F5A3A` 对白 6.56（褐做文字用它，`#8C7448` 4.46 只用于线条与大号半粗）；明黄底上必须用青黑文字（`#2B3534` 对 `#F4CE6B` 8.36、对 `#F6DFA6` 9.64），不得用白字。文档侧：README「界面」段的「青灰」改「青黑」并补浅黄层次规则，主题描述按 R2/R7 的最终选择改写。

## 4. 目标 token 表

两套主题共用画布取值（暗色分支按 R2 重定义后与亮色一致），括号为该值承担的族。

| token | 现值（亮 / 暗） | 目标值 | 族 |
| --- | --- | --- | --- |
| `--paper-0` | `#ffffff` / `#171b19` | `#FFFFFF` | 白 |
| `--surface` | `#ffffff` / `#1f2421` | `#FFFFFF` | 白 |
| `--surface-2` | `#fbfaf7` / `#242a26` | `#FBF8F1` | 近白 |
| `--surface-3` | `#f4f2ec` / `#2b322d` | `#FEFBF2` | 嫩黄 pale |
| `--yellow-pale` | `#fdfbf4` / `#2b2a21` | `#FEFBF2` | 嫩黄 1 级 |
| `--yellow-soft` | `#faf3dd` / `#34301f` | `#FBF2DA` | 嫩黄 2 级 |
| `--yellow` | `#ecd693` / `#d8b96d` | `#F6DFA6` | 嫩黄 3 级 |
| `--yellow-bright` | `#f6e9bd` / `#e7cd8f` | `#F4CE6B` | 明黄 |
| `--yellow-deep` | `#c8a85f` / `#b4934f` | `#D9A94B` | 明黄 深 |
| `--ink` | `#41514b` / `#e9e5da` | `#2B3534` | 青黑 |
| `--ink-2` | `#5b6a64` / `#cbc5b8` | `#4C5856` | 青黑 |
| `--text` | `#3e4843` / `#e5e1d6` | `#333F3D` | 青黑 |
| `--muted` | `#6b7570` / `#b2aea3` | `#4C5856` | 青黑 |
| `--faint` | `#8b9490` / `#8a8e84` | `#5F6A68` | 青黑 浅 |
| `--brown` | `#8a6d57` / `#c4a689` | `#8C7448` | 褐 |
| `--brown-2` | `#715641` / `#d9c1a8` | `#6F5A3A` | 褐 深 |
| `--line` | `#eeeae3` / `#333a35` | `#F0E7D4` | 浅黄白（发丝线） |
| `--line-strong` | `#dcd6cb` / `#48534c` | `#D8C9A6` | 浅黄褐 |
| `--accent` | `#8f6f3a` / `#d7b268` | `#8C7448` | 褐 |
| `--accent-strong` | `#74582b` / `#e6c98a` | `#6F5A3A` | 褐 深 |
| `--accent-soft` | `#f7edd4` / `#363121` | `#FBF2DA` | 嫩黄 |
| `--on-accent` | `#3a443f` / `#1c211d` | `#2B3534`（明黄底）/ `#FFFFFF`（褐-深底） | 青黑 / 白 |
| `--sakura` | `#d9a8b0` / `#d5a1aa` | `#EE8E90` | 樱 |
| `--sakura-deep` | `#95636d` / `#e5bcc3` | `#C4666E` | 樱 深 |
| `--sakura-soft` | `#f9eff0` / `#332629` | `#FCEFF1` | 樱 浅 |
| `--sakura-text` | 新增 | `#A05A66` | 樱（文字级，5.06:1） |
| `--ok` | `#557460` / `#95b090` | `#4C5856` | 青黑（替换绿） |
| `--ok-soft` | `#edf3ee` / `#283229` | `#F7F5EE` | 近白 |
| `--info` | `#54747d` / `#8fadb4` | `#4C5856` | 青黑 |
| `--info-soft` | `#edf3f4` / `#243033` | `#F7F5EE` | 近白 |
| `--warn` | `#966d3a` / `#cfa66c` | `#8C7448` | 褐 |
| `--warn-soft` | `#f8f0e2` / `#342c1f` | `#FBF2DA` | 嫩黄 |
| `--bad` | `#985d65` / `#d39aa1` | `#C4666E` | 樱 深 |
| `--bad-soft` | `#f8edef` / `#342528` | `#FCEFF1` | 樱 浅 |
| `--neutral-soft` | `#f2f0ea` / `#2a302c` | `#FBF8F1` | 近白 |
| `--cat` | `#e7c572` / `#dfbd6f` | `#F4CE6B` | 明黄 |
| `--cat-shade` | `#cfaf5e` / `#c6a35a` | `#D9A94B` | 明黄 深 |
| `--cat-ear` | `#daa8b0` / `#d4a1a9` | `#EE8E90` | 樱 |
| `--moss` / `--moss-soft` | `#7f9274` / `#eef2ea` | 删除，引用点按 R6 改写 | 绿 |

## 5. 复现与预览

配色审计（C1–C6，只读）：

```sh
cd desktopCode && node tools/palette-report.mjs --css styles.css
```

logo 色调分布（§1 表格）：

```sh
python3 - <<'PY'
from PIL import Image
import colorsys, math
img = Image.open("desktopCode/assets/liwen.jpg").convert("RGB")
px = [tuple(img.tobytes()[i:i+3]) for i in range(0, len(img.tobytes()), 3)]
hsv = lambda p: colorsys.rgb_to_hsv(*[c/255 for c in p])
hx = lambda p: "#{:02X}{:02X}{:02X}".format(*p)
mean = lambda g: tuple(round(sum(c[i] for c in g)/len(g)) for i in range(3))
fam = {
  "near-white":    [p for p in px if hsv(p)[2] > 0.72 and hsv(p)[1] <= 0.10],
  "pale-yellow":   [p for p in px if 40 <= hsv(p)[0]*360 < 75 and 0.10 < hsv(p)[1] <= 0.45 and hsv(p)[2] > 0.80],
  "bright-yellow": [p for p in px if 40 <= hsv(p)[0]*360 < 70 and hsv(p)[1] > 0.45],
  "sakura":        [p for p in px if (hsv(p)[0]*360 >= 330 or hsv(p)[0]*360 < 15) and 0.15 < hsv(p)[1] <= 0.60 and hsv(p)[2] > 0.60],
  "brown":         [p for p in px if 15 <= hsv(p)[0]*360 < 45 and 0.30 <= hsv(p)[2] <= 0.78 and hsv(p)[1] > 0.20],
  "green":         [p for p in px if 75 <= hsv(p)[0]*360 < 150 and hsv(p)[1] > 0.18],
}
print(f"pixels={len(px)}")
for k, g in fam.items():
    print(f"{k:<15} share {100*len(g)/len(px):5.2f}%  mean {hx(mean(g))}  top {[hx(p) for p in sorted(g, key=lambda p: -hsv(p)[1])[:3]]}")
dark = sorted(px, key=lambda p: sum(p))[:len(px)//200]
print(f"{'teal-black':<15} share {100*len(dark)/len(px):5.2f}%  mean {hx(mean(dark))}  top {[hx(p) for p in dark[:3]]}")
PY
```

对比度（C7）与浏览器实测背景色：

```sh
node -e 'const Y=h=>{const f=c=>c<=0.04045?c/12.92:((c+0.055)/1.055)**2.4;const[r,g,b]=[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255);return 0.2126*f(r)+0.7152*f(g)+0.0722*f(b)};const cr=(a,b)=>{const x=Y(a),y=Y(b);return ((Math.max(x,y)+0.05)/(Math.min(x,y)+0.05)).toFixed(2)};console.log(cr("#333F3D","#FFFFFF"),cr("#5F6A68","#FBF8F1"),cr("#C4666E","#F6DFA6"))'
agent-browser set viewport 1440 900 && agent-browser set media dark \
  && agent-browser open http://127.0.0.1:4173/ \
  && agent-browser eval "getComputedStyle(document.body).backgroundColor"
```

按 §4 取值做的模拟副本在 `temp/studio-preview/`（原目录未改），可用 `node temp/studio-preview/tools/serve.mjs --port 4181 --root temp/studio-preview` 打开 <http://127.0.0.1:4181/> 直接看效果；该副本只替换了 token 取值，R3/R4/R6 的引用位置重分配尚未做，因此黄色族占比停在 19.7% 而非 ≥35%。

## 6. 本轮状态

只出要求，未改动 `styles.css`、`index.html`、`src/app.js`、`README.md`（AGENTS.md §4：改既有文件需当轮批准）。本轮新增两个文件：本文档与 `tools/palette-report.mjs`（只读审计工具，未接入 `npm run verify:all`）。批准后按 R1–R9 一次改完，把 `palette-report.mjs` 的 C1–C7 变成 `verify:all` 的失败条件，并交付 1440px 明暗两套与 820px 窄屏的改前/改后截图。
