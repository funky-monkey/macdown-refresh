//
//  MPRenderer.swift
//  MacDown
//
//  Swift port of MPRenderer.{h,m}: Markdown -> HTML through hoedown, wrapped in the
//  Handlebars page template together with stylesheets and scripts. MPDocument is its
//  data source and delegate (Objective-C), so the protocols keep their selectors.
//

import Foundation

// Warning: If the version of MathJax is ever updated, please check the status
// of https://github.com/mathjax/MathJax/issues/548. If the fix has been merged
// in to MathJax, then the WebResourceLoadDelegate can be removed from MPDocument
// and MathJax.js can be removed from this project.
private let mathJaxCDN =
    "https://cdnjs.cloudflare.com/ajax/libs/mathjax/2.7.3/MathJax.js"
    + "?config=TeX-AMS-MML_HTMLorMML"
private let prismScriptDirectory = "Prism/components"
private let prismThemeDirectory = "Prism/themes"
private let prismPluginDirectory = "Prism/plugins"
// SIZE_MAX as a Swift Int (size_t is imported as Int).
private let rendererNestingLevel = Int(bitPattern: UInt.max)
private let rendererTOCLevel: Int32 = 6  // h1 to h6.

// Renderer flags from hoedown_html_patch.h. Swift cannot use that header's `static`
// variables (not concurrency-safe), so the values are repeated here.
private let htmlUseTaskList: Int32 = 1 << 4
private let htmlBlockcodeLineNumbers: Int32 = 1 << 5

@objc(MPCodeBlockAccessoryType)
enum MPCodeBlockAccessoryType: UInt {
    @objc(MPCodeBlockAccessoryNone) case none = 0
    @objc(MPCodeBlockAccessoryLanguageName) case languageName
    @objc(MPCodeBlockAccessoryCustom) case custom
}

@objc(MPRendererDataSource)
protocol MPRendererDataSource: NSObjectProtocol {
    func rendererLoading() -> Bool
    func rendererMarkdown(_ renderer: MPRenderer) -> String?
    func rendererHTMLTitle(_ renderer: MPRenderer) -> String?
}

@objc(MPRendererDelegate)
protocol MPRendererDelegate: NSObjectProtocol {
    func rendererExtensions(_ renderer: MPRenderer) -> Int32
    func rendererHasSmartyPants(_ renderer: MPRenderer) -> Bool
    func rendererRendersTOC(_ renderer: MPRenderer) -> Bool
    func rendererStyleName(_ renderer: MPRenderer) -> String?
    func rendererDetectsFrontMatter(_ renderer: MPRenderer) -> Bool
    func rendererHasSyntaxHighlighting(_ renderer: MPRenderer) -> Bool
    func rendererHasMermaid(_ renderer: MPRenderer) -> Bool
    func rendererHasGraphviz(_ renderer: MPRenderer) -> Bool
    func rendererHasWavedrom(_ renderer: MPRenderer) -> Bool
    func rendererCodeBlockAccesory(_ renderer: MPRenderer) -> MPCodeBlockAccessoryType
    func rendererHasMathJax(_ renderer: MPRenderer) -> Bool
    func rendererHighlightingThemeName(_ renderer: MPRenderer) -> String?
    func renderer(_ renderer: MPRenderer, didProduceHTMLOutput html: String?)
}

// MARK: - Helpers

private func extensionURL(_ name: String, _ ext: String) -> URL? {
    Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Extensions")
}

private func prismPluginURL(_ name: String, _ ext: String) -> URL? {
    let bundle = Bundle.main
    let dirPath = "\(prismPluginDirectory)/\(name)"
    if let url = bundle.url(forResource: "prism-\(name).min", withExtension: ext, subdirectory: dirPath) {
        return url
    }
    return bundle.url(forResource: "prism-\(name)", withExtension: ext, subdirectory: dirPath)
}

