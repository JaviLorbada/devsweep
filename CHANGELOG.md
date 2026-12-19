# Changelog

What changed in each release, newest first. The release workflow takes a
version's notes from its section here, so every change a user would notice
gets a line under Unreleased as it lands. A section can end with a Before
and after table of its pull requests' screenshots, which the release page
shows and the update window leaves out.

## Unreleased

- When a clean can't delete a folder, the app and `pengki` say why, such
  as "something was still writing to it" or "some of it is locked or
  protected by macOS".
- A clean tries a folder it couldn't delete once more, after the rest of
  its item, so one that something held up for a moment still goes.
- Pengki's new icon is a glass ring in the chart's five colours, with a
  bite out of the blue segment. The menu bar keeps its ring.
- Why a clean couldn't delete a folder goes to the system log, under the
  Clean category, to find what held it up.
- While a scan runs, the items being measured lead the Overview's list,
  so their sizes count up where you can see them, and each moves to its
  place by size once measured.
- When a clean leaves a lot alone, its alert stays short enough to fit
  the screen, with a line for each item and its OK button in reach. Show
  All lists everything in a sheet that scrolls, and you can select and
  copy from it. A put back that leaves many folders in the Trash does the
  same.
- node_modules, Pods, Cargo and build folders count up as each one is
  found, instead of showing their size only once the search of your
  project folders ends.
- A scan measures DerivedData and the compilation caches right after the
  quick items, so the biggest sizes count up from the first second,
  instead of last.
- A scan searches your project folders once for node_modules, Pods,
  Cargo and build folders together, instead of once for each, so it
  finishes sooner.
- A scan stops waiting for Homebrew after a minute, so a stuck `brew`
  can no longer keep it from finishing. Homebrew's size then shows as
  unknown, in the app and in `pengki`, whose report now says unknown for
  anything it couldn't measure, where it said none.

## 0.10.0

DevSweep is now Pengki, and updating renames the app where it is, keeping
its settings, its last scan and Open at login. The Simulators screen deletes
or erases the simulator you pick, and deletes every previews and tests
simulator at once, after asking. And the Overview reads better with Increase
Contrast, the keyboard and VoiceOver.

- DevSweep is now called Pengki, after the bamboo dustpan of Indonesia
  and Malaysia: in the menu bar, the window, About, notifications and
  Settings. The project is now at github.com/JaviLorbada/pengki, and the
  old links lead there.
- Updating from DevSweep renames the app's file to Pengki.app where it
  is, and opens it again, so nobody has to rename it; at login, it opens
  in the background, as before. Its settings, last scan, Open at login and
  the permissions macOS gave it carry over. Where it can't, such as in
  Applications on an account without admin rights, or beside another
  Pengki.app, the file stays DevSweep.app and the app works the same; it
  tries again at each launch.
- The command line tool is now called `pengki`, and its variables
  `PENGKI_PROJECT_DIRS` and `PENGKI_APPLICATIONS_DIRS`. The `DEVSWEEP_`
  ones still work. `Scripts/install-cli.sh` links `pengki` and removes the
  `devsweep` link it made before. If you copied `devsweep` from a
  release's zip, put the new zip's `pengki` in its place.
- The Simulators screen can delete the simulator you pick, after asking.
  The simulator and its apps and data go for good, skipping the Trash.
- The Simulators screen can also erase all content and settings of the
  simulator you pick, after asking. Its apps, data and settings go for
  good, and the device stays.
- Delete All, on the Simulators screen's previews and tests card, deletes
  every simulator Xcode made for previews and tests that's shut down,
  after asking. The sheet names the booted ones it leaves.
- With Increase Contrast on, the Overview's charts draw stronger: the
  ring's segments sit further apart, faded ones keep more of their color,
  each block gets a darker outline, and quieter text darkens.
- VoiceOver names the menu bar item, and says when an update waits. It
  reads each Overview row once, with its size and whether it's marked;
  pressing a row selects it, and Mark and Clean are its actions. In the
  inspector, the item and its sections are headings, and each line is
  read once, with its size and whether it's marked; VoiceOver's press
  ticks it, as Space does. The blocks chart reads its blocks as one
  group, largest first.
