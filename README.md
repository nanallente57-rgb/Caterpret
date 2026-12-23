<p align="center"><img src="docs/images/icon.png" width="128" alt="Caterpret icon"></p>

<h1 align="center">Caterpret</h1>

<p align="center"><b>Formulas, screen translation and live captions, in one app.</b><br>
Frame a formula and paste it into Word as an equation. Frame a paragraph and read it in your language.<br>No subtitles for the film? They appear as it plays. And you are never alone with it: Claude, GPT and Gemini keep you company.</p>

<p align="center">
  <a href="../../releases/latest"><b>Download for Mac</b></a> · Free · macOS 26 or later · Apple silicon<br>
  <sub>The first time you open it, it also downloads its 800 MB model.</sub>
</p>

<p align="center">English · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.zh-CN.md">简体中文</a></p>

<p align="center"><img src="docs/images/en/hero.gif" width="820" alt="Three short scenes: a formula in a paper is framed, pasted into a document and changed; a paragraph in Chinese is framed and appears with its translation; a film gets captions in two languages as it plays, and Claude looks over the edge of the caption bar"></p>

<p align="center"><sub>The app's windows, what it read and what it translated are real. The paper, the document and the film around them are drawn.</sub></p>

| Formulas ⌃⌘M | Translate Screen ⌃⌘T | Live Captions ⌃⌘L |
|:---:|:---:|:---:|
| Frame one, paste it into Word, edit it there | Frame a paragraph, even in a picture or a scan | No subtitles for the film? They appear as it plays |

## Why Caterpret

- **Three jobs, one app.** One app for formulas, one for translation, one for captions: that fills a menu bar, and some of them want a subscription each. Caterpret takes up one place in it, the one with the cat.
- **It reads accurately.** Formulas and text go to the same model. In my tests it got 47 of 48 formulas right, and every character of 20 paragraphs.
- **Offline, free, no account.** Once it is set up, it needs no internet and no API key. Nobody counts your formulas or your minutes. What you read and what you watch stays on your Mac, and the source is open.
- **Good company.** Claude, GPT and Gemini look over the edge of the captions, drink tea, peek and doze off. They never cover a word.

<p align="center"><img src="docs/images/ai-chan.gif" width="820" alt="Claude, GPT and Gemini take turns coming up slowly from behind the caption bar with bubble tea, hands over the face, a cup of tea and light sticks, then hide again"></p>

<p align="center"><sub>This is how they move in the app, recorded and cut together.</sub></p>

## Formulas: if you can see it, you can have it

A PDF gives you a formula as a picture, or as scrambled text. In Word you build it again, fraction by fraction.

- **Take it from anywhere.** PDFs, slides, web pages, a paused video. If you can see it, you can frame it.
- **Paste a real equation.** Not an image: click into it in Word and change a symbol.
- **Or take the LaTeX.** One click switches between Word and LaTeX, and you can correct the LaTeX before you copy.
- **Handwriting can be improved.** Download a second model made for it, and when a formula comes out wrong, click **Handwritten** to have it read again. If you mostly read handwriting, a tick in the settings saves you the click.
- **Nothing to ration.** Ten formulas a month are gone after a few days of serious writing, and the handful beyond that is hardly worth a subscription.

![Nine formulas as Caterpret read them: Schrödinger, a rotation matrix, Navier–Stokes, Butler–Volmer, attention and others](docs/images/gallery.png)

## Screen translation: nothing to select, just frame it

Most translators want you to select the text first. In a PDF the selection jumps to the next column, and in a scan or a picture of a slide you may not get one at all.

- **If you can see it, it can be translated.** Press **⌃⌘T** and frame a paragraph: in an image, in a scanned page, in a paused video.
- **Broken lines are mended.** Narrow columns cut words in half. Caterpret puts the sentence back together before it is translated, so the translation is not in pieces.
- **Text and translation side by side.** If either is wrong, correct it right there.
- **Chinese the way you write it,** Traditional or Simplified. To change that, click the small 繁／简 next to the text.

![A paragraph in Chinese, read from a screenshot and translated into English](docs/images/en/translate.png)

## Live captions: subtitles for the film that has none

No subtitles in your language for the film you want to watch? Press **⌃⌘L**, and captions in two languages float over the picture as it plays.

- **You still hear the actors.** No second voice talks over them. Their tone, the music and the sound of the scene all stay.
- **No subtitle file to look for.** Caterpret listens to what your Mac is playing, so there is no timing to fix either.
- **Out of the way of the picture.** Drag the captions anywhere, and set their size, the size of the text and the transparency. With a clear background, only the words are left.
- **Nobody counts the minutes.** Speech is recognized and translated on your Mac. The sound never leaves it, and no upgrade window opens halfway through the film.
- **The lines are yours to keep.** Copy the whole transcript, or save it.

