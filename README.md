<p align="center"><img src="docs/images/icon.png" width="128" alt="Picral icon"></p>

<h1 align="center">Picral</h1>

<p align="center"><b>Formula on your screen. Equation in Word. Free, with no monthly limit.</b><br>
It translates what you see and captions what you hear, too. And you never read alone: Claude, GPT and Gemini keep you company.</p>

<p align="center">
  <a href="../../releases/latest"><b>Download for Mac</b></a> · Free · No account · macOS 26 or later · Apple silicon<br>
  <sub>The first time you open it, it also downloads its 800 MB model.</sub>
</p>

<p align="center">English · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a></p>

<p align="center"><b>⌃⌘M</b> → frame the formula → <b>⌘V</b> in Word</p>

<p align="center"><img src="docs/images/en/hero.gif" width="820" alt="A formula in a paper is framed, read in a fraction of a second, pasted into a document with Command-V, and one symbol is changed"></p>

<p align="center"><sub>The app window and its result are real. The paper and the document around it are drawn.</sub></p>

## Why Picral

I once downloaded a formula reader that gave me 3 free formulas a month. I needed a few more than that, and far too few to pay for a subscription. So there is Picral.

- **Free, with no limit.** Read 3 formulas or 300. There is no subscription, no quota and no account.
- **No more retyping.** Frame a formula. It is read in 0.3 seconds, and you paste it into Word as an equation you can edit.
- **Read and listen in another language.** Frame a paragraph to translate it. Lectures, videos and calls get subtitles in two languages while you listen.
- **Works offline.** Once it is set up, it needs no internet and no API key. Your papers stay on your Mac, and the source is open.
- **Good company.** Claude, GPT the dragon and Gemini the cat look over the edge of the captions, drink tea, peek and doze off. They never cover a word.

<p align="center"><img src="docs/images/ai-chan.gif" width="820" alt="Claude, GPT and Gemini take turns coming up slowly from behind the caption bar with bubble tea, hands over the face, a cup of tea and light sticks, then hide again"></p>

<p align="center"><sub>This is how they move in the app, recorded and cut together.</sub></p>

## Any formula you can see

A PDF gives you a formula as a picture, or as scrambled text. In Word you build it again, fraction by fraction.

- **Take it from anywhere.** PDFs, slides, web pages, a paused video. If you can see it, you can frame it.
- **Paste a real equation.** Not an image: click into it in Word and change a symbol.
- **Or take the LaTeX.** One click switches between Word and LaTeX, and you can correct the LaTeX before you copy.

![Nine formulas as Picral read them: Schrödinger, a rotation matrix, Navier–Stokes, Butler–Volmer, attention and others](docs/images/gallery.png)

## It reads the words, too

**Translate what you see: ⌃⌘T.** Frame a paragraph, even inside an image or a scanned page. You get the text and the translation, and you can correct both.

Chinese appears the way you write it, Traditional or Simplified. To change that, click the small 繁／简 next to the text.

![A paragraph in Chinese, read from a screenshot and translated into English](docs/images/en/translate.png)

**Caption what you hear: ⌃⌘L.** Lectures, videos and calls get subtitles in two languages, floating above every window. Afterwards, copy or save the transcript.

![A lecture in English with English and Chinese captions](docs/images/en/captions.png)

It listens to English, Japanese, Korean, Mandarin, Cantonese, French, German and Spanish.

## How well does it read?

I typeset 48 formulas from mathematics, physics, materials science, statistics and machine learning, and had Picral read the screenshots.

| | |
|---|---|
| Read correctly | **47 of 48** |
| Became an equation in Word | **47 of 48** |
| Time to read one | **0.3 s** on an M4 Pro, without framing and pasting. About 2 s for the first one, while the model opens |

Of the 47, 42 are identical to the original when a program compares them. The other 5 (a limit, Cauchy–Schwarz, Michaelis–Menten, standard deviation and correlation) are only written differently, for example with a longer bar over the mean. Set side by side, they are the same formulas. The one it got wrong is a nested continued fraction.

I checked the equations with Word's own converter. The [formulas](docs/tools/formulas.json), the [results](docs/tools/results.json) and the [test](docs/tools/bench.py) are all here.

These were clean, printed formulas. Handwriting is much harder: in an earlier test, it read 6 of 15.

## You never read alone

Fans have given every AI a character of her own. In Picral, three of them react to what you are doing.

- **While your text is being read,** she frowns at it, and she is pleased when the translation is there.
- **During a lecture,** she stands beside the transcript and listens.
- **With the captions on,** she slowly comes up from behind the bar at the bottom of the screen. At the top, she is on a swing below it, and GPT's hangs in a crescent moon. At the side, the bar gets narrow, Chinese and Japanese run from top to bottom, and she looks over the top.
- **Pause the captions,** and she falls asleep.
- **Click her,** and she hides, with only a bit of hair left to see. Click again and she is back, doing something else. If you need to concentrate, leave her there.

![Claude, GPT and Gemini at the caption bar](docs/images/en/bars.png)

Each of them brings her own colors, for light and dark mode, and the windows wear them while she is there. Even the cat in the corner of the menu changes its coat. If you would rather keep one look, pick it in Settings → Appearance.

![Three Picral windows: Claude next to a formula, GPT next to a translation, Gemini next to a transcript](docs/images/en/characters.png)

The cat is Picral's icon: a capture frame for the ears and the face, and the × of a formula for the mouth. It is a calico until one of them comes along.

