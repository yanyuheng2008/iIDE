//
//  IDEEnvironments.swift
//  iIDE
//
//  One-tap language environments for the Arch Linux ARM backend.  Everything
//  goes through ISHGuestCommandRunner, so it uses the same boot, background
//  assertion and suspend guard as the rest of the app.
//

import SwiftUI
import UIKit

struct IDELanguageEnvironment: Identifiable {
    let id: String
    let name: String
    let detail: String
    let packages: [String]
    let checkCommand: String

    var packageList: String {
        packages.joined(separator: " ")
    }

    var installCommand: String {
        // fix-pacman.sh is idempotent and quick once the keyring exists.  Run
        // it before every install so an interrupted first attempt never leaves
        // the package manager in the Landlock/keyring state that made old
        // builds fail.
        "sh /AOK/fixes/arch/fix-pacman.sh >/dev/null 2>&1 && " +
            "pacman -Sy --noconfirm --needed \(packageList) && \(checkCommand)"
    }

    var uninstallCommand: String {
        "pacman -Rns --noconfirm \(packageList) 2>&1 || true; \(checkCommand)"
    }

    static let all: [IDELanguageEnvironment] = [
        .init(id: "python", name: "Python 3", detail: "python, pip, venv",
              packages: ["python", "python-pip"],
              checkCommand: "python --version && pip --version"),
        .init(id: "node", name: "Node.js", detail: "node, npm",
              packages: ["nodejs", "npm"],
              checkCommand: "node --version && npm --version"),
        .init(id: "go", name: "Go", detail: "compiler and go tool",
              packages: ["go"],
              checkCommand: "go version"),
        .init(id: "rust", name: "Rust", detail: "rustc, cargo",
              packages: ["rust"],
              checkCommand: "rustc --version && cargo --version"),
        .init(id: "native", name: "C / C++ toolchain", detail: "gcc, make, clang, cmake, ninja",
              packages: ["base-devel", "clang", "cmake", "ninja"],
              checkCommand: "cc --version && make --version && cmake --version"),
        .init(id: "java", name: "Java", detail: "OpenJDK",
              packages: ["jdk-openjdk"],
              checkCommand: "java -version"),
        .init(id: "ruby", name: "Ruby", detail: "ruby and gem",
              packages: ["ruby"],
              checkCommand: "ruby --version && gem --version"),
        .init(id: "php", name: "PHP", detail: "php CLI",
              packages: ["php"],
              checkCommand: "php --version"),
        .init(id: "git", name: "Git", detail: "version control",
              packages: ["git"],
              checkCommand: "git --version"),
    ]
}

final class IDEEnvironmentModel: ObservableObject {
    @Published private(set) var isArch = false
    @Published private(set) var busyID: String?
    @Published private(set) var status = ""
    @Published private(set) var output = ""
    @Published private(set) var lastSucceeded = false

    func refresh() {
        isArch = IDECurrentBackendIsArch()
    }

    func install(_ environment: IDELanguageEnvironment) {
        perform(environment, title: String(format: NSLocalizedString("Installing %@…", comment: ""), environment.name), command: environment.installCommand)
    }

    func uninstall(_ environment: IDELanguageEnvironment) {
        perform(environment, title: String(format: NSLocalizedString("Removing %@…", comment: ""), environment.name), command: environment.uninstallCommand)
    }

    func check(_ environment: IDELanguageEnvironment) {
        perform(environment, title: String(format: NSLocalizedString("Checking %@…", comment: ""), environment.name), command: environment.checkCommand)
    }

    private func perform(_ environment: IDELanguageEnvironment, title: String, command: String) {
        guard busyID == nil else { return }
        isArch = IDECurrentBackendIsArch()
        guard isArch else {
            status = String(localized: "The environment manager is only available with the Arch Linux ARM backend.")
            output = ""
            lastSucceeded = false
            return
        }
        busyID = environment.id
        status = title
        output = ""
        lastSucceeded = false
        IDEOpenTerminalCommand(command, { [weak self] in
            guard let self = self else { return }
            self.busyID = nil
            self.lastSucceeded = true
            self.status = String(format: NSLocalizedString("%@: terminal closed", comment: ""), environment.name)
            self.refresh()
        })
    }
}

struct IDEEnvironmentView: View {
    @ObservedObject var project: IDEProjectModel
    @StateObject private var manager = IDEEnvironmentModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section {
                    if manager.isArch {
                        Label("Arch Linux ARM · pacman", systemImage: "checkmark.seal.fill")
                            .foregroundColor(IDEChrome.accent)
                    } else {
                        Label("Requires the Arch Linux ARM backend", systemImage: "exclamationmark.triangle.fill")
                            .foregroundColor(IDEChrome.warning)
                        Text("Current backend: \(project.backendName). Use Backend to install the bundled Arch image first.")
                            .font(.footnote)
                            .foregroundColor(IDEChrome.dim)
                    }
                }

                Section("Language environments") {
                    ForEach(IDELanguageEnvironment.all) { environment in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Image(systemName: IDEIcon.forEnvironment(environment.id).symbol)
                                    .foregroundColor(IDEIcon.forEnvironment(environment.id).color)
                                    .frame(width: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(environment.name)
                                        .font(.headline)
                                    Text(environment.detail)
                                        .font(.caption)
                                        .foregroundColor(IDEChrome.dim)
                                }
                                Spacer()
                                if manager.busyID == environment.id {
                                    ProgressView()
                                }
                            }
                            Text(environment.packages.joined(separator: ", "))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(IDEChrome.dim)
                            HStack(spacing: 10) {
                                Button {
                                    manager.install(environment)
                                } label: {
                                    Label("Install", systemImage: "arrow.down.circle")
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(IDEChrome.accent)
                                .disabled(manager.busyID != nil || !manager.isArch)

                                Menu {
                                    Button { manager.check(environment) } label: {
                                        Label("Check", systemImage: "checkmark.circle")
                                    }
                                    Button(role: .destructive) {
                                        manager.uninstall(environment)
                                    } label: {
                                        Label("Uninstall", systemImage: "trash")
                                    }
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                        .font(.title3)
                                }
                                .disabled(manager.busyID != nil || !manager.isArch)
                                Spacer()
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section("Last operation") {
                    HStack {
                        Image(systemName: manager.lastSucceeded ? "checkmark.circle.fill" : "terminal")
                            .foregroundColor(manager.lastSucceeded ? Color.green : IDEChrome.accent)
                        Text(manager.status.isEmpty ? "Choose an environment above." : manager.status)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(IDEChrome.text)
                        Spacer()
                        if !manager.output.isEmpty {
                            Button {
                                UIPasteboard.general.string = manager.output
                            } label: {
                                Image(systemName: "doc.on.doc")
                            }
                            .accessibilityLabel("Copy output")
                        }
                    }
                    if !manager.output.isEmpty {
                        ScrollView {
                            Text(manager.output)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(IDEChrome.text)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 220)
                    }
                }
            }
            .navigationTitle("Environments")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { manager.refresh() }
        }
        .preferredColorScheme(.dark)
    }
}
