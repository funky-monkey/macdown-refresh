# MacDown Refresh

A modernized continuation of [MacDown](https://github.com/MacDownApp/macdown), the open source Markdown editor for macOS, released under the MIT License.

**MacDown Refresh is a fork**, maintained by [Sidney de Koning (@funky-monkey)](https://github.com/funky-monkey). MacDown was created by [Tzu-ping Chung (@uranusjr)](https://github.com/uranusjr) and built by many contributors; the full history is kept here. See [CREDITS.md](CREDITS.md) for the original authors and a thank-you to everyone whose pull requests were merged.

## What's new in 1.0.2

- Markdown parsing fixes: fenced code and lists can start right after a paragraph line (like GitHub); lines like `[key]: value` are no longer dropped from fenced code (#1332, #1333, #1344)
- Front-matter detection is on by default (#1361)

## What's new in 1.0.1

- Builds and runs natively on Apple Silicon (universal binary) with Xcode 26 / macOS 26
- Launch-crash and clean-build fixes for modern Xcode
- Modernized Preferences window: all five tabs are always visible (System Settings–style toolbar) and the Rendering pane layout no longer overlaps
- The command-line tool installer now uses the Homebrew prefix, creates missing folders and reports errors instead of failing silently
- Merged community pull requests (task-list continuation, zoom shortcuts, PDF margin fixes, Mermaid upgrade, Wavedrom, French localization, and more — see CREDITS.md)
- New bundle ID (`nl.funky-monkey.macdown-refresh`), so it installs alongside the original MacDown. Settings are not migrated.
- Automatic update checks are disabled; the original MacDown update feed is not used.

## Install

Download the latest `MacDown Refresh` zip from the [Releases](https://github.com/funky-monkey/macdown-refresh/releases) page, unzip, and drag the app to Applications. The build is not notarized: on first launch, right-click the app and choose Open.

## Screenshots

![Editor and live preview](assets/screenshot.png)

![Preferences](assets/preferences.png)

## License

MacDown Refresh (like MacDown) is released under the terms of MIT License. You may find the content of the license [here](http://opensource.org/licenses/MIT), or inside the `LICENSE` directory.

You may find full text of licenses about third-party components in the `LICENSE` directory, or the **About MacDown** panel in the application.

The following editor themes and CSS files are extracted from [Mou](http://mouapp.com), courtesy of Chen Luo:

* Mou Fresh Air
* Mou Fresh Air+
* Mou Night
* Mou Night+
* Mou Paper
* Mou Paper+
* Tomorrow
* Tomorrow Blue
* Tomorrow+
* Writer
* Writer+
* Clearness
* Clearness Dark
* GitHub
* GitHub2

## Development

### Requirements

If you wish to build MacDown yourself, you will need the following components/tools:

* OS X SDK (10.14 or later)
* Git
* [Bundler](http://bundler.io)

> Note: Old versions of CocoaPods are not supported. Please use Bundler to execute CocoaPods, or make sure your CocoaPods is later than shown in `Gemfile.lock`.

> Note: The Command Line Tools (CLT) should be unnecessary. If you failed to compile without it, please install CLT with
>
>     xcode-select --install
>
> and report back.

An appropriate SDK should be bundled with Xcode 5 or later versions.

### Environment Setup

After cloning the repository, run the following commands inside the repository root (directory containing this `README.md` file):

    git submodule update --init
    bundle install
    bundle exec pod install
    make -C Dependency/peg-markdown-highlight

and open `MacDown.xcworkspace` in Xcode. The first command initialises the dependency submodule(s) used in MacDown; the second one installs dependencies managed by CocoaPods.

Refer to the official guides of Git and CocoaPods if you need more instructions. If you run into build issues later on, try running the following commands to update dependencies:

    git submodule update
    bundle exec pod install

### Translation

Please help translation on [Transifex](https://www.transifex.com/macdown/macdown/).

![Transifex translation percentage](https://www.transifex.com/projects/p/macdown/resource/macdownxliff/chart/image_png/)

## Discussion

[![Gitter](https://badges.gitter.im/Join%20Chat.svg)](https://gitter.im/MacDownApp/macdown)

Join our [Gitter channel](https://gitter.im/MacDownApp/macdown) if you have any problems with MacDown. Any suggestions are welcomed, too!

You can also [file an issue directly](https://github.com/MacDownApp/macdown/issues/new) on GitHub if you prefer so. But please, **search first to make sure no-one has reported the same issue already** before opening one yourself. MacDown does not update in your computer immediately when we make changes, so something you experienced might be known, or even fixed in the development version.

MacDown depends a lot on other open source projects, such as [Hoedown](https://github.com/hoedown/hoedown) for Markdown-to-HTML rendering, [Prism](http://prismjs.com) for syntax highlighting (in code blocks), and [PEG Markdown Highlight](https://github.com/ali-rantakari/peg-markdown-highlight) for editor highlighting. If you find problems when using those particular features, you can also consider reporting them directly to upstream projects as well as to MacDown’s issue tracker. I will do what I can if you report it here, but sometimes it can be more beneficial to interact with them directly.

## Tipping

If you find MacDown suitable for your needs, please consider [giving me a tip through PayPal](http://macdown.uranusjr.com/faq/#donation). Or, if you prefer to buy me a drink *personally* instead, just [send me a tweet](https://twitter.com/uranusjr) when you visit [Taipei, Taiwan](http://en.wikipedia.org/wiki/Taipei), where I live. I look forward to meeting you!

