//
//  IDEProjectModel.swift
//  AOK-Workstation IDE
//
//  The editor's document and execution state.  Files live in the app group's
//  AOK/persist/ide directory, which the AOK guest mounts at /AOK/persist, so
//  the same file the editor saves is the one the shell runs.
//

import Foundation
import Combine

struct IDEFileEntry: Identifiable, Hashable {
    let name: String
    var id: String { name }
}

final class IDEProjectModel: ObservableObject {
    @Published private(set) var files: [IDEFileEntry] = []
    @Published private(set) var selectedFileName: String?
    @Published var text: String = ""

    @Published private(set) var backendName: String = ""
    @Published private(set) var backendABI: String = ""
    @Published private(set) var hasBackend: Bool = false
    @Published private(set) var isPreparingBackend: Bool = false
    @Published private(set) var backendPrepareProgress: Double = 0
    @Published private(set) var backendPrepareMessage: String = ""
    @Published private(set) var backendPrepareFailed: Bool = false

    @Published private(set) var isRunning: Bool = false
    @Published private(set) var lastOutput: String = ""
    @Published private(set) var lastStatus: String = ""
    @Published var runCommand: String {
        didSet {
            UserDefaults.standard.set(runCommand, forKey: Self.runCommandDefaultsKey)
        }
    }

    let projectName = "iIDE"