- Tab moves through the Overview's items, largest first, and the
  inspector follows the one focused; Space marks it. In the inspector, Tab
  stops at each line you can tick or open, and Space presses it.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The app menu | <img width="390" alt="Before: the app menu says About, Hide and Quit DevSweep Dev" src="https://github.com/user-attachments/assets/7db5a2d3-1d92-491e-9d4f-a92a078650ae" /> | <img width="390" alt="After: the app menu says About, Hide and Quit Pengki Dev" src="https://github.com/user-attachments/assets/e50cf5cf-2ce3-46f9-af99-d12c48d5aaca" /> |
| The menu bar | <img width="296" alt="Before: the menu bar panel says Open DevSweep" src="https://github.com/user-attachments/assets/c802768f-cf39-4302-b85b-72ddeb4e415e" /> | <img width="296" alt="After: the menu bar panel says Open Pengki" src="https://github.com/user-attachments/assets/64972cab-e982-4f15-86c9-99f24279ac66" /> |
| Deleting a simulator | <img width="400" alt="Before: the Simulators inspector, with no way to delete the simulator" src="https://github.com/user-attachments/assets/e8ce5c58-52b5-4c00-89c9-2b25951f8303" /> | <img width="400" alt="After: the Simulators inspector with Delete Simulator" src="https://github.com/user-attachments/assets/15d43d3e-9064-41a9-afd8-78b2235b39c1" /> |
| Deleting a simulator, the question | | <img width="300" alt="The question before deleting: the simulator, its apps and data go for good" src="https://github.com/user-attachments/assets/33ae0e59-8c8d-46ed-ba5d-4740220a2ae0" /> |
| Erasing a simulator | <img width="400" alt="Before: the Simulators inspector with Delete Simulator only" src="https://github.com/user-attachments/assets/9b59b427-583b-4b91-99cb-4a6ea0ab1491" /> | <img width="400" alt="After: Erase All Content and Settings above Delete Simulator" src="https://github.com/user-attachments/assets/4ed69e74-234b-457b-a77b-ade1671166b7" /> |
| Erasing a simulator, the question | | <img width="300" alt="The question before erasing: its apps, their data and its settings go, and the simulator stays" src="https://github.com/user-attachments/assets/7987175f-061a-47db-a4ae-cd06d0ab41b2" /> |
| Delete All, on the previews and tests card | <img width="400" alt="Before: the Previews and tests card with no Delete All" src="https://github.com/user-attachments/assets/9fb094e4-5002-4b14-a1a6-eebdb1a6d1b4" /> | <img width="400" alt="After: the Previews and tests card with Delete All in its title line" src="https://github.com/user-attachments/assets/f7429713-84b1-4f49-b20b-9e39c6efe25a" /> |
| Delete All, the question | | <img width="300" alt="The question before deleting 3 simulators for previews and tests, 5.7 GB" src="https://github.com/user-attachments/assets/9da8b09a-0376-4f11-a1fe-4ce7356f0000" /> |
| The ring, with Increase Contrast | <img width="400" alt="Before: the unselected segments faded, thin gaps, gray captions" src="https://github.com/user-attachments/assets/922061b9-f1aa-4fa7-ba14-f4274b972b71" /> | <img width="400" alt="After: the unselected segments keep more color, wider gaps, lighter captions" src="https://github.com/user-attachments/assets/bf526915-eb5e-4cda-babe-f61e0af1882c" /> |
| The blocks, with Increase Contrast | <img width="400" alt="Before: faint edges in each block's own hue" src="https://github.com/user-attachments/assets/c00619b3-343a-4d33-b25d-543aeb611b91" /> | <img width="400" alt="After: each block outlined a shade darker than its color, darker captions" src="https://github.com/user-attachments/assets/9b4e7b1c-c02a-49df-842b-ef1e8c031974" /> |
| Tab, five times from the sidebar | <img width="400" alt="Before: focus stays in the sidebar" src="https://github.com/user-attachments/assets/2d12da78-a0f2-4b85-83a3-8ef64fc5346b" /> | <img width="400" alt="After: the fifth row selected, the inspector following" src="https://github.com/user-attachments/assets/008f5b02-a797-4ecb-aff4-460badc709bf" /> |