private func prismScriptURLs(forLanguage language: String) -> [URL] {
    var baseURL: URL?
    var extraURL: URL?
    let bundle = Bundle.main

    let language = language.lowercased()
    let baseFileName = "prism-\(language)"
    let extraFileName = "prism-\(language)-extras"

    for ext in ["min.js", "js"] {
        if baseURL == nil {
            baseURL = bundle.url(forResource: baseFileName, withExtension: ext, subdirectory: prismScriptDirectory)
        }
        if extraURL == nil {
            extraURL = bundle.url(forResource: extraFileName, withExtension: ext, subdirectory: prismScriptDirectory)
        }
    }

    var urls: [URL] = []
    if let baseURL { urls.append(baseURL) }
    if let extraURL { urls.append(extraURL) }
    return urls
}

private func nilableStringsEqual(_ s1: String?, _ s2: String?) -> Bool {
    // isEqualToString: semantics (UTF-16 comparison), and two nils are equal.
    guard let s1, let s2 else { return s1 == nil && s2 == nil }
    return (s1 as NSString).isEqual(to: s2)
}

private func htmlTemplate() -> String? {
    // Loaded once, from the preference at the time of the first render.
    MPRendererTemplate.contents
}

private enum MPRendererTemplate {
    static let contents: String? = {
        let url = Bundle.main.url(forResource: MPPreferences.sharedInstance().htmlTemplateName as String?,
                                  withExtension: ".handlebars", subdirectory: "Templates")
        let f = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        assert(!(f ?? "").isEmpty, "Could not read template")
        return f
    }()
}

/// The page: template + title + body + stylesheet and script tags.
private func pageHTML(title: String?, body: String?, styles: [MPAsset], styleOption: MPAssetOption,
                      scripts: [MPAsset], scriptOption: MPAssetOption) -> String? {
    var styleTags: [String] = []
    var scriptTags: [String] = []
    for style in styles {
        if let s = style.html(for: styleOption) { styleTags.append(s) }
    }
    for script in scripts {
        if let s = script.html(for: scriptOption) { scriptTags.append(s) }
    }

    guard let template = htmlTemplate() else { return nil }

    var titleTag = ""
    if let title, !title.isEmpty { titleTag = "<title>\(title)</title>" }

    let context: [String: Any] = [
        "title": title ?? "",
        "titleTag": titleTag,
        "styleTags": styleTags,
        "body": body ?? "",
        "scriptTags": scriptTags,
    ]
    return try? HBHandlebars.renderTemplateString(template, withContext: context)
}

private let tocPlaceholder = try! NSRegularExpression(
    pattern: "<p.*?>\\s*\\[TOC\\]\\s*</p>", options: .caseInsensitive)

private func htmlFromMarkdown(
    _ text: String, flags: Int32, smartypants: Bool, frontMatter: String?,
    htmlRenderer: UnsafeMutablePointer<hoedown_renderer>,
    tocRenderer: UnsafeMutablePointer<hoedown_renderer>?
) -> String {
    let input = Array(text.utf8)
    let extensions = hoedown_extensions(rawValue: UInt32(bitPattern: flags))
    let document = hoedown_document_new(htmlRenderer, extensions, rendererNestingLevel)
    var ob = hoedown_buffer_new(64)!
    input.withUnsafeBufferPointer { hoedown_document_render(document, ob, $0.baseAddress, $0.count) }
    if smartypants {
        let ib = ob
        ob = hoedown_buffer_new(64)
        hoedown_html_smartypants(ob, ib.pointee.data, ib.pointee.size)
        hoedown_buffer_free(ib)
    }
    var result = String(cString: hoedown_buffer_cstr(ob))
    hoedown_document_free(document)
    hoedown_buffer_free(ob)

    if let tocRenderer {
        let document = hoedown_document_new(tocRenderer, extensions, rendererNestingLevel)
        let ob = hoedown_buffer_new(64)!
        input.withUnsafeBufferPointer { hoedown_document_render(document, ob, $0.baseAddress, $0.count) }
        let toc = String(cString: hoedown_buffer_cstr(ob))
        result = tocPlaceholder.stringByReplacingMatches(
            in: result, options: [], range: NSRange(location: 0, length: (result as NSString).length),
            withTemplate: toc)
        hoedown_document_free(document)
        hoedown_buffer_free(ob)
    }
    if let frontMatter { result = "\(frontMatter)\n\(result)" }
    return result
}

// MARK: - Prism languages

