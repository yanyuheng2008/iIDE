//
//  IDELanguages.swift
//  iIDE
//
//  File-extension to Tree-sitter mapping.  The parsers and highlight queries
//  come from the local Runestone package's PocketIDELanguages product;
//  Runestone consumes them through TreeSitterLanguage.
//

import Foundation
import SwiftUI
import Runestone
import PocketIDELanguages

enum IDELanguages {
    static func language(for fileName: String) -> TreeSitterLanguage? {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "py", "pyw", "pyi":
            return .pocketPython
        case "js", "mjs", "cjs", "jsx":
            return .pocketJavaScript
        case "json", "jsonc", "ipynb":
            return .pocketJSON
        case "html", "htm", "xhtml":
            return .pocketHTML
        case "yml", "yaml":
            return .pocketYAML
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


struct IDEIcon {
    let symbol: String
    let color: Color

    static func forFile(_ fileName: String) -> IDEIcon {
        let ext = (fileName as NSString).pathExtension.lowercased()
        switch ext {
        case "py", "pyw", "pyi":
            return IDEIcon(symbol: "chevron.left.forwardslash.chevron.right", color: .yellow)
        case "js", "mjs", "cjs", "jsx", "ts", "tsx":
            return IDEIcon(symbol: "curlybraces", color: .yellow)
        case "json", "jsonc":
            return IDEIcon(symbol: "curlybraces", color: .orange)
        case "sh", "bash", "zsh", "bashrc", "zshrc":
            return IDEIcon(symbol: "terminal", color: .green)
        case "c", "h", "cc", "cpp", "cxx", "hpp":
            return IDEIcon(symbol: "chevron.left.forwardslash.chevron.right", color: .blue)
        case "rs":
            return IDEIcon(symbol: "gearshape.2", color: .orange)
        case "go":
            return IDEIcon(symbol: "g.circle", color: .cyan)
        case "java":
            return IDEIcon(symbol: "cup.and.saucer", color: .brown)
        case "rb":
            return IDEIcon(symbol: "diamond", color: .red)
        case "php":
            return IDEIcon(symbol: "p.circle", color: .purple)
        case "html", "htm", "xhtml":
            return IDEIcon(symbol: "chevron.left.forwardslash.chevron.right", color: .orange)
        case "yml", "yaml":
            return IDEIcon(symbol: "list.bullet.rectangle", color: .purple)
        case "md", "markdown":
            return IDEIcon(symbol: "text.alignleft", color: .gray)
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "tiff":
            return IDEIcon(symbol: "photo", color: .teal)
        case "mp4", "mov", "m4v", "webm", "avi":
            return IDEIcon(symbol: "film", color: .indigo)
        case "mp3", "wav", "flac", "ogg", "m4a":
            return IDEIcon(symbol: "waveform", color: .pink)
        case "pdf":
            return IDEIcon(symbol: "doc.richtext", color: .red)
        case "zip", "gz", "xz", "tar", "tgz", "7z", "rar":
            return IDEIcon(symbol: "archivebox", color: .brown)
        case "ttf", "otf", "woff", "woff2":
            return IDEIcon(symbol: "textformat", color: .blue)
        case "app", "exe", "bin":
            return IDEIcon(symbol: "terminal", color: .green)
        default:
            return IDEIcon(symbol: "doc.text", color: .gray)
        }
    }

    static func forEnvironment(_ id: String) -> IDEIcon {
        switch id {
        case "python": return forFile("hello.py")
        case "node": return forFile("hello.js")
        case "go": return forFile("hello.go")
        case "rust": return forFile("hello.rs")
        case "native": return forFile("hello.c")
        case "java": return forFile("Hello.java")
        case "ruby": return forFile("hello.rb")
        case "php": return forFile("hello.php")
        case "git": return IDEIcon(symbol: "arrow.triangle.branch", color: .orange)
        default: return IDEIcon(symbol: "shippingbox", color: .gray)
        }
    }
}
