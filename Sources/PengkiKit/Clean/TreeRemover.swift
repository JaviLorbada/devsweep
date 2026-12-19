import Darwin
import Dispatch
import Synchronization
import System

/// Deletes a folder and everything in it, like `rm -rf`, two to three times
/// faster than `FileManager`: four threads share the work, and each
/// directory's files go in the order of their inode numbers, which APFS
/// removes about twice as fast as the order the directory lists them in.
/// Four threads beat eight: past that, APFS makes them wait on each other.
///
/// Every step starts from the folder's parent, opened once, and refuses a
/// symlink anywhere along the way, so nothing the walk meets can lead it out
/// of the folder. A symlink inside is removed itself, as `rm` does.
/// Directories are listed with `getattrlistbulk`, which also gives each
/// file's allocated size for the progress at no extra cost; a `stat` per file
/// made the whole thing 40% slower.
struct TreeRemover {
    private let threads = 4

    /// Removes everything it can, then throws the first error it met, if
    /// any. `progress` receives the bytes removed so far, from any of the
    /// threads.
    func remove(_ path: String, progress: (@Sendable (Int64) -> Void)? = nil) throws(Errno) {
        let base = unsafe open(FileSystem.dirname(path), O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard base >= 0 else {
            throw Errno(rawValue: errno)
        }

        defer { close(base) }
        let removal = Removal(base: base, threads: self.threads, progress: progress)
        removal.push([.list(Removal.Directory(path: FileSystem.basename(path), parent: nil))])
        DispatchQueue.concurrentPerform(iterations: self.threads) { _ in removal.work() }
        if let error = removal.firstError {
            throw error
        }
    }
}

private final class Removal: Sendable {
    /// A directory being emptied, by its path from the base.
    final class Directory: Sendable {
        let path: String
        let parent: Directory?
        /// Its listings and subdirectories still to finish; at zero it goes.
        let pending = Atomic<Int>(0)

        init(path: String, parent: Directory?) {
            self.path = path
            self.parent = parent
        }
    }

    struct File: Sendable {
        let name: String
        let bytes: Int64
    }

    enum Work: Sendable {
        /// List a directory, delete its files and queue its subdirectories.
        case list(Directory)
        /// Delete some of a big directory's files.
        case unlink(Directory, ArraySlice<File>)
    }

    struct Queue {
        var stack: [Work] = []
        /// Work queued or running; at zero the removal is over.
        var outstanding = 0
    }

    /// Big directories' files are split into chunks this size, so the
    /// threads can share one directory.
    static let chunk = 512
    static let openFlags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC

    let base: Int32
    /// The threads sharing the work, each woken when it is all done.
    let threads: Int
    let progress: (@Sendable (Int64) -> Void)?
    let queue = Mutex(Queue())
    /// Signaled once per queued work, and once per thread when it is all done.
    let ready = DispatchSemaphore(value: 0)
    /// The errno of the first step that failed; zero while none has.
    let firstErrno = Atomic<CInt>(0)
    let removedBytes = Atomic<Int64>(0)

    init(base: Int32, threads: Int, progress: (@Sendable (Int64) -> Void)?) {
        self.base = base
        self.threads = threads
        self.progress = progress
    }

    var firstError: Errno? {
        let code = self.firstErrno.load(ordering: .relaxed)
        return code == 0 ? nil : Errno(rawValue: code)
    }

    func push(_ work: [Work]) {
        self.queue.withLock {
            $0.stack.append(contentsOf: work)
            $0.outstanding += work.count
        }
        for _ in work {
            self.ready.signal()
        }
    }

    /// One thread's loop. The stack is last in, first out, so the walk goes
    /// deep before wide and holds few paths at once.
    func work() {
        while true {
            self.ready.wait()
            guard let next = queue.withLock({ $0.stack.popLast() }) else {
                return
            }

            self.run(next)
            let over = self.queue.withLock {
                $0.outstanding -= 1
                return $0.outstanding == 0
            }
            if over {
                for _ in 0..<self.threads {
                    self.ready.signal()
                }
            }
        }
    }

    private func run(_ work: Work) {
        switch work {
        case let .list(directory):
            self.list(directory)
        case let .unlink(directory, files):
            let fd = unsafe openat(self.base, directory.path, Self.openFlags)
            if fd >= 0 {
                self.unlink(files, in: fd)
                close(fd)
            } else {
                self.fail(errno)
            }
            self.childFinished(directory)
        }
    }

