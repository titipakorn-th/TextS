# TextS

<p align="center">
  <img src="Resources/AppIcon.png" alt="TextS app icon" width="144">
</p>

TextS is a macOS menu bar app that captures a screen region, recognizes its text, and copies the result to your clipboard. It also includes a command-line tool for images.

## Features

- Start a screen capture with `⌘⇧2` or choose **Capture Text** from the menu bar.
- Change the global shortcut and enable **Launch at Login** in **Settings…**.
- Turn on **Faster recognition** in **Settings…** for quicker results with slightly less accurate text. The quick recognizer covers Latin text only; Chinese, Japanese and Korean need the accurate recognizer.
- See an on-screen confirmation and hear the macOS Glass sound when text is copied.
- Recognize text with automatic language detection and language correction.
- Keep the recognizer loaded between captures.
- Choose which languages TextS prepares in the background at launch.
- Retry a failed OCR helper once with a fresh process and the same recognition mode.
- Update from the menu bar when a newer release is published.
- Run OCR on an image from the command line.

TextS uses the OCR models built into macOS and does not bundle separate language models. On macOS 27.0.1, the default accurate recognizer reports 33 supported language and locale identifiers. These include Thai (`th-TH`), English (`en-US`), simplified Chinese (`zh-Hans`), traditional Chinese (`zh-Hant`), Cantonese (`yue-Hans`), and Japanese (`ja-JP`). TextS reads all of them: the automatic detection picks the model for the script it finds, and TextS only asks macOS for a short list of languages so the ones it names win a line that mixes two scripts.

The list can change with macOS updates. It includes script and regional variants, and language support does not guarantee accurate recognition for every image. A selection that mixes two scripts, such as a Chinese menu next to English words, is read line by line, and a line that is mostly Latin can lose its Chinese half.

## Capture languages

The first time you open TextS, check the languages you usually capture and click **Save**. TextS suggests languages from your Mac’s preferred languages and enabled keyboards. **Use Suggestions** or closing the window accepts the initial suggestions. To change your choices, open **Settings… → Capture languages → Choose…**.

TextS saves your choices on this Mac. It does not build a profile from your screenshots or recognized text. The selection controls which sample texts TextS reads at launch. Accurate recognition still detects other supported languages automatically.

Preparation starts when you save and on every subsequent launch, even if you never take a capture. TextS prepares English first if selected, otherwise the first selected language in the list. It keeps that helper running and prepares any remaining languages separately. An English-only profile skips this second step. Preparation leaves your clipboard untouched.

The first launch after an update can take tens of seconds while macOS compiles models. While the menu says **Preparing accurate recognition…**, you can select text as usual. An accurate capture waits for the remaining preparation time. **Preparing additional languages…** means the first language is available. Turn on **Launch at Login** in Settings to start this work when you sign in.

## Recognition modes

With **Faster recognition** off, every capture uses the accurate recognizer. TextS allows up to 90 seconds per accurate attempt. If a helper fails, TextS retries once with the same image and mode. If both attempts fail, TextS reports the error and keeps your selected mode for the next capture.

**Faster recognition** asks the quicker recognizer, which has a model for English, French, German, Italian, Spanish and Portuguese. It reads some other scripts well and turns others into Latin nonsense, so leave the setting off if you read Thai, Chinese, Korean, Russian or Arabic. TextS falls back to the accurate recognizer when the quicker one finds nothing at all, which is why a selection in those languages can still come back correct.

## Requirements

- macOS 13 or later
- Rust and Cargo
- Xcode Command Line Tools, which provide `swiftc`

## Build and install

For the published app, download the macOS disk image from the [latest release](https://github.com/titipakorn-th/TextS/releases/latest). Open the DMG, drag `TextS.app` to Applications, then eject the mounted image.

The release supports Apple silicon and macOS 13 or later. It is ad-hoc signed and not notarized, so macOS may ask you to approve it before the first launch.

Installed versions check GitHub for a newer release and offer to install it from the menu bar. The first launch of a downloaded update may ask you to approve the app again.

To build from source, run:

```sh
./build-app.sh
```

The script builds the Rust OCR helper in release mode, compiles the macOS app, and creates `build/TextS.app` with an ad-hoc signature for local use.

The version lives in `version.txt` and nowhere else. The build writes it into the app bundle and the Cargo manifest, so a new release only needs that one file changed.

Copy the app to Applications:

```sh
ditto build/TextS.app /Applications/TextS.app
```

Open TextS from Applications. The app runs from the menu bar and does not add a Dock icon.

## Capture text

Choose **Capture Text** from the TextS menu bar menu or press `⌘⇧2`. Drag to select text on screen. TextS copies recognized text to the clipboard and shows a brief confirmation near the bottom center of the screen.

To change the shortcut, open the menu bar menu, choose **Settings…**, then click the shortcut button. Turn on **Launch at Login** in Settings to start TextS when you sign in.

## Use the command-line tool

To select a screen region and copy the recognized text:

```sh
cargo run --release
```

To recognize an image file, print the result to standard output, and copy it to the clipboard:

```sh
cargo run --release -- ./screenshot.png
```

Pass one image path. TextS reports an error if the image has no recognized text or cannot be read.

## Screen recording permission

On the first screen capture, allow access when macOS prompts. If capture fails, open **System Settings → Privacy & Security → Screen & System Audio Recording** and allow the app that started the capture. For command-line use, allow your terminal app.
