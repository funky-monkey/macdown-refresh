import Foundation

/// Command-line options for `macdown [file ...]`.
struct Options {
    var showHelp = false
    var showVersion = false
    var paths: [String] = []
    var unknown: [String] = []

    init(arguments: [String]) {
        var onlyPaths = false
        for argument in arguments {
            if onlyPaths {
                paths.append(argument)
                continue
            }
            switch argument {
            case "--": onlyPaths = true
            case "-h", "--help": showHelp = true
            case "-v", "--version": showVersion = true
            case _ where argument.hasPrefix("-") && argument.count > 1: unknown.append(argument)
            default: paths.append(argument)
            }
        }
    }
}
