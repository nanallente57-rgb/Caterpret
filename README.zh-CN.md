<p align="center"><img src="docs/images/icon.png" width="128" alt="Picral 图示"></p>

<h1 align="center">Picral</h1>

<p align="center"><b>框选公式，粘贴到 Word 就能改。免费，不限次数。</b><br>
英文看不顺就截图翻译，演讲听不懂就开字幕。一个人读论文太闷，还有 AI 娘陪你。</p>

<p align="center">
  <a href="../../releases/latest"><b>下载 Mac 版</b></a> · 免费 · 不用注册 · macOS 26 以上 · Apple 芯片 · 中文界面<br>
  <sub>第一次打开时，会另外下载 800 MB 的识别模型。</sub>
</p>

<p align="center"><a href="README.md">English</a> · <a href="README.zh-TW.md">繁體中文</a> · 简体中文</p>

<p align="center"><b>⌃⌘M</b> → 框选公式 → 到 Word 按 <b>⌘V</b></p>

<p align="center"><img src="docs/images/zh-CN/hero.gif" width="820" alt="框选论文里的公式，不到一秒就识别完，在文档里按 Command-V 粘贴，再改掉其中一个符号"></p>

<p align="center"><sub>App 的窗口和识别结果都是真的，旁边的论文和文档是画出来的。</sub></p>

## 为什么用 Picral

我之前下载过一个公式识别软件，一个月只能免费读 3 条。我用得不多，为了这几条去订阅又不划算，于是有了 Picral。

- **免费，不限次数。** 读 3 条或 300 条都一样。没有订阅、没有额度，也不用注册。
- **公式不用再重打。** 框一下，0.3 秒读完，粘贴到 Word 就是能改的公式。
- **看不懂、听不懂，都能翻。** 框一段文字就有译文；讲座、视频、会议，边听边出双语字幕。
- **离线也能用。** 装好以后不用联网，也不用 API 密钥。论文留在你的 Mac，代码公开。
- **有 AI 娘陪你读。** Claude 娘、GPT 龙娘和 Gemini 娘会从字幕框后面探出头来，喝茶、偷看、打瞌睡，一个字都不会挡到。

<p align="center"><img src="docs/images/ai-chan.gif" width="820" alt="Claude 娘、GPT 龙娘和 Gemini 娘轮流从字幕框后面慢慢伸出头来，喝奶茶、捂脸、喝茶、挥荧光棒，再缩回去"></p>

<p align="center"><sub>这是她们在 App 里的实际动作，录下来剪在一起的。</sub></p>

## 看得到的公式，都拿得到

从 PDF 复制公式，粘贴出来不是图片，就是一串乱码。最后只好在 Word 里一个分数、一个根号慢慢拼。

- **哪里的公式都行。** PDF、幻灯片、网页、暂停的视频，看得到就框得到。
- **粘贴的是真的公式。** 不是图片。在 Word 里点进去，哪个符号要改就改哪个。
- **也可以拿 LaTeX。** Word 和 LaTeX 一键切换，复制前还能先修改。

![Picral 读出来的九条公式：薛定谔方程、旋转矩阵、Navier–Stokes、Butler–Volmer、Attention 等](docs/images/gallery.png)

## 不只公式，文字也读

**看到的，截图翻译：⌃⌘T。** 框一段文字，图片里的、扫描件里的都可以。原文和译文一起出来，读错了、翻错了都能直接改。

读到中文时，会按你平常用的简体或繁体显示。想换的话，点一下文字旁边的“繁／简”。

![框选一段英文，读出原文并翻成中文](docs/images/zh-CN/translate.png)

**听到的，实时字幕：⌃⌘L。** 在线讲座、视频、会议，双语字幕浮在所有窗口上面。听完可以复制或保存逐字稿。

![英文讲座，下方是中英双语字幕](docs/images/zh-CN/captions.png)

听得懂英文、日文、韩文、中文、粤语、法文、德文和西班牙文。

## 读得准不准？

我排了 48 条公式，涵盖数学、物理、材料、统计和机器学习，截图让 Picral 读一遍。

| | |
|---|---|
| 读对 | **48 条里 47 条** |
| 能变成 Word 公式 | **48 条里 47 条** |
| 识别一条 | **0.3 秒**（M4 Pro，不含框选和粘贴）；第一条要等模型打开，约 2 秒 |