/// Prism language tables, read once: the alias map and each language's "require" entries.
private enum MPPrismLanguages {
    // Read-only after initialisation (never mutated), so safe to share across threads.
    nonisolated(unsafe) static let tables: (aliases: [String: Any], languages: [String: Any]) = {
        let bundle = Bundle.main
        var aliases: [String: Any] = [:]
        if let url = bundle.url(forResource: "syntax_highlighting", withExtension: "json"),
           let info = try? JSONSerialization.jsonObject(withFileAt: url) as? [String: Any],
           let map = info["aliases"] as? [String: Any] {
            aliases = map
        }
        var languages: [String: Any] = [:]
        if let url = bundle.url(forResource: "components", withExtension: "js", subdirectory: "Prism"),
           let code = try? String(contentsOf: url, encoding: .utf8),
           let comp = MPGetObjectFromJavaScript(code as NSString?, "components") as? [String: Any],
           let map = comp["languages"] as? [String: Any] {
            languages = map
        }
        return (aliases, languages)
    }()

    /// Moves `lang` to the front of `languages`, then does the same for what it requires.
    static func add(_ lang: String, to languages: inout [String]) {
        // Move language to root of dependencies.
        if let index = languages.firstIndex(of: lang) { languages.remove(at: index) }
        languages.insert(lang, at: 0)

        // Add dependencies of this language.
        let require = (tables.languages[lang] as? [String: Any])?["require"]
        if let name = require as? String {
            add(name, to: &languages)
        } else if let names = require as? [Any] {
            for name in names {
                if let name = name as? String { add(name, to: &languages) }
            }
        } else if let require {
            NSLog("Unknown Prism langauge requirement %@ dropped for unknown format", "\(require)")
        }
    }
}

// MARK: - MPRenderer

@objc(MPRenderer)
final class MPRenderer: NSObject, @unchecked Sendable {
    // Like the Objective-C original, parsing runs on a background queue while the
    // main thread renders. The mutable state is guarded by `lock` (the Objective-C
    // properties were atomic); everything else is immutable.
    private struct State {
        var rendererFlags: Int32 = 0
        var currentHtml = ""
        var currentLanguages: [String] = []
        var extensions: Int32 = 0
        var smartypants = false
        var toc = false
        var styleName: String?
        var frontMatter = false
        var syntaxHighlighting = false
        var mermaid = false
        var graphviz = false
        var wavedrom = false
        var codeBlockAccesory = MPCodeBlockAccessoryType.none
        var highlightingThemeName: String?
    }

    private let lock = NSLock()
    private var state = State()
    private let parseQueue = OperationQueue()

    @objc weak var dataSource: MPRendererDataSource?
    @objc weak var delegate: MPRendererDelegate?

    @objc override init() {
        super.init()
        parseQueue.maxConcurrentOperationCount = 1  // Serial queue
    }

