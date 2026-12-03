//
//  MPPlugIn.swift
//  MacDown
//
//  Swift port of MPPlugIn.{h,m}. Wraps the principal class of a plug-in bundle and forwards
//  to its optional `name`, `plugInDidInitialize` and `run:` methods dynamically.
//

import Foundation

@objc(MPPlugIn)
final class MPPlugIn: NSObject, @unchecked Sendable {
    @objc private(set) var name: String?

    private var content: NSObject?

    @objc(initWithBundle:)
    init?(bundle: Bundle?) {
        super.init()

        guard let bundle else { return nil }    // [nil loadAndReturnError:] was NO in Objective-C.
        if !bundle.isLoaded {
            do {
                try bundle.loadAndReturnError()
            } catch {
                return nil
            }
        }
        guard let plugInClass = bundle.principalClass as? NSObject.Type else { return nil }
        content = plugInClass.init()

        if let content, content.responds(to: NSSelectorFromString("name")) {
            name = content.value(forKey: "name") as? String
        }
        if name == nil {
            name = ((bundle.bundleURL.lastPathComponent) as NSString).deletingPathExtension
        }
    }

    @objc
    func plugInDidInitialize() {
        let selector = NSSelectorFromString("plugInDidInitialize")
        if let content, content.responds(to: selector) {
            content.perform(selector)
        }
    }

    @objc(run:)
    func run(_ sender: Any?) -> Bool {
        let selector = NSSelectorFromString("run:")
        if let content, content.responds(to: selector) {
            // The plug-in's `run:` returns a BOOL, which `perform` cannot hand back.
            typealias RunFunction = @convention(c) (AnyObject, Selector, Any?) -> Bool
            let implementation = content.method(for: selector)
            return unsafeBitCast(implementation, to: RunFunction.self)(content, selector, sender)
        }
        return false
    }
}