## 0.9.0

A Simulators screen lists every simulator, and flags the ones you no longer
use. The compilation caches and package checkouts that Xcode builds can
share outside DerivedData show up, to clean like the rest. And an update
found as DevSweep opens waits in the menu bar.

- A Simulators screen, under Xcode in the sidebar, lists every simulator
  with its runtime, state, size and last use, and flags the ones unused for
  as long as Settings says, as it flags runtimes. The ones Xcode makes for
  SwiftUI previews and for running tests in parallel are listed apart, and
  the ones whose runtime is gone are marked, with what removes them. The
  screen only lists them: nothing is erased or deleted.
- The compilation caches Xcode builds can share outside DerivedData, in
  `~/Library/Caches`, show in the Overview and the report.
- Shared package checkouts outside DerivedData appear in the report and under
  Swift packages in the Overview.
- An update the automatic check finds waits as the menu bar item's dot even
  right after DevSweep opens, as at login, instead of opening its window.
- Automatic checks look every six hours instead of once a day, so an
  update's dot shows soon after its release.
- Free space shows the disk's free blocks instead of 0 KB when macOS
  doesn't report it.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The Simulators screen | | <img width="400" alt="The Simulators screen, with iPhone Air flagged as unused, two simulators marked runtime gone, and the Previews and tests card" src="https://github.com/user-attachments/assets/afab6f94-1698-4efb-840d-3035658c83db" /> |
| A shared compilation cache | <img width="400" alt="Before: the Overview, with no shared compilation cache listed" src="https://github.com/user-attachments/assets/3e00fcac-d3a1-4cea-97d6-c92a3c6b633c" /> | <img width="400" alt="After: the Overview lists the shared Xcode compilation cache, and its inspector the folder it found" src="https://github.com/user-attachments/assets/c20a7af8-1f5e-476e-b717-8fb7baa50017" /> |
| Shared package checkouts | <img width="400" alt="Before: the Overview, with no shared package checkouts listed" src="https://github.com/user-attachments/assets/c20a7af8-1f5e-476e-b717-8fb7baa50017" /> | <img width="400" alt="After: the Overview lists the shared package checkouts under Swift packages, and its inspector the folder it found" src="https://github.com/user-attachments/assets/f21507d9-b1e5-47dc-92de-59305e70eee3" /> |
| An update found right after DevSweep opens | <img width="400" alt="Before: Sparkle's window, opened on its own: DevSweep 0.8.1 is now available, you have 0.8.0" src="https://github.com/user-attachments/assets/65462b0e-e772-4d06-9d0a-6c38538db197" /> | <img width="396" alt="The menu bar item with an update waiting, in dark and light menu bars: an orange dot in the middle of the ring" src="https://github.com/user-attachments/assets/5930f9fc-ee40-4994-bba6-da7e6dad3181" /> |
| Settings, General | <img width="300" alt="Before: Settings' General tab says DevSweep checks for updates once a day" src="https://github.com/user-attachments/assets/cd4445ea-0e90-42a4-8d16-fa15a69006ce" /> | <img width="300" alt="After: Settings' General tab says DevSweep checks for updates every six hours" src="https://github.com/user-attachments/assets/fab2fbb9-478d-43cf-afae-d2d40fb04a69" /> |
| Free space macOS doesn't report, in the window | <img width="233" alt="Before: the window's footer shows 0 KB free" src="https://github.com/user-attachments/assets/f5108f6f-31c1-4eb9-b4b2-75090c9a876e" /> | <img width="233" alt="After: the window's footer shows 127.9 GB free" src="https://github.com/user-attachments/assets/e0418fde-4ac6-4271-96fd-b7581e403bd2" /> |
| Free space macOS doesn't report, in the menu bar | <img width="296" alt="Before: the menu bar panel shows 0 KB free" src="https://github.com/user-attachments/assets/e2b8c903-041d-4ce9-b091-22291df5e32b" /> | <img width="296" alt="After: the menu bar panel shows 127.9 GB free" src="https://github.com/user-attachments/assets/11b49213-77d7-4c0b-8682-6f4fe140fe6b" /> |

