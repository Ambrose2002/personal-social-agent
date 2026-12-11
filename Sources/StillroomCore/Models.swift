import Foundation
import CryptoKit

public struct MediaItem: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var revision: String
    public var title: String
    public init(id: String, revision: String, title: String) {
        self.id = id; self.revision = revision; self.title = title
    }
    public var filename: String { Self.digest(id + "|" + revision) + ".jpg" }
    public static func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

public enum PostStatus: String, Codable, Sendable { case draft, approved, exported }
public struct Post: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var media: MediaItem
    public var date: Date
    public private(set) var caption: String
    public private(set) var status: PostStatus
    public private(set) var approvalDigest: String?
    public init(media: MediaItem, date: Date, caption: String) {
        id = UUID(); self.media = media; self.date = date; self.caption = caption; status = .draft
    }
    public var digest: String { MediaItem.digest(media.id + "|" + media.revision + "|" + caption + "|" + String(date.timeIntervalSince1970)) }
    public var hasValidApproval: Bool { status != .draft && approvalDigest == digest }
    public mutating func edit(caption: String, date: Date) {
        guard caption != self.caption || date != self.date else { return }
        self.caption = caption; self.date = date; revoke()
    }
    public mutating func approve() throws {
        guard !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw WorkflowError.emptyCaption }
        status = .approved; approvalDigest = digest
    }
    public mutating func revoke() { status = .draft; approvalDigest = nil }
    public mutating func markExported(current: [MediaItem]) throws {
        try validate(current: current); status = .exported
    }
    public func validate(current: [MediaItem]) throws {
        guard hasValidApproval else { throw WorkflowError.approvalRequired }
        guard current.contains(where: { $0.id == media.id && $0.revision == media.revision }) else { throw WorkflowError.mediaChanged }
    }
}

public struct Profile: Codable, Equatable, Sendable {
    public var postsPerWeek = 3
    public var captionTemplate = "A moment worth keeping."
    public var privacyNotes = "Check for faces, addresses, screens, and anything others have not agreed to share."
    public init() {}
}

public enum Planner {
    public static func propose(media: [MediaItem], existing: [Post], profile: Profile, start: Date, calendar: Calendar = .current) -> [Post] {
        let used = Set(existing.map { $0.media.id })
        var seen = used
        let candidates = media.filter { seen.insert($0.id).inserted }
        let count = min(max(profile.postsPerWeek, 3), 4)
        let offsets = count == 4 ? [0, 2, 4, 6] : [0, 2, 4]
        // A second plan starts after the existing rhythm, rather than stacking posts on the same days.
        let gap = count == 4 ? 1 : 3
        let nextStart = existing.map(\.date).max().flatMap { calendar.date(byAdding: .day, value: gap, to: $0) }
        let anchor = max(start, nextStart ?? start)
        return zip(candidates.prefix(count), offsets).compactMap { item, offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: anchor) else { return nil }
            return Post(media: item, date: date, caption: profile.captionTemplate)
        }
    }
}

public enum WorkflowError: LocalizedError {
    case emptyCaption, approvalRequired, mediaChanged, unsafeDestination, missingMedia
    public var errorDescription: String? {
        switch self {
        case .emptyCaption: "Write a caption before approving this post."
        case .approvalRequired: "Review and approve the current caption and image before exporting."
        case .mediaChanged: "This photo changed or left the approved album. Refresh the library and create a new draft."
        case .unsafeDestination: "Choose a writable folder outside any code repository. Symbolic links are not accepted for app output."
        case .missingMedia: "The prepared image is missing. Sync the album again."
        }
    }
}

public struct LocalState: Codable, Sendable {
    public var albumID = ""
    public var albumName = ""
    public var destinationBookmark: Data?
    public var profile = Profile()
    public var posts: [Post] = []
    public var namespace = UUID().uuidString
    public init() {}
}
