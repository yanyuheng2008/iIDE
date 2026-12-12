//
//  IDELanguages.swift
//  iIDE
//
//  File-extension to Tree-sitter mapping.  The parsers and highlight queries
//  come from SimonBS's TreeSitterLanguages package; Runestone consumes them
//  through TreeSitterLanguage.
//

import Foundation
import Runestone
import TreeSitterBashRunestone
import TreeSitterCRunestone
import TreeSitterGoRunestone
import TreeSitterHTMLRunestone
import TreeSitterJavaRunestone
import TreeSitterJavaScriptRunestone
import TreeSitterJSONRunestone
import TreeSitterPythonRunestone
import TreeSitterRustRunestone
import TreeSitterYAMLRunestone

enum IDELanguages {
    static func language(for fileName: String) -> TreeSitterLanguage? {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "py", "pyw", "pyi":
            return .python
        case "sh", "bash", "zsh", "bashrc", "zshrc":
            return .bash
        case "c", "h":
            return .c
        case "js", "mjs", "cjs", "jsx":
            return .javaScript
        case "json", "jsonc", "ipynb":
            return .json
        case "html", "htm", "xhtml":
            return .html
        case "rs":
            return .rust
        case "go":
            return .go
        case "java":
            return .java
        case "yml", "yaml":
            return .yaml
        default:
            return nil
        }
    }

    static func displayName(for fileName: String) -> String {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "py", "pyw", "pyi": return "Python"
        case "sh", "bash", "zsh", "bashrc", "zshrc": return "Shell"
        case "c", "h": return "C"
        case "js", "mjs", "cjs", "jsx": return "JavaScript"
        case "json", "jsonc", "ipynb": return "JSON"
        case "html", "htm", "xhtml": return "HTML"
        case "rs": return "Rust"
        case "go": return "Go"
        case "java": return "Java"
        case "yml", "yaml": return "YAML"
        default: return ext.isEmpty ? "Plain text" : ext.uppercased()
        }
    }
}
