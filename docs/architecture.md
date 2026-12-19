# Architecture

One Swift package, three products:

| Target | What it is |
|---|---|
| `PengkiKit` | Scanning, measuring, the path policy, cleaning, the report. No AppKit except where a macOS API needs it (the Trash). |
| `pengki` | The command line tool on top of the kit. Run under the original script's name, `devclean`, it behaves as the bash script, byte for byte. |
| `PengkiApp` | The SwiftUI app: the window, Settings and the menu bar item. |

## The scan

`Engine` scans one home folder. `Engine.scan(_:)` returns an `AsyncStream<ScanEvent>`:
the project folders it searches, then each item `started`, its `progress` and
`finished`, `done` with the total, and then the extras (installed Xcodes and
simulator runtimes, and for the app every simulator) and, when the app asks
for it, what Android Studio keeps.
The command line scans one item at a time in report order (`ScanOptions.report`);
the app scans four at a time: the quick fixed folders first, then DerivedData
and the compilation caches, which count up from the start, then Homebrew and
the project folder searches (`ScanOptions.interactive`).

Each item has a `Scanner`: it lists the folders the item would delete, each
through the path policy, and measures them the way `du -sk` does. Groups the
scan lists without cleaning them, like the extras and Android Studio's, have
a `ListingScanner`: the same contract with a listing for a result, so a clean
step can be added later without touching the command line's items.

The shared compilation caches and package checkouts under
`~/Library/Caches` each have their own scanner and item. The shared package
checkouts appear under Swift packages. A cache inside the configured
DerivedData folder still counts with DerivedData.

`PathPolicy` is the safety rule in code: a path is acted on only when it is a
directory, not itself a symlink, and resolves strictly inside the resolved
home folder, checked when it is listed and again right before it goes.

Build folders in projects have two more checks. `GitTracking` lists one
only when git provably tracks nothing in it. `RepositorySearch` keeps one
that holds a git repository, a `.git` of any kind at any depth, since the
project's repository ignores the folder and can't see that clone's edits or
commits. In a `.build` or an Xcode `build` folder, the clones SwiftPM makes
as it resolves packages, and Xcode through it, don't count: each sits in a
`checkouts` folder next to the `repositories` it was cloned from, at any
depth (in `.build`, SourceKit-LSP's `.build/index-build`, or the
`SourcePackages` of any folder Xcode builds into), and resolving the
packages clones it again. The search runs inside the measurer's walk, which
goes on past the first `.git` to measure the kept folder, so no folder is
walked twice. The command line leaves a kept folder out with a warning; the
app's scan lists it with the others, flagged in the result's `kept`
(`ScanConfig.listsKeptFolders`), and warns at its row.

`ProjectSearch` walks the project folders once for every name it looks
for: pengki keeps out of every build folder, so each name's own walk would
go through the same folders. Under the script's name, whose search goes
inside `.build` and `target`, it walks once per name. It hands each folder
over as it finds it, so git is asked and the folder measured while the
walk goes on, and the item's count climbs from its first folder. The walk
stops only once every item waiting on it has stopped. The result is sorted
once all are in, so the report reads the same.

Deleting for good goes through `TreeRemover`, about twice as fast as
`FileManager` on a DerivedData folder: four threads share the walk, and each
directory's files go in the order of their inode numbers, which APFS
removes fastest. Every step starts from the folder's parent, opened once,
and refuses a symlink anywhere along the path (`O_NOFOLLOW_ANY`), so the
walk can't be led out of the folder; directories are listed with
`getattrlistbulk`, which gives each file's size for the progress as well.
Whatever it can't remove, `FileManager` tries again; when it can't either,
the walk's first errno says why. It goes in the outcome's `reasons` and the
unified log, the path private and the errno public. A clean tries each
folder that couldn't go once more after the item's others
(`ScanConfig.retriesFailedRemovals`), and the warning about one that
still couldn't says why in plain words, `Errno.explanation`
(`ScanConfig.explainsFailedRemovals`).