## 0.8.1

A build folder kept because it holds a git repository no longer hides in
the scan's notes: the app counts it, warns at its row and lists it under
Kept. And a `.build` with Xcode's DerivedData deeper inside is listed again.

- A build folder that holds a git repository no longer hides in the scan's
  notes: the app counts it, with a yellow warning under its item's row, and
  the inspector lists it under Kept, with its size and the repository
  inside it. A clean that takes one asks first, even to the Trash, and an
  item holding one never starts ticked. The command line still keeps it.
- The scan's notes stand out in yellow.
- A `.build` folder with Xcode's DerivedData deeper inside it, where a
  build script can put it, no longer counts as holding a git repository.
  The package clones Xcode keeps there come back when it resolves the
  packages, so the folder is listed, and cleaned, like any other.

### Before and after

| | Before | After |
|---|:---:|:---:|
| A build folder kept for a git repository | <img width="400" alt="Before: Cargo target folders reads none, and its inspector 0 KB, nothing to clean" src="https://github.com/user-attachments/assets/174eeee2-c9d9-4284-95dd-8b47169e8c3c" /> | <img width="400" alt="After: Cargo target folders reads 1 kept, and its inspector lists ferris under Kept, 8 MB, ticked, with Clean 1 folder, 8 MB" src="https://github.com/user-attachments/assets/c90f1ff1-016d-46c6-86b4-84860cca3654" /> |
| Kept, in the inspector | <img width="400" alt="Before: node_modules lists two folders, and nothing says dashboard's was kept" src="https://github.com/user-attachments/assets/a4097ad7-28e0-4cfc-ba43-0ce4ed933634" /> | <img width="400" alt="After: node_modules lists two folders, then dashboard under Kept, 5 MB, holding a git repository, chart-kit" src="https://github.com/user-attachments/assets/8f30f25c-7bc3-41fc-90d6-1feb1d2cc5ca" /> |
| A kept folder, counted and warned at its row | <img width="400" alt="Before: node_modules counts 25 MB, with dashboard's 5 MB left out, and 3 grey notes from the scan" src="https://github.com/user-attachments/assets/2ca7cf24-873a-4912-b236-e5a1ab01cd31" /> | <img width="400" alt="After: node_modules counts 30 MB, with a yellow line saying dashboard/node_modules has a git repository, and 1 yellow note" src="https://github.com/user-attachments/assets/918bd365-3def-4791-9275-49b7dd2c92c3" /> |
| A kept target folder, counted | <img width="400" alt="Before: Cargo target folders reads 1 kept, and its inspector 0 KB, nothing to clean" src="https://github.com/user-attachments/assets/897f0bc2-1474-4557-b34e-3fc4e081c15e" /> | <img width="400" alt="After: Cargo target folders counts 8 MB, with a yellow line saying ferris/target has a git repository" src="https://github.com/user-attachments/assets/44ff5b46-4fbe-406c-8f34-eaa4904dc6e3" /> |
| The menu bar panel's totals | <img width="296" alt="Before: the menu bar panel, npm 39 MB, Other tools 18 MB, 283 MB reclaimable" src="https://github.com/user-attachments/assets/d64009cd-1635-4d89-8d48-a1f66f50446a" /> | <img width="296" alt="After: the menu bar panel counts the kept folders, npm 44 MB, Other tools 26 MB, 296 MB reclaimable" src="https://github.com/user-attachments/assets/aa557648-9258-423b-8c21-6c35cfb33df8" /> |
| A `.build` with Xcode's DerivedData deeper inside | <img width="400" alt="Before: SwiftPM .build folders (5) with a yellow warning that Lantern/.build has a git repository, and Lantern under Kept" src="https://github.com/user-attachments/assets/843f17b7-bf8e-46c0-b9de-6c1de09031a5" /> | <img width="400" alt="After: SwiftPM .build folders (5) ticked, with Lantern's .build under Folders at 14 MB and no warning" src="https://github.com/user-attachments/assets/b57f01a3-c02f-45c7-9854-bbf3116943ad" /> |

## 0.8.0