读对的 47 条里，42 条用程序比对和原题完全一致。另外 5 条（极限、柯西不等式、米氏方程、标准差、相关系数）只是写法不同，例如平均值上面的横线长一点，排出来对照过，是同一条公式。读错的那条是层层相叠的连分数。

能不能变成 Word 公式，是用 Word 自己的转换功能测的。[题目](docs/tools/formulas.json)、[结果](docs/tools/results.json)和[测试程序](docs/tools/bench.py)都放在这里。

这些都是清楚的印刷体公式。手写的难很多，之前测 15 条只读对 6 条。

## 一个人读论文，也有人陪

AI 娘是同好给各家 AI 画的拟人形象。在 Picral 里，她们会跟着你正在做的事动起来。

- **读文字的时候**，她皱着眉头认真看，翻好了就笑。
- **听演讲的时候**，她站在逐字稿旁边一起听。
- **开字幕的时候**，框在屏幕下方，她从后面慢慢伸出头来；框在上方，她在底下荡秋千，GPT 龙娘的秋千还挂在月亮里；框在两侧，字幕变成竖排的窄条，她就从顶上探头。
- **字幕暂停**，她就睡着了。
- **点她一下**，她会躲起来，只露出一点头发；再点一下，她又换个姿势回来。想专心的时候，让她躲着就好。

![字幕框旁边的 Claude 娘、GPT 龙娘和 Gemini 娘](docs/images/zh-CN/bars.png)

每位都有自己的配色，浅色和深色都有。她在的时候，窗口就换成她的颜色，连菜单左上角的小猫都会换毛色。想固定用一种外观，到“设置 → 外观”选就好。

![三个 Picral 窗口：公式旁边是 Claude 娘，翻译旁边是 GPT 龙娘，逐字稿旁边是 Gemini 娘](docs/images/zh-CN/characters.png)

这只小猫就是 Picral 的图标：截图框是它的耳朵和脸，公式里的 × 是它的嘴。平时是三花猫，她们来了就跟着换。

![Picral 的菜单，四种配色：平时是三花猫，Claude 娘在的时候是橘棕色，GPT 龙娘是银紫色，Gemini 娘是蓝紫色](docs/images/zh-CN/coats.png)

**Claude 娘的花样特别多。** 截公式的时候，GPT 和 Gemini 各有两张图轮流出场，Claude 有三十几张。这个 App 有一大半是和 Claude 一起写的，她好像趁机给自己多塞了一些：有时候拿着放大镜，有时候抱着笔记本赶工，有时候端出生日蛋糕，有时候戴上猫耳，出错了还有别的花样。GPT 和 Gemini 还不知道这件事。

![公式旁边的 Claude 娘：拿放大镜、敲笔记本、端蛋糕、戴猫耳](docs/images/zh-CN/surprises.png)

**怎么见到她们？** 填了哪一家的 API 密钥，就是哪一位来。没有密钥也见得到，只是她们躲起来了。提示：到设置里找到你的模型，敲敲门，多敲几下。

<sub>非官方的同人创作。[作者和出处](Resources/mascots/NOTICE.md)</sub>

## 论文留在你的 Mac

- 公式由跑在你 Mac 上的模型识别，翻译和语音识别用 macOS 自带的。
- 什么都不会上传。只有你自己选了云端模型（Claude、OpenAI 或 Gemini）、填了自己的 API 密钥，截图才会发出去，费用也由那家公司跟你算。云端模型还没有实际测过。
- 只需要一个权限：“录屏与系统录音”，用来截图，也用来听要加字幕的声音。要给麦克风收到的声音加字幕，才会用到麦克风。
- Picral 只会下载模型这一个文件，来源是 Hugging Face，或 ModelScope 上的同一份。文件检查过才会使用。
- 模型用到才会打开，10 分钟没用就自己关掉，不会一直占着内存。

## 记三组快捷键就好

<img src="docs/images/zh-CN/menu.png" width="327" align="right" alt="Picral 的菜单：公式识别、截图翻译、听声翻译">

| | |
|---|---|
| **⌃⌘M** | 公式变成 Word 或 LaTeX |
| **⌃⌘T** | 翻译屏幕上的一块 |
| **⌃⌘L** | 开关实时字幕 |

前两组再加按 ⌥，就改用你已经复制好的图片。

