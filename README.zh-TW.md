<p align="center"><img src="docs/images/icon.png" width="128" alt="Caterpret 圖示"></p>

<h1 align="center">Caterpret</h1>

<p align="center"><b>公式辨識、截圖翻譯、聽聲翻譯，一個 App 就夠。</b><br>
公式框一下，貼到 Word 就能改；英文框一下，就有譯文；電影沒有字幕，就邊播邊出。<br>一個人讀論文、看電影太悶，還有 AI 娘陪你。</p>

<p align="center">
  <a href="../../releases/latest"><b>下載 Mac 版</b></a> · 免費 · macOS 26 以上 · Apple 晶片 · 中文介面<br>
  <sub>第一次打開時，會另外下載 800 MB 的辨識模型。</sub>
</p>

<p align="center"><a href="README.md">English</a> · 繁體中文 · <a href="README.zh-CN.md">简体中文</a></p>

<p align="center"><img src="docs/images/zh-TW/hero.gif" width="820" alt="三段示範：框選論文裡的公式，貼到文件再改掉一個符號；框選一段英文，原文和譯文一起出來；電影播到一半，下方出現中英雙語字幕，Claude 娘從字幕框後面探出頭"></p>

<p align="center"><sub>App 的視窗、辨識和翻譯結果都是真的，旁邊的論文、文件和電影是畫出來的。</sub></p>

| 公式辨識 ⌃⌘M | 截圖翻譯 ⌃⌘T | 聽聲翻譯 ⌃⌘L |
|:---:|:---:|:---:|
| 框選公式，到 Word 貼上就是能改的方程式 | 框選文字就有譯文，圖片和掃描檔也行 | 電影、影集沒有字幕，就邊播邊出 |

## 為什麼用 Caterpret

- **三件事，不用裝三個 App。** 公式一個、翻譯一個、字幕又一個，選單列就滿了，有的還要各自訂閱。Caterpret 只佔一個位置，就是那隻小貓。
- **讀得準。** 公式和文字交給同一個模型讀。測試的 48 條公式讀對 47 條，20 段文字一個字都沒錯。
- **離線、免費、不用註冊。** 裝好以後不用連網，也不用 API 金鑰。公式不數條數，字幕不算分鐘。讀了什麼、看了什麼，都留在你的 Mac，程式碼公開。
- **有 AI 娘陪你讀。** Claude 娘、GPT 娘和 Gemini 娘會從字幕框後面探出頭來，喝茶、偷看、打瞌睡，一個字都不會擋到。

<p align="center"><img src="docs/images/ai-chan.gif" width="820" alt="Claude 娘、GPT 娘和 Gemini 娘輪流從字幕框後面慢慢伸出頭來，喝珍奶、遮臉、喝茶、揮螢光棒，再縮回去"></p>

<p align="center"><sub>這是她們在 App 裡的實際動作，錄下來剪在一起的。</sub></p>

## 公式辨識：看得到的公式，都拿得到

從 PDF 複製公式，貼出來不是圖片，就是一串亂碼。最後只好在 Word 裡一個分數、一個根號慢慢拼。

- **哪裡的公式都行。** PDF、投影片、網頁、暫停的影片，看得到就框得到。
- **貼上的是真的方程式。** 不是圖片。在 Word 裡點進去，哪個符號要改就改哪個。
- **也可以拿 LaTeX。** Word 和 LaTeX 一鍵切換，複製前還能先修改。
- **手寫的可以加強。** 多下載一個專門的模型，哪一條讀錯了，按一下「手寫」就用它重讀。平常大多讀手寫的話，到設定裡勾一下，就不用每次按。
- **趕論文也不必省著用。** 一個月十條的額度，認真寫起來幾天就用完；為了多出來的那幾條去訂閱，又划不來。

![Caterpret 讀出來的九條公式：薛丁格方程式、旋轉矩陣、Navier–Stokes、Butler–Volmer、Attention 等](docs/images/gallery.png)

## 截圖翻譯：不用選字，框起來就好

劃詞翻譯要先選得到字。偏偏 PDF 常常一選就跳欄，投影片截圖和掃描檔又不一定選得到。

