//
//  IDERootView.swift
//  AOK-Workstation IDE
//

import SwiftUI
import UIKit

enum IDEChrome {
    static let background = Color(red: 0.055, green: 0.063, blue: 0.078)
    static let panel = Color(red: 0.085, green: 0.098, blue: 0.118)
    static let panelRaised = Color(red: 0.115, green: 0.132, blue: 0.16)
    static let border = Color.white.opacity(0.09)
    static let text = Color(red: 0.90, green: 0.92, blue: 0.95)
    static let dim = Color(red: 0.58, green: 0.62, blue: 0.68)
    static let accent = Color(red: 0.35, green: 0.78, blue: 0.98)
    static let warning = Color(red: 0.98, green: 0.66, blue: 0.31)
}

struct IDERootView: View {
    @StateObject private var model = IDEProjectModel()
    @Environment(\.scenePhase) private var scenePhase

    @State private var drawerOpen = false
    @State private var showFiles = false
    @State private var showBackend = false
    @State private var showEnvironments = false
    @State private var showNewFile = false
    @State private var showRunSettings = false
    @State private var showAbout = false

    var body: some View {
        ZStack(alignment: .leading) {
            IDEChrome.background.ignoresSafeArea()

            editorContent

            if drawerOpen {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeOut(duration: 0.18)) { drawerOpen = false }
                    }
                    .transition(.opacity)

                IDEDrawer(
                    model: model,
                    close: { withAnimation(.easeOut(duration: 0.18)) { drawerOpen = false } },
                    openFiles: { drawerOpen = false; showFiles = true },
                    openTerminal: { drawerOpen = false; IDEOpenTerminal() },
                    openBackend: { drawerOpen = false; showBackend = true },
                    openEnvironments: { drawerOpen = false; showEnvironments = true },
                    openAOKSettings: { drawerOpen = false; IDEOpenAOKSettings() },
                    newFile: { drawerOpen = false; showNewFile = true },
                    runSettings: { drawerOpen = false; showRunSettings = true },
                    about: { drawerOpen = false; showAbout = true }
                )
                .frame(width: min(UIScreen.main.bounds.width * 0.84, 340))
                .transition(.move(edge: .leading))
                .zIndex(2)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            model.refresh()
            model.prepareBackendIfNeeded()
            model.presentInitialPacmanFixIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background { model.saveNow() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            model.refresh()
            model.prepareBackendIfNeeded()
        }
        .sheet(isPresented: $showFiles, onDismiss: { model.refresh() }) {
            IDEProjectBrowser(model: model)
        }
        .sheet(isPresented: $showBackend, onDismiss: { model.refresh() }) {
            IDEBackendView(model: model)
        }
        .sheet(isPresented: $showEnvironments, onDismiss: { model.refresh() }) {
            IDEEnvironmentView(project: model)
        }
        .sheet(isPresented: $showNewFile, onDismiss: { model.refresh() }) {
            IDENewFileView(model: model)
        }
        .sheet(isPresented: $showRunSettings) {
            IDERunSettingsView(model: model)
        }
        .sheet(isPresented: $showAbout) {
            IDEAboutView()
        }
    }

