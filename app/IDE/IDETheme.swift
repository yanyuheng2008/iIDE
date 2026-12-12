//
//  IDETheme.swift
//  AOK-Workstation IDE
//
//  A dark, high-contrast Runestone theme tuned for a phone in bright light.
//  Deliberately self-contained: no asset catalogue lookup, so an unsigned build
//  cannot lose its colours to a resource-copying mistake.
//

import UIKit
import Runestone

final class IDETheme: Runestone.Theme {
    static let background = UIColor(red: 0.075, green: 0.086, blue: 0.105, alpha: 1)
    static let foreground = UIColor(red: 0.88, green: 0.90, blue: 0.93, alpha: 1)
    static let dim = UIColor(red: 0.52, green: 0.56, blue: 0.62, alpha: 1)
    static let accent = UIColor(red: 0.35, green: 0.78, blue: 0.98, alpha: 1)

    let font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
    let textColor = IDETheme.foreground
    let gutterBackgroundColor = UIColor(red: 0.095, green: 0.108, blue: 0.13, alpha: 1)
    let gutterHairlineColor = UIColor(red: 0.18, green: 0.20, blue: 0.24, alpha: 1)
    let lineNumberColor = IDETheme.dim
    let lineNumberFont = UIFont.monospacedSystemFont(ofSize: 11, weight: .regular)
    let selectedLineBackgroundColor = UIColor(red: 0.12, green: 0.14, blue: 0.17, alpha: 1)
    let selectedLinesLineNumberColor = IDETheme.accent
    let selectedLinesGutterBackgroundColor = UIColor(red: 0.11, green: 0.13, blue: 0.16, alpha: 1)
    let invisibleCharactersColor = UIColor(red: 0.30, green: 0.33, blue: 0.38, alpha: 1)
    let pageGuideHairlineColor = UIColor(red: 0.25, green: 0.28, blue: 0.33, alpha: 1)
    let pageGuideBackgroundColor = UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1)
    let markedTextBackgroundColor = UIColor(red: 0.20, green: 0.27, blue: 0.36, alpha: 1)

    var selectionColor: UIColor { IDETheme.accent.withAlphaComponent(0.28) }

    func textColor(for highlightName: String) -> UIColor? {
        switch highlightName {
        case "comment":
            return UIColor(red: 0.45, green: 0.55, blue: 0.47, alpha: 1)
        case "keyword", "keyword.function", "keyword.operator":
            return UIColor(red: 0.98, green: 0.55, blue: 0.72, alpha: 1)
        case "string", "string.special":
            return UIColor(red: 0.78, green: 0.86, blue: 0.52, alpha: 1)
        case "number", "constant", "constant.builtin":
            return UIColor(red: 0.98, green: 0.70, blue: 0.42, alpha: 1)
        case "function", "function.method", "function.call":
            return UIColor(red: 0.50, green: 0.80, blue: 0.98, alpha: 1)
        case "type", "type.builtin", "constructor":
            return UIColor(red: 0.60, green: 0.86, blue: 0.80, alpha: 1)
        case "property", "variable", "variable.parameter":
            return IDETheme.foreground
        case "operator", "punctuation", "punctuation.bracket":
            return UIColor(red: 0.70, green: 0.74, blue: 0.80, alpha: 1)
        default:
            return nil
        }
    }

    func fontTraits(for highlightName: String) -> FontTraits {
        highlightName.hasPrefix("keyword") ? .bold : []
    }
}