- **看得到就翻得了。** 按 **⌃⌘T** 框一段，圖片裡的、掃描檔裡的、暫停的影片上的字都可以。
- **斷行會自己接好。** 論文的窄欄常把一個字切成兩半，Caterpret 會先接回完整的句子再翻，譯文才不會斷斷續續。
- **原文和譯文擺在一起。** 讀錯了、翻錯了都能直接改。
- **繁體簡體照你的習慣。** 讀到中文時，會照你平常用的顯示；想換的話，按一下文字旁邊的「繁／简」。

![框選一段英文，讀出原文並翻成中文](docs/images/zh-TW/translate.png)

## 聽聲翻譯：沒有字幕的電影，邊播邊出字幕

想看的電影、影集找不到中文字幕？按 **⌃⌘L**，雙語字幕就浮在畫面上，像外掛字幕一樣。

- **原音照聽。** 不會有另一個聲音蓋過去唸翻譯，演員的語氣、配樂和音效都還在。
- **不用找字幕檔。** Caterpret 直接聽 Mac 正在播的聲音，聽到哪，字幕就到哪，也沒有時間軸要對。
- **不擋畫面。** 字幕框可以拖到任何位置，大小、字級和透明度都能調。調到全透明，就只剩下字。
- **不算分鐘。** 語音辨識和翻譯都在你的 Mac 上跑，聲音不會傳出去；電影看到一半，也不會跳出來叫你升級方案。
- **台詞留得住。** 整段逐字稿可以複製，也可以存下來。

![一格電影畫面：夜裡的燈塔，下方是中英雙語字幕，沒有背景框](docs/images/zh-TW/captions.png)

<p align="center"><sub>這張把背景調成全透明。其他示範圖為了看清楚，字幕框都放得比較顯眼，實際上你可以照自己的習慣調。</sub></p>

線上課程、訪談和視訊會議也能用；改用麥克風，現場說的話也聽得到。聽得懂英文、日文、韓文、中文、粵語、法文、德文和西班牙文。

## 讀得準不準？

**公式：** 我排了 48 條，涵蓋數學、物理、材料、統計和機器學習，截圖讓 Caterpret 讀一遍。

| | |
|---|---|
| 讀對 | **48 條裡 47 條** |
| 能變成 Word 方程式 | **48 條裡 47 條** |
| 辨識一條 | **0.3 秒**（M4 Pro，不含框選和貼上）；第一條要等模型打開，約 2 秒 |

讀對的 47 條裡，42 條用程式比對和原題完全一致。另外 5 條（極限、柯西不等式、米氏方程式、標準差、相關係數）只是寫法不同，例如平均值上面的橫線長一點，排出來對照過，是同一條公式。讀錯的那條是層層相疊的連分數。

能不能變成方程式，是用 Word 自己的轉換功能測的。[題目](docs/tools/formulas.json)、[結果](docs/tools/results.json)和[測試程式](docs/tools/bench.py)都放在這裡。