    private func withState<T>(_ body: (inout State) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&state)
    }

    @objc var rendererFlags: Int32 {
        get { withState { $0.rendererFlags } }
        set { withState { $0.rendererFlags = newValue } }
    }

    @objc var currentHtml: String { withState { $0.currentHtml } }

    // MARK: Assets

    private var baseStylesheets: [MPAsset] {
        guard let path = MPStylePathForName(delegate?.rendererStyleName(self) as NSString?) else { return [] }
        return [MPStyleSheet.css(with: URL(fileURLWithPath: path as String))]
    }

    private var codeBlockAccessory: MPCodeBlockAccessoryType {
        delegate?.rendererCodeBlockAccesory(self) ?? .none
    }

    private var prismStylesheets: [MPAsset] {
        let name = delegate?.rendererHighlightingThemeName(self)
        var stylesheets: [MPAsset] = [MPStyleSheet.css(with: MPHighlightingThemeURLForName(name as NSString?) as URL?)]

        if rendererFlags & htmlBlockcodeLineNumbers != 0 {
            stylesheets.append(MPStyleSheet.css(with: prismPluginURL("line-numbers", "css")))
        }
        if codeBlockAccessory == .languageName {
            stylesheets.append(MPStyleSheet.css(with: prismPluginURL("show-language", "css")))
        }
        return stylesheets
    }

    private var prismScripts: [MPAsset] {
        let url = Bundle.main.url(forResource: "prism-core.min", withExtension: "js",
                                  subdirectory: prismScriptDirectory)
        var scripts: [MPAsset] = [MPScript.javaScript(with: url)]
        for language in withState({ $0.currentLanguages }) {
            for url in prismScriptURLs(forLanguage: language) {
                scripts.append(MPScript.javaScript(with: url))
            }
        }

        if rendererFlags & htmlBlockcodeLineNumbers != 0 {
            scripts.append(MPScript.javaScript(with: prismPluginURL("line-numbers", "js")))
        }
        if codeBlockAccessory == .languageName {
            scripts.append(MPScript.javaScript(with: prismPluginURL("show-language", "js")))
        }
        return scripts
    }

    private var mathjaxScripts: [MPAsset] {
        let url = URL(string: mathJaxCDN)
        let config = MPEmbeddedScript(
            url: Bundle.main.url(forResource: "init", withExtension: "js", subdirectory: "MathJax"),
            andType: kMPMathJaxConfigType)
        return [config, MPScript.javaScript(with: url)]
    }

    private var mermaidScripts: [MPAsset] {
        // TODO
        [MPScript.javaScript(with: extensionURL("mermaid.min", "js")),
         MPScript.javaScript(with: extensionURL("mermaid.init", "js"))]
    }

    private var wavedromScripts: [MPAsset] {
        [MPScript.javaScript(with: extensionURL("wavedrom_default_skin", "js")),
         MPScript.javaScript(with: extensionURL("wavedrom", "js")),
         MPScript.javaScript(with: extensionURL("wavedrom.init", "js"))]
    }

    private var graphvizScripts: [MPAsset] {
        // TODO
        [MPScript.javaScript(with: extensionURL("viz", "js")),
         MPScript.javaScript(with: extensionURL("viz.init", "js"))]
    }

    private var stylesheets: [MPAsset] {
        let delegate = self.delegate

        var stylesheets = baseStylesheets
        if delegate?.rendererHasSyntaxHighlighting(self) ?? false {
            stylesheets += prismStylesheets
        }

        if (delegate?.rendererCodeBlockAccesory(self) ?? .none) == .custom {
            stylesheets.append(MPStyleSheet.css(with: extensionURL("show-information", "css")))
        }
        return stylesheets
    }

    private var scripts: [MPAsset] {
        let d = self.delegate
        var scripts: [MPAsset] = []
        if rendererFlags & htmlUseTaskList != 0 {
            scripts.append(MPScript.javaScript(with: extensionURL("tasklist", "js")))
        }
        if d?.rendererHasSyntaxHighlighting(self) ?? false {
            scripts += prismScripts
            // mermaid
            if d?.rendererHasMermaid(self) ?? false { scripts += mermaidScripts }
            // graphviz
            if d?.rendererHasGraphviz(self) ?? false { scripts += graphvizScripts }
            // wavedrom
            if d?.rendererHasWavedrom(self) ?? false { scripts += wavedromScripts }
        }
        if d?.rendererHasMathJax(self) ?? false { scripts += mathjaxScripts }
        return scripts
    }

    // MARK: Public

    private func parseAndRender(withMaxDelay maxDelay: TimeInterval) {
        parseQueue.cancelAllOperations()
        parseQueue.addOperation { [self] in
            // Fetch the markdown (from the main thread)
            let markdown = DispatchQueue.main.sync { self.dataSource?.rendererMarkdown(self) }

            // Parse in backgound
            parseMarkdown(markdown)

            // Wait untils is renderer has finished loading OR until the maxDelay has passed
            // This should result in overall faster update times
            let start = Date()
            var rendererIsLoading = true
            while rendererIsLoading || start.timeIntervalSinceNow >= maxDelay {
                rendererIsLoading = DispatchQueue.main.sync { self.dataSource?.rendererLoading() ?? false }
            }

            // Render on main thread
            DispatchQueue.main.async { self.render() }
        }
    }

    @objc func parseAndRenderNow() {
        parseAndRender(withMaxDelay: 0)
    }

    @objc func parseAndRenderLater() {
        parseAndRender(withMaxDelay: 0.5)
    }

    @objc func parseIfPreferencesChanged() {
        let delegate = self.delegate
        let s = withState { $0 }
        if (delegate?.rendererExtensions(self) ?? 0) != s.extensions
            || (delegate?.rendererHasSmartyPants(self) ?? false) != s.smartypants
            || (delegate?.rendererRendersTOC(self) ?? false) != s.toc
            || (delegate?.rendererDetectsFrontMatter(self) ?? false) != s.frontMatter {
            parseMarkdown(dataSource?.rendererMarkdown(self))
        }
    }

    private func parseMarkdown(_ markdown: String?) {
        withState { $0.currentLanguages.removeAll() }

        let delegate = self.delegate
        let extensions = delegate?.rendererExtensions(self) ?? 0
        let smartypants = delegate?.rendererHasSmartyPants(self) ?? false
        let hasFrontMatter = delegate?.rendererDetectsFrontMatter(self) ?? false
        let hasTOC = delegate?.rendererRendersTOC(self) ?? false

        var markdown = (markdown ?? "") as NSString
        var frontMatter: Any?
        if hasFrontMatter {
            var offset: UInt = 0
            frontMatter = markdown.frontMatter(&offset)
            markdown = markdown.substring(from: Int(offset)) as NSString
        }
        let htmlRenderer = createHTMLRenderer()
        var tocRenderer: UnsafeMutablePointer<hoedown_renderer>?
        if hasTOC { tocRenderer = Self.createHTMLTOCRenderer() }
        let html = htmlFromMarkdown(
            markdown as String, flags: extensions, smartypants: smartypants,
            frontMatter: (frontMatter as AnyObject?).flatMap { ($0 as? NSObject)?.htmlTable() },
            htmlRenderer: htmlRenderer, tocRenderer: tocRenderer)
        if let tocRenderer { hoedown_html_renderer_free(tocRenderer) }
        Self.freeHTMLRenderer(htmlRenderer)

        withState {
            $0.currentHtml = html
            $0.extensions = extensions
            $0.smartypants = smartypants
            $0.toc = hasTOC
            $0.frontMatter = hasFrontMatter
        }
    }

    @objc func renderIfPreferencesChanged() {
        let d = self.delegate
        let s = withState { $0 }
        let changed: Bool
        if (d?.rendererHasSyntaxHighlighting(self) ?? false) != s.syntaxHighlighting {
            changed = true
        } else if (d?.rendererHasMermaid(self) ?? false) != s.mermaid {
            changed = true
        } else if (d?.rendererHasGraphviz(self) ?? false) != s.graphviz {
            changed = true
        } else if (d?.rendererHasWavedrom(self) ?? false) != s.wavedrom {
            changed = true
        } else if !nilableStringsEqual(d?.rendererHighlightingThemeName(self), s.highlightingThemeName) {
            changed = true
        } else if !nilableStringsEqual(d?.rendererStyleName(self), s.styleName) {
            changed = true
        } else if (d?.rendererCodeBlockAccesory(self) ?? .none) != s.codeBlockAccesory {
            changed = true
        } else {
            changed = false
        }

        if changed { render() }
    }

    @objc func render() {
        let delegate = self.delegate

        let title = dataSource?.rendererHTMLTitle(self)
        let html = pageHTML(title: title, body: currentHtml, styles: stylesheets, styleOption: .fullLink,
                            scripts: scripts, scriptOption: .fullLink)
        delegate?.renderer(self, didProduceHTMLOutput: html)

        let styleName = delegate?.rendererStyleName(self)
        let syntaxHighlighting = delegate?.rendererHasSyntaxHighlighting(self) ?? false
        let mermaid = delegate?.rendererHasMermaid(self) ?? false
        let graphviz = delegate?.rendererHasGraphviz(self) ?? false
        let wavedrom = delegate?.rendererHasWavedrom(self) ?? false
        let themeName = delegate?.rendererHighlightingThemeName(self)
        let accessory = delegate?.rendererCodeBlockAccesory(self) ?? .none
        withState {
            $0.styleName = styleName
            $0.syntaxHighlighting = syntaxHighlighting
            $0.mermaid = mermaid
            $0.graphviz = graphviz
            $0.wavedrom = wavedrom
            $0.highlightingThemeName = themeName
            $0.codeBlockAccesory = accessory
        }
    }

    @objc(HTMLForExportWithStyles:highlighting:)
    func htmlForExport(withStyles: Bool, highlighting: Bool) -> String? {
        var stylesOption = MPAssetOption.none
        var scriptsOption = MPAssetOption.none
        var styles: [MPAsset] = []
        var scripts: [MPAsset] = []

        if withStyles {
            stylesOption = .embedded
            styles += baseStylesheets
        }
        if highlighting {
            stylesOption = .embedded
            scriptsOption = .embedded
            styles += prismStylesheets
            scripts += prismScripts
            if delegate?.rendererHasMermaid(self) ?? false { scripts += mermaidScripts }
            if delegate?.rendererHasGraphviz(self) ?? false { scripts += graphvizScripts }
            if delegate?.rendererHasWavedrom(self) ?? false { scripts += wavedromScripts }
        }
        if delegate?.rendererHasMathJax(self) ?? false {
            scriptsOption = .embedded
            scripts += mathjaxScripts
        }

        let title = dataSource?.rendererHTMLTitle(self) ?? ""
        return pageHTML(title: title, body: currentHtml, styles: styles, styleOption: stylesOption,
                        scripts: scripts, scriptOption: scriptsOption)
    }

    // MARK: hoedown renderers

    /// Called by hoedown (through the patched blockcode renderer) for each fenced code
    /// block's language. Returns the buffer of the "real" name when the language is an
    /// alias, and records the language and what it requires for the Prism scripts.
    private static let languageAddition: @convention(c) (
        UnsafePointer<hoedown_buffer>?, UnsafeMutableRawPointer?
    ) -> UnsafeMutablePointer<hoedown_buffer>? = { language, owner in
        guard let language, let owner else { return nil }
        let renderer = Unmanaged<MPRenderer>.fromOpaque(owner).takeUnretainedValue()
        let bytes = UnsafeBufferPointer(start: language.pointee.data, count: language.pointee.size)
        guard var lang = String(bytes: bytes, encoding: .utf8) else { return nil }

        // Try to identify alias and point it to the "real" language name.
        var mapped: UnsafeMutablePointer<hoedown_buffer>?
        if let real = MPPrismLanguages.tables.aliases[lang] as? String {
            lang = real
            let data = Array(lang.utf8)
            mapped = hoedown_buffer_new(64)
            hoedown_buffer_put(mapped, data, data.count)
        }

        // Walk dependencies to include all required scripts.
        renderer.withState { MPPrismLanguages.add(lang, to: &$0.currentLanguages) }

        return mapped
    }

    private func createHTMLRenderer() -> UnsafeMutablePointer<hoedown_renderer> {
        let flags = rendererFlags
        let htmlRenderer = hoedown_html_renderer_new(
            hoedown_html_flags(rawValue: UInt32(bitPattern: flags)), rendererTOCLevel)!
        htmlRenderer.pointee.blockcode = hoedown_patch_render_blockcode
        htmlRenderer.pointee.listitem = hoedown_patch_render_listitem

        let extra = hoedown_malloc(MemoryLayout<hoedown_html_renderer_state_extra>.size)!
            .bindMemory(to: hoedown_html_renderer_state_extra.self, capacity: 1)
        extra.pointee.language_addition = Self.languageAddition
        extra.pointee.owner = Unmanaged.passUnretained(self).toOpaque()

        let state = htmlRenderer.pointee.opaque.assumingMemoryBound(to: hoedown_html_renderer_state.self)
        state.pointee.opaque = UnsafeMutableRawPointer(extra)
        return htmlRenderer
    }

    private static func createHTMLTOCRenderer() -> UnsafeMutablePointer<hoedown_renderer> {
        let tocRenderer = hoedown_html_toc_renderer_new(rendererTOCLevel)!
        tocRenderer.pointee.header = hoedown_patch_render_toc_header
        return tocRenderer
    }

    private static func freeHTMLRenderer(_ htmlRenderer: UnsafeMutablePointer<hoedown_renderer>) {
        let state = htmlRenderer.pointee.opaque.assumingMemoryBound(to: hoedown_html_renderer_state.self)
        if let extra = state.pointee.opaque { free(extra) }
        hoedown_html_renderer_free(htmlRenderer)
    }
}