    private var editorContent: some View {
        VStack(spacing: 0) {
            topBar
            Divider().overlay(IDEChrome.border)

            if !model.hasBackend {
                backendBanner
            }

            Group {
                if model.selectedFileName == nil {
                    emptyState
                } else {
                    RunestoneEditor(
                        text: Binding(
                            get: { model.text },
                            set: { model.updateText($0) }
                        ),
                        fileName: model.selectedFileName ?? ""
                    )
                    .id(model.selectedFileName)
                    .background(IDEChrome.background)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            statusBar
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) { drawerOpen.toggle() }
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 19, weight: .semibold))
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Open menu")

            VStack(alignment: .leading, spacing: 1) {
                Text(model.selectedFileName ?? "iIDE")
                    .font(.system(.headline, design: .monospaced))
                    .lineLimit(1)
                Text(model.backendLabel)
                    .font(.caption2)
                    .foregroundColor(IDEChrome.dim)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            HStack(spacing: 1) {
                Button {
                    model.run()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(model.hasBackend ? .black : IDEChrome.dim)
                        .frame(width: 42, height: 36)
                }
                .disabled(!model.hasBackend)
                .accessibilityLabel("Run")

                Menu {
                    Button { showRunSettings = true } label: {
                        Label("Edit Run Command…", systemImage: "slider.horizontal.3")
                    }
                    Button {
                        model.runCommand = ""
                    } label: {
                        Label("Use Automatic Command", systemImage: "wand.and.stars")
                    }
                    Divider()
                    Button {
                        model.runCommand = model.effectiveRunCommand
                    } label: {
                        Label("Use Current Command as Custom", systemImage: "pin")
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(model.hasBackend ? .black : IDEChrome.dim)
                        .frame(width: 24, height: 36)
                }
                .accessibilityLabel("Run options")
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(model.hasBackend ? IDEChrome.accent : IDEChrome.panelRaised)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Button {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                to: nil, from: nil, for: nil)
            } label: {
                Image(systemName: "keyboard.chevron.compact.down")
                    .font(.system(size: 18, weight: .regular))
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Hide Keyboard")

            Menu {
                Button { showFiles = true } label: { Label("Files", systemImage: "folder") }
                Button { showNewFile = true } label: { Label("New File", systemImage: "doc.badge.plus") }
                Button { showRunSettings = true } label: { Label("Run Settings", systemImage: "terminal") }
                Divider()
                Button { showBackend = true } label: { Label("Backend", systemImage: "shippingbox") }
                Button { showEnvironments = true } label: { Label("Environments", systemImage: "wrench.and.screwdriver") }
                Button { IDEOpenTerminal() } label: { Label("Terminal", systemImage: "terminal") }
                Divider()
                Button { IDEOpenAOKSettings() } label: { Label("AOK Settings", systemImage: "gearshape") }
                Button { showAbout = true } label: { Label("About", systemImage: "info.circle") }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 20, weight: .regular))
                    .frame(width: 38, height: 38)
                    .contentShape(Rectangle())
            }
        }
        .foregroundColor(IDEChrome.text)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(IDEChrome.panel)
    }