In code, a scan and a clean read like this:

```swift
let engine = try Engine(config: ScanConfig.fromEnvironment(environment),
                        dependencies: .live(environment: environment))
for await event in engine.scan() { ... }   // projectFolders, started, progress, warning,
                                           // finished, done, extras, android
let outcome = await engine.clean(result, mode: .trash)   // or .delete, with
                                                         // { bytes in } for progress
let restored = await engine.putBack(outcome)
```

## Seams

Everything with a side effect sits behind a protocol, so tests run it fake.
The kit's public entry points, `Engine.init(config:dependencies:)` and
`CommandLineSession.run(_:environment:dependencies:terminal:)`, take one
`Dependencies` value:

| Seam | Protocol | Live | In tests |
|---|---|---|---|
| Processes: simctl, brew, defaults, xcode-select, git | `SimctlClient`, `BrewClient`, `XcodeDefaultsReading`, `XcodeSelectReading`, `GitClient`, over `ProcessRunner` | Found through `PATH` | `FakeTools` records calls and answers |
| Spotlight's last-used dates (mdls) | `LastUsedDateReading` | `SpotlightLastUsedDates` | A dictionary |
| Running apps | `RunningAppsChecking` | `PgrepRunningApps`; the app's `WorkspaceRunningApps` | A set |
| The Trash | `TrashService` | `SystemTrash` | `FolderTrash`, a folder inside the temp home |
| Files: list, attributes, read, remove | `FileSystemAccess` | `LiveFileSystem` | The temp folder itself, or a recording fake |
| The time | `WallClock` | `SystemClock` | `FixedClock` |

`Dependencies.live(environment:)` builds the real one, and the app's
`Dependencies(app:runningApps:)` the same with `WorkspaceRunningApps` and, in
a debug build, a `FolderTrash` when `PENGKI_TRASH_FOLDER` names one.
`Tools.unavailable` is a machine with none of the tools, which the app's tests
use. The path policy
and the `du`-style measurer stay on the real disk on purpose: they are the
safety rule and the numbers the report must match, and each test gets its
own temp folder to run them against.

The app adds its own:

| Seam | Protocol | Live | In tests |
|---|---|---|---|
| Preferences | `PreferencesStore` | `UserDefaults.standard` | `InMemoryPreferencesStore` |
| The last scan | `ScanMemoryStore` (kit) | `ScanStore`, a JSON file in Application Support | `InMemoryScanStore`, or the file in a temp home |
| Notifications | `NotificationPoster` | `UserNotificationPoster` | `SilentNotificationPoster`, a recording poster |
| Quitting Xcode and Simulator | `AppQuitting` | `WorkspaceAppQuitter`, as choosing Quit would | `FakeDeveloperApps`, which also says what runs |
| Opening a page in the browser | `LinkOpening` | `WorkspaceLinkOpener`, the default browser | `RecordingLinkOpener`, which keeps the links |
| Updates | `AppUpdating` | `SparkleUpdater`, in a build with a feed; none in a development build | None, or `FakeUpdater`; screenshots use `StandInUpdater`, which checks nothing |
| The Dock icon | `DockIconShowing` | `ActivationPolicyDockIcon`, the app's activation policy | `FakeDockIcon`, which keeps what was asked |
| Bringing the app to the front, quitting it | `AppActivating` | `ApplicationActivator`, through `NSApplication` | `FakeActivator`, which keeps what was asked |
| Opening at login | `LoginItemRegistering` | `MainAppLoginItem`, `SMAppService.mainApp` | `FakeLoginItem`, which keeps what was asked |
| Renaming the app's own file, and opening the renamed copy | `AppBundleMoving` | `InstalledAppBundle`: `FileManager`, and a shell that opens the renamed copy once this one quits, in the background (`open -g`) at login | `FakeAppBundle`, which moves folders in a temp folder and keeps the relaunches |

No Swift test puts a stub on `PATH`; stubs on `PATH` live only in the bats
suite, which runs the built binary as a user would.

## The app

