//
//  NSUserDefaults+Suite.swift
//  MacDown
//
//  Swift port of NSUserDefaults+Suite.{h,m}. Exposed to Objective-C unchanged.
//

import Foundation

extension UserDefaults {
    @objc(initWithSuiteNamed:)
    convenience init(suiteNamed suiteName: String) {
        self.init()
        addSuite(named: suiteName)
    }

    /// Reads straight from the suite's preferences, bypassing the in-memory defaults.
    @objc(objectForKey:inSuiteNamed:)
    func object(forKey key: String, inSuiteNamed suiteName: String) -> Any? {
        return CFPreferencesCopyValue(key as CFString, suiteName as CFString,
                                      kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    @objc(setObject:forKey:inSuiteNamed:)
    func setObject(_ value: Any?, forKey key: String, inSuiteNamed suiteName: String) {
        CFPreferencesSetValue(key as CFString, value as CFPropertyList?, suiteName as CFString,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}
