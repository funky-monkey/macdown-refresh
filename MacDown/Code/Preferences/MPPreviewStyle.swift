//
//  MPPreviewStyle.swift
//  MacDown
//
//  Makes the preview follow the editor theme. When the preview style is set to "Match editor
//  theme", the preview uses the CSS that ships with the editor theme (same name) or, for every
//  other theme, a stylesheet generated from the theme's own colours.
//

import Foundation

/// Value of the `htmlStyleName` preference that means "use the preview style of the editor theme".
let kMPMatchEditorThemeStyleName = "Match editor theme"

private let kMPFallbackPreviewStyleName = "GitHub2"
private let kMPGeneratedStylesFolder = "Generated"

@objc(MPPreviewStyle)
final class MPPreviewStyle: NSObject {

    // MARK: - Resolving

    /// The name `MPStylePathForName` should resolve for the preview, given the user's preview
    /// style preference and the current editor theme.
    @objc(resolvedStyleNameForPreference:editorTheme:)
    static func resolvedStyleName(forPreference preference: String?, editorTheme: String?) -> String? {
        guard preference == kMPMatchEditorThemeStyleName else { return preference }
        return styleName(forEditorTheme: editorTheme)
    }

    /// The preview style for an editor theme: the shipped CSS of the same name if there is one,
    /// otherwise a stylesheet generated (and cached) from the theme file.
    @objc(styleNameForEditorTheme:)
    static func styleName(forEditorTheme theme: String?) -> String {
        guard let theme, !theme.isEmpty else { return kMPFallbackPreviewStyleName }
        let fileManager = FileManager.default

        // A stylesheet with the theme's name (the Sand, Sepia, Teal and Xmas themes ship one).
        let shipped = MPStylePathForName(theme as NSString) as String?
        if let shipped, fileManager.fileExists(atPath: shipped) { return theme }

        // Otherwise generate one from the theme file, and keep it until the theme file changes.
        let themePath = MPThemePathForName(theme as NSString) as String
        guard fileManager.fileExists(atPath: themePath) else { return kMPFallbackPreviewStyleName }

        let generatedName = "\(kMPGeneratedStylesFolder)/\(theme)"
        guard let generatedPath = MPStylePathForName(generatedName as NSString) as String? else {
            return kMPFallbackPreviewStyleName
        }
        if needsGeneration(source: themePath, generated: generatedPath),
           let text = try? String(contentsOfFile: themePath, encoding: .utf8) {
            let css = generatedCSS(forThemeText: text, name: theme)
            let folder = (generatedPath as NSString).deletingLastPathComponent
            try? fileManager.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try? css.write(toFile: generatedPath, atomically: true, encoding: .utf8)
        }
        return fileManager.fileExists(atPath: generatedPath) ? generatedName : kMPFallbackPreviewStyleName
    }

    private static func needsGeneration(source: String, generated: String) -> Bool {
        let fileManager = FileManager.default
        guard let generatedDate = (try? fileManager.attributesOfItem(atPath: generated))?[.modificationDate] as? Date else {
            return true
        }
        guard let sourceDate = (try? fileManager.attributesOfItem(atPath: source))?[.modificationDate] as? Date else {
            return false
        }
        return sourceDate > generatedDate
    }

    // MARK: - Parsing a theme (.style) file

