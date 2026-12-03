//
//  NSObject+HTMLTabularize.swift
//  MacDown
//
//  Swift port of NSObject+HTMLTabularize.{h,m}. Renders objects (e.g. YAML front matter)
//  as nested HTML tables. Exposed to Objective-C as `-HTMLTable`.
//

import Foundation

extension NSObject {
    /// HTML for this object: containers become tables, anything else its escaped description.
    ///
    /// One method that checks the type, in the same precedence the Objective-C category
    /// overrides had: NSNull, ordered dictionary, dictionary, array, then everything else.
    @objc(HTMLTable)
    func htmlTable() -> String? {
        switch self {
        case is NSNull:
            return ""
        case let ordered as M13OrderedDictionary<NSString, AnyObject>:
            return HTMLTables.keyedTable(keys: ordered.allKeys as NSArray, objects: ordered.allObjects as NSArray)
        case let dictionary as NSDictionary:
            let keys = dictionary.allKeys as NSArray
            let objects = NSMutableArray(capacity: keys.count)
            for key in dictionary.allKeys { objects.add(dictionary[key] as Any) }
            return HTMLTables.keyedTable(keys: keys, objects: objects)
        case let array as NSArray:
            return HTMLTables.render(HTMLTables.arrayTemplate, context: ["objects": array])
        default:
            return HTMLTables.escape(description)
        }
    }

    /// Property names Handlebars may read on any object.
    @objc class func validKeysForHandlebars() -> [String] {
        ["HTMLTable"]
    }
}

private enum HTMLTables {
    static let arrayTemplate =
        "<table><tbody><tr>"
        + "{{#each objects}}<td>{{{HTMLTable this}}}</td>{{/each}}"
        + "</tr></tbody></table>"

    static let keyedTemplate =
        "<table><thead><tr>"
        + "{{#each keys}}<th>{{{HTMLTable this}}}</th>{{/each}}"
        + "</tr></thead><tbody><tr>"
        + "{{#each objects}}<td>{{{HTMLTable this}}}</td>{{/each}}"
        + "</tr></tbody></table>"

    // Handlebars objects are created once and only read afterwards.
    nonisolated(unsafe) private static let escapeFunction: HBEscapingFunction = HBEscapingFunctions.htmlEscapingFunction()

    /// The `HTMLTable` helper: renders its first argument (every cell, recursively).
    nonisolated(unsafe) private static let helpers: [String: Any] = {
        let block: @convention(block) (HBHelperCallingInfo?) -> String? = { info in
            (info?.positionalParameters.first as? NSObject)?.htmlTable()
        }
        return ["HTMLTable": unsafeBitCast(block, to: AnyObject.self)]
    }()

    static func escape(_ string: String) -> String {
        escapeFunction(string) ?? ""
    }

    static func keyedTable(keys: NSArray, objects: NSArray) -> String? {
        render(keyedTemplate, context: ["keys": keys, "objects": objects])
    }

    static func render(_ template: String, context: [String: Any]) -> String? {
        try? HBHandlebars.renderTemplateString(template, withContext: context, withHelperBlocks: helpers)
    }
}
