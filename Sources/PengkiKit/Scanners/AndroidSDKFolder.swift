/// A folder at the top of the Android SDK, read for the part it holds.
struct AndroidSDKFolder {
    let name: String

    init(_ name: String) {
        self.name = name
    }

    /// "Platform tools" for `platform-tools`; the folder's own name for one
    /// this doesn't know.
    var title: String {
        switch self.name {
        case "emulator":
            "Emulator"
        case "platform-tools":
            "Platform tools"
        case "cmdline-tools":
            "Command-line tools"
        case "sources":
            "Sources"
        case "ndk",
             "ndk-bundle":
            "NDK"
        case "cmake":
            "CMake"
        case "extras":
            "Extras"
        case "skins":
            "Device skins"
        case "fonts":
            "Fonts"
        case "licenses":
            "Licenses"
        case "patcher":
            "Patcher"
        case "tools":
            "SDK tools, old"
        default:
            self.name
        }
    }
}