DevSweep can live in the menu bar alone now: out of the Dock, started when
you log in, with updates waiting in its menu bar item. And a `.build` folder
Xcode builds into is listed again.

- Settings > General has Show in Dock. Turned off, DevSweep leaves the
  Dock and the app switcher when its windows close, and its menu bar item
  opens it again.
- Settings > General has Open at login. Turned on, DevSweep starts when
  you log in, without its window or taking the front, and waits in the
  menu bar, out of the Dock with Show in Dock off, so its daily scan
  carries on after a restart. macOS keeps the setting: Login Items in
  System Settings changes it too.
- The menu bar item's panel lists About and Check for Updates…, then
  Settings…, then Quit, grouped as in a menu, so a DevSweep out of the
  Dock needs no window to reach them.
- An update the daily check finds no longer opens behind other apps: an
  orange dot sits in the menu bar item's ring, and the same dot leads
  Update Available… at the top of its panel, which brings the update up.
  Once an automatic download is done, the row reads Install Update and
  Relaunch, and installs it. Without the menu bar item, the update window
  opens as before.
- A `.build` folder Xcode builds into, with `-derivedDataPath .build`, is
  listed again. Since 0.7.1 the package clones Xcode keeps in its
  `SourcePackages` kept the whole folder, as if they were work of your own.

### Before and after

| | Before | After |
|---|:---:|:---:|
| Show in Dock, in Settings > General | <img width="400" alt="Settings' General tab before: Show in menu bar on its own" src="https://github.com/user-attachments/assets/7ff678cd-c8a3-49a4-8b35-3b240836af76" /> | <img width="400" alt="Settings' General tab after: Show in Dock under Show in menu bar" src="https://github.com/user-attachments/assets/50492ebb-057b-4052-b337-5d1703a330cb" /> |
| Open at login, in Settings > General | <img width="400" alt="Settings' General tab before: Show in menu bar and Show in Dock" src="https://github.com/user-attachments/assets/b6c4f6a6-1a8c-4022-bc21-202716158554" /> | <img width="400" alt="Settings' General tab after: Open at login under Show in Dock" src="https://github.com/user-attachments/assets/27c52338-1393-4720-a56a-e54a0205824b" /> |
| Open at login, waiting on approval | | <img width="400" alt="Settings' General tab while macOS waits on approval for Open at login, with an Open Login Items button" src="https://github.com/user-attachments/assets/a24df642-dee8-4fa9-898c-d50e14c501c5" /> |
| The menu bar panel | <img width="296" alt="The menu bar panel before: Scan Now and Open DevSweep at the bottom, and nothing under them" src="https://github.com/user-attachments/assets/43b548f6-257c-43e2-836a-36a632b77501" /> | <img width="296" alt="The menu bar panel after: About DevSweep and Check for Updates…, then Settings…, then Quit DevSweep, with separators between the groups" src="https://github.com/user-attachments/assets/fa4233bb-1f6f-4d13-a443-fa86d35776cb" /> |
| The menu bar item, with an update waiting | <img width="400" alt="The menu bar item before, in dark and light menu bars: the ring and the free space" src="https://github.com/user-attachments/assets/4f27d0c3-dd11-4654-acaf-cde9661f658b" /> | <img width="396" alt="The menu bar item with an update waiting, in dark and light menu bars: an orange dot in the middle of the ring" src="https://github.com/user-attachments/assets/5930f9fc-ee40-4994-bba6-da7e6dad3181" /> |
| An update found | | <img width="296" alt="The menu bar panel with an update found: the orange dot leads Update Available…, in its own group at the top" src="https://github.com/user-attachments/assets/93c0211e-cd2e-4ef1-938f-d4a1f521022a" /> |
| An update downloaded | | <img width="296" alt="The menu bar panel with an update downloaded: the orange dot leads Install Update and Relaunch, in its own group at the top" src="https://github.com/user-attachments/assets/f57265cc-ae23-4ad6-bb53-efd9c78d83f7" /> |
| A `.build` Xcode builds into | <img width="400" alt="Before: SwiftPM .build folders (4), without Compass, and 1 note from the scan" src="https://github.com/user-attachments/assets/0000081b-959f-4ecd-9e7a-92f90003cbf2" /> | <img width="400" alt="After: SwiftPM .build folders (5), with Compass's .build at 10 MB, and no note" src="https://github.com/user-attachments/assets/796f8a29-9d18-4f30-ae5e-cd66eae90370" /> |