    private var backendBanner: some View {
        Button {
            if !model.isPreparingBackend {
                showBackend = true
            }
        } label: {
            HStack(spacing: 12) {
                if model.isPreparingBackend {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: IDEChrome.accent))
                } else {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(IDEChrome.warning)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.isPreparingBackend ? "Preparing the default filesystem" : (model.backendPrepareFailed ? "Could not prepare the backend" : "Install a Linux backend"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(IDEChrome.text)
                    Text(model.isPreparingBackend ? model.backendPrepareMessage : (model.backendPrepareFailed ? model.backendPrepareMessage : "Arch Linux ARM (aarch64) is bundled and loads automatically"))
                        .font(.caption)
                        .foregroundColor(IDEChrome.dim)
                        .lineLimit(2)
                    if model.isPreparingBackend {
                        ProgressView(value: model.backendPrepareProgress)
                            .tint(IDEChrome.accent)
                            .padding(.top, 2)
                    }
                }
                Spacer()
                if !model.isPreparingBackend {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(IDEChrome.dim)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(IDEChrome.warning.opacity(0.12))
            .overlay(Rectangle().frame(height: 1).foregroundColor(IDEChrome.border), alignment: .bottom)
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 44, weight: .light))
                .foregroundColor(IDEChrome.dim)
            Text("No file selected")
                .font(.headline)
                .foregroundColor(IDEChrome.text)
            Text("Open Files from the drawer, or create a new file.")
                .font(.subheadline)
                .foregroundColor(IDEChrome.dim)
            Button("New File") { showNewFile = true }
                .buttonStyle(.borderedProminent)
                .tint(IDEChrome.accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(IDEChrome.background)
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(model.hasBackend ? Color.green : IDEChrome.warning)
                .frame(width: 7, height: 7)
            Text(model.isRunning ? "Running…" : (model.lastStatus.isEmpty ? "Ready" : model.lastStatus))
                .lineLimit(1)
            Spacer()
            Image(systemName: IDEIcon.forFile(model.selectedFileName ?? "").symbol)
                .foregroundColor(IDEIcon.forFile(model.selectedFileName ?? "").color)
            Text(IDELanguages.displayName(for: model.selectedFileName ?? ""))
                .lineLimit(1)
            Text(model.effectiveRunCommand)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(.system(.caption2, design: .monospaced))
        .foregroundColor(IDEChrome.dim)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(IDEChrome.panel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(IDEChrome.border), alignment: .top)
    }
}

private struct IDEDrawer: View {
    @ObservedObject var model: IDEProjectModel
    let close: () -> Void
    let openFiles: () -> Void
    let openTerminal: () -> Void
    let openBackend: () -> Void
    let openEnvironments: () -> Void
    let openAOKSettings: () -> Void
    let newFile: () -> Void
    let runSettings: () -> Void
    let about: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("iIDE")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundColor(IDEChrome.text)
                Text("A Linux workstation on your phone")
                    .font(.caption)
                    .foregroundColor(IDEChrome.dim)
            }
            .padding(.horizontal, 20)
            .padding(.top, 54)
            .padding(.bottom, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    drawerButton("Editor", icon: "chevron.left", action: close)
                    drawerButton("Files", icon: "folder", action: openFiles)
                    drawerButton("New File", icon: "doc.badge.plus", action: newFile)
                    drawerButton("Terminal", icon: "terminal", action: openTerminal)
                    drawerButton("Run Settings", icon: "slider.horizontal.3", action: runSettings)
                    drawerButton("Environments", icon: "wrench.and.screwdriver", action: openEnvironments)
                    drawerButton("Backend", icon: "shippingbox", action: openBackend)
                    drawerButton("AOK Settings", icon: "gearshape", action: openAOKSettings)

                    Divider().overlay(IDEChrome.border).padding(.vertical, 10)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Backend")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(IDEChrome.dim)
                        Text(model.backendName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(IDEChrome.text)
                        Text(model.backendABI.isEmpty ? "No guest architecture" : model.backendABI)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundColor(IDEChrome.dim)
                        if !model.hasBackend {
                            Button("Prepare Arch Linux ARM") { openBackend() }
                                .font(.caption.weight(.semibold))
                                .foregroundColor(IDEChrome.accent)
                                .padding(.top, 4)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(IDEChrome.panelRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Divider().overlay(IDEChrome.border).padding(.vertical, 10)
                    drawerButton("About", icon: "info.circle", action: about)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 30)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(IDEChrome.panel)
        .ignoresSafeArea()
        .overlay(Rectangle().frame(width: 1).foregroundColor(IDEChrome.border), alignment: .trailing)
    }

    private func drawerButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 26)
                Text(LocalizedStringKey(title))
                    .font(.body.weight(.medium))
                Spacer()
            }
            .foregroundColor(IDEChrome.text)
            .padding(.horizontal, 12)
            .frame(height: 48)
            .contentShape(Rectangle())
            .background(IDEChrome.panelRaised.opacity(0.001))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct IDEProjectBrowser: View {
    @ObservedObject var model: IDEProjectModel
    @Environment(\.dismiss) private var dismiss
    @State private var showNew = false

    var body: some View {
        NavigationView {
            List {
                ForEach(model.files) { file in
                    Button {
                        model.openFile(file.name)
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: IDEIcon.forFile(file.name).symbol)
                                .foregroundColor(IDEIcon.forFile(file.name).color)
                            Text(file.name)
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(IDEChrome.text)
                            Spacer()
                            if file.name == model.selectedFileName {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(IDEChrome.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { indexSet in
                    let names = indexSet.compactMap { index in
                        index < model.files.count ? model.files[index].name : nil
                    }
                    for name in names {
                        model.deleteFile(name)
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Files")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showNew = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showNew) {
                IDENewFileView(model: model)
            }
        }
    }
}

private struct IDENewFileView: View {
    @ObservedObject var model: IDEProjectModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = "untitled.py"

    var body: some View {
        NavigationView {
            Form {
                Section("File name") {
                    TextField("e.g. main.py", text: $name)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .font(.system(.body, design: .monospaced))
                }
                Section {
                    Text("Files are stored in the Linux guest at \(model.guestDirectory).")
                        .font(.footnote)
                        .foregroundColor(IDEChrome.dim)
                }
            }
            .navigationTitle("New File")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        if model.createFile(named: name) { dismiss() }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct IDERunSettingsView: View {
    @ObservedObject var model: IDEProjectModel
    @Environment(\.dismiss) private var dismiss
    @State private var command = ""

    var body: some View {
        NavigationView {
            Form {
                Section("Run command") {
                    TextField("Leave empty for automatic", text: $command)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .font(.system(.body, design: .monospaced))
                    Button("Use Automatic Command") {
                        command = ""
                    }
                }
                Section("Automatic for this file") {
                    Text(model.autoRunCommand(for: model.selectedFileName))
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                    Text("The command opens in a half-height interactive terminal. Type freely after it finishes.")
                        .font(.footnote)
                        .foregroundColor(IDEChrome.dim)
                }
                Section {
                    Text("Runs in \(model.guestDirectory). The command goes to the AOK guest shell; anything installed there (python, clang, node, make…) works.")
                        .font(.footnote)
                        .foregroundColor(IDEChrome.dim)
                }
            }
            .navigationTitle("Run Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.runCommand = command
                        dismiss()
                    }
                }
            }
            .onAppear { command = model.runCommand }
        }
    }
}

private struct IDEOutputView: View {
    @ObservedObject var model: IDEProjectModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    if model.isRunning {
                        ProgressView()
                    } else {
                        Image(systemName: model.lastStatus.hasPrefix("Exited with status 0") ? "checkmark.circle.fill" : "terminal")
                            .foregroundColor(IDEChrome.accent)
                    }
                    Text(model.lastStatus.isEmpty ? "Ready" : model.lastStatus)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(IDEChrome.text)
                    Spacer()
                    Button {
                        UIPasteboard.general.string = model.lastOutput
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .accessibilityLabel("Copy output")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(IDEChrome.panel)

                ScrollView {
                    Text(model.lastOutput.isEmpty ? (model.isRunning ? "Running…" : "(no output)") : model.lastOutput)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundColor(IDEChrome.text)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                .background(IDEChrome.background)
            }
            .navigationTitle("Output")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct IDEBackendView: View {
    @ObservedObject var model: IDEProjectModel
    @Environment(\.dismiss) private var dismiss

    @State private var installing = false
    @State private var progress = 0.0
    @State private var progressMessage = ""
    @State private var installMessage: String?
    @State private var installFailed = false

    var body: some View {
        NavigationView {
            Form {
                Section("Current backend") {
                    HStack {
                        Text("Filesystem")
                        Spacer()
                        Text(model.backendName)
                            .foregroundColor(IDEChrome.dim)
                            .multilineTextAlignment(.trailing)
                    }
                    if !model.backendABI.isEmpty {
                        HStack {
                            Text("Architecture")
                            Spacer()
                            Text(model.backendABI)
                                .foregroundColor(IDEChrome.dim)
                        }
                    }
                    if model.hasBackend {
                        Text("Commands run as root in this guest. Files from the editor are under /AOK/persist/ide/\(model.projectName).")
                            .font(.footnote)
                            .foregroundColor(IDEChrome.dim)
                    }
                }

                Section("Recommended") {
                    Button {
                        installArch()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "cube.transparent")
                                .foregroundColor(IDEChrome.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Arch Linux ARM (aarch64)")
                                    .foregroundColor(IDEChrome.text)
                                Text("Bundled with the app · no download")
                                    .font(.caption)
                                    .foregroundColor(IDEChrome.dim)
                            }
                            Spacer()
                            if installing { ProgressView() }
                        }
                    }
                    .disabled(installing)

                    if installing {
                        ProgressView(value: progress)
                        Text(progressMessage.isEmpty ? "Preparing…" : progressMessage)
                            .font(.caption)
                            .foregroundColor(IDEChrome.dim)
                    }

                    if let message = installMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundColor(installFailed ? Color.red : IDEChrome.accent)
                    }
                }

                Section("Other filesystems") {
                    Button("Manage installed filesystems…") {
                        IDEOpenBackendManager({
                            model.refresh()
                        })
                    }
                    Text("Install Alpine, Devuan, a custom archive, or switch which filesystem boots next. The Arch image is also listed there under Community Distributions.")
                        .font(.footnote)
                        .foregroundColor(IDEChrome.dim)
                }

                Section("Notes") {
                    Text("Installing a backend while the current one is booted changes the next launch. Close and reopen the app to boot the new filesystem.")
                        .font(.footnote)
                        .foregroundColor(IDEChrome.dim)
                }
            }
            .navigationTitle("Backend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func installArch() {
        guard !installing else { return }
        installing = true
        progress = 0
        progressMessage = "Preparing the bundled Arch Linux ARM image…"
        installMessage = nil
        installFailed = false

        IDEInstallArchLinux({ fraction, message in
            progress = max(0, min(1, fraction))
            progressMessage = message
        }, { success, message in
            installing = false
            installFailed = !success
            installMessage = message
            model.refresh()
        })
    }
}

private struct IDEAboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("iIDE")
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    Text("A feasibility build that pairs the Runestone editor with the AOK-Workstation Linux backend.")
                        .foregroundColor(IDEChrome.dim)
                    Text("The editor is Runestone. The backend is iSH-AOK: a Linux guest with files, packages and a real shell. Nothing is compiled on the phone; IPA builds come from GitHub Actions.")
                        .font(.callout)
                    Text("Default backend: the bundled Arch Linux ARM (aarch64) image, imported automatically on first launch. You can install another filesystem from the Backend sheet, or open the terminal from the drawer.")
                        .font(.callout)
                    Text("Unsigned build")
                        .font(.headline)
                    Text("The GitHub Actions workflow builds with CODE_SIGNING_ALLOWED=NO. The .app/.ipa it produces must be re-signed (AltStore, SideStore, Sideloadly) before it can run on a device.")
                        .font(.footnote)
                        .foregroundColor(IDEChrome.dim)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
