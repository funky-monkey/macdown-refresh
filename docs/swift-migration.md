# Swift migration guide

MacDown Refresh is migrating from Objective-C to Swift one class at a time. The app target is a
hybrid: Swift 6 and Objective-C side by side. This guide is the contract for everyone porting classes.

## The one rule: behaviour must not change

A port is correct only if it behaves exactly like the Objective-C original, quirks included.
Prove it, do not assume it:

1. **Oracle.** Before deleting an Objective-C file, compile it (`git show HEAD:<path>`) into a
   scratch command-line program together with a small `main.m`, run it on a broad set of inputs
   (edge cases, empty/nil, unicode, malformed), and keep the printed results.
2. **Tests.** Turn the oracle's answers into permanent XCTests in `MacDownTests/` (Objective-C
   or Swift). Existing tests must keep passing unchanged, apart from their import lines.
   See `MacDownTests/MPSwiftPortTests.m` for the pattern.
3. Classes that are hard to unit test (views, controllers) need an explicit written checklist of
   behaviours you preserved, and the code must be a line-by-line faithful translation.

## Compatibility rules

- **Keep the Objective-C API.** Other Objective-C files still call your class. Keep every selector
  (`@objc(selector:)`), class name (`@objc(MPFoo) class MPFoo`), property name, nullability and
  protocol conformance. Xib/nib files reference classes by name; bindings use KVC key paths.
- **Name Swift members as Swift would import the Objective-C selector**, e.g.
  `-locationOfFirstNewlineBefore:` -> `locationOfFirstNewline(before:)`, so Swift code written
  against the old Objective-C class keeps compiling once the class is Swift.
- **Swift 6 language mode.** Use `nonisolated(unsafe)` only for genuinely read-only shared objects
  and say why. UI classes are `@MainActor` where Objective-C callers are on the main thread.
- No new dependencies. No behaviour changes, bug fixes or refactors beyond what the language needs;
  note suspected bugs in the manifest notes instead.
- Preserve deprecated-API usage faithfully (e.g. `WebView`). Do not modernize in the same step.
- Comments: keep the useful ones, in the style of the surrounding code. Code and identifiers in English.

## Mechanics

Each port consists of
- the new `.swift` file next to the old file (same folder),
- deletion of the old `.h`/`.m` (`git rm`),
- an entry in your manifest `Tools/swift-ports/<area>.json` (see `Tools/swift_wire.rb` for the format),
- tests.

`Tools/swift_wire.sh` wires everything into the Xcode project and fixes importers: it adds Swift
files and tests to the right targets, removes the deleted Objective-C files from the project,
rewrites `#import "Old.h"` to `#import "MacDown-Swift.h"` in `.m` files and strips them from the
bridging headers. It is idempotent: run it after every change to the manifest.

Swift code that needs an Objective-C header adds an `#import` to **your area's** header in
`MacDown/Code/Bridging/<Area>.h` (never to the shared `MacDown-Bridging-Header.h`).

## Build and test

```
Tools/swift_wire.sh
xcodebuild -workspace MacDown.xcworkspace -scheme MacDown -configuration Release -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
xcodebuild -workspace MacDown.xcworkspace -scheme MacDown -configuration Debug -derivedDataPath build-test CODE_SIGNING_ALLOWED=NO test
```

Work only inside your own git worktree. Do not launch the GUI app, do not `pkill` it, do not push.

## Status

Ported to Swift: the editor views and toolbar, the preference classes, the renderer, `MPDocument` and
`MPMainController`, the utilities, and the command-line tool (`macdown-cli`).

Still Objective-C on purpose:
- `main.m` (a one-line `NSApplicationMain`), `MPGlobals.h` (constants), `hoedown_html_patch.{h,c}` (C glue
  for hoedown), `DOMNode+Text` (a WebKit DOM category; exporting it from Swift breaks the test target,
  which does not link WebKit), `WebView+WebViewPrivateHeaders.h`.
- Slim headers kept for Objective-C callers of Swift `@_cdecl` functions: `MPUtilities.h`,
  `MPAsset.h`, `MPHomebrewSubprocessController.h`. Do not import them into the bridging headers:
  Swift would see the same names twice.
- Dead code that is not in any target and has no tests: `MPRMarkdownRenderer`, `MPRMarkdownParser`,
  `MPLaTeXRenderer`, `MPLaTeXParser`, `MPLaTeXCompiler`, `MPRCodeExecutor`, `MPDocument+FileTypeSupport`.

Lessons from the first parallel port: after merging branches, run `Tools/swift_wire.sh` and expect a round of
API-name mismatches between areas (a Swift port exposes the names the old Objective-C selectors imported as,
but callers written earlier may use another spelling). Also run the full test suite with an isolated
`PRODUCT_BUNDLE_IDENTIFIER`, because the test host shares one defaults domain.