## 0.7.1

Project build folders that hold work of their own stay where they are.

- A build folder that holds a git repository, like a dependency cloned
  into `node_modules`, is kept with a warning. Your project's repository
  ignores the folder, so it can't see that clone's edits or commits.
  SwiftPM's own clones in `.build/checkouts` and `.build/repositories`,
  and in `.build/index-build` where SourceKit-LSP indexes, don't count:
  `swift package resolve` clones them again.

### Before and after

| | Before | After |
|---|:---:|:---:|
| A `node_modules` with a git repository | <img width="400" alt="Before: node_modules folders (3), the dashboard's included, and no note" src="https://github.com/user-attachments/assets/cc54bd66-31fb-48e3-b7a6-f6492b50eded" /> | <img width="400" alt="After: node_modules folders (2), and a note that the dashboard's node_modules holds a git repository" src="https://github.com/user-attachments/assets/44c13331-2b86-435d-adeb-6c6e90ff2242" /> |

## 0.7.0

DevSweep updates itself from this version on, and finds your projects'
`node_modules`, Pods and Cargo `target` folders. Download this one by hand:
the versions before it have no updater.

- Help > Report a Problem… and Suggest an Idea… open the issue forms on
  GitHub in your browser, with DevSweep's version filled in, and for a
  problem the macOS version too. DevSweep sends nothing itself: you read
  the form and decide whether to submit it.
- `devsweep --version` prints the version and build, as the About window
  writes them, for the bug form's "DevSweep version".
- The app updates itself. Check for Updates… in the DevSweep menu looks
  for a new version, and on its second launch DevSweep asks whether to
  look once a day; Settings > General changes that later, and whether
  updates also install on their own. The update check asks GitHub for the
  latest release, sending only the app's version, and it is the only
  connection DevSweep makes. Versions before this one have no updater:
  download this one by hand, and it updates itself from here on.
- Settings resizes from its edges, and opens tall enough to show General
  whole. A tab taller than the window scrolls, as before.
- Three more items, listed and cleaned per project like `.build` folders:
  `node_modules` next to a `package.json`, CocoaPods' `Pods` next to a
  `Podfile.lock`, and Cargo's `target` next to a `Cargo.toml`. Folders git
  tracks stay. A build folder inside another, like a `node_modules` in
  Gradle's `build` folder, counts as part of the outer one, so nothing is
  counted twice. The app never ticks them on its own; `devsweep --run`
  deletes them with the rest unless you `--skip` them.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The overview | <img width="400" alt="Before: the overview with 11 items" src="https://github.com/user-attachments/assets/f7037bb1-a799-414e-ad79-7f6cb99735a5" /> | <img width="400" alt="After: 14 items, with node_modules folders third biggest and unticked" src="https://github.com/user-attachments/assets/2e2d07fa-f8bb-4f1f-b308-21bf3923d8ed" /> |
| Settings > General | <img width="300" alt="Settings' General tab before the updater" src="https://github.com/user-attachments/assets/553fee22-a17e-4682-a3f0-b739e171c855" /> | <img width="300" alt="Settings' General tab with the daily check for updates on" src="https://github.com/user-attachments/assets/c897839b-7695-4002-a00a-3d650adc309b" /> |
| Settings, as it opens | <img width="400" alt="Before: Settings' General tab as it opens, cut off after Show in menu bar" src="https://github.com/user-attachments/assets/12b7f377-fb2f-40c9-8127-d92dca7b3df9" /> | <img width="400" alt="After: Settings' General tab as it opens, tall enough to show the whole tab, down to the update settings" src="https://github.com/user-attachments/assets/73d29eee-96e1-4bab-876c-744b61b3c05b" /> |
| The second launch | | <img width="420" alt="DevSweep asks whether to check for updates automatically" src="https://github.com/user-attachments/assets/d762682c-0f3a-4d6a-9770-b85f34b3dad1" /> |
| The Help menu | <img width="311" alt="The Help menu before: DevSweep on GitHub, Report a Problem and Support DevSweep" src="https://github.com/user-attachments/assets/cf8b446e-ffa3-4a03-91aa-49c3ec5c6425" /> | <img width="311" alt="The Help menu after: DevSweep on GitHub, Report a Problem…, Suggest an Idea… and Support DevSweep" src="https://github.com/user-attachments/assets/791d6cf0-bf03-4b54-b354-57ef2a01f3aa" /> |
| `devsweep --version` | <img width="400" alt="Before: devsweep --version is an unknown option" src="https://github.com/user-attachments/assets/f9145bbf-b100-46fb-8a12-54a670002347" /> | <img width="363" alt="After: devsweep --version prints devsweep 0.6.0 (202611141450)" src="https://github.com/user-attachments/assets/ec2f1b58-7f25-4ae0-8c59-34dfd0e6d4a4" /> |

