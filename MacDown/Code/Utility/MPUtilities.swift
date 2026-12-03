//
//  MPUtilities.swift
//  MacDown
//
//  Swift port of MPUtilities.{h,m}. The functions are exported to Objective-C under their
//  original C names with @_cdecl; MPUtilities.h (kept) holds their prototypes and constants.
//  Swift code in the app calls them directly by these names.
//

import Foundation
import JavaScriptCore

let kMPStylesDirectoryName = "Styles"
let kMPStyleFileExtension = "css"
let kMPThemesDirectoryName = "Themes"
let kMPThemeFileExtension = "style"
let kMPPlugInsDirectoryName = "PlugIns"
let kMPPlugInFileExtension = "plugin"

private let dataRootDirectory: String = {
    let paths = NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true)
    precondition(paths.count > 0, "Cannot find directory for NSApplicationSupportDirectory.")
    let infoDictionary = Bundle.main.infoDictionary
    return NSString.path(withComponents: [paths[0], infoDictionary?["CFBundleName"] as? String ?? ""])
}()

@_cdecl("MPDataDirectory")
func MPDataDirectory(_ relativePath: NSString?) -> NSString {
    guard let relativePath else { return dataRootDirectory as NSString }
    return NSString.path(withComponents: [dataRootDirectory, relativePath as String]) as NSString
}

@_cdecl("MPPathToDataFile")
func MPPathToDataFile(_ name: NSString, _ dirPath: NSString?) -> NSString {
    return NSString.path(withComponents: [MPDataDirectory(dirPath) as String, name as String]) as NSString
}

@_cdecl("MPListEntriesForDirectory")
func MPListEntriesForDirectory(
    _ dirName: NSString?, _ processor: (@convention(block) (NSString) -> NSString?)?
) -> NSArray {
    let dirPath = MPDataDirectory(dirName) as String

    guard let fileNames = try? FileManager.default.contentsOfDirectory(atPath: dirPath),
          !fileNames.isEmpty else { return [] }

    let items = NSMutableArray()
    for fileName in fileNames {
        var item: NSString? = NSString.path(withComponents: [dirPath, fileName]) as NSString
        if let processor, let path = item {
            item = processor(path)
        }
        if let item {
            items.add(item)
        }
    }
    return items.copy() as! NSArray
}

// Block factory for MPListEntriesForDirectory
@_cdecl("MPFileNameHasExtensionProcessor")
func MPFileNameHasExtensionProcessor(_ ext: NSString?) -> @convention(block) (NSString) -> NSString? {
    return { absPath in
        let name = absPath.lastPathComponent as NSString
        var processed: NSString? = nil
        if let ext, name.hasExtension(ext as String) && FileManager.default.fileExists(atPath: absPath as String) {
            processed = name.deletingPathExtension as NSString
        }
        return processed
    }
}

// Read-only character sets, created once; NSCharacterSet is immutable here.
nonisolated(unsafe) private let whitespaces = CharacterSet.whitespaces as NSCharacterSet
nonisolated(unsafe) private let newlines = CharacterSet.newlines as NSCharacterSet

@_cdecl("MPCharacterIsWhitespace")
func MPCharacterIsWhitespace(_ character: UInt16) -> Bool {
    return whitespaces.characterIsMember(character)
}

@_cdecl("MPCharacterIsNewline")
func MPCharacterIsNewline(_ character: UInt16) -> Bool {
    return newlines.characterIsMember(character)
}

@_cdecl("MPStringIsNewline")
func MPStringIsNewline(_ str: NSString) -> Bool {
    if str.length != 1 {
        return false
    }
    return MPCharacterIsNewline(str.character(at: 0))
}

@_cdecl("MPStylePathForName")
func MPStylePathForName(_ name: NSString?) -> NSString? {
    guard var name else { return nil }
    if !name.hasExtension(kMPStyleFileExtension) {
        name = name.appendingPathExtension(kMPStyleFileExtension)! as NSString
    }
    return MPPathToDataFile(name, kMPStylesDirectoryName as NSString)
}

