//
//  MPMathJaxListener.swift
//  MacDown
//
//  Swift port of MPMathJaxListener.{h,m}: the object the preview's JavaScript calls back into.
//

import Foundation
import WebKit   // declares the WebScripting methods of NSObject that are overridden below

@objc(MPMathJaxListener)
final class MPMathJaxListener: NSObject {
    // Exposed to WebScript as the key "_callbacks": the Objective-C version exposed its ivar of
    // that name through KVC, which is nil until the first callback is added.
    @objc(_callbacks) private(set) var storedCallbacks: NSMutableDictionary?

    private var callbacks: NSMutableDictionary {
        if let storedCallbacks {
            return storedCallbacks
        }
        let created = NSMutableDictionary()
        storedCallbacks = created
        return created
    }

    @objc(addCallback:forKey:)
    func addCallback(_ block: @escaping @convention(block) () -> Void, forKey key: String) {
        callbacks[key] = block
    }

    @objc(invokeCallbackForKey:)
    func invokeCallback(forKey key: String) {
        if let block = callbacks[key] {
            // Stored as an Objective-C block, as before.
            unsafeBitCast(block as AnyObject, to: (@convention(block) () -> Void).self)()
        }
    }

    // MARK: - WebScripting

    @objc(isSelectorExcludedFromWebScript:)
    override class func isSelectorExcluded(fromWebScript selector: Selector) -> Bool {
        if selector == #selector(MPMathJaxListener.invokeCallback(forKey:)) {
            return false
        }
        return true
    }

    @objc(isKeyExcludedFromWebScript:)
    override class func isKeyExcluded(fromWebScript name: UnsafePointer<CChar>) -> Bool {
        if strncmp(name, "_callbacks", 10) == 0 {
            return false
        }
        return true
    }
}
