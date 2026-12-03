//
//  MPWindowAppearance.swift
//  MacDown
//
//  The window appearance modes (View > Appearance): follow the theme, or force light/dark, or
//  follow macOS. In "match" mode the window's title bar and toolbar take the theme's colour.
//  (macOS does not let an app recolour the system menu bar itself; the app's own menus and
//  panels follow the chosen light or dark appearance instead.)
//

import AppKit

enum MPWindowAppearance: String, CaseIterable {
    /// Light/dark follows the editor theme's brightness; title bar and toolbar take the theme colour.
    case match
    case light
    case dark
    /// Follow the macOS appearance setting.
    case system

    /// The mode stored in the preferences; `match` when nothing (or something unknown) is stored.
    @MainActor
    static var current: MPWindowAppearance {
        let stored = MPPreferences.sharedInstance().windowAppearance as String?
        return stored.flatMap(MPWindowAppearance.init(rawValue:)) ?? .match
    }

    var menuTitle: String {
        switch self {
        case .match: return NSLocalizedString("Match Theme", comment: "View > Appearance menu item.")
        case .light: return NSLocalizedString("Light", comment: "View > Appearance menu item.")
        case .dark: return NSLocalizedString("Dark", comment: "View > Appearance menu item.")
        case .system: return NSLocalizedString("System", comment: "View > Appearance menu item.")
        }
    }

    /// The NSAppearance to force, or nil to follow the system. `themeIsLight` is only used by `match`.
    func appearance(themeIsLight: Bool) -> NSAppearance? {
        switch self {
        case .match: return NSAppearance(named: themeIsLight ? .aqua : .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        case .system: return nil
        }
    }

    /// Whether the title bar and toolbar are drawn in the theme's colour.
    var tintsWindow: Bool { self == .match }
}