Picral 平常待在菜单栏。界面有繁体中文、简体中文和 English。

<br clear="right">

## 安装

1. 从 [Releases](../../releases/latest) 下载 `Picral.zip`（约 130 MB），解压后把 Picral 拖到“应用程序”。
2. 打开它。第一次会被 macOS 拦下，因为这个 App 没有经过苹果公证。到“系统设置 › 隐私与安全性”点“仍要打开”。[苹果的说明在这里。](https://support.apple.com/zh-cn/102445)
3. 在打开的窗口点“下载”，把模型下载下来。800 MB，只要一次，中途可以暂停，之后再继续。
4. 第一次框选时，macOS 会问能不能录制屏幕。到“系统设置 › 隐私与安全性 › 录屏与系统录音”打开 Picral，再重开一次 Picral。

<p align="center"><img src="docs/images/zh-CN/download.png" width="640" alt="Picral 的窗口，正在下载模型，旁边有暂停按钮"></p>

这样就好了。不用装 Python，也不用敲命令。

没有模型也能用字幕和翻译，翻译会改用 macOS 自带的识别来读文字。macOS 可能会请你下载它自己的语言文件。

## 什么时候该用别的

- **你用 Windows 或 Linux：** [OpenMathpix](https://github.com/JhuoW/OpenMathpix) 免费、可以离线，也能复制成 Word 公式。
- **你要转整份 PDF，或常常要读手写：** 这是 [Mathpix](https://mathpix.com/pricing/snip) 的强项。免费版每个月可以用 10 张图和 10 页 PDF。

<sub>2026 年 12 月查的。</sub>

## 名字的由来

把钢材磨到像镜子一样亮，放到显微镜下，几乎什么都看不到。用 **picral**（苦味酸酒精溶液，一种黄色的浸蚀剂）处理过，里面一层一层的组织才会浮现，清楚得可以读。

组织一直都在，只是少了一样东西让它看得懂。Picral 对你的屏幕做的，就是这件事。

picral 最擅长显现的组织叫做珠光体，英文是 pearlite，也就是我另一个 App 的名字：[Pearlite](https://github.com/nanallente57-rgb/Pearlite) 专门画论文图。

## 先说清楚

- 模型可以在“设置 › 识别”移除。Pearlite 也能用同一份。
- Picral 还很新。公式读错时，请附上截图[反馈](../../issues)，这种反馈最有帮助。
- 用 Word for Mac 16 测过。分段函数粘贴到 Word 后，各列可能变成居中，不是靠左。
- 专业词可能翻错，因为 macOS 的翻译是给一般用途的。引用前请自己核对。
- 云端模型还没有用真的密钥测过，因为我手上没有。你有在用的话，请[告诉我](../../issues)能不能用。Ollama 和 LM Studio 的测试也还不多。

## 从源代码构建

需要 Xcode Command Line Tools 和 [Python 3.14](https://www.python.org/downloads/macos/)。`build.sh` 会把用得到的 Python 放进 App。

```bash
python3.14 -m venv .venv && .venv/bin/pip install -r engine/requirements.txt
```

```bash
zsh build.sh --install
```

整个 App 用 Swift 写成，不需要 Xcode。

## 许可证

代码和图标采用 [MIT 许可证](LICENSE)。

**AI 娘的图不是 MIT。** 这些是 ApprenTice、lmy414、“Claude大小姐的日记本”、CatVinci Studio、wangshenze、P1antera 等人按 ZipZipPipe（胖次狐）的设计做的同人图，几乎都采用 CC BY-NC-SA 4.0（[每张图是谁画的](Resources/mascots/NOTICE.md)）：可以分享，但要标明作者、用同样的许可证，而且不能商用。要做商用版本，请先把这些图删掉，App 没有它们也能正常使用。

公式排版用 [Temml](https://temml.org)（MIT）；识别用 [PaddleOCR-VL](https://huggingface.co/PaddlePaddle/PaddleOCR-VL)（Apache 2.0），由 [mlx-vlm](https://github.com/Blaizzy/mlx-vlm)（MIT）运行。[App 里其他的开源软件](THIRD_PARTY_LICENSES.md)。

Word 是 Microsoft 的商标。Picral 和 Microsoft、Anthropic、OpenAI、Google，以及这里提到的其他公司都没有关系。
