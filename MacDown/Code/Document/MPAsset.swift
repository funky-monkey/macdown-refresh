//
//  MPAsset.swift
//  MacDown
//
//  Swift port of MPAsset.{h,m}: CSS and JavaScript assets rendered as HTML tags. The extern
//  constants live in MPAsset.h (kept), which also imports MacDown-Swift.h.
//

import Foundation

@objc enum MPAssetOption: Int {
    @objc(MPAssetNone) case none
    @objc(MPAssetEmbedded) case embedded
    @objc(MPAssetFullLink) case fullLink
}

let kMPPlainType = "text/plain"
let kMPCSSType = "text/css"
let kMPJavaScriptType = "text/javascript"
let kMPMathJaxConfigType = "text/x-mathjax-config"

@objc(MPAsset)
class MPAsset: NSObject {
    var url: URL?
    private var _typeName: String?

    @objc fileprivate var typeName: String {
        return _typeName ?? defaultTypeName
    }

    @objc fileprivate var defaultTypeName: String {
        return kMPPlainType
    }

    @objc(assetWithURL:andType:)
    class func asset(with url: URL?, andType typeName: String?) -> Self {
        return self.init(url: url, andType: typeName)
    }

    @objc(initWithURL:andType:)
    required init(url: URL?, andType typeName: String?) {
        super.init()
        self.url = url
        _typeName = typeName
    }

    override convenience init() {
        self.init(url: nil, andType: nil)
    }

    @objc(templateForOption:)
    fileprivate func template(for option: MPAssetOption) -> String? {
        let reason = "Method templateForOption: requires overriding"
        NSException(name: .internalInconsistencyException, reason: reason, userInfo: nil).raise()
        return nil
    }

    @objc(htmlForOption:)
    func html(for option: MPAssetOption) -> String? {
        var context: [String: Any] = ["typeName": typeName]
        switch option {
        case .none:
            break
        case .embedded:
            if let url, url.isFileURL {
                // NSString semantics: a trailing "\r\n" is not a "\n" suffix for Swift's String.
                var content = MPReadFileOfPath(url.path as NSString)
                if content.hasSuffix("\n") {
                    content = content.substring(to: content.length - 1) as NSString
                }
                context["content"] = content as String
                break
            }
            // Non-file URLs fallthrough to be treated as full links.
            context["url"] = url?.absoluteString
        case .fullLink:
            context["url"] = url?.absoluteString
        }

        guard let template = template(for: option), !context.isEmpty else { return nil }

        return try? HBHandlebars.renderTemplateString(template, withContext: context)
    }
}


@objc(MPStyleSheet)
class MPStyleSheet: MPAsset {
    override fileprivate var defaultTypeName: String {
        return kMPCSSType
    }

    @objc(CSSWithURL:)
    class func css(with url: URL?) -> Self {
        return asset(with: url, andType: kMPCSSType)
    }

    override fileprivate func template(for option: MPAssetOption) -> String? {
        var template: String? = nil
        switch option {
        case .none:
            break
        case .embedded:
            if let url, url.isFileURL {
                template = "<style type=\"{{ typeName }}\">\n{{{ content }}}\n</style>"
                break
            }
            // Non-file URLs fallthrough to be treated as full links.
            template = "<link rel=\"stylesheet\" type=\"{{ typeName }}\" href=\"{{ url }}\">"
        case .fullLink:
            template = "<link rel=\"stylesheet\" type=\"{{ typeName }}\" href=\"{{ url }}\">"
        }
        return template
    }
}


@objc(MPScript)
class MPScript: MPAsset {
    override fileprivate var defaultTypeName: String {
        return kMPJavaScriptType
    }

    @objc(javaScriptWithURL:)
    class func javaScript(with url: URL?) -> Self {
        return asset(with: url, andType: kMPJavaScriptType)
    }

    override fileprivate func template(for option: MPAssetOption) -> String? {
        var template: String? = nil
        switch option {
        case .none:
            break
        case .embedded:
            if let url, url.isFileURL {
                template = "<script type=\"{{ typeName }}\">\n{{{ content }}}\n</script>"
                break
            }
            // Non-file URLs fall-through to be treated as full links.
            template = "<script type=\"{{ typeName }}\" src=\"{{ url }}\"></script>"
        case .fullLink:
            template = "<script type=\"{{ typeName }}\" src=\"{{ url }}\"></script>"
        }
        return template
    }
}


@objc(MPEmbeddedScript)
class MPEmbeddedScript: MPScript {
    override func html(for option: MPAssetOption) -> String? {
        var option = option
        if option == .fullLink {
            option = .embedded
        }
        return super.html(for: option)
    }
}