這些都是印刷公式。手寫的也能讀，下載手寫模型還可以加強：從公開題庫 [UniMER-Test](https://huggingface.co/datasets/wanderkid/UniMER_Dataset) 隨機抽 500 條手寫公式，全對的從 332 條變成 381 條，另外 71 條只差一個符號、大小寫或標點。

**文字：** 20 段，2523 個字，全部讀對。裡面有期刊那種會斷字的窄欄、深色投影片、很小的字，也有刻意弄歪、弄糊、加了雜點的掃描檔，語言是英文、德文、法文、日文和中文。一段大約 0.5 秒。[題目](docs/tools/texts.json)、[結果](docs/tools/results_text.json)和[測試程式](docs/tools/bench_text.py)也在這裡。

這裡測的是讀字，不是翻譯。譯文來自 macOS 內建的翻譯，專業詞還是要自己核對。

## 一個人讀論文，也有人陪

AI 娘是同好替各家 AI 畫的擬人形象。在 Caterpret 裡，她們會跟著你正在做的事動起來。

- **讀文字的時候**，她皺著眉頭認真看，翻好了就笑。
- **聽聲翻譯的時候**，她站在逐字稿旁邊一起聽。
- **開字幕的時候**，框在螢幕下方，她從後面慢慢伸出頭來；框在上方，她在底下盪鞦韆，GPT 娘的鞦韆還掛在月亮裡；框在兩側，字幕變成直排的窄條，她就從頂上探頭。
- **字幕暫停**，她就睡著了。
- **點她一下**，她會躲起來，只露出一點頭髮；再點一下，她又換個姿勢回來。想專心的時候，讓她躲著就好。

![字幕框旁邊的 Claude 娘、GPT 娘和 Gemini 娘](docs/images/zh-TW/bars.png)

每位都有自己的配色，淺色和深色都有。她在的時候，視窗就換成她的顏色，連選單左上角的小貓都會換毛色。想固定用一種外觀，到「設定 → 外觀」選就好。

![三個 Caterpret 視窗：公式旁邊是 Claude 娘，翻譯旁邊是 GPT 娘，逐字稿旁邊是 Gemini 娘](docs/images/zh-TW/characters.png)

這隻小貓就是 Caterpret 的圖示：截圖框是牠的耳朵和臉，公式裡的 × 是牠的嘴。平常是三花貓，她們來了就跟著換。

![Caterpret 的選單，四種配色：平常是三花貓，Claude 娘在的時候是橘棕色，GPT 娘是銀紫色，Gemini 娘是藍紫色](docs/images/zh-TW/coats.png)

**Claude 娘的花樣特別多。** 截公式的時候，GPT 和 Gemini 各有兩張圖輪流出場，Claude 有三十幾張。這個 App 有一大半是和 Claude 一起寫的，她好像趁機幫自己多塞了一些：有時候拿著放大鏡，有時候抱著筆電趕工，有時候端出生日蛋糕，有時候戴上貓耳，出錯了還有別的花樣。GPT 和 Gemini 還不知道這件事。

![公式旁邊的 Claude 娘：拿放大鏡、打筆電、端蛋糕、戴貓耳](docs/images/zh-TW/surprises.png)

**怎麼見到她們？** 填了哪一家的 API 金鑰，就是哪一位來。沒有金鑰也見得到，只是她們躲起來了。提示：到設定裡找到你的模型，敲敲門，多敲幾下。

<sub>非官方的同人創作。[作者和出處](Resources/mascots/NOTICE.md)</sub>

## 論文留在你的 Mac

- 公式由跑在你 Mac 上的模型辨識，翻譯和語音辨識用 macOS 內建的。
- 什麼都不會上傳。只有你自己選了雲端模型（Claude、OpenAI 或 Gemini）、填了自己的 API 金鑰，截圖才會送出去，費用也由那家公司跟你算。雲端模型還沒有實際測過。
- 只需要一個權限：「螢幕與系統錄音」，用來截圖，也用來聽要上字幕的聲音。要替麥克風收到的聲音上字幕，才會用到麥克風。
- Caterpret 只會下載模型。主要的那個來自 Hugging Face，或 ModelScope 上的同一份；手寫的來自 Hugging Face。檔案檢查過才會使用。
- 模型用到才會打開，10 分鐘沒用就自己關掉，不會一直佔著記憶體。

## 記三組快捷鍵就好

<img src="docs/images/zh-TW/menu.png" width="327" align="right" alt="Caterpret 的選單：公式辨識、截圖翻譯、聽聲翻譯">

| | |
|---|---|
| **⌃⌘M** | 公式變成 Word 或 LaTeX |
| **⌃⌘T** | 翻譯螢幕上的一塊 |
| **⌃⌘L** | 開關即時字幕 |

前兩組加按 ⌥，就改用你已經複製好的圖片。

Caterpret 平常待在選單列。介面有正體中文、简体中文和 English。

<br clear="right">

## 安裝

1. 從 [Releases](../../releases/latest) 下載 `Caterpret.zip`（約 130 MB），解壓縮後把 Caterpret 拖到「應用程式」。
2. 打開它。第一次會被 macOS 擋下，因為這個 App 沒有經過蘋果公證。到「系統設定 › 隱私權與安全性」按「強制打開」。[蘋果的說明在這裡。](https://support.apple.com/zh-tw/102445)
3. 在打開的視窗按「下載」，把模型抓下來。800 MB，只要一次，中途可以暫停，之後再繼續。常讀手寫公式的話，先勾「也要讀手寫公式」（多 170 MB），之後到設定裡再加也行。
4. 第一次框選時，macOS 會問能不能錄製螢幕。到「系統設定 › 隱私權與安全性 › 螢幕與系統錄音」打開 Caterpret，再重開一次 Caterpret。

<p align="center"><img src="docs/images/zh-TW/download.png" width="640" alt="Caterpret 的視窗，正在下載模型，旁邊有暫停按鈕"></p>

這樣就好了。不用裝 Python，也不用打指令。

沒有模型也能用字幕和翻譯，翻譯會改用 macOS 內建的辨識來讀文字。macOS 可能會請你下載它自己的語言檔。

## 什麼時候該用別的

- **你用 Windows 或 Linux：** [OpenMathpix](https://github.com/JhuoW/OpenMathpix) 免費、可以離線，也能複製成 Word 方程式。
- **你要轉整份 PDF：** 這是 [Mathpix](https://mathpix.com/pricing/snip) 的強項。免費版每個月可以用 10 張圖和 10 頁 PDF。

<sub>2026 年 12 月查的。</sub>

## 名字的由來

**Caterpret** 是 cat 加上 interpret。interpret 可以是解讀，可以是翻譯，也可以是口譯，剛好就是這隻貓做的三件事：讀公式、翻文字、聽電影。

貓本來就這樣，安安靜靜待在角落，眼睛和耳朵卻什麼都沒漏掉。這一隻只是多做了一步：把看到的、聽到的，都告訴你。

我另一個 App 叫 [Pearlite](https://github.com/nanallente57-rgb/Pearlite)，專門畫論文圖。

（1.1 版以前，Caterpret 叫 Picral。）

## 先說清楚

- 模型可以在「設定 › 辨識」移除。Pearlite 也能用同一份。
- Caterpret 還很新。公式讀錯時，請附上截圖[回報](../../issues)，這種回報最有幫助。
- 用 Word for Mac 16 測過。分段函數貼到 Word 後，欄位可能變成置中，不是靠左。
- 配樂很大聲的時候，聽聲翻譯偶爾會聽錯字。譯文是一句一句翻的，有時候接不上前後文。
- 專業詞可能翻錯，因為 macOS 的翻譯是給一般用途的，例如「常態分布」會翻成「正態分佈」。引用前請自己核對。
- 雲端模型還沒有用真的金鑰測過，因為我手上沒有。你有在用的話，請[告訴我](../../issues)能不能用。Ollama 和 LM Studio 的測試也還不多。

## 從原始碼建立

需要 Xcode Command Line Tools 和 [Python 3.14](https://www.python.org/downloads/macos/)。`build.sh` 會把用得到的 Python 放進 App。

```bash
python3.14 -m venv .venv && .venv/bin/pip install -r engine/requirements.txt
```

```bash
zsh build.sh --install
```

整個 App 用 Swift 寫成，不需要 Xcode。

## 授權

程式碼和圖示採用 [MIT 授權](LICENSE)。

**AI 娘的圖不是 MIT。** 這些是 ApprenTice、lmy414、「Claude大小姐的日记本」、CatVinci Studio、wangshenze、P1antera 等人依 ZipZipPipe（胖次狐）的設計做的同人圖，幾乎都採用 CC BY-NC-SA 4.0（[每張圖是誰畫的](Resources/mascots/NOTICE.md)）：可以分享，但要標明作者、用同樣的授權，而且不能商用。要做商用版本，請先把這些圖刪掉，App 沒有它們也能正常使用。

公式排版用 [Temml](https://temml.org)（MIT）；辨識用 [PaddleOCR-VL](https://huggingface.co/PaddlePaddle/PaddleOCR-VL)（Apache 2.0），由 [mlx-vlm](https://github.com/Blaizzy/mlx-vlm)（MIT）執行。手寫模型是 Wei Zhuo 做的 [screen2tex](https://huggingface.co/wei2hu0/screen2tex-student-104m)，採用 CC BY-NC-SA 4.0，不能商用；沒下載就不會用到。[App 裡其他的開源軟體](THIRD_PARTY_LICENSES.md)。

Word 是 Microsoft 的商標。Caterpret 和 Microsoft、Anthropic、OpenAI、Google，以及這裡提到的其他公司都沒有關係。
