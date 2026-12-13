public import Foundation

/// The product's names and version, in one place with `version.env`, so a new
/// name or version is a change to these two files.
public enum ProductInfo {
    /// The app's name, in the menu bar, the window and the text.
    public static let name = "Pengki"
    /// Its name before the rename, for the data it kept under it.
    public static let formerName = "DevSweep"
    /// The command line tool's name, in its usage and messages.
    public static let cliName = "pengki"
    /// The prefix of the tool's environment variables: `PENGKI_PROJECT_DIRS`.
    public static let environmentPrefix = "PENGKI"
    /// Their prefix before the rename, still read when the new name isn't
    /// set, so a `DEVSWEEP_PROJECT_DIRS` in a shell profile keeps working.
    public static let formerEnvironmentPrefix = "DEVSWEEP"
    public static let bundleIdentifier = "com.javilorbada.devsweep"
    /// The folder in `~/Library/Application Support` the app keeps its last
    /// scan in: Pengki, or Pengki Dev for a development build.
    public static var applicationSupportFolder: String {
        BuildIdentity.current.supportFolder
    }

    /// The folder it kept its last scan in before the rename.
    public static var formerApplicationSupportFolder: String {
        BuildIdentity.current.formerSupportFolder
    }

    /// The app's UserDefaults domain: its bundle's standard defaults.
    public static let defaultsSuite = bundleIdentifier

    /// The version, as in `version.env`; a test keeps the two equal. The
    /// command line tool has no Info.plist to read it from, so the app's
    /// About and `pengki --version` both read it here.
    public static let version = "0.9.0"

    /// The build number, as in `version.env`: when the release was cut, in UTC.
    public static let build = "202612022332"

    /// Where the project lives; the About window and the Help menu link here.
    public static let repository = URL(string: "https://github.com/JaviLorbada/devsweep")!
    /// Where to report a problem.
    public static let issues = repository.appending(path: "issues")
    /// The MIT license the project is under.
    public static let license = repository.appending(path: "blob/main/LICENSE")
    /// Where to sponsor the project, from About.
    public static let sponsor = URL(string: "https://github.com/sponsors/JaviLorbada")!
    /// A tip jar, from About and the Help menu.
    public static let tipJar = URL(string: "https://ko-fi.com/javilorbada")!
}

/// The name the command line tool answers to, and its environment variables'
/// prefix. Run as `pengki` it is Pengki's tool. Run under the original
/// bash script's name, `devclean`, it is that script word for word: its name
/// in every message and its `DEVCLEAN_` variables. That is how the script's
/// bats suite and the side-by-side comparison run it.
public struct CommandName: Sendable, Equatable {
    public let name: String
    public let environmentPrefix: String
    /// The prefix read when a variable with `environmentPrefix` isn't set:
    /// the tool's from before the rename, and none for the bash script.
    public let formerEnvironmentPrefix: String?

    public static let product = CommandName(
        name: ProductInfo.cliName,
        environmentPrefix: ProductInfo.environmentPrefix,
        formerEnvironmentPrefix: ProductInfo.formerEnvironmentPrefix,
    )
    /// The bash script this tool replaces.
    public static let original = CommandName(
        name: "devclean",
        environmentPrefix: "DEVCLEAN",
        formerEnvironmentPrefix: nil,
    )

    /// The name for a tool started as `path`, its `argv[0]`.
    public static func invoked(as path: String) -> CommandName {
        FileSystem.basename(path) == self.original.name ? .original : .product
    }

    /// `PENGKI_PROJECT_DIRS` for `PROJECT_DIRS`.
    public func variable(_ name: String) -> String {
        "\(self.environmentPrefix)_\(name)"
    }

    /// The variable `environment` sets for `name`: `PENGKI_PROJECT_DIRS` for
    /// `PROJECT_DIRS`, or when that is unset or empty, `DEVSWEEP_PROJECT_DIRS`.
    /// Nil when neither has a value.
    public func variable(_ name: String, setIn environment: [String: String]) -> String? {
        let prefixes = [self.environmentPrefix] + [self.formerEnvironmentPrefix].compactMap(\.self)
        return prefixes
            .map { "\($0)_\(name)" }
            .first { !(environment[$0] ?? "").isEmpty }
    }

    /// The value `environment` gives `name`'s variable; an empty one counts
    /// as unset.
    public func value(_ name: String, in environment: [String: String]) -> String? {
        self.variable(name, setIn: environment).flatMap { environment[$0] }
    }
}
