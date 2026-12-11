import Foundation

public enum SafeFiles {
    /// Resolve ancestors and reject repositories and symlinks before writing any private content.
    public static func validateDirectory(_ url: URL) throws {
        let fm = FileManager.default
        let absolute = url.standardizedFileURL
        guard absolute.isFileURL, absolute.resolvingSymlinksInPath().path == absolute.path else { throw WorkflowError.unsafeDestination }
        var ancestor = absolute
        while true {
            if fm.fileExists(atPath: ancestor.appendingPathComponent(".git").path) { throw WorkflowError.unsafeDestination }
            if ancestor.path == "/" { break }
            ancestor.deleteLastPathComponent()
        }
        var directory: ObjCBool = false
        guard fm.fileExists(atPath: absolute.path, isDirectory: &directory), directory.boolValue,
              fm.isWritableFile(atPath: absolute.path) else { throw WorkflowError.unsafeDestination }
    }
    public static func childDirectory(_ name: String, in parent: URL) throws -> URL {
        try validateDirectory(parent)
        guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else { throw WorkflowError.unsafeDestination }
        let url = parent.appendingPathComponent(name, isDirectory: true)
        if FileManager.default.fileExists(atPath: url.path) { try validateDirectory(url) }
        else { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false) }
        try validateDirectory(url)
        return url
    }
    public static func write(_ data: Data, name: String, in folder: URL) throws {
        try validateDirectory(folder)
        guard !name.isEmpty, !name.contains("/"), name != ".", name != ".." else { throw WorkflowError.unsafeDestination }
        let url = folder.appendingPathComponent(name)
        guard (try? FileManager.default.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType) != .typeSymbolicLink,
              url.resolvingSymlinksInPath().path == url.standardizedFileURL.path else { throw WorkflowError.unsafeDestination }
        try data.write(to: url, options: .atomic)
    }
    public static func export(post: Post, current: [MediaItem], jpeg: Data, to folder: URL) throws -> URL {
        try post.validate(current: current)
        let destination = try childDirectory("Post-" + UUID().uuidString, in: folder)
        do {
            try write(jpeg, name: "photo.jpg", in: destination)
            try write(Data(post.caption.utf8), name: "caption.txt", in: destination)
            let formatter = ISO8601DateFormatter()
            let note = "Approved for manual publishing.\nSuggested time: \(formatter.string(from: post.date))\nNothing has been published automatically.\n"
            try write(Data(note.utf8), name: "READ-ME.txt", in: destination)
            return destination
        } catch {
            // Remove only the fresh, uniquely named directory created by this operation.
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }
}
