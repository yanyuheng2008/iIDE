//
//  RunestoneEditor.swift
//  AOK-Workstation IDE
//

import SwiftUI
import Runestone

/// SwiftUI wrapper around Runestone's `TextView`.
///
/// The file view is recreated with `.id(selectedFileName)` by the caller, so
/// this representable only needs to install the document once.  Keystrokes flow
/// out through the binding; external document changes are a new identity, not a
/// `setState` on the live editor (which would move the caret).
struct RunestoneEditor: UIViewRepresentable {
    @Binding var text: String
    let fileName: String

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> TextView {
        let theme = IDETheme()
        let textView = TextView(frame: .zero)
        textView.theme = theme
        textView.backgroundColor = IDETheme.background
        textView.editorDelegate = context.coordinator
        textView.showLineNumbers = true
        textView.isLineWrappingEnabled = true
        textView.lineHeightMultiplier = 1.22
        textView.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 28, right: 10)
        textView.autocorrectionType = .no
        textView.autocapitalizationType = .none
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.smartInsertDeleteType = .no
        textView.spellCheckingType = .no
        if let language = IDELanguages.language(for: fileName) {
            textView.setState(TextViewState(text: text, theme: theme, language: language))
        } else {
            textView.setState(TextViewState(text: text, theme: theme))
        }
        return textView
    }

    func updateUIView(_ uiView: TextView, context: Context) {
        context.coordinator.parent = self
        // Deliberately no setState here.  The only source of a different
        // document is a file switch, which gets a fresh view via .id().
        _ = uiView
    }

    final class Coordinator: NSObject, TextViewDelegate {
        var parent: RunestoneEditor

        init(_ parent: RunestoneEditor) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: TextView) {
            if parent.text != textView.text {
                parent.text = textView.text
            }
        }

        func textViewShouldBeginEditing(_ textView: TextView) -> Bool {
            true
        }

        func textView(_ textView: TextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            true
        }
    }
}
