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
    private var saveWorkItem: DispatchWorkItem?
    private let fileManager = FileManager.default

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.runCommandDefaultsKey)
        runCommand = (saved?.isEmpty == false) ? saved! : "sh main.sh"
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
                self.ensureArchPacmanFixedIfNeeded()
            }
        })
    }

    /// Runs the bundled pacman repair once per launch when the backend is
    /// Arch.  The script itself is idempotent; IDEHost coalesces calls.
    func ensureArchPacmanFixedIfNeeded(force: Bool = false) {
        guard IDECurrentBackendIsArch() else { return }
        IDEEnsureArchPacmanFixed(force, { _, _ in })
    }

    // MARK: - Execution

    func run() {
        guard !isRunning else { return }
        saveNow()
        guard hasBackend else {
            lastOutput = "No distribution is installed yet.\n\nOpen the drawer → Backend → Prepare Arch Linux ARM (aarch64), or manage filesystems to choose another image."
            lastStatus = "No backend"
            return
        }
        let command = "cd \(shellQuote(guestDirectory)) && \(runCommand)"
        isRunning = true
        lastOutput = ""
        lastStatus = "Running…"
        IDERunGuestCommand(command, 120) { [weak self] output, ok, status in
            guard let self = self else { return }
            self.isRunning = false
            self.lastOutput = output
            self.lastStatus = status
            if ok && output.isEmpty {
                self.lastOutput = "(no output)"
            }
        }
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
