//
//  MPFileType.swift
//  MacDown
//
//  Swift port of MPFileType.{h,m}. Exposed to Objective-C unchanged
//  (MPFileType, MPFileTypeMarkdown, ..., MPFileTypeHelper).
//

import Foundation

@objc enum MPFileType: UInt {
    @objc(MPFileTypeMarkdown) case markdown
    @objc(MPFileTypeRMarkdown) case rMarkdown
    @objc(MPFileTypeLaTeX) case laTeX
    @objc(MPFileTypeUnknown) case unknown
}

@objc(MPFileTypeHelper)
final class MPFileTypeHelper: NSObject {
    @objc(fileTypeForExtension:)
    class func fileType(forExtension ext: String?) -> MPFileType {
        guard let ext else { return .unknown }

        switch ext.lowercased() {
        case "md", "markdown":
            return .markdown
        case "rmd":     // The original also compared against "Rmd", which can never match a lowercased string.
            return .rMarkdown
        case "tex", "latex":
            return .laTeX
        default:
            return .unknown
        }
    }

    @objc(fileTypeForUTI:)
    class func fileType(forUTI uti: String?) -> MPFileType {
        guard let uti else { return .unknown }

        switch uti {
        case "net.daringfireball.markdown":
            return .markdown
        case "com.macdown.rmarkdown":
            return .rMarkdown
        case "com.macdown.latex":
            return .laTeX
        case "public.plain-text":
            return .markdown
        default:
            return .unknown
        }
    }

    @objc(extensionForFileType:)
    class func `extension`(for fileType: MPFileType) -> String {
        switch fileType {
        case .markdown: return "md"
        case .rMarkdown: return "rmd"
        case .laTeX: return "tex"
        default: return "txt"
        }
    }

    @objc(typeNameForFileType:)
    class func typeName(for fileType: MPFileType) -> String {
        switch fileType {
        case .markdown: return "Markdown"
        case .rMarkdown: return "RMarkdown"
        case .laTeX: return "LaTeX"
        default: return "Text"
        }
    }

    @objc(supportsPreviewForFileType:)
    class func supportsPreview(for fileType: MPFileType) -> Bool {
        return fileType == .markdown || fileType == .rMarkdown || fileType == .laTeX
    }
}