## 0.6.0

A new icon, and one way of counting everywhere: simulator runtimes with
the download macOS keeps for them, and the command line as the app counts.

- A new icon: DevSweep's ring of caches floating over a frosted dish, in
  light and dark versions that follow the icon style you choose in macOS 26.
- A simulator runtime's size counts the download macOS keeps for it, which
  removing the runtime removes too: an older runtime such as iOS 18.5 can
  take twice what simctl says. The inspector shows both parts, and the
  command line counts it too.
- The command line writes sizes and free space as the app and Finder do: in
  thousands, rounded, and free space with what macOS frees on its own. Its
  numbers now match the app's. Run as `devclean` it still matches the bash
  script, which counts the same way now.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The icon | | <img width="256" alt="The new icon: DevSweep's five-colour ring floating over a frosted glass dish, on a porcelain tile" src="https://github.com/user-attachments/assets/1b36655c-1321-4840-9b5a-38ecf72e9150" /> |
| A simulator runtime | <img width="400" alt="Before: iOS 18.5 at 8.2 GB, 21.4 GB in 3 runtimes, and no Size section in the inspector" src="https://github.com/user-attachments/assets/3642cdc6-76cf-410d-900e-02b65d88bcbf" /> | <img width="400" alt="After: iOS 18.5 at 17.3 GB, 30.5 GB in 3 runtimes, and the inspector's Size section: 8.2 GB is the runtime, and 9.1 GB a download macOS keeps for it" src="https://github.com/user-attachments/assets/51359311-28f2-4031-828e-04de01bee4a9" /> |
| The command line | <img width="400" alt="Before: sizes in 1024s, DerivedData 18.5 GB, Total 33.5 GB, Free space now 320.2 GB" src="https://github.com/user-attachments/assets/eb42e326-7e98-49df-a4fe-8c6e25127984" /> | <img width="400" alt="After: sizes in thousands, DerivedData 20.2 GB, Total 36.3 GB, Free space now 354.2 GB, as the app shows them" src="https://github.com/user-attachments/assets/b12a4ae6-d516-430c-b1fe-7273aa9b2418" /> |

## 0.5.1

The app's numbers now match your Mac's.

- The app writes sizes as Finder and System Settings do, in thousands and
  rounded, so its numbers match the Mac's: a 1 TB disk reads 995 GB, not
  926 GB. The DerivedData growth threshold counts the same way. `devsweep`
  keeps the bash script's report, in 1024s.
- Free space is what Finder and System Settings show: it counts the space
  macOS frees on its own, such as local snapshots, and the menu reads
  "337.6 GB free of 995 GB".

### Before and after

| | Before | After |
|---|:---:|:---:|
| The menu bar | <img width="296" alt="Before: the menu bar reads 381.7 GB, and the panel 381.7 GB free" src="https://github.com/user-attachments/assets/a8d218cc-b7f2-4969-bb42-65e665afc9ae" /> | <img width="296" alt="After: the menu bar reads 389.0 GB, and the panel 389.0 GB free of 995 GB" src="https://github.com/user-attachments/assets/8e7781d5-42cc-4e60-bd08-674389f71b89" /> |

## 0.5.0