The kit is the domain and the data: its model types are the entities,
`Engine`'s methods the use cases, the scanners, `PathPolicy` and the cleaner
the rules, and `Dependencies` the ports, live or fake. The app is MVVM on
Observation, in four kinds of piece:

- **Shared models** hold what several screens read, once.
- **View models**, one per screen, hold what that screen owns.
- **Plain values** work out the numbers and the words, with nothing to observe.
- **`AppCoordinator`** builds them all and wires one model's events to the others.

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
Views call view models and shared models; view models call shared models;
only shared models call the kit, and only the kit touches macOS. No view
reads the coordinator: the scenes put its models in the environment with
`environment(models:)`, and each view takes only those it reads. Rows,
cells and ring segments take plain values. The App Intents, which
Shortcuts, Spotlight and Siri run, are the other way in: they call the
models and the window's view model through protocols, as view models do.

| Type | What it owns | Who uses it |
|---|---|---|
| `WindowViewModel` | The screen on show, Ring or Blocks, whether the inspector shows and where: docked, or floating once the window is too narrow; the sheet that lists a notice in full; and the window asked to open from outside it, which the window's scene opens. | Sidebar, header, the View menu, the window's scene |
| `OverviewViewModel` | The selected item, picking a family, the status line, the Clean buttons and Put Back. | Ring, Blocks, items list, inspector, Overview footer |
| `KeptFoldersViewModel` | The build folders a scan kept for their git repositories: the warning under their row, the inspector's list of them, and ticking one to clean it. | Items list, the inspector's Kept list |
| `XcodesViewModel` | The selected Xcode and the screen's subtitle. | Xcode versions |
| `RuntimesViewModel` | The selected runtime, its removal sheet, the subtitle. | Simulator runtimes |
| `SimulatorsViewModel` | The selected simulator and its delete or erase sheet, and the sheet that deletes all the previews and tests ones; the ones Xcode and Simulator show, apart from those Xcode made for previews and tests; the subtitle and what each card says. | Simulators |
| `WorktreesViewModel` | The selected worktree, its removal sheet, the subtitle, the git command. | Worktrees |
| `AndroidViewModel` | A selection for each Android screen, their lists and subtitles. | The three Android screens |
| `MenuBarViewModel` | An update that waits, Scan Now's title and whether it can start, Check for Updates…, bringing the app to the front once the window, Settings or About opens, Quit. | The menu bar item and its panel |
| `SettingsViewModel` | Open at login: the login item's status, read again whenever Settings shows since macOS keeps it, turning it on or off, Login Items when it waits on approval, and why a change failed. | Settings > General |
| `Removal` | One removal sheet's state: what is waiting, whether it runs, why it failed. | Runtimes, Simulators, Worktrees |
| `ScanModel` | The rows, one per item, and the scan that fills them; the listings, the free space, the last scan kept for the next launch. Only it changes the rows. Scanning, cleaning and removing a listing each require the others to be idle. | Every screen, the menu bar, `CleaningModel` |
| `CleaningModel` | A clean from the question to the end: quitting Xcode, confirming, the Trash or deleting, Put Back, cleaning parts, this session's totals, the notices. | Overview footer, items list, inspector, the window's alerts |
| `MarksModel` | What is ticked, items and parts, and the three biggest ticked by default. | Items list, inspector, `CleaningModel` |
| `RunningAppsModel` | Whether Xcode and Simulator are open, and quitting them. | `CleaningModel`, `SimulatorsViewModel`, the status line |
| `UpdatesModel` | Whether the build updates itself, Check for Updates…, the automatic checks, as Sparkle keeps them, and an update the automatic check found waiting. | The app menu, Settings, the menu bar |
| `DockModel` | Whether the app is in the Dock and the app switcher: which of the window and Settings are open, whether launching opened the window (not at login), and the two settings `DockIcon` decides it from. | The scenes, as the window and Settings open and close; the coordinator, as launching finishes |
| `AppRenameModel` | A copy updated from DevSweep, still called `DevSweep.app`: renaming it to `Pengki.app` in its folder and opening the renamed copy, or leaving it for a later launch when it can't; turning Open at login back on in the renamed copy if macOS lost it; a renamed copy opened in place of a launch at login launching as at login, its window closed until launching finishes. | The coordinator, as launching finishes; the window's scene, for whether it opens at launch |
| `Tally` | Row order, totals, each family's share, the ring's weights. | `ScanModel`, the charts, the sidebar |
| `StatusText` | The status lines, the subtitles' words, "3 minutes ago". | The view models, the menu bar |
| `CleanPrompt` | The questions' words, by name up to three and by count past that. | `CleaningModel`, the window's alerts |
| `AppCoordinator` | Builds everything; wires a scan's start and end to the marks, the selection and the growth check; the half-minute tick and the daily scan, which waits while a clean runs or waits on an answer; what launching does: renaming a copy still called DevSweep.app first, then the app to the front, or, at login, left in the background. | The app's scenes and menus |

