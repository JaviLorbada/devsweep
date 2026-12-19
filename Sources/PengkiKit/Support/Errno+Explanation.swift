import System

/// Why a clean couldn't remove a folder, in the words its warning gives.
extension Errno {
    /// What this errno most often means when a folder won't go, worded to
    /// follow "Couldn't fully delete <folder>: ".
    var explanation: String {
        switch self {
        case .permissionDenied:
            "some of it is read-only or belongs to another user"
        case .notPermitted:
            "some of it is locked or protected by macOS"
        case .directoryNotEmpty:
            "something was still writing to it"
        case .resourceBusy:
            "some of it is in use"
        case .tooManyOpenFiles,
             .tooManyOpenFilesInSystem:
            "too many files were open at once"
        case .readOnlyFileSystem:
            "its disk is read-only"
        case .ioError:
            "the disk reported an error"
        default:
            // The system's own words, as the middle of a sentence.
            self.description.prefix(1).lowercased() + self.description.dropFirst()
        }
    }
}