    private static let runCommandDefaultsKey = "IDERunCommand"
    private static let pacmanFixShownKey = "IDEPacmanFixShown"
    private var saveWorkItem: DispatchWorkItem?
    private let fileManager = FileManager.default

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.runCommandDefaultsKey)
        runCommand = saved ?? ""
        ensureProject()
        refresh()
    }

    var projectDirectory: URL {
        URL(fileURLWithPath: IDEProjectsDirectoryPath(), isDirectory: true)
            .appendingPathComponent(projectName, isDirectory: true)
    }

    var guestDirectory: String {
        IDEProjectGuestPath(projectName)
    }

    var backendLabel: String {
        if !hasBackend { return "No backend" }
        if backendABI.isEmpty { return backendName }
        return "\(backendName) · \(backendABI)"
    }

    // MARK: - Files

    private func ensureProject() {
        try? fileManager.createDirectory(at: projectDirectory,
                                         withIntermediateDirectories: true,
                                         attributes: nil)
        let main = projectDirectory.appendingPathComponent("main.sh")
        if !fileManager.fileExists(atPath: main.path) {
            let starter = """
            #!/bin/sh
            # iIDE — this file is inside the Linux guest at
            # /AOK/persist/ide/iIDE. The Run button executes the command
            # configured in the drawer's Run Settings (default: sh main.sh).
            echo "Hello from iIDE"
            uname -a

            """
            try? starter.write(to: main, atomically: true, encoding: .utf8)
        }
    }

    func refresh() {
        let names = (try? fileManager.contentsOfDirectory(atPath: projectDirectory.path)) ?? []
        files = names
            .filter { !$0.hasPrefix(".") }
            .filter { !$0.hasSuffix("~") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map(IDEFileEntry.init)

        backendName = IDECurrentBackendName()
        backendABI = IDECurrentBackendABIName()
        hasBackend = IDEHasBackend()

        if let selected = selectedFileName,
           files.contains(where: { $0.name == selected }) {
            return
        }
        if let first = files.first {
            loadFile(first.name)
        } else {
            selectedFileName = nil
            text = ""
        }
    }

    func openFile(_ name: String) {
        guard name != selectedFileName else { return }
        saveNow()
        loadFile(name)
    }

    private func loadFile(_ name: String) {
        let url = projectDirectory.appendingPathComponent(name)
        selectedFileName = name
        text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    func updateText(_ newText: String) {
        text = newText
        scheduleSave()
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
    }

    func saveNow() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
        guard let name = selectedFileName else { return }
        let url = projectDirectory.appendingPathComponent(name)
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    @discardableResult
    func createFile(named rawName: String) -> Bool {
        let name = String(rawName.filter { character in
            character.unicodeScalars.allSatisfy({ $0.isASCII }) &&
                (character.isLetter || character.isNumber || "._-".contains(character))
        })
        guard !name.isEmpty, !name.hasPrefix(".") else { return false }
        let url = projectDirectory.appendingPathComponent(name)
        guard !fileManager.fileExists(atPath: url.path) else {
            openFile(name)
            return true
        }
        guard (try? Data().write(to: url, options: .atomic)) != nil else { return false }
        refresh()
        openFile(name)
        return true
    }

    func deleteFile(_ name: String) {
        guard name != selectedFileName else {
            selectedFileName = nil
            text = ""
            saveWorkItem?.cancel()
            saveWorkItem = nil
            try? fileManager.removeItem(at: projectDirectory.appendingPathComponent(name))
            refresh()
            return
        }
        try? fileManager.removeItem(at: projectDirectory.appendingPathComponent(name))
        refresh()
    }

    // MARK: - First-run backend

    /// Installs the bundled Arch Linux ARM image on a fresh launch, so the
    /// first terminal tap has something to boot.  Idempotent: once a root
    /// exists, IDEEnsureDefaultBackendInstalled returns immediately.
    func prepareBackendIfNeeded() {
        guard !hasBackend, !isPreparingBackend else { return }
        isPreparingBackend = true
        backendPrepareFailed = false
        backendPrepareProgress = 0
        backendPrepareMessage = String(localized: "Preparing the bundled Arch Linux ARM filesystem…")

        IDEEnsureDefaultBackendInstalled({ [weak self] fraction, message in
            guard let self = self else { return }
            self.backendPrepareProgress = max(0, min(1, fraction))
            if !message.isEmpty {
                self.backendPrepareMessage = message
            }
        }, { [weak self] success, message in
            guard let self = self else { return }
            self.isPreparingBackend = false
            self.backendPrepareFailed = !success
            self.backendPrepareMessage = message
            self.refresh()
            if success {
                self.presentInitialPacmanFixIfNeeded()
            }
        })
    }

    /// On the first Arch-backed launch, run the pacman repair visibly in a
    /// half-height terminal instead of silently.  The flag is written only when
    /// the sheet is about to open; if the app dies before the person sees it,
    /// the next launch tries again.
    func presentInitialPacmanFixIfNeeded() {
        guard IDECurrentBackendIsArch() else { return }
        guard !UserDefaults.standard.bool(forKey: Self.pacmanFixShownKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.pacmanFixShownKey)
        IDEOpenTerminalCommand("sh /AOK/fixes/arch/fix-pacman.sh", { [weak self] in
            self?.refresh()
        })
    }

    // MARK: - Execution

    var effectiveRunCommand: String {
        let custom = runCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? autoRunCommand(for: selectedFileName) : custom
    }

    func autoRunCommand(for fileName: String?) -> String {
        guard let fileName = fileName, !fileName.isEmpty else { return "sh main.sh" }
        let ext = (fileName as NSString).pathExtension.lowercased()
        let quoted = shellQuote(fileName)
        let base = shellQuote((fileName as NSString).deletingPathExtension)
        switch ext {
        case "py", "pyw", "pyi": return "python3 \(quoted)"
        case "sh", "bash", "zsh": return "bash \(quoted)"
        case "js", "mjs", "cjs": return "node \(quoted)"
        case "ts": return "npx --yes ts-node \(quoted)"
        case "go": return "go run \(quoted)"
        case "rs": return "rustc \(quoted) -o /tmp/iide-run && /tmp/iide-run"
        case "c", "h": return "cc \(quoted) -o /tmp/iide-run && /tmp/iide-run"
        case "cc", "cpp", "cxx", "hpp": return "c++ \(quoted) -o /tmp/iide-run && /tmp/iide-run"
        case "java": return "javac \(quoted) && java \(base)"
        case "rb": return "ruby \(quoted)"
        case "php": return "php \(quoted)"
        default: return "cat \(quoted)"
        }
    }

    func run() {
        saveNow()
        let command = "cd \(shellQuote(guestDirectory)) && \(effectiveRunCommand)"
        IDEOpenTerminalCommand(command, { [weak self] in self?.refresh() })
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