State is `private(set)`. What a view binds stays settable (the screen, the
chart, the Trash toggle, an open sheet); everything else changes through a
method named for what it does: `select(_:)`, `askToRemove(_:)`,
`requestClean(_:)`.

### Protocols

The models and view models take each other through protocols, each named
for what its user reads and no more, and the App Intents take them the same
way.
`ScanResults`, `Navigation` and `Scanning` are `Sendable` for the intents,
which aren't on the main actor. `AppCoordinator` is the one place that
names the classes: it builds each model and hands it the real ones. A test
hands it fakes instead, so a view model's test needs no scan.

| Protocol | What it gives | Who conforms | Who takes it |
|---|---|---|---|
| `ScanResults` | The tally, the facts the status lines are written from, whether a clean holds the rows, and paths with a `~`. | `ScanModel` | `OverviewViewModel`, `MarksModel`, `KeptFoldersViewModel`, `ReclaimableSpaceIntent` |
| `Listings` | The Xcodes, runtimes, simulators, worktrees and Android lists; removing one runtime, simulator or worktree, erasing a simulator, and deleting several. | `ScanModel` | The Xcodes, runtimes, simulators, worktrees and Android view models |
| `ScanRows` | The rows as a clean changes them, and the lock that hands over the `Cleaner` when scanning, cleaning and listing removal are idle. | `ScanModel` | `CleaningModel` |
| `Cleaner` | Cleaning an item or some of its parts, and Put Back. | The kit's `Engine` | `CleaningModel`, only from `ScanRows.beginCleaning()` |
| `Marking` | The ticked parts, ticking or toggling one, whether they can be ticked while a scan or a clean runs, and clearing what was cleaned. | `MarksModel` | `CleaningModel`, `KeptFoldersViewModel` |
| `RunningApps` | Whether Xcode and Simulator are open, and quitting them. | `RunningAppsModel` | `CleaningModel`, `OverviewViewModel`, `SimulatorsViewModel` |
| `Cleaning` | Asking to clean items or an item's ticked parts, and Put Back. | `CleaningModel` | `OverviewViewModel` |
| `CleaningTotals` | What this session moved to the Trash and deleted. | `CleaningModel` | `OverviewViewModel` |
| `Navigation` | The screen on show, showing another, and opening the window on one from outside it. | `WindowViewModel` | `OverviewViewModel`, `AndroidViewModel`, `ScanIntent` |
| `Scanning` | Whether a scan runs, whether the window's scan control is available, and starting a scan. | `ScanModel` | `MenuBarViewModel`, `ScanIntent` |
| `UpdateChecking` | Whether the build updates itself, whether a check can start, starting one, and the update that waits, with installing it once it is downloaded. | `UpdatesModel` | `MenuBarViewModel` |

Three things have no protocol, on purpose:

- **`AppCoordinator`.** Nothing depends on it: it calls the models and sets
  their hooks (`scan.onStart`), and nothing calls back into it. Its tests
  build it on a fake home and check that wiring.
