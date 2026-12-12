# AOK IDE — feasibility build

This is a deliberately small, end-to-end proof that the two codebases in this
repository can be combined into an iPhone/iPad IDE:

- **Editor:** [Runestone](https://github.com/simonbs/Runestone) 0.5.2, through a
  local SwiftUI wrapper (`app/IDE/RunestoneEditor.swift`).
- **Backend:** the existing **iSH-AOK** guest. The IDE does not emulate anything
  itself; it asks the app's existing boot path and `ISHGuestCommandRunner` to
  run commands in the guest.
- **Build:** GitHub Actions only. There is no local build step in this design.
  The workflow builds an **unsigned** `.app`; signing is deliberately not part
  of CI.

> Status: feasibility / MVP. The intended target is the unsigned workflow
> below; run it in Actions before treating this as a verified green build. The
> design opens on the editor, can install an Arch Linux ARM (aarch64) rootfs,
> runs one command per Run tap, and borrows the existing terminal and
> filesystem manager from AOK-Workstation. It is not a full IDE (no LSP,
> debugger, multi-project workspace, tabs, or Git UI yet).

---

## 中文快速说明

- 应用默认直接进入 **编辑器**（Runestone），不再先落在终端。
- 抽屉（左上角菜单）里可以进入 **Terminal**、**Files**、**Run Settings**、**Backend**。
- 推荐后端是 **Arch Linux ARM (aarch64)**；首次启动显示安装提示，约 831 MB。也可以从
  Backend → “Manage installed filesystems…” 安装 Alpine、Devuan 或自定义 rootfs。
- IDE 项目文件放在 App Group 的 `AOK/persist/ide/AOKIDE`，对应 guest 内的
  `/AOK/persist/ide/AOKIDE`；编辑器保存的文件和终端里看到的是同一份。
- 运行按钮执行 **Run Settings** 里的命令（默认 `sh main.sh`；起始文件是 `main.sh`，不依赖额外语言包），输出显示在 Output 面板。
- 所有编译都在 GitHub Actions 完成，产物是 **未签名** 的 `.app` zip 和 `.ipa`；安装前需要自行重签名。
- 关闭 IDE、恢复原启动方式：在 `NSUserDefaults` 写入 `ISHIDEEnabled = NO`。
- 包名/Bundle ID 已改为 `com.aokide.ide`，App Group 为 `group.com.aokide.ide`，显示名称为 **AOK IDE**，可与原版 AOK/iSH 同时安装。

## App identity

The IDE is a separate install from the original AOK-Workstation / iSH-AOK app:

| Item | Value |
| --- | --- |
| App bundle identifier | `com.aokide.ide` |
| App Group | `group.com.aokide.ide` |
| File Provider extension | `com.aokide.ide.FileProvider` |
| Home Screen name | `AOK IDE` |

The Xcode target, scheme and product file are still named `iSH-AOK` on purpose:
the existing meson/Xcode scripts, scheme and workflow paths keep working, while
iOS sees a different bundle identifier, so both apps can be installed side by
side without sharing roots, sessions or the App Group container. If the
internal product name is changed later, update
`.github/workflows/ide-unsigned.yml` and `tools/dev-ipa.sh` at the same time.

## What was added

| Path | Purpose |
| --- | --- |
| `app/IDE/IDEHost.h/.m` | The only Objective-C boundary. Makes the IDE root, exposes backend name/ABI, runs a guest command, installs Arch, and presents the existing Terminal / Filesystems screens. |
| `app/IDE/ISHIDERootViewController.swift` | The `UIHostingController` that `SceneDelegate` creates via `NSClassFromString`. |
| `app/IDE/IDERootView.swift` | SwiftUI shell: editor-first screen, mobile drawer, files, output, backend and about sheets. |
| `app/IDE/IDEProjectModel.swift` | Project file I/O, debounced saving, backend refresh and one-shot command execution. |
| `app/IDE/RunestoneEditor.swift` | `UIViewRepresentable` wrapper around Runestone `TextView`. |
| `app/IDE/IDETheme.swift` | Self-contained dark theme (no asset-catalogue lookup). |
| `app/Roots.m` | Adds an `archlinuxarm64` catalogue entry and prefers it as the fallback default when installed. |
| `app/AppDelegate.m` | When the IDE is enabled, does not auto-create the AOK Native root on a fresh install, so the IDE can show its backend setup flow. |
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
Actions → Build IDE (unsigned) → Run workflow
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

The artifact contains an unsigned `AOK-IDE-unsigned-<sha>.zip` (the bare
`iSH-AOK.app`), an unsigned `AOK-IDE-unsigned-<sha>.ipa` (the same bundle under
`Payload/`), and the xcodebuild log. **Neither app is installable as-is.**
Re-sign it with AltStore/SideStore/Sideloadly or your own certificate.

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
2. The first-run banner says **Install a Linux backend**.
3. Drawer → **Backend** → **Install Arch Linux ARM (aarch64)**. The image is
   about 831 MB and is downloaded by the existing `Roots` download machinery.
   Alternatively use **Manage installed filesystems…** to install Alpine,
   Devuan, a custom archive, or a cached root.
4. After installing, Arch is set as the default root. Quit and reopen the app
   to boot it. The status bar then shows the booted filesystem and its ABI.
5. Drawer → **Terminal** opens the real AOK terminal. Drawer → **Files** manages
   files in the current project.

The app group container directory `AOK/persist/ide/AOKIDE` is mounted in the
guest at `/AOK/persist/ide/AOKIDE`. The editor and the shell therefore agree on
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
  File, Terminal, Run Settings, Backend, About. Tapping the scrim closes it.
- **One action per screen.** Files is a sheet; output is a sheet; backend is a
  sheet. Nothing nests more than one level.
- **No local compilation.** “Run” is a headless `shell -c` call into the guest
  via the existing `ISHGuestCommandRunner`. Output is captured and shown; it is
  not a streaming terminal. Use the Terminal drawer for interactive work.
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
                 ├─ Files / Output / Backend / Run Settings sheets
                 └─ IDEOpenTerminal()  ───────┐
                                              │
ISHGuestCommandRunner ────────────────────────┴─► iSH-AOK kernel/guest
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

1. **Output is not streamed.** `ISHGuestCommandRunner` returns after the
   command finishes (capped at 256 KB). For builds/tests, use the Terminal.
   Next step: a pty-backed output view or the existing LLM tool runner with
   incremental callbacks.
2. **No syntax highlighting yet.** Runestone is used in plain-text mode. The
   package already ships `PocketIDELanguages` and `TestTreeSitterLanguages`;
   wire a language by extension (`TextViewState(text:theme:language:)`) and add
   the product to the target.
3. **No tabs / split view.** One project, one open file. Add a tab model in
   `IDEProjectModel` and a strip between the top bar and editor.
4. **No LSP / debugger / Git UI.** Those would use the same guest-command
   adapter or a dedicated socket; the backend is a full Linux userland.
5. **Arch download is large and HTTP-redirected.** The official redirector
   currently points at an HTTP mirror. `Info.plist` already allows arbitrary
   loads; if that policy is tightened, the download will need an HTTPS mirror
   or a download proxy.
6. **Installing a backend does not hot-swap the running guest.** The default
   root changes; the booted root remains until the app is restarted. The UI
   says so.
7. **The IDE root is not persisted as a Workspace layout.** This MVP uses a
   single new root view controller, not the Workspace app/window system.
8. **No XCUITest for the IDE yet.** Add one to `iSH-AOKUITests` once the first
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
- If command output is empty but status is 0, that is a successful silent
  command; the app substitutes `(no output)`.
- If Arch install fails, use **Manage installed filesystems…** and try a
  smaller bundled root (Alpine 3.24.2 is shipped) to separate network/mirror
  problems from importer problems.

---

## License notes

Runestone is MIT-licensed. The iSH-AOK components keep their existing licenses
(GPLv3 for the emulator/kernel; see `LICENSE.md`, `LICENSE.IOS` and
`docs/gpl-source-offer.md`). The IDE files added here are part of this tree and
follow the repository's existing licensing.