![Picral's menu in four color schemes: a calico cat on its own, orange and brown with Claude, silver violet with GPT, blue violet with Gemini](docs/images/en/coats.png)

**Claude has more tricks than the others.** Next to a formula, GPT and Gemini have two pictures each. Claude has more than thirty. Much of this app was written with Claude, and it seems she put in a few extras for herself: now and then she turns up with a magnifying glass, a laptop, a birthday cake or cat ears, and when something goes wrong, she has other ideas. Nobody has told GPT and Gemini.

![Claude with a magnifying glass, a laptop, a cake and cat ears, each time next to a captured formula](docs/images/en/surprises.png)

**How do you meet them?** Enter an API key, and the character of that AI shows up. They are there without a key as well, but they hide. A hint: find your model in the settings, and knock. More than once.

<sub>Unofficial fan art. [Who made it](Resources/mascots/NOTICE.md)</sub>

## Your papers stay on your Mac

- Formulas are read by a model that runs on your Mac. Translation and speech recognition are the ones built into macOS.
- Nothing is uploaded, unless you choose a cloud model (Claude, OpenAI or Gemini) and enter your own API key. That company then charges you for it. Cloud models have not been tested yet.
- It needs one permission, **Screen & System Audio Recording**, to take the screenshots and to hear what it captions. The microphone is only needed if you want to caption that.
- The only thing Picral downloads is the model, from Hugging Face or its copy on ModelScope. The file is checked before it is used.
- The model opens when you need it and closes itself after 10 minutes without use.

## Three shortcuts

<img src="docs/images/en/menu.png" width="327" align="right" alt="The Picral menu, with formulas, screen translation and live captions">

| | |
|---|---|
| **⌃⌘M** | Formula to Word or LaTeX |
| **⌃⌘T** | Translate part of the screen |
| **⌃⌘L** | Live captions on and off |

Add ⌥ to the first two to use a picture you have already copied.

Picral lives in the menu bar. The interface is in English, Traditional Chinese and Simplified Chinese.

<br clear="right">

## Install

1. Download `Picral.zip` from [Releases](../../releases/latest) (about 130 MB), unzip it, and drag Picral to Applications.
2. Open it. macOS will stop it the first time, because the app is not notarized by Apple. Go to **System Settings › Privacy & Security** and click **Open Anyway**. [Apple explains this here.](https://support.apple.com/en-us/102445)
3. In the window that opens, click **Download**. This gets the model: 800 MB, only once. You can pause it and go on later.
4. The first time you frame something, macOS asks whether Picral may record the screen. Turn it on in **System Settings › Privacy & Security › Screen & System Audio Recording**, then reopen Picral.

<p align="center"><img src="docs/images/en/download.png" width="640" alt="The Picral window with the model being downloaded and a Pause button"></p>

That is all. There is no Python to install and no command to type.

Captions work without the model, and so does translation, which then reads the text with macOS. macOS may ask you to download its own language files.

## When another tool is the better choice

- **You use Windows or Linux:** [OpenMathpix](https://github.com/JhuoW/OpenMathpix) is free, works offline, and also copies equations for Word.
- **You need whole PDFs or handwriting:** [Mathpix](https://mathpix.com/pricing/snip) is made for that. The free plan covers 10 images and 10 PDF pages a month.

<sub>Checked in December 2026.</sub>

## Where the name comes from

Polish a piece of steel like a mirror, put it under the microscope, and you see almost nothing. Etch it with **picral**, a yellow solution, and the layers inside appear, sharp enough to read.

The structure was there all along. It only needed something to make it readable. Picral does the same for what is on your screen.

The structure picral brings out best is called pearlite. That is also the name of my other app: [Pearlite](https://github.com/nanallente57-rgb/Pearlite) makes the figures for your paper.

## Good to know

- The model can be removed in **Settings › Recognition**. Pearlite can use the same copy.
- Picral is still new. If a formula comes out wrong, please [open an issue](../../issues) with a screenshot. Those help the most.
- Tested with Word for Mac 16. In Word, the columns of piecewise functions may be centered instead of left-aligned.
- Specialist terms in translations can be wrong, because macOS translates for general use. Check them before you quote.
- Cloud models have not been tested with real keys, because I have none. If you use one, please [tell me](../../issues) whether it works. Ollama and LM Studio have had little testing.

## Build from source

You need the Xcode Command Line Tools and [Python 3.14](https://www.python.org/downloads/macos/). `build.sh` packs the parts of Python that Picral uses into the app.

```bash
python3.14 -m venv .venv && .venv/bin/pip install -r engine/requirements.txt
```

```bash
zsh build.sh --install
```

The app is written in Swift and does not need Xcode. Comments in the source are in English and Traditional Chinese.

## License

The code and the icons are under the [MIT License](LICENSE).

**The character pictures are not.** They are fan art by ApprenTice, lmy414, Claude大小姐的日记本, CatVinci Studio, wangshenze, P1antera and others after designs by ZipZipPipe, almost all under CC BY-NC-SA 4.0 ([who made what](Resources/mascots/NOTICE.md)): share them with credit and under the same license, but not commercially. If you need a version for commercial use, delete them; the app works without.

Picral typesets formulas with [Temml](https://temml.org) (MIT) and reads them with [PaddleOCR-VL](https://huggingface.co/PaddlePaddle/PaddleOCR-VL) (Apache 2.0), run by [mlx-vlm](https://github.com/Blaizzy/mlx-vlm) (MIT). [Everything else that is inside](THIRD_PARTY_LICENSES.md).

Word is a trademark of Microsoft. Picral is not affiliated with Microsoft, Anthropic, OpenAI, Google or any other company named here.
