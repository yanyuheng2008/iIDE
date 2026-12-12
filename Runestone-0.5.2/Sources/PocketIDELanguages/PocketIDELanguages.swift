import Foundation
import Runestone
import TestTreeSitterLanguages

// PocketIDE's tree-sitter language catalogue.
//
// Runestone intentionally ships no languages.  The parsers below already live
// in this package (they are what Runestone's own tests use), so exposing a few
// of them here keeps the IDE self-contained.  JavaScript gets the complete
// highlight query copied from Runestone's example language; the others still
// parse correctly and therefore get bracket matching, indentation and
// injection support, but currently fall back to plain text colouring.
public extension TreeSitterLanguage {
    static var pocketJavaScript: TreeSitterLanguage {
        let highlights = queryURL(named: "highlights")
        let injections = queryURL(named: "injections")
        return TreeSitterLanguage(
            tree_sitter_javascript()!,
            highlightsQuery: highlights.flatMap { TreeSitterLanguage.Query(contentsOf: $0) },
            injectionsQuery: injections.flatMap { TreeSitterLanguage.Query(contentsOf: $0) },
            indentationScopes: .pocketJavaScript
        )
    }

    static var pocketPython: TreeSitterLanguage {
        TreeSitterLanguage(
            tree_sitter_python()!,
            highlightsQuery: queryURL(named: "python-highlights").flatMap { TreeSitterLanguage.Query(contentsOf: $0) }
        )
    }

    static var pocketJSON: TreeSitterLanguage {
        TreeSitterLanguage(
            tree_sitter_json()!,
            highlightsQuery: queryURL(named: "json-highlights").flatMap { TreeSitterLanguage.Query(contentsOf: $0) }
        )
    }

    static var pocketYAML: TreeSitterLanguage {
        TreeSitterLanguage(
            tree_sitter_yaml()!,
            highlightsQuery: queryURL(named: "yaml-highlights").flatMap { TreeSitterLanguage.Query(contentsOf: $0) }
        )
    }

    static var pocketHTML: TreeSitterLanguage {
        TreeSitterLanguage(
            tree_sitter_html()!,
            highlightsQuery: queryURL(named: "html-highlights").flatMap { TreeSitterLanguage.Query(contentsOf: $0) }
        )
    }

    private static func queryURL(named name: String) -> URL? {
        Bundle.module.url(forResource: name, withExtension: "scm")
    }
}

private extension TreeSitterIndentationScopes {
    static var pocketJavaScript: TreeSitterIndentationScopes {
        TreeSitterIndentationScopes(
            indent: [
                "array",
                "object",
                "arguments",
                "statement_block",
                "class_body",
                "parenthesized_expression",
                "jsx_element",
                "jsx_opening_element",
                "jsx_expression",
                "switch_body"
            ],
            outdent: [
                "else",
                "}",
                "]"
            ]
        )
    }
}