    private func list(_ directory: Directory) {
        let fd = unsafe openat(self.base, directory.path, Self.openFlags)
        guard fd >= 0 else {
            let error = errno
            switch error {
            case ENOENT:
                break
            // A file or a symlink now, not a directory: it goes itself. A
            // symlink further up makes this fail too, and is left alone.
            case ENOTDIR,
                 ELOOP:
                if unsafe unlinkat(self.base, directory.path, AT_SYMLINK_NOFOLLOW_ANY) != 0, errno != ENOENT {
                    self.fail(errno)
                }
            default:
                self.fail(error)
            }
            directory.parent.map(self.childFinished)
            return
        }

        let (files, subdirectories) = self.entries(fd)
        var work: [Work] = []
        if files.count <= Self.chunk {
            self.unlink(files[...], in: fd)
        } else {
            for start in stride(from: 0, to: files.count, by: Self.chunk) {
                work.append(.unlink(directory, files[start..<min(start + Self.chunk, files.count)]))
            }
        }
        close(fd)
        for name in subdirectories {
            work.append(.list(Directory(path: "\(directory.path)/\(name)", parent: directory)))
        }
        if work.isEmpty {
            self.finish(directory)
        } else {
            directory.pending.store(work.count, ordering: .releasing)
            self.push(work)
        }
    }

    /// A directory's files in inode order, and its subdirectories.
    private func entries(_ fd: Int32) -> (files: [File], subdirectories: [String]) {
        var list = attrlist()
        list.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        list.commonattr = attrgroup_t(ATTR_CMN_RETURNED_ATTRS) | attrgroup_t(ATTR_CMN_NAME)
            | attrgroup_t(ATTR_CMN_OBJTYPE) | attrgroup_t(ATTR_CMN_FILEID)
        list.fileattr = attrgroup_t(ATTR_FILE_ALLOCSIZE)
        let size = 128 * 1024
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 8)
        defer { unsafe buffer.deallocate() }

        var files: [(file: File, inode: UInt64)] = []
        var subdirectories: [String] = []
        while true {
            let count = unsafe getattrlistbulk(fd, &list, buffer, size, 0)
            if count < 0 {
                self.fail(errno)
            }
            guard count > 0 else {
                break
            }

            // Each entry: its length, the attributes returned, then each
            // attribute in order. The name's offset counts from its own field.
            var entry = unsafe buffer
            for _ in 0..<count {
                var field = unsafe entry + MemoryLayout<UInt32>.size
                let returned = unsafe field.loadUnaligned(as: attribute_set_t.self)
                unsafe field += MemoryLayout<attribute_set_t>.size
                let nameOffset = unsafe Int(field.loadUnaligned(as: Int32.self))
                let name = unsafe String(cString: (field + nameOffset).assumingMemoryBound(to: CChar.self))
                unsafe field += MemoryLayout<attrreference_t>.size
                let type = unsafe field.loadUnaligned(as: fsobj_type_t.self)
                unsafe field += MemoryLayout<fsobj_type_t>.size
                let inode = unsafe field.loadUnaligned(as: UInt64.self)
                unsafe field += MemoryLayout<UInt64>.size
                if type == VDIR.rawValue {
                    subdirectories.append(name)
                } else {
                    let bytes = unsafe returned.fileattr & attrgroup_t(ATTR_FILE_ALLOCSIZE) != 0
                        ? field.loadUnaligned(as: off_t.self)
                        : 0
                    files.append((File(name: name, bytes: bytes), inode))
                }
                unsafe entry += Int(entry.loadUnaligned(as: UInt32.self))
            }
        }
        files.sort { $0.inode < $1.inode }
        return (files.map(\.file), subdirectories)
    }

    private func unlink(_ files: ArraySlice<File>, in fd: Int32) {
        var removed: Int64 = 0
        for file in files {
            // A name from the listing is one component; the flag makes sure.
            if unsafe Darwin.unlinkat(fd, file.name, AT_SYMLINK_NOFOLLOW_ANY) == 0 {
                removed += file.bytes
            } else if errno != ENOENT {
                self.fail(errno)
            }
        }
        let total = self.removedBytes.wrappingAdd(removed, ordering: .relaxed).newValue
        self.progress?(total)
    }

    private func childFinished(_ directory: Directory) {
        if directory.pending.wrappingSubtract(1, ordering: .acquiringAndReleasing).newValue == 0 {
            self.finish(directory)
        }
    }

    /// Everything in it is done: the directory goes, and its parent counts one less.
    private func finish(_ directory: Directory) {
        if unsafe unlinkat(self.base, directory.path, AT_REMOVEDIR | AT_SYMLINK_NOFOLLOW_ANY) != 0, errno != ENOENT {
            self.fail(errno)
        }
        directory.parent.map(self.childFinished)
    }

    /// Keeps `code` when it is the first: later ones often follow from it.
    private func fail(_ code: CInt) {
        _ = self.firstErrno.compareExchange(expected: 0, desired: code, ordering: .relaxed)
    }
}