    /// `[element: [property: value]]` from the text of a `.style` file.
    @objc(parseThemeText:)
    static func parse(themeText text: String) -> [String: [String: String]] {
        var result: [String: [String: String]] = [:]
        var current: String?
        for line in text.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                current = nil
            } else if let colon = trimmed.firstIndex(of: ":"), let element = current {
                let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
                let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                result[element, default: [:]][key] = value
            } else if !trimmed.contains(":") {
                current = trimmed
                result[trimmed, default: [:]] = result[trimmed] ?? [:]
            }
        }
        return result
    }

    // MARK: - Generating CSS

    /// A preview stylesheet in the colours of the given theme file text.
    @objc(generatedCSSForThemeText:name:)
    static func generatedCSS(forThemeText text: String, name: String) -> String {
        let theme = parse(themeText: text)
        func value(_ element: String, _ property: String = "foreground") -> RGB? {
            theme[element]?[property].flatMap(RGB.init(hex:))
        }

        let background = value("editor", "background") ?? RGB(r: 1, g: 1, b: 1)
        let dark = background.contrast(with: RGB(r: 1, g: 1, b: 1)) > background.contrast(with: RGB(r: 0, g: 0, b: 0))
        let foreground = (value("editor") ?? (dark ? RGB(r: 0.85, g: 0.85, b: 0.85) : RGB(r: 0.1, g: 0.1, b: 0.1)))
            .readable(on: background, minimum: 7)

        func readableText(_ colour: RGB?, fallback: RGB, minimum: Double = 4.5) -> RGB {
            (colour ?? fallback).readable(on: background, minimum: minimum)
        }
        let defaultLink = dark ? RGB(hex: "58a6ff")! : RGB(hex: "0366d6")!
        let link = readableText(value("LINK"), fallback: defaultLink)
        let heading = readableText(value("H1"), fallback: foreground)
        let strong = readableText(value("STRONG"), fallback: heading)
        let emph = readableText(value("EMPH"), fallback: foreground)
        let accent = readableText(value("LIST_BULLET") ?? value("BLOCKQUOTE"), fallback: link)
        let muted = readableText(value("COMMENT") ?? value("CODE"), fallback: foreground.blended(with: background, 0.45), minimum: 3.5)

        let toward = dark ? RGB(r: 1, g: 1, b: 1) : RGB(r: 0, g: 0, b: 0)
        let border = background.blended(with: toward, dark ? 0.16 : 0.14)
        let panel = background.blended(with: toward, dark ? 0.07 : 0.05)
        let stripe = background.blended(with: toward, dark ? 0.035 : 0.025)
        let mark = background.blended(with: accent, 0.35)

        return styleSheet(name: name, background: background, foreground: foreground, heading: heading,
                          strong: strong, emph: emph, accent: accent, link: link, muted: muted,
                          border: border, panel: panel, stripe: stripe, mark: mark)
    }

    private static func styleSheet(name: String, background: RGB, foreground: RGB, heading: RGB, strong: RGB,
                                   emph: RGB, accent: RGB, link: RGB, muted: RGB, border: RGB, panel: RGB,
                                   stripe: RGB, mark: RGB) -> String {
        return """
        /* \(name) — preview style generated from the editor theme by MacDown Refresh */
        body {
          font-family: -apple-system, 'Helvetica Neue', Helvetica, sans-serif;
          font-size: 15px;
          line-height: 1.65;
          padding: 30px;
          background-color: #\(background.hex);
          color: #\(foreground.hex); }
        body > *:first-child { margin-top: 0 !important; }
        body > *:last-child { margin-bottom: 0 !important; }

        a { color: #\(link.hex); text-decoration: none; }
        a:hover { text-decoration: underline; }
        a.absent { color: #\(accent.hex); }

        h1, h2, h3, h4, h5, h6 {
          margin: 1.4em 0 0.5em;
          padding: 0;
          font-weight: bold;
          line-height: 1.25;
          color: #\(heading.hex);
          word-break: break-word; }
        h1 { font-size: 2em; padding-bottom: 0.3em; border-bottom: 1px solid #\(border.hex); }
        h2 { font-size: 1.6em; padding-bottom: 0.25em; border-bottom: 1px solid #\(border.hex); }
        h3 { font-size: 1.3em; }
        h4 { font-size: 1.1em; }
        h5 { font-size: 1em; }
        h6 { font-size: 1em; color: #\(muted.hex); }

        p, blockquote, ul, ol, dl, table, pre { margin: 0.9em 0; }
        ul, ol { padding-left: 2em; }
        li > p { margin: 0.4em 0; }
        ul li::marker, ol li::marker { color: #\(accent.hex); }

        strong { color: #\(strong.hex); }
        em { color: #\(emph.hex); }
        del { color: #\(muted.hex); }
        mark { background-color: #\(mark.hex); color: #\(foreground.hex); padding: 0 0.2em; }
        hr { border: 0; border-top: 2px solid #\(border.hex); margin: 1.6em 0; }
        img { max-width: 100%; }

        blockquote {
          margin-left: 0;
          padding: 0.2em 1em;
          color: #\(muted.hex);
          background-color: #\(panel.hex);
          border-left: 4px solid #\(accent.hex); }
        blockquote > :first-child { margin-top: 0; }
        blockquote > :last-child { margin-bottom: 0; }

        code, tt {
          font-family: Menlo, Monaco, Consolas, monospace;
          font-size: 0.9em;
          padding: 0.15em 0.4em;
          background-color: #\(panel.hex);
          border: 1px solid #\(border.hex);
          border-radius: 4px; }
        pre {
          padding: 0.9em 1em;
          overflow: auto;
          background-color: #\(panel.hex);
          border: 1px solid #\(border.hex);
          border-radius: 6px; }
        pre code { padding: 0; border: 0; background: none; font-size: 0.9em; }
        kbd {
          font-family: Menlo, Monaco, Consolas, monospace; font-size: 0.85em; padding: 0.1em 0.45em;
          border: 1px solid #\(border.hex); border-bottom-width: 2px; border-radius: 4px;
          background-color: #\(panel.hex); }

        table { border-collapse: collapse; border-spacing: 0; }
        th, td { padding: 0.45em 0.9em; border: 1px solid #\(border.hex); text-align: left; }
        th { color: #\(heading.hex); background-color: #\(panel.hex); font-weight: bold; }
        tr:nth-child(even) td { background-color: #\(stripe.hex); }

        .footnotes { font-size: 0.9em; color: #\(muted.hex); }
        .footnotes hr { margin-top: 2em; }
        input[type=checkbox] { margin-right: 0.4em; }

        """
    }
}