![A frame of a film, a lighthouse at night, with English and Chinese captions and no box behind them](docs/images/en/captions.png)

<p align="center"><sub>Here the background is fully clear. In the other pictures the caption bar is easy to see on purpose; set yours the way you like it.</sub></p>

It works for online courses, interviews and calls, too, and with the microphone for people in the room. It listens to English, Japanese, Korean, Mandarin, Cantonese, French, German and Spanish.

## How well does it read?

**Formulas:** I typeset 48 of them, from mathematics, physics, materials science, statistics and machine learning, and had Caterpret read the screenshots.

| | |
|---|---|
| Read correctly | **47 of 48** |
| Became an equation in Word | **47 of 48** |
| Time to read one | **0.3 s** on an M4 Pro, without framing and pasting. About 2 s for the first one, while the model opens |

Of the 47, 42 are identical to the original when a program compares them. The other 5 (a limit, Cauchy–Schwarz, Michaelis–Menten, standard deviation and correlation) are only written differently, for example with a longer bar over the mean. Set side by side, they are the same formulas. The one it got wrong is a nested continued fraction.

I checked the equations with Word's own converter. The [formulas](docs/tools/formulas.json), the [results](docs/tools/results.json) and the [test](docs/tools/bench.py) are all here.

These were printed formulas. It reads handwriting, too, and the model for handwriting makes it better: of 500 handwritten formulas taken at random from the public [UniMER-Test](https://huggingface.co/datasets/wanderkid/UniMER_Dataset) set, 381 instead of 332 were completely right, and another 71 were off by a single symbol, a capital letter or punctuation.

**Text:** 20 paragraphs, 2,523 characters, all of them right. Among them are narrow, hyphenated columns like in a journal, dark slides, very small print, and scans that I tilted, blurred and sprinkled with noise on purpose, in English, German, French, Japanese and Chinese. A paragraph takes about 0.5 s. The [texts](docs/tools/texts.json), the [results](docs/tools/results_text.json) and the [test](docs/tools/bench_text.py) are here as well.

This is about reading, not about translating. The translation is the one built into macOS, so check technical terms yourself.

## You never read alone

Fans have given every AI a character of her own. In Caterpret, three of them react to what you are doing.

- **While your text is being read,** she frowns at it, and she is pleased when the translation is there.
- **While it listens,** she stands beside the transcript and listens along.
- **With the captions on,** she slowly comes up from behind the bar at the bottom of the screen. At the top, she is on a swing below it, and GPT's hangs in a crescent moon. At the side, the bar gets narrow, Chinese and Japanese run from top to bottom, and she looks over the top.
- **Pause the captions,** and she falls asleep.
- **Click her,** and she hides, with only a bit of hair left to see. Click again and she is back, doing something else. If you need to concentrate, leave her there.

![Claude, GPT and Gemini at the caption bar](docs/images/en/bars.png)

Each of them brings her own colors, for light and dark mode, and the windows wear them while she is there. Even the cat in the corner of the menu changes its coat. If you would rather keep one look, pick it in Settings → Appearance.

![Three Caterpret windows: Claude next to a formula, GPT next to a translation, Gemini next to a transcript](docs/images/en/characters.png)

The cat is Caterpret's icon: a capture frame for the ears and the face, and the × of a formula for the mouth. It is a calico until one of them comes along.

![Caterpret's menu in four color schemes: a calico cat on its own, orange and brown with Claude, silver violet with GPT, blue violet with Gemini](docs/images/en/coats.png)

**Claude has more tricks than the others.** Next to a formula, GPT and Gemini have two pictures each. Claude has more than thirty. Much of this app was written with Claude, and it seems she put in a few extras for herself: now and then she turns up with a magnifying glass, a laptop, a birthday cake or cat ears, and when something goes wrong, she has other ideas. Nobody has told GPT and Gemini.

![Claude with a magnifying glass, a laptop, a cake and cat ears, each time next to a captured formula](docs/images/en/surprises.png)

**How do you meet them?** Enter an API key, and the character of that AI shows up. They are there without a key as well, but they hide. A hint: find your model in the settings, and knock. More than once.

<sub>Unofficial fan art. [Who made it](Resources/mascots/NOTICE.md)</sub>

## Your papers stay on your Mac

- Formulas are read by a model that runs on your Mac. Translation and speech recognition are the ones built into macOS.
- Nothing is uploaded, unless you choose a cloud model (Claude, OpenAI or Gemini) and enter your own API key. That company then charges you for it. Cloud models have not been tested yet.
- It needs one permission, **Screen & System Audio Recording**, to take the screenshots and to hear what it captions. The microphone is only needed if you want to caption that.
- Caterpret only downloads models: the main one from Hugging Face or its copy on ModelScope, the one for handwriting from Hugging Face. The files are checked before they are used.
- The model opens when you need it and closes itself after 10 minutes without use.

## Three shortcuts

<img src="docs/images/en/menu.png" width="327" align="right" alt="The Caterpret menu, with formulas, screen translation and live captions">

| | |
|---|---|
| **⌃⌘M** | Formula to Word or LaTeX |
| **⌃⌘T** | Translate part of the screen |
| **⌃⌘L** | Live captions on and off |

Add ⌥ to the first two to use a picture you have already copied.

Caterpret lives in the menu bar. The interface is in English, Traditional Chinese and Simplified Chinese.

<br clear="right">

## Install

1. Download `Caterpret.zip` from [Releases](../../releases/latest) (about 130 MB), unzip it, and drag Caterpret to Applications.
2. Open it. macOS will stop it the first time, because the app is not notarized by Apple. Go to **System Settings › Privacy & Security** and click **Open Anyway**. [Apple explains this here.](https://support.apple.com/en-us/102445)
3. In the window that opens, click **Download**. This gets the model: 800 MB, only once. You can pause it and go on later. If you often read handwriting, tick **Read handwritten formulas, too** first (170 MB more), or add it later in the settings.
4. The first time you frame something, macOS asks whether Caterpret may record the screen. Turn it on in **System Settings › Privacy & Security › Screen & System Audio Recording**, then reopen Caterpret.

<p align="center"><img src="docs/images/en/download.png" width="640" alt="The Caterpret window with the model being downloaded and a Pause button"></p>

That is all. There is no Python to install and no command to type.

Captions work without the model, and so does translation, which then reads the text with macOS. macOS may ask you to download its own language files.

## When another tool is the better choice

- **You use Windows or Linux:** [OpenMathpix](https://github.com/JhuoW/OpenMathpix) is free, works offline, and also copies equations for Word.
- **You need whole PDFs:** [Mathpix](https://mathpix.com/pricing/snip) is made for that. The free plan covers 10 images and 10 PDF pages a month.

<sub>Checked in December 2026.</sub>

## The name

**Caterpret** is *cat* plus *interpret*. To interpret something is to work out what it means, or to put it into another language, on paper or out loud. This cat does all of it: it reads formulas, translates text and listens to films.

Cats are like that anyway. They sit quietly in a corner, and their eyes and ears miss nothing. This one goes a step further and tells you what it saw and heard.

My other app is called [Pearlite](https://github.com/nanallente57-rgb/Pearlite). It draws figures for papers.

(Up to version 1.1, Caterpret was called Picral.)

## Good to know

- The model can be removed in **Settings › Recognition**. Pearlite can use the same copy.
- Caterpret is still new. If a formula comes out wrong, please [open an issue](../../issues) with a screenshot. Those help the most.
- Tested with Word for Mac 16. In Word, the columns of piecewise functions may be centered instead of left-aligned.
- When the music is loud, live captions sometimes mishear a word. They are translated sentence by sentence, so one may not quite follow from the last.
- Specialist terms in translations can be wrong, because macOS translates for general use. Check them before you quote.
- Cloud models have not been tested with real keys, because I have none. If you use one, please [tell me](../../issues) whether it works. Ollama and LM Studio have had little testing.

## Build from source

You need the Xcode Command Line Tools and [Python 3.14](https://www.python.org/downloads/macos/). `build.sh` packs the parts of Python that Caterpret uses into the app.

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

Caterpret typesets formulas with [Temml](https://temml.org) (MIT) and reads them with [PaddleOCR-VL](https://huggingface.co/PaddlePaddle/PaddleOCR-VL) (Apache 2.0), run by [mlx-vlm](https://github.com/Blaizzy/mlx-vlm) (MIT). The model for handwriting is [screen2tex](https://huggingface.co/wei2hu0/screen2tex-student-104m) by Wei Zhuo, under CC BY-NC-SA 4.0, so not for commercial use. It is only there if you download it. [Everything else that is inside](THIRD_PARTY_LICENSES.md).

Word is a trademark of Microsoft. Caterpret is not affiliated with Microsoft, Anthropic, OpenAI, Google or any other company named here.