- **The view models, as views see them.** A view takes its view model's
  class from the environment, as SwiftUI's `@Environment(Type.self)` needs.
  The layout tests and the screenshots cover the views.
- **`Preferences`.** It is settings, already behind `PreferencesStore`, and
  a test builds it on an in-memory store in one line.

Below the models, the kit's own protocols fake the world: the disk,
processes, simctl, brew, git, the Trash and the clock, in `Dependencies`;
the app adds quitting apps, notifications, updates, the Dock icon,
bringing the app forward and quitting it, opening it at login, the
preferences store and the last scan's file.

### Folders

The app's folders follow those kinds, and its tests use the same ones.

| Folder | What's in it |
|---|---|
| `App` | `PengkiApp` (the scenes, and what the App Intents reach), `AppCommands` and `HelpCommands` (the menus), `AppCoordinator`, the daily scan and the growth check. |
| `Protocols` | What the models and view models see of each other. |
| `Intents` | The App Intents, Scan and Get Reclaimable Space, and `PengkiShortcuts`, their phrases. |
| `Models` | The shared models and `Preferences`. |
| `ViewModels` | A view model per screen, and `Removal`. |
| `Values` | `Tally`, `StatusText`, `CleanPrompt`, `ReclaimableSpace` (what Get Reclaimable Space answers), `CleanNotice` (what the window says after a clean, a few lines however much was left alone), `LeftAlone` (what a clean left alone of one item), `AlertLines` (an alert's lines, the first few when there are many), `PendingClean` (the question a clean waits on), `PartsClean` (what a parts clean took, and putting it back), `FeedbackLink` (the issue forms, filled in), the items', a kept folder's and the simulators' words, what VoiceOver says for an Overview row and an inspector line (`SpokenRow`, `SpokenLine`), the Simulators screen's subtitle (`SimulatorsSubtitle`), `SimulatorRequest`, the delete or erase a simulator's sheet waits on, `SimulatorsDeletion`, what Delete All deletes and the booted ones it leaves, free space and a disk's capacity as Finder writes them (sizes are the kit's `SizeText`), the window's and Settings' sizes (`WindowLayout`, `SettingsLayout`), `ScanStopwatch`, which times a scan, `DockIcon`, when the app shows in the Dock, `WaitingUpdate`, an update found or downloaded, with its row's words, `LaunchEnvironment`, the `PATH` the tools run with, Homebrew's places added when Finder opens the app, and `LaunchEvent`, whether macOS opened the app at login. |
| `Views` | A folder per screen (`Overview`, `Xcodes`, `Runtimes`, `Simulators`, `Worktrees`, `Android`), the window's frame (`Window`), `MenuBar`, `Settings`, pieces the screens share (`Shared`), and `Style`: the palette, how the charts draw at each contrast (`ChartContrast`) and the icon. |
| `System` | The app's own ways into macOS: its live dependencies, quitting Xcode, Reveal in Finder, opening a page in the browser, Sparkle, the Dock icon, bringing the app forward and quitting it, the login item, and when launching finishes. |
| `Debug` | Development builds only: the debug launch and the screenshots. |

### A scan

```mermaid
sequenceDiagram
  actor You
  participant Header as CenterHeaderView
  participant Scan as ScanModel
  participant Engine
  participant Coordinator as AppCoordinator
  You->>Header: Scan Again
  Header->>Scan: scan()
  Scan->>Coordinator: onStart
  Coordinator->>Coordinator: clear the marks and the last parts cleans
  Scan->>Engine: scan(.interactive)
  loop each item, four at a time
    Engine-->>Scan: started, progress, finished
    Scan-->>Header: the rows change, views redraw
  end
  Engine-->>Scan: done
  Scan->>Coordinator: onItemsMeasured
  Coordinator->>Coordinator: tick the three biggest, select the first
  Engine-->>Scan: extras, then Android
  Scan->>Scan: keep it for the next launch
  Scan->>Coordinator: onFinished
  Coordinator->>Coordinator: DerivedData grew past the threshold? Notify
```