// MARK: - Colour maths

/// An sRGB colour with components in 0...1, and the few operations the generator needs.
private struct RGB {
    var r: Double, g: Double, b: Double

    init(r: Double, g: Double, b: Double) {
        self.r = r; self.g = g; self.b = b
    }

    /// `rrggbb` or `rgb` (with an optional leading `#`).
    init?(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(r: Double((value >> 16) & 0xFF) / 255, g: Double((value >> 8) & 0xFF) / 255,
                  b: Double(value & 0xFF) / 255)
    }

    var hex: String {
        func byte(_ v: Double) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "%02x%02x%02x", byte(r), byte(g), byte(b))
    }

    /// WCAG relative luminance.
    var luminance: Double {
        func channel(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    func contrast(with other: RGB) -> Double {
        let (high, low) = (max(luminance, other.luminance), min(luminance, other.luminance))
        return (high + 0.05) / (low + 0.05)
    }

    func blended(with other: RGB, _ amount: Double) -> RGB {
        RGB(r: r + (other.r - r) * amount, g: g + (other.g - g) * amount, b: b + (other.b - b) * amount)
    }

    /// Moves the lightness away from the background until the contrast reaches `minimum`.
    func readable(on background: RGB, minimum: Double) -> RGB {
        let (h, s, startLightness) = hsl
        var l = startLightness
        let towardLight = background.luminance < 0.4
        var colour = self
        var steps = 0
        while colour.contrast(with: background) < minimum && steps < 100 {
            l += towardLight ? 0.01 : -0.01
            l = min(max(l, 0), 1)
            colour = RGB(h: h, s: s, l: l)
            steps += 1
        }
        return colour
    }

    // HSL conversion
    var hsl: (Double, Double, Double) {
        let maxV = max(r, g, b), minV = min(r, g, b)
        let l = (maxV + minV) / 2
        guard maxV != minV else { return (0, 0, l) }
        let d = maxV - minV
        let s = l > 0.5 ? d / (2 - maxV - minV) : d / (maxV + minV)
        var h: Double
        switch maxV {
        case r: h = (g - b) / d + (g < b ? 6 : 0)
        case g: h = (b - r) / d + 2
        default: h = (r - g) / d + 4
        }
        h /= 6
        return (h, s, l)
    }

    init(h: Double, s: Double, l: Double) {
        guard s != 0 else { self.init(r: l, g: l, b: l); return }
        func channel(_ p: Double, _ q: Double, _ tIn: Double) -> Double {
            var t = tIn
            if t < 0 { t += 1 }
            if t > 1 { t -= 1 }
            if t < 1.0 / 6 { return p + (q - p) * 6 * t }
            if t < 0.5 { return q }
            if t < 2.0 / 3 { return p + (q - p) * (2.0 / 3 - t) * 6 }
            return p
        }
        let q = l < 0.5 ? l * (1 + s) : l + s - l * s
        let p = 2 * l - q
        self.init(r: channel(p, q, h + 1.0 / 3), g: channel(p, q, h), b: channel(p, q, h - 1.0 / 3))
    }
}
