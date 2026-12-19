# Packaging

The repository is SwiftPM only; there is no Xcode project. To work in Xcode,
open `Package.swift`: Xcode keeps its workspace in
`.swiftpm/xcode/package.xcworkspace`, which stays out of git.

## The app

```bash
Scripts/package_app.sh          # release build into build/Pengki Dev.app
Scripts/package_app.sh debug    # debug build, with the debug-only harnesses
```

Both are development builds: Pengki Dev, with its own icon
(`docs/icon/development/AppIcon.icon`), the bundle id
`com.javilorbada.devsweep.dev`, and its own settings and last scan
(`~/Library/Application Support/Pengki Dev`), so one runs beside the
Pengki you installed and neither touches the other's. Only
`Scripts/build_release.sh` packages the app people download, with
`FOR_RELEASE=1`: Pengki, its bundle id and icon.

The debug build goes to `build/debug/Pengki Dev.app` with the bundle id
`com.javilorbada.devsweep.debug`. `Scripts/snapshot.sh` uses it, so
captures never replace the bundle you open, and its settings stay apart
from the release build's. `OUTPUT=<folder>` puts either somewhere else, as
`Scripts/try_update.sh` does with its two copies.

The script builds the `PengkiApp` executable and wraps it in a bundle:

- **Info.plist** gets the bundle id, name and version from `version.env`:
  `PRODUCT_NAME`, `BUNDLE_ID`, `MARKETING_VERSION` and `BUILD_NUMBER`. Change
  them there, never in the plist. `ProductInfo.swift` holds the same names and
  version for the code, and a test fails when the two disagree. The command
  line tool has no Info.plist; `pengki --version` prints them from there.
- **Which build it is** goes in the plist too: `PengkiCommit`, the short
  commit; `PengkiTreeDirty`, whether the tree had uncommitted changes;
  `PengkiReleaseSigned`, whether it was signed with a Developer ID; and
  `PengkiDevelopment`, whether it is a development build. About
  shows the commit, and so does the overview's status line unless the build
  is signed for release. `defaults read <bundle>/Contents/Info PengkiCommit`
  reads it from outside.
- **The icon** in `docs/icon/AppIcon.icon` shows the five cache families as
  a glass ring with a bite out of the blue segment. A faint grid of rounded
  cells sits behind it, six across, on a frosted white tile in light mode
  and deep indigo in dark mode. Clear and tinted use their own monochrome
  layers without the grid. Pengki Dev's `docs/icon/development/AppIcon.icon`
  is a dark blueprint of the same ring, outlined in white with DEV in the
  centre and amber dashes tracing the bite.
  Open either file in Icon Composer to adjust the layers or replace an SVG.
  `Scripts/compile_icon.sh` uses Xcode's `actool` to compile the layers into
  `Assets.car` and draw a flat `AppIcon.icns`. The plist names both as
  `AppIcon`. For a PNG as Finder shows it, run
  `swift Scripts/render_icon.swift <icon> <png> [side] [light|dark]`.
  The social preview uses the 1024-pixel `AppIcon.png` and the README uses
  `readme-light.png` and `readme-dark.png` at 256 pixels.
- **Sparkle**, which updates the app, goes in `Contents/Frameworks`, copied
  with `ditto` so its symlinks stay, and the executable gets the rpath
  `@executable_path/../Frameworks` to find it there. Its XPC services are
  left out, as only a sandboxed app uses them, and so are its headers and
  module map, as Xcode leaves them out. Its license is in
  `THIRD_PARTY_NOTICES.txt`, which goes in `Contents/Resources` beside
  Pengki's `LICENSE`.
- **Updates**: the app people download gets `SUFeedURL`, the appcast the
  release workflow attaches to each release, and `SUPublicEDKey`, the key
  its updates are signed with, both from `version.env`. A development build
  gets no feed, so it never offers to replace itself with a release;
  `FEED_URL=<url>` and `PUBLIC_KEY=<key>` give it a feed and a key of its
  own, as `Scripts/try_update.sh` does to try an update from a local
  appcast, and the app people download ignores both. `SUEnableAutomaticChecks`
  is left out, so Sparkle asks on the second launch whether to check
  automatically, and `SUEnableSystemProfiling` is off.
- **The App Intents**, the actions Shortcuts, Spotlight and Siri offer, go
  in `Contents/Resources/Metadata.appintents`: the system reads them from
  there, not from the code. Xcode makes it after linking with two tools,
  which SwiftPM compiles the inputs for but doesn't run, so the script runs
  them with Xcode's flags: `appintentsmetadataprocessor` writes the actions,
  `extract.actionsdata`, and `appintentsnltrainingprocessor` trains Siri on
  the phrases, in `nlu`, in the plist's `CFBundleDevelopmentRegion`. The
  script fails when their inputs aren't in SwiftPM's intermediates folder,
  as after a new Xcode moves it, or a tool writes nothing: an app without
  them still runs, with no actions. macOS reads a bundle's actions once it
  has opened; `/usr/bin/log show --last 5m --predicate 'process == "linkd"'`
  says when it has.
- **The signature** is ad hoc with the hardened runtime, enough to run the app
  on this Mac. When `DEVELOPER_ID_APPLICATION` names a Developer ID Application
  identity in the keychain, the script signs with it and a secure timestamp
  instead; `Scripts/sign-and-notarize.sh` then notarizes and staples. Either
  way it signs inside out: Sparkle's `Autoupdate` and `Updater.app`, then its
  framework, then the app. The hardened runtime loads only frameworks signed
  by the app's own team, which an ad hoc signature has none of, so an ad hoc
  build is signed with `com.apple.security.cs.disable-library-validation`; a
  Developer ID build needs no entitlements. App Sandbox stays off: the app
  has to read and clean other tools' caches.

The bundle is put together in a temp folder and replaces the one in `build/`
only once it is signed, so a failed build or signature leaves the previous
bundle as it was.

An ad hoc signed app is not notarized, so the first time it opens Gatekeeper
refuses it; open it from Finder with Control-click > Open, or allow it in
System Settings > Privacy & Security.

## The command line tool

```bash
swift build -c release --product pengki      # .build/release/pengki
Scripts/install-cli.sh                       # link it into ~/.local/bin
Scripts/install-cli.sh --uninstall           # put back what was there
```

## Renaming

The product's names live in `version.env` and `Sources/PengkiKit/Support/ProductInfo.swift`.
A new name is a change to those two files, the folder names that carry it
(`Sources/PengkiApp`, the test targets), and the Homebrew files in `packaging/`.