### A clean

```mermaid
sequenceDiagram
  actor You
  participant Window as The window
  participant Cleaning as CleaningModel
  participant Apps as RunningAppsModel
  participant Scan as ScanModel
  participant Marks as MarksModel
  participant Engine
  You->>Window: Clean the marked items
  Window->>Cleaning: requestClean(items)
  Cleaning->>Apps: refresh()
  alt Xcode is open and an item needs it closed
    Cleaning-->>Window: pendingClean, quit Xcode and Simulator?
    You->>Window: Quit and Clean
    Window->>Cleaning: quitAppsAndClean(pending)
    Cleaning->>Apps: quit(apps)
  end
  opt deleting for good, or simctl or brew removes it
    Cleaning-->>Window: pendingClean, confirm?
    You->>Window: Clean
    Window->>Cleaning: confirmClean(pending)
  end
  Cleaning->>Scan: beginCleaning()
  Scan-->>Cleaning: the Engine, as a Cleaner, or nil while a scan runs
  loop each item
    opt the item needs Xcode closed
      Cleaning->>Apps: refresh(), skipped if Xcode opened since
    end
    Cleaning->>Engine: clean(result, mode)
    Engine-->>Cleaning: removed so far
    Cleaning->>Scan: cleaningProgress, the row counts down
    Cleaning->>Scan: finishCleaning(item, outcome)
    Cleaning->>Marks: cleaned(item), no longer ticked
  end
  Cleaning->>Scan: endCleaning(warnings:), kept for the next launch
  opt something was skipped or couldn't be removed
    Cleaning-->>Window: cleanNotice, what was left alone, a line an item when it's a lot
  end
```

### App Intents

Scan and Get Reclaimable Space run from Shortcuts, Spotlight and Siri, and
`PengkiShortcuts` gives them phrases that say the app's name, so Pengki Dev
answers to its own. An intent takes the protocols as `@Dependency`
properties, which `PengkiApp.init` registers with App Intents'
`AppDependencyManager` before one can run, as the system may launch the app
just to perform one. The coordinator doesn't, as tests build many of it at
once. `perform()` only calls the protocols: what it decides is in
`ReclaimableSpace` and `WindowViewModel.open(_:)`, which the tests build
with fakes. The window's scene opens the window each time `openRequests`
grows: the scene is there while the window is closed and the menu bar item
is off, when no view is. macOS has no App Intents routing to scenes
(`onAppIntentExecution`), so the scene watches the count instead. Nothing
cleans from an intent yet.
`Scripts/package_app.sh` writes the metadata the system reads them from, as
[packaging](packaging.md) says.

### Layout

Layout decisions that depend on width are made inside a `GeometryReader`
with a fixed height, so no view's minimum size follows the width it last had;
`WindowLayout` holds the column sizes the layout tests check every screen
against, and `SettingsLayout` the sizes Settings opens at and resizes down to.

## Tests

- Swift Testing for the kit and the app, run in parallel: every test makes its
  own temp folder and fakes; nothing is shared between tests.
- In the app, each model and view model has its own test file, named after
  it, that builds it with fakes for the protocols it takes: an
  `OverviewViewModel` gets a `FakeScanResults` with the rows the test needs,
  a `CleaningModel` gets fake rows that never let a clean begin, so its
  tests see what it asks without anything being cleaned. `Tally`,
  `StatusText` and `CleanPrompt` are checked without a model.
- Some behaviour only shows with the real pieces together, so a few tests
  build the whole app on a fake home: the coordinator's wiring, the views'
  layout, and, in `Flows`, a clean from the question to the folders gone and
  back from the Trash. The accessibility tests read a view's tree as
  VoiceOver does (`AccessibilityTree`) and press its elements.
- The bats suite from the dotfiles repository, run against the binary: the
  acceptance test that the tool behaves as the bash script did.
- `Scripts/compare.sh` runs the bash script and the binary side by side on
  the same fake home and diffs output, exit status, tool calls and what is left.