@_cdecl("MPThemePathForName")
func MPThemePathForName(_ name: NSString) -> NSString {
    var name = name
    if !name.hasExtension(kMPThemeFileExtension) {
        name = name.appendingPathExtension(kMPThemeFileExtension)! as NSString
    }
    return MPPathToDataFile(name, kMPThemesDirectoryName as NSString)
}

@_cdecl("MPHighlightingThemeURLForName")
func MPHighlightingThemeURLForName(_ name: NSString?) -> NSURL? {
    var name = "prism-\(name?.lowercased ?? "(null)")" as NSString
    if name.hasExtension("css") {
        name = name.deletingPathExtension as NSString
    }

    let bundle = Bundle.main
    var url = bundle.url(forResource: name as String, withExtension: "css", subdirectory: "Prism/themes")

    // Safty net: file not found, use default.
    if url == nil {
        url = bundle.url(forResource: "prism", withExtension: "css", subdirectory: "Prism/themes")
    }
    return url as NSURL?
}

@_cdecl("MPReadFileOfPath")
func MPReadFileOfPath(_ path: NSString) -> NSString {
    guard let s = try? NSString(contentsOfFile: path as String, encoding: String.Encoding.utf8.rawValue) else {
        return ""
    }
    return s
}

@_cdecl("MPGetDataMap")
func MPGetDataMap(_ name: NSString) -> NSDictionary? {
    let bundle = Bundle.main
    guard let filePath = bundle.path(forResource: name as String, ofType: "map", inDirectory: "Data"),
          let data = NSData(contentsOfFile: filePath) else { return nil }

    let classes: [AnyClass] = [
        NSDictionary.self, NSMutableDictionary.self,
        NSString.self, NSMutableString.self,
        NSData.self, NSMutableData.self,
    ]
    let object = try? NSKeyedUnarchiver.unarchivedObject(ofClasses: classes, from: data as Data)
    return object as? NSDictionary
}

@_cdecl("MPGetObjectFromJavaScript")
func MPGetObjectFromJavaScript(_ code: NSString?, _ variableName: NSString?) -> AnyObject? {
    guard let code, code.length > 0, let variableName else { return nil }

    var object: AnyObject? = nil
    var cxt: JSGlobalContextRef? = nil
    var js: JSStringRef? = nil
    var varn: JSStringRef? = nil
    var jsonr: JSStringRef? = nil

    repeat {
        var exc: JSValueRef? = nil

        cxt = JSGlobalContextCreate(nil)
        js = JSStringCreateWithCFString(code as CFString)
        JSEvaluateScript(cxt, js, nil, nil, 0, &exc)
        if exc != nil {
            break
        }

        varn = JSStringCreateWithUTF8CString(variableName.utf8String)
        let global = JSContextGetGlobalObject(cxt)
        let val = JSObjectGetProperty(cxt, global, varn, &exc)

        // JavaScript Object -> JSON -> Foundation Object.
        // Not the best way to do this, but enough for our purpose.
        jsonr = JSValueCreateJSONString(cxt, val, 0, &exc)
        if exc != nil {
            break
        }
        // An undefined variable yields no JSON string (the Objective-C version crashed here).
        guard let jsonr else { break }
        // The buffer is sized by the UTF-16 length, so non-ASCII JSON is truncated and fails to
        // parse, exactly as it always did.
        let sz = JSStringGetLength(jsonr) + 1   // NULL terminated.
        var buffer = [CChar](repeating: 0, count: sz)
        JSStringGetUTF8CString(jsonr, &buffer, sz)
        let data = buffer.withUnsafeBytes { Data($0.prefix(sz - 1)) }
        object = try? JSONSerialization.jsonObject(with: data, options: []) as AnyObject
    } while false

    if let jsonr {
        JSStringRelease(jsonr)
    }
    if let varn {
        JSStringRelease(varn)
    }
    if let cxt {
        JSGlobalContextRelease(cxt)
    }
    if let js {
        JSStringRelease(js)
    }
    return object
}
