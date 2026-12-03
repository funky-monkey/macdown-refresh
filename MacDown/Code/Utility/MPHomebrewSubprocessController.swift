//
//  MPHomebrewSubprocessController.swift
//  MacDown
//
//  Swift port of MPHomebrewSubprocessController.{h,m}. The C function
//  MPDetectHomebrewPrefixWithCompletionhandler is declared in the (kept) header.
//

import Foundation

@objc(MPHomebrewSubprocessController)
final class MPHomebrewSubprocessController: NSObject {
    private let task: Process
    private var completionHandler: ((String?) -> Void)?

    @objc(initWithArguments:)
    init(arguments args: [String]?) {
        let stdoutPipe = Pipe()
        let stdoutReadHandle = stdoutPipe.fileHandleForReading

        task = Process()
        task.launchPath = "brew"
        if let args {
            task.arguments = args
        }
        task.standardOutput = stdoutPipe

        super.init()

        NotificationCenter.default.addObserver(
            self, selector: #selector(homebrewReadDidComplete(_:)),
            name: .NSFileHandleReadToEndOfFileCompletion, object: stdoutReadHandle)
        stdoutReadHandle.readToEndOfFileInBackgroundAndNotify()
    }

    override convenience init() {
        self.init(arguments: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(
            self, name: .NSFileHandleReadToEndOfFileCompletion, object: nil)
    }

    @objc(runWithCompletionHandler:)
    func run(completionHandler handler: ((String?) -> Void)?) {
        completionHandler = handler
        do {
            try task.run()
        } catch {   // Homebrew not installed.
            handler?(nil)
        }
    }

    @objc private func homebrewReadDidComplete(_ notification: Notification) {
        let outData = notification.userInfo?[NSFileHandleNotificationDataItem] as? Data
        let output = outData.flatMap { String(data: $0, encoding: .utf8) }
        completionHandler?(output)
    }
}

@_cdecl("MPDetectHomebrewPrefixWithCompletionhandler")
func MPDetectHomebrewPrefix(withCompletionHandler handler: @escaping @convention(block) (NSString?) -> Void) {
    let c = MPHomebrewSubprocessController(arguments: ["--prefix"])
    c.run { handler($0 as NSString?) }
}
