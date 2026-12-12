# iIDE — feasibility build

This is a deliberately small, end-to-end proof that the two codebases in this
repository can be combined into an iPhone/iPad IDE:

- **Editor:** [Runestone](https://github.com/simonbs/Runestone) 0.5.2, through a
  local SwiftUI wrapper (`app/IDE/RunestoneEditor.swift`).
- **Backend:** the existing **iSH-AOK** guest. The IDE does not emulate anything
  itself; it asks the app's existing boot path and `ISHGuestCommandRunner` to
  run commands in the guest.
- **Build:** GitHub Actions only. There is no local build step in this design.
  The workflow publishes only an **unsigned** `.ipa` and the build log;
  signing is deliberately not part of CI.

> Status: feasibility / MVP. The intended target is the unsigned workflow
> below; run it in Actions before treating this as a verified green build. The
> design opens on the editor, automatically installs the bundled Arch Linux ARM
> (aarch64) rootfs on first launch, runs one command per Run tap, and borrows
> the existing terminal and filesystem manager from AOK-Workstation. It is not
> a full IDE (no LSP, debugger, multi-project workspace, tabs, or Git UI yet).

---

## 中文快速说明

- 应用默认直接进入 **编辑器**（Runestone），不再先落在终端。
- 抽屉（左上角菜单）里可以进入 **Terminal**、**Files**、**Run Settings**、**Backend**。
- 抽屉里还有 **Environments / 环境管理** 和 **AOK Settings / AOK 设置**；原 AOK 工作区桌面已禁用。
- 默认后端是仓库内的 **archlinuxarm-minirootfs-latest-aarch64.tar.xz**；首次进入会
  自动导入并设为默认文件系统，不需要下载。也可以从 Backend → “Manage installed
  filesystems…” 安装 Alpine、Devuan 或自定义 rootfs。
- 加载 Arch 后会自动执行 `sh /AOK/fixes/arch/fix-pacman.sh` 修复 pacman。抽屉里的
  **Environments / 环境管理** 可一键安装、卸载、检查 Python、Node.js、Go、Rust、
  C/C++、Java、Ruby、PHP、Git。
- 编辑器按扩展名提供语法高亮：Python、Bash、C、JavaScript/JSX、JSON、HTML、Rust、
  Go、Java、YAML。终端默认主题为 **Tokyo Night**。
- 新界面支持简体中文和繁体中文。
- IDE 项目文件放在 App Group 的 `AOK/persist/ide/iIDE`，对应 guest 内的
  `/AOK/persist/ide/iIDE`；编辑器保存的文件和终端里看到的是同一份。
- 运行按钮会根据当前文件类型自动选择命令（如 `.py` → `python3`、`.sh` → `bash`、`.go` → `go run`、`.rs` → `rustc`），运行按钮右侧的下拉菜单可以固定自定义命令或恢复自动命令。
- 运行、环境安装/卸载/检查、首次 fix-pacman 都会弹出半屏交互式终端：能实时看输出、继续输入，点 **Stop** 发送 Ctrl-C，点 **Hide Keyboard** 收起键盘。
- 所有编译都在 GitHub Actions 完成，产物只有 **未签名** 的 `.ipa` 和构建日志；安装前需要自行重签名。
- 关闭 IDE、恢复原启动方式：在 `NSUserDefaults` 写入 `ISHIDEEnabled = NO`。
- 包名/Bundle ID 已改为 `com.lyann.iide`，App Group 为 `group.com.lyann.iide`，显示名称为 **iIDE**，可与原版 AOK/iSH 同时安装。

## App identity

The IDE is a separate install from the original AOK-Workstation / iSH-AOK app:

| Item | Value |
| --- | --- |
| App bundle identifier | `com.lyann.iide` |
| App Group | `group.com.lyann.iide` |
| File Provider extension | `com.lyann.iide.FileProvider` |
| Home Screen name | `iIDE` |

The Xcode target and scheme keep the internal name `iSH-AOK` because the
existing meson build and scheme references use it. The product is now
`iIDE.app` (`PRODUCT_NAME = iIDE`), and the bundle identifier is
`com.lyann.iide`, so both apps can be installed side by side without sharing
roots, sessions or the App Group container. The workflow and dev-IPA path are
already updated for `iIDE.app`.

## Editor, backend and environments

- **Syntax highlighting** for Python, Bash, C, JavaScript/JSX, JSON, HTML,
  Rust, Go, Java and YAML, selected by file extension.  Parsers and highlight
  queries come from the `TreeSitterLanguages` Swift package (pinned to
  `15cf3a9e`), consumed through Runestone `TextViewState(text:theme:language:)`.
- **Environment manager** (drawer → Environments): one-tap install/uninstall
  and check for Python, Node.js, Go, Rust, the C/C++ toolchain, Java, Ruby, PHP
  and Git.  Every operation opens a half-height interactive terminal; **Stop**
  sends Ctrl-C and **Hide Keyboard** dismisses the keyboard.  Installs first run
  `/AOK/fixes/arch/fix-pacman.sh`.
- **Interactive Run**: the Run button opens a half-height terminal and types
  the automatically selected command into a normal shell, so output is streamed
  and the shell stays usable.  The chevron beside Run stores a custom command or
  restores automatic detection.  The command is chosen by extension (Python,
  Shell, Node, Go, Rust, C/C++, Java, Ruby, PHP, plain text).
- **First-run pacman fix is visible**: after the bundled Arch image is imported
  iIDE opens the same terminal sheet and runs
  `sh /AOK/fixes/arch/fix-pacman.sh`, instead of doing it silently.
- **Icons**: the file browser and environment manager use per-file-type and
  per-language SF Symbols.
- **Keyboard control**: the editor top bar has a Hide Keyboard button; the
  terminal sheet has its own Hide Keyboard and Stop buttons.
- **AOK Settings**: drawer → **AOK Settings** opens the existing settings screen.
  The residual Workspace desktop is disabled and its switch/quick action is
  hidden in IDE mode.
- **Automatic pacman repair**: after the bundled Arch image is loaded, iIDE runs
  `sh /AOK/fixes/arch/fix-pacman.sh` once per process.  The environment manager
  forces it again before package operations if needed.
- **Terminal theme**: the default theme is **Tokyo Night** (Settings → Themes
  still lets you choose another one).
- **Chinese UI**: the existing AOK string catalogue is extended with Simplified
  and Traditional Chinese entries for the new iIDE surfaces; the rest of the
  app keeps its existing translations.
- **Unsigned CI output**: only the unsigned `.ipa` and `xcodebuild-ide.log` are
  uploaded.  There is no `.app` zip and no signing step.

## What was added

| Path | Purpose |
| --- | --- |
| `app/IDE/IDEHost.h/.m` | The only Objective-C boundary. Makes the IDE root, exposes backend name/ABI, runs a guest command, installs Arch, and presents the existing Terminal / Filesystems screens. |
| `app/IDE/ISHIDERootViewController.swift` | The `UIHostingController` that `SceneDelegate` creates via `NSClassFromString`. |
| `app/IDE/IDERootView.swift` | SwiftUI shell: editor-first screen, mobile drawer, files, output, backend and about sheets. |
| `app/IDE/IDEProjectModel.swift` | Project file I/O, debounced saving, backend refresh, first-run Arch import and one-shot command execution. |
| `app/IDE/IDELanguages.swift` | File-extension to Tree-sitter language mapping, display names and file/language icons. |
| `app/IDE/IDEEnvironments.swift` | One-tap Arch language environment install/uninstall/check UI, opening a live half terminal. |
| `app/IDE/RunestoneEditor.swift` | `UIViewRepresentable` wrapper around Runestone `TextView`. |
| `app/IDE/IDETheme.swift` | Self-contained dark theme (no asset-catalogue lookup). |
| `app/Roots.m` | Adds the bundled `archlinuxarm64` catalogue entry (iIDE-Arch) and prefers it as the fallback default when installed. |
| `app/AppDelegate.m` | When the IDE is enabled, does not auto-create the AOK Native root on a fresh install; `IDEProjectModel` imports the bundled Arch image automatically instead. |
| `app/SceneDelegate.m` | Cold launch goes to the IDE unless diagnostics/recovery/an explicit activity/Workspace/Wayland/“choose filesystem” asks for something else. |
| `fs/proc/iSH-AOK-Bridging-Header.h` | Imports `IDEHost.h` for the Swift target. |
| `iSH-AOK.xcodeproj/project.pbxproj` | Adds the Runestone Swift package and the IDE sources to the existing app target. |
| `.github/workflows/ide-unsigned.yml` | Unsigned GitHub Actions build and artifact upload. |

No new Xcode target was created. The IDE is a new root view controller inside
the existing `iSH-AOK` app target. That is the smallest plausible integration:
the guest, roots, terminal, App Group container and entitlements are already
wired up there.

---

## Build

The canonical build is the workflow:

```text
Actions → Build iIDE (unsigned) → Run workflow
```

It runs on `macos-15`, checks out submodules, installs meson/ninja/llvm/lld,
builds the existing `libish`/`libfakefs`/`libish_emu` products, resolves the
Runestone Swift package, then runs:

```bash
xcodebuild build \
  -project iSH-AOK.xcodeproj \
  -scheme iSH-AOK \
  -configuration Release \
  -arch arm64 -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  PROVISIONING_PROFILE_SPECIFIER="" \
  AOK_REFUSE_LOCKDOWN=NO
```

The workflow checks that `archlinuxarm-minirootfs-latest-aarch64.tar.xz` is in
the repository root before building; it is the bundled default filesystem and
must be committed (it is about 83 MB).

The workflow publishes only two artifacts: an unsigned `iIDE-unsigned-<sha>.ipa`
(the `iIDE.app` bundle under `Payload/`) and `xcodebuild-ide.log`. **The IPA is
not installable as-is.** Re-sign it with AltStore/SideStore/Sideloadly or your
own certificate.

The Runestone dependency is the upstream GitHub repository at **exact version
0.5.2**, not the `Runestone-0.5.2/` folder in this checkout. That keeps the CI
workflow reproducible from a clean clone without committing a 67 MB vendored
tree. If you need an offline/local-package build, replace the
`XCRemoteSwiftPackageReference` in `iSH-AOK.xcodeproj/project.pbxproj` with a
local package reference to `Runestone-0.5.2`.

---

## First run and backend

1. Launch the app. With the IDE enabled, a fresh install opens on the editor,
   not the session shell.
2. On first appearance the IDE automatically imports the bundled
   `archlinuxarm-minirootfs-latest-aarch64.tar.xz` from the app bundle, sets it
   as the default root, and shows progress in the banner. There is no network
   download. After the import the app opens a half-height terminal and runs
   `sh /AOK/fixes/arch/fix-pacman.sh`, so the keyring/configuration work is visible.
3. If the automatic import is still running when Terminal is tapped, the app
   shows a preparation alert and opens the terminal as soon as the filesystem
   is ready. Drawer → **Terminal** then runs `startNewSession` explicitly, so
   the "Starting terminal..." overlay is replaced by a real prompt.
4. Drawer → **Backend** can install Alpine, Devuan, a custom archive, or another
   cached root. The Filesystems screen has a close button when opened from the
   drawer.
5. Drawer → **Files** manages files in the current project.

The app group container directory `AOK/persist/ide/iIDE` is mounted in the
guest at `/AOK/persist/ide/iIDE`. The editor and the shell therefore agree on
the file contents. The starter file is `main.sh`; the default Run command is `sh main.sh` and
can be changed in **Run Settings**. It uses only a POSIX shell, so it runs on
Arch, Alpine, Devuan and the native backend without extra packages. To use
Python, install it with `pacman -S python` (Arch) and set the Run command to
`python3 main.py`.

### Disabling the IDE

The cold-launch switch is a preference, not a compile-time flag:

```bash
# from the guest / a test tool, or Xcode scheme arguments
defaults write <bundle-id> ISHIDEEnabled -bool NO
```

With `ISHIDEEnabled = NO`, launch behavior is the classic AOK-Workstation
behavior (terminal/workspace, and Native root provisioning on an empty
install). The IDE is still reachable in code through `ISHIDEMakeRootViewController`,
but there is intentionally no debug menu entry in this MVP.

---

## Mobile UX decisions

- **Editor first, full screen.** The file name, backend and Run button are in a
  44 pt top bar; the actual editor fills the rest of the screen.
- **Drawer, not tabs.** A left drawer with large 48 pt rows: Editor, Files, New
  File, Terminal, Run Settings, Environments, Backend, AOK Settings, About.
  Tapping the scrim closes it.
- **A Run opens a live terminal.** The Run button and the chevron beside it are
  one control. Run types the automatically selected command into a half-height
  terminal, so output streams and the shell stays usable. The chevron stores a
  custom command or restores automatic detection.
- **Environment work is visible.** Install/uninstall/check and the first-run
  pacman repair open the same half-height terminal. Stop sends Ctrl-C; Hide
  Keyboard dismisses the keyboard without closing the session.
- **Keyboard control.** The editor top bar has its own Hide Keyboard button.
- **Autosave with a short debounce.** Switching files, backgrounding, and
  leaving the app flush pending edits.

This is a phone-comfortable shell, not a desktop UI squeezed onto a phone: the
drawer and sheets are thumb-reachable, and the keyboard is Runestone's own
`UITextInput` implementation.

---

## Architecture and data flow

```text
SceneDelegate
  └─ ISHIDEMakeRootViewController()          (IDEHost.m)
       └─ ISHIDERootViewController            (SwiftUI host)
            └─ IDERootView
                 ├─ RunestoneEditor            (Runestone TextView)
                 ├─ IDEProjectModel            (files + backend state)
                 ├─ Files / Environments / Backend / Run Settings sheets
                 ├─ RunestoneEditor + TreeSitterLanguages
                 └─ IDEOpenTerminalCommand() ──┐
                                               │
TerminalViewController / shell ────────────────┴─► iSH-AOK kernel/guest
Roots.instance ──────────────────────────────────► rootfs install / default root
```

The IDE never touches the kernel directly. `IDEHost.m` is a thin adapter over
already-supported app APIs:

- `ISHGuestCommandRunner` for one-shot execution (boot on demand, background
  assertion, suspend guard).
- `Roots` for catalog choices, import and default-root selection.
- `RootsTableViewController` and `TerminalViewController` for the two borrowed
  screens.
- `ContainerURL()` / `AOK/persist` for shared files.

### Why the project files live under `/AOK/persist`

`/AOK/persist` is the only stable, host-backed directory that every guest root
sees, and it survives root reinstalls. Putting the IDE project there means:

- the editor's `FileManager` writes and the shell's `cd` see the same bytes;
- a different backend image still sees the project;
- no extra File Provider or document-picker entitlement is involved.

A future multi-project workspace can add a project list under the same
directory without changing the execution path.

---

## Known limitations / next steps

These are intentionally out of scope for the feasibility build:

1. **Run/environment output is a terminal session.** It is streamed and
   interactive, but it is not a structured build log or a per-task console; the
   environment manager cannot parse exit status after the sheet closes.
2. **Highlighting is extension-based.** Python, Bash, C, JavaScript, JSON, HTML,
   Rust, Go, Java and YAML have queries; other languages fall back to plain text.
   There is no LSP, completion or semantic navigation yet.
3. **No tabs / split view.** One project, one open file. Add a tab model in
   `IDEProjectModel` and a strip between the top bar and editor.
4. **No LSP / debugger / Git UI.** Those would use the same guest-command
   adapter or a dedicated socket; the backend is a full Linux userland.
5. **The bundled Arch image makes the app larger.** `archlinuxarm-minirootfs-latest-aarch64.tar.xz`
   is about 83 MB and is copied into the app bundle by the "Download Root"
   phase. It is not downloaded at runtime.
6. **Installing a backend does not hot-swap the running guest.** The default
   root changes; the booted root remains until the app is restarted. The UI
   says so.
7. **The IDE root is not persisted as a Workspace layout.** This MVP uses a
   single new root view controller, not the Workspace app/window system.
8. **The environment manager is package-level.** It installs/removes the Arch
   packages listed in `IDEEnvironments.swift`; it does not pin versions, create
   virtualenvs/toolchains, or manage per-project SDKs yet.
9. **No XCUITest for the IDE yet.** Add one to `iSH-AOKUITests` once the first
   signing-capable test run is available.

---

## Debugging checklist for the next person/LLM

- If the app opens the terminal instead of the IDE, check
  `ISHIDEShouldLaunchAsDefault()` and `ISHIDEEnabled` in `NSUserDefaults`, then
  confirm `SceneDelegate` reached the `scene.rootController.ide` breadcrumb.
- If the IDE window is blank, confirm `ISHIDERootViewController` is linked
  (`NSClassFromString` in `IDEHost.m`); the fallback should open Terminal.
- If Runestone does not compile, check that the Swift package is resolved at
  0.5.2 and that `Runestone` is in the app target's *Frameworks* phase and
  *Package Product Dependencies*.
- If the editor has no Run button, check `IDEHasBackend()`; with no root, the
  button is disabled and the setup banner is shown.
- If the terminal overlay stays on “Starting terminal...”, check that the
  presenter calls `-[TerminalViewController startNewSession]`. Presenting the
  storyboard alone does not create a session; `IDEPresentTerminal` in
  `IDEHost.m` does this after the modal finishes presenting.
- If the Filesystems sheet has no way out, check
  `-[RootsTableViewController _installModalCloseButtonIfNeeded]` and the close
  button on `IDECloseNavigationController`.
- If command output is empty but status is 0, that is a successful silent
  command; the app substitutes `(no output)`.
- If the bundled Arch import fails, use **Manage installed filesystems…** and
  try the bundled Alpine 3.24.2 root to separate importer problems from the
  Arch image itself.

---

## License notes

Runestone is MIT-licensed. The iSH-AOK components keep their existing licenses
(GPLv3 for the emulator/kernel; see `LICENSE.md`, `LICENSE.IOS` and
`docs/gpl-source-offer.md`). The IDE files added here are part of this tree and
follow the repository's existing licensing.