The first public release. DevSweep shows how much space developer caches
take up on your Mac, from Xcode's DerivedData and old Device Support to
simulators, SwiftPM, Homebrew, npm and Gradle, and cleans what you choose:
to the Trash by default, so anything can be put back. It's a window, a menu
bar item and a command line tool, `devsweep`.

### Highlights
- See where the space went, as a ring or as blocks, and clean what you mark,
  with Put Back.
- Clean part of an item: tick single DerivedData projects or build folders
  in the inspector, and keep the rest.
- See what DevSweep won't clean for you: installed Xcodes, simulator
  runtimes, Android Studio's files and git worktrees, with their sizes and
  what looks unused. A worktree can be removed when nothing in it would be
  lost.
- A menu bar item with the free space, a daily scan, and a notification when
  DerivedData grows past a threshold.
- `devsweep` reports the same items in the terminal, and cleans them with
  `--run`.

### Since 0.1.4
- Cleaning tool caches keeps Playwright MCP's logged-in browser profiles,
  which older versions kept in Playwright's cache folder; only the browsers
  go.
- Each of the three Android screens keeps its own selection.
- Put Back waits while a clean is running.
- The daily scan waits while a clean is asking you something. If a scan
  starts before you answer anyway, nothing is cleaned and the window says so.
- Worktree paths show correctly when your home folder is reached through a
  symlink and its real name has a letter like ö.

### For developers
- The app is split into a view model per screen, four shared models, plain
  values for the numbers and wording, and a coordinator that builds them.
  [docs/architecture.md](docs/architecture.md) draws it.
- Building DevSweep needs Xcode 27 or newer; CI and releases build with
  Xcode 27.2.

## 0.1.4

Preview, November 5, 2026.

- Worktrees are also found through a folder where a tool keeps them: add
  that folder as a project folder, and each worktree in it leads back to its
  repository, wherever that is.
- With no worktrees found, the Worktrees screen says where it looked.

## 0.1.3

Preview, November 4, 2026.

- Deleting for good is about twice as fast on a large DerivedData folder:
  four threads, removing files in the order APFS frees them fastest.
- While an item is deleted for good, its size counts down, and Scan Again
  waits until it's done.
- In the inspector, tick single DerivedData projects or its shared caches,
  or single SwiftPM, Xcode and Gradle build folders, and clean just those,
  with Put Back from the Trash. A project can go while Xcode is open, after
  a question.
- Polish: the panels' controls sit further in from the edges, the hidden
  sidebar's toggle is a plain icon with the title under it, and the main
  buttons' labels are easier to read.

## 0.1.2

Preview, October 30, 2026.

- The sidebar shows how much worktrees can free, and the Worktrees screen
  says how much stays because it holds work.
- The About window shows the right version again.

## 0.1.1

Preview, October 30, 2026. Its About window says 0.1.0.

- A Worktrees screen for the git worktrees of the repositories in your
  project folders, with their size, branch and last commit. It removes one
  only when you ask, with git, and only when nothing in it would be lost;
  the branch stays.
- `devsweep` lists the same worktrees, with the command that removes each.

## 0.1.0

Preview, October 25, 2026. The first build.

### App
- A window that scans your home folder for developer caches, charts them
  as a ring or as blocks, and cleans what you mark: to the Trash by default,
  with Put Back.
- An inspector that says where each item lives, what cleaning it does, and
  what's inside. In a narrow window it floats over the list.
- Lists, without cleaning, installed Xcodes, simulator runtimes, and what
  Android Studio keeps: its installs, the SDK, emulators and Gradle's caches.
- Settings for project folders, items to skip, when something counts as
  unused, how cleaning starts out, and scanning on launch.
- A menu bar item with the free space and a daily scan while the app runs,
  and a notification when DerivedData grows past a threshold.
- Keyboard shortcuts: ⌘1 and ⌘2 for the ring and blocks, ⌥⌘I for the
  inspector, ⌘R to scan again.
- An About window with the version, the license, and where to sponsor or tip.

### Command line
- `devsweep`, a Swift port of the bash script `devclean`, with the same
  flags and safety rules. Run under the script's name, it prints the same
  output, byte for byte.
