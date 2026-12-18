import Foundation
import System

/// `Errno` is the System framework's type for the number a system call
/// leaves in C's `errno` when it fails: why it failed, such as 13,
/// "Permission denied", or 24, "Too many open files".
extension Errno {
    /// The errno behind `error`: the error itself, or the POSIX error a
    /// FileManager error wraps. Nil when it has none.
    init?(_ error: any Error) {
        if let errno = error as? Errno {
            self = errno
            return
        }

        let error = error as NSError
        let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError
        guard let posix = [error, underlying].compactMap(\.self).first(where: { $0.domain == NSPOSIXErrorDomain })
        else {
            return nil
        }

        self.init(rawValue: CInt(posix.code))
    }
}
