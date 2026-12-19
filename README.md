<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/icon/readme-dark.png">
  <img width="128" alt="Pengki's five-colour glass ring with a bite out of the blue segment, on a faint grid" src="docs/icon/readme-light.png">
</picture>

# Pengki

Formerly DevSweep.

See how much space developer caches take up on your Mac, and clean what you
choose. A SwiftUI app and a command line tool, `pengki`, for macOS 26 on
Apple silicon.

**[Download for Mac](https://github.com/JaviLorbada/pengki/releases/latest)** · macOS 26 on Apple silicon

[![CI](https://github.com/JaviLorbada/pengki/actions/workflows/ci.yml/badge.svg)](https://github.com/JaviLorbada/pengki/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/JaviLorbada/pengki?include_prereleases&sort=semver)](https://github.com/JaviLorbada/pengki/releases)
![macOS 26 on Apple silicon](https://img.shields.io/badge/macOS-26_on_Apple_silicon-blue)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
  <img alt="The Pengki window: a ring of what each cache holds, the items to clean, and the inspector for DerivedData" src="docs/screenshot-light.png">
</picture>

## Why

Pengki began as `devclean`, a bash script in my dotfiles for when Xcode's
leftovers filled the disk. Then every branch got its own worktree, and
every worktree its own `.build` and DerivedData. On my Mac today Pengki
finds 64 GB it can give back, 35 GB of it in twelve `.build` folders. It
also shows an iOS 18.5 simulator runtime taking 18 GB on its own. It moves
what you pick to the Trash, where Put Back can restore it, and never
touches what git tracks.

### Why the name

This app used to be called DevSweep, like at least eight others that clean
developers' disks. I wanted a name of its own and chose pengki, the woven
bamboo dustpan of Indonesia and Malaysia. A dustpan only takes what you
sweep into it, and this app only cleans what you choose.

## What it does

- **Shows where the space went:** Xcode's DerivedData, old Device Support,
  SwiftPM, Homebrew, npm, Gradle, your projects' `node_modules`, Pods and
  Cargo `target` folders, and more, as a ring or as blocks.
- **Cleans what you mark**, to the Trash by default, with Put Back.
- **Cleans part of an item:** tick single DerivedData projects or build
  folders, and keep the rest.
- **Points at the rest:** installed Xcodes, simulator runtimes, every
  simulator and what its data takes, Android Studio's SDK and emulators,
  and git worktrees, with what looks unused flagged. Remove a runtime, a
  simulator or a worktree from there, after it asks.
- **Keeps an eye out:** a menu bar item with the free space, a daily scan,
  and a notification when DerivedData has grown a lot.
- **Works from the terminal too:** `pengki` reports the same items and
  cleans them with `--run`.

## Safety first

Pengki deletes only caches that tools rebuild or download again, and it is
built to err on the side of keeping things.

- **Report by default.** `pengki` on its own only reports. It deletes only
  with `--run`, after asking; without a terminal to ask in, it needs `--yes`.
  The app only cleans when you press Clean.
- **Trash by default.** The app moves what it cleans to the Trash, with Put
  Back on each item. Deleting for good is a setting, and asks first.
- **Inside your home folder only.** A folder is acted on only if it is a
  directory, is not itself a symlink, and resolves strictly inside your home
  folder. Each one is checked again right before it goes; one that changed
  since the scan is skipped with a warning.
- **Never what git tracks.** Build folders are removed only when git provably
  tracks nothing in them. Any doubt keeps the folder.
- **Never a repository inside, unasked.** A build folder that holds a git
  repository, like a dependency cloned into `node_modules`, gets a yellow
  warning in the app, which asks before cleaning it, and `pengki` keeps it
  with a warning: your project's repository ignores the folder, so it can't
  see that clone's edits or commits. The clones SwiftPM and Xcode make of
  your packages don't count, wherever a build puts them: each sits in a
  `checkouts` folder next to the `repositories` it came from, and resolving
  the packages clones it again.
- **Your projects' installs are yours to tick.** `node_modules`, Pods and
  Cargo `target` folders never start ticked in the app: a project needs
  `npm install`, `pod install` or a full build before it runs again. On the
  command line, `--run` deletes them with the rest of the report; add
  `--skip node-modules,cocoapods-pods,cargo-builds` to keep them.
- **Not while Xcode runs.** Cleaning the Xcode items or shared package
  checkouts waits until Xcode and Simulator have quit. Pengki asks to quit
  them for you.
- **Worktrees only with nothing to lose.** Pengki removes a git worktree
  only when you ask, with git's own `git worktree remove`, and only when it
  has no uncommitted changes and a branch holds every commit in it. The
  branch stays.
- **Simulators only when you ask.** Pengki deletes or erases a simulator,
  or all the shut-down ones Xcode made for previews and tests, only when you
  ask from the Simulators screen.
- **Simulator runtimes only when you ask.** The app removes one, with
  Apple's own `xcrun simctl runtime delete`, only from the Simulator
  runtimes screen and after asking. The command line tool never does.
- **Never touched:** Xcode Archives (their dSYMs symbolicate crash reports),
  installed Xcodes, Android Studio and its SDK and emulators, build folders
  tracked in git, and any other file outside your home folder. Xcodes and
  Android Studio's files are listed with their sizes, for you to remove.
- It never runs as root.

If Pengki ever deletes, or would delete, something it shouldn't, please
report it privately, as [SECURITY.md](SECURITY.md) describes.

## What it cleans

| Item | What | Where |
|---|---|---|
| `derived-data` | Xcode's build products, indexes and shared caches | `~/Library/Developer/Xcode/DerivedData`, or Xcode's custom location inside home |
| `compile-cache` | Compilation caches Xcode builds share outside DerivedData | `~/Library/Caches/*/CompilationCache.noindex` |
| `simulators` | Simulators whose runtime is gone | removed by `xcrun simctl delete unavailable` |
| `device-installs` | Cached app installs for physical devices | the CoreDevice cache in `~/Library/Containers` |
| `device-support` | Device debug symbols, except the newest per device model | `~/Library/Developer/Xcode/<OS> DeviceSupport` |
| `swiftpm-cache` | SwiftPM's shared package clones | `~/Library/Caches/org.swift.swiftpm` |
| `source-packages` | Package checkouts and artifacts Xcode builds share | `~/Library/Caches/*/SourcePackages` with `checkouts`, `repositories` and `artifacts` |
| `swiftpm-builds` | `.build` folders next to a `Package.swift` | your project folders |
| `xcode-builds` | `build` folders holding Xcode output | your project folders |
| `gradle-builds` | `build` folders next to a Gradle build file | your project folders |
| `cocoapods-pods` | `Pods` folders next to a `Podfile.lock` | your project folders |
| `cargo-builds` | `target` folders next to a `Cargo.toml` | your project folders |
| `node-modules` | `node_modules` folders next to a `package.json` | your project folders |
| `npm-cache` | npm's download cache | `~/.npm/_cacache`, `~/.npm/_npx` |
| `homebrew` | Old versions and downloads | removed by `brew cleanup` |
| `tool-caches` | CocoaPods, Carthage, Sourcery, Playwright and JetBrains Toolbox downloads; Playwright MCP's browser profiles stay | `~/Library/Caches` |

Project folders default to `~/Developer`, `~/Development`, `~/dev`,
`~/Documents/Workspace` and `~/Projects`; Settings changes them. A build
folder inside another one, like a `node_modules` in Gradle's `build` folder
or a `.build` in Cargo's `target`, or one inside a Python `.venv`, belongs
to the folder around it and isn't listed on its own.

## Install

Pengki needs macOS 26 on a Mac with Apple silicon.

Download it from the [releases page](https://github.com/JaviLorbada/pengki/releases):
`Pengki-<version>.zip` holds the app, `pengki-<version>-macos.zip` the
command line tool.

Both are signed with Developer ID and notarized by Apple, so they open like
anything else you download. Move Pengki to Applications, and `pengki`
to a folder on your `PATH`, like `~/.local/bin`.

From then on the app updates itself: choose Check for Updates… in the
Pengki menu, or let it look every six hours, which it asks about on its
second launch. The command line tool doesn't; download its new zip from the
releases page.

Updating from DevSweep, the app's name before 0.10.0, renames its file to
Pengki.app where it is, the first time the new version opens. Its settings
and Open at login carry over. In a folder your account can't change, it
keeps the old file name and works the same. The command line tool was
called `devsweep`; put `pengki` in its place.

### From source

```bash
git clone https://github.com/JaviLorbada/pengki.git && cd pengki
make app                       # builds build/Pengki Dev.app
Scripts/install-cli.sh         # links pengki into ~/.local/bin
```

## Using the app

- **Scan and clean.** Pengki scans when it opens. Mark items and press
  Clean, or click Clean on a single row.
- **Keep part of an item.** Select DerivedData and tick single projects, or
  a shared cache, in the inspector, then clean just those. Build folders
  work the same way. A project can go while Xcode is open, after a question.
- **See what holds a repository.** A build folder that holds a git
  repository counts with its item, with a yellow warning under the row, and
  its inspector lists it under Kept, with its size and where the repository
  sits, to tick and clean on its own. An item holding one never starts
  ticked, and cleaning it asks first.
- **Look at what it won't clean.** The sidebar's Also worth a look lists
  installed Xcodes, simulator runtimes, simulators, Android Studio's files
  and git worktrees, with their sizes, flagging what looks unused. A runtime
  can be removed from there after confirming, and a worktree when nothing in
  it would be lost.
- **See where simulators take space.** Simulators lists each simulator with
  its runtime, state, size and last use, and flags the ones unused for as
  long as Settings says, as it flags runtimes. The ones Xcode makes on its
  own, for SwiftUI previews and for running tests in parallel, are listed
  apart. You can delete a shut-down simulator from its inspector after
  confirming. Its apps and data go with it for good. Or erase all its
  content and settings: its apps, data and settings go, and the device
  stays. Delete All, on the previews and tests card, deletes every one of
  those that's shut down and names the booted ones it leaves; Xcode makes
  new ones when it needs them. The screen marks simulators whose runtime is
  gone and shows what removes them.
- **Find worktrees.** Pengki lists the worktrees of the repositories in
  your project folders, wherever the worktrees are. If a tool keeps its
  worktrees in a folder of its own, add that folder as a project folder.
- **Settings** has your project folders, items to skip, when something
  counts as unused, whether to clean to the Trash, scanning on opening, the
  menu bar item, the Dock icon and opening at login.
- **The menu bar item** shows the free space and keeps Pengki running after
  you close the window, so it can scan once a day. Turn off Show in Dock
  and, once its windows close, Pengki is in the menu bar only; the
  item's panel has About, Check for Updates…, Settings… and Quit. When the
  automatic check finds an update, an orange dot sits in the item's ring
  until you look at it, and the same dot leads Update Available… at the top
  of the panel; no update window opens on its own. When updates download on
  their own, the row reads Install Update and Relaunch once the download is
  done. Turn on Open at login and it starts when you log in, waiting in the
  menu bar without its window, so the daily scan carries on after a restart.
- **Shortcuts and Spotlight** have two of Pengki's actions: Scan opens
  the window and starts a scan, and Get Reclaimable Space says how much
  the last scan found, without scanning again. Use them in a shortcut or
  an automation, or type their names in Spotlight.
- **The keyboard, VoiceOver and Increase Contrast** work on the Overview:
  Tab stops at each item and inspector line, VoiceOver reads each one once
  with its actions, and Increase Contrast makes the charts and the muted
  text stronger.
- **Report a problem or suggest an idea** from the Help menu. It opens the
  issue form on GitHub, with the versions filled in, for you to finish and
  send.

| Shortcut | |
|---|---|
| ⌘R | Scan again |
| ⌘1, ⌘2 | Show the ring, or the blocks |
| ⌥⌘I | Show or hide the inspector |
| Tab, Space | Move through the items, selecting each, and the inspector's lines; mark the one focused |

## Using the command line

```bash
pengki                            # report only
pengki --run                      # clean the items in the report, after asking
pengki --skip homebrew,npm-cache --projects ~/Code:~/Work
pengki --help
pengki --version                  # the version and build, for a bug report
```

`PENGKI_PROJECT_DIRS` and `PENGKI_APPLICATIONS_DIRS` set the project and
applications folders (their names from before the rename,
`DEVSWEEP_PROJECT_DIRS` and `DEVSWEEP_APPLICATIONS_DIRS`, still work), and
`NO_COLOR` turns colors off. The report also lists installed Xcodes,
simulator runtimes and the git worktrees it found, with the command that
removes a runtime it flags or a worktree with nothing to lose.

## Privacy

Pengki collects nothing, and makes one network connection: the app's
update check. It asks GitHub for the appcast of Pengki's latest release,
`https://github.com/JaviLorbada/pengki/releases/latest/download/appcast.xml`,
sending only the app's version, never a profile of your Mac. It checks every
six hours only if you allow it, which it asks on its second launch; Check
for Updates… in the Pengki menu checks when you choose it. To turn the
automatic check off, untick "Check for updates automatically" in Settings >
General.
The command line tool makes no network connections.

It reads folders in your home folder, and runs a few developer tools to
find and clean what they own: `xcrun simctl`, `xcode-select`, `defaults`
(to read where Xcode keeps DerivedData), `brew` and `git`, and the command
line tool also `pgrep`, to see whether Xcode runs. It keeps its last scan
in `~/Library/Application Support/Pengki` and its settings in its
preferences. Help > Report a Problem… and Suggest an Idea… only open
GitHub's issue form in your browser. The link carries Pengki's
version, and for a problem the macOS version, so GitHub sees those when
the page opens; no issue is created unless you submit the form.

## Questions

**macOS asks whether Pengki may access data from other apps.** That's the
device install cache, which lives inside Apple's CoreDevice container.
Allow it to measure and clean that cache, or skip "Device install cache" in
Settings.

**Why does it ask to quit Xcode?** Xcode writes to DerivedData and its
caches while it runs, so those wait until Xcode and Simulator have quit.
Pengki asks them to quit for you, and Xcode asks to save your work first.

**Why does an installed Xcode show 3.7 GB when Finder says 9 GB?** Xcode's
files are stored compressed. Pengki counts what removing them would free,
the way `du` does.

**Where does what I clean go?** To the Trash, unless you turned that off in
Settings, and Put Back returns it until you empty the Trash. Caches come
back as you build, resolve packages or download again.

## Uninstalling

1. Quit Pengki, and move it to the Trash.
2. Remove what it keeps: `~/Library/Application Support/Pengki` (and
   `DevSweep`, from before the rename), the update check's cache in
   `~/Library/Caches/com.javilorbada.devsweep` and
   `~/Library/HTTPStorages/com.javilorbada.devsweep`, and its settings with
   `defaults delete com.javilorbada.devsweep`. The bundle id keeps the old
   name, so updates and settings carry over.
3. Remove the `pengki` tool, or run `Scripts/install-cli.sh --uninstall`
   if you linked it from a checkout.

## For developers

```bash
make build        # the kit, the tool and the app
make test         # Swift Testing, in parallel
make lint         # SwiftFormat, SwiftLint, ShellCheck and actionlint, strict
make analyze      # unused imports and declarations (minutes)
make benchmark    # the tool's report timed on a large fake home (minutes)
make app          # build/Pengki Dev.app, beside the released app
```

- [docs/development.md](docs/development.md): requirements, the three test
  layers, recording and timing a scan, checking the window from a script.
- [docs/architecture.md](docs/architecture.md): how the kit and the app are
  built.
- [docs/parity.md](docs/parity.md): how the tool matches `devclean`, the bash
  script it started as.
- [docs/releasing.md](docs/releasing.md) and
  [docs/packaging.md](docs/packaging.md): releases, signing, notarizing and
  the app bundle.
- [docs/design.md](docs/design.md): how the app uses color and motion.
- [AGENTS.md](AGENTS.md): the rules for working on the code, and
  [CONTRIBUTING.md](CONTRIBUTING.md): issues and pull requests.

### How it's built

One Swift package: `PengkiKit` scans, measures and cleans; the
`pengki` command line and the app sit on it. The app is MVVM on
Observation: a view model per screen, shared models underneath, plain
values for the numbers and the words, and a coordinator that builds them.
The models take each other through small protocols, so each one is tested
with fakes in place of the others.

```mermaid
flowchart TB
  subgraph Views["Views · SwiftUI"]
    direction LR
    Screens["Overview · Xcodes · Runtimes<br/>Simulators · Worktrees · Android"]
    Chrome["Sidebar · header · inspector<br/>menu bar · Settings"]
  end

  subgraph ViewModels["View models · one per screen"]
    direction LR
    WindowVM[WindowViewModel]
    OverviewVM[OverviewViewModel]
    KeptVM[KeptFoldersViewModel]
    XcodesVM[XcodesViewModel]
    RuntimesVM[RuntimesViewModel]
    SimulatorsVM[SimulatorsViewModel]
    WorktreesVM[WorktreesViewModel]
    AndroidVM[AndroidViewModel]
    MenuBarVM[MenuBarViewModel]
    SettingsVM[SettingsViewModel]
  end

  subgraph Models["Shared models · one source of truth"]
    direction LR
    Scan[ScanModel]
    Cleaning[CleaningModel]
    Marks[MarksModel]
    Apps[RunningAppsModel]
    Updates[UpdatesModel]
    Dock[DockModel]
    Rename[AppRenameModel]
  end

  subgraph Kit["PengkiKit"]
    Engine
    Rules["Scanners · PathPolicy<br/>SizeMeasurer · cleaning"]
    Deps["Dependencies<br/>live, or fake in tests"]
  end

  Coordinator["AppCoordinator<br/>builds the models, hands each<br/>the others, wires their events"]
  Values["Tally · StatusText · CleanPrompt<br/>numbers and words, as plain values"]
  Seams["App seams<br/>preferences · last scan · notifications<br/>quitting · opening links · updates<br/>the Dock icon · bringing forward, quitting<br/>opening at login · the app's own file"]
  CLI["pengki<br/>command line"]
  Intents["App Intents<br/>Shortcuts · Spotlight · Siri"]
  Mac[("macOS<br/>files · Trash · simctl · brew · git")]
  GitHub[("GitHub<br/>the latest release's appcast")]

  Views -->|"read state, call methods"| ViewModels
  Views -->|"read state, call methods"| Models
  ViewModels -->|"through protocols"| Models
  Intents -->|"through protocols"| ViewModels
  Intents -->|"through protocols"| Models
  ViewModels -.-> Values
  Models -.-> Values
  Models -->|"async calls, scan events back"| Engine
  Models --> Seams
  Views -->|"the Help menu's links"| Seams
  Seams -->|"Sparkle: the update check"| GitHub
  CLI --> Engine
  Engine --> Rules
  Rules --> Deps
  Deps --> Mac
  Coordinator -.->|creates| ViewModels
  Coordinator -.->|creates| Models
```

Arrows point the way calls go; state comes back up through Observation.
[docs/architecture.md](docs/architecture.md) says what each type owns and
follows a scan and a clean through them.

In the code, each kind of piece has a folder under `Sources/PengkiApp`
(`App`, `Protocols`, `Intents`, `Models`, `ViewModels`, `Values`, `Views`,
and `System` and `Debug` for the app's own ways into macOS and development
builds), and the tests use the same folders. To read it, start at `App/AppCoordinator.swift`,
where everything is built and wired, then pick a screen's view model and
its test, which builds it with fakes.

## Support

To support Pengki: [GitHub Sponsors](https://github.com/sponsors/JaviLorbada)
or [Ko-fi](https://ko-fi.com/javilorbada).

## License

MIT. See [LICENSE](LICENSE).
