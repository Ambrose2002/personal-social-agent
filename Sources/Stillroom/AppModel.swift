import AppKit
import Observation
import StillroomCore

@Observable @MainActor final class AppModel {
    var state = LocalState()
    var albums: [Album] = []
    var media: [MediaItem] = []
    var thumbnails: [String: NSImage] = [:]
    var selectedPage = Page.overview
    var isDemo = false
    var busy = false
    var allowNetwork = false
    var progress = 0.0
    var status = "Your photos. Your pace."
    var error: String?
    var destination: URL?
    var skippedVideos = 0
    var lastPrepared = 0
    private var loadFailed = false
    private let stateURL: URL
    private var realState: LocalState?
    private var realDestination: URL?

    init() {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Stillroom", isDirectory: true)
        stateURL = directory.appendingPathComponent("state.json")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: stateURL.path) {
                state = try JSONDecoder().decode(LocalState.self, from: Data(contentsOf: stateURL))
            }
            if let bookmark = state.destinationBookmark {
                var stale = false
                destination = try URL(resolvingBookmarkData: bookmark, options: .withSecurityScope, bookmarkDataIsStale: &stale)
                if stale { destination = nil; status = "Choose your Drive folder again to renew access." }
            }
        } catch { loadFailed = true; self.error = "Saved settings could not be read. They have been preserved. \(error.localizedDescription)" }
        if CommandLine.arguments.contains("--demo") { startDemo() }
    }
    func save() {
        guard !isDemo, !loadFailed else { return }
        do {
            try SafeFiles.write(JSONEncoder().encode(state), name: stateURL.lastPathComponent, in: stateURL.deletingLastPathComponent())
        } catch { self.error = "Could not save your changes: \(error.localizedDescription)" }
    }
    func startDemo() {
        guard !busy, !isDemo else { return }
        realState = state; realDestination = destination
        isDemo = true; state = LocalState(); destination = nil
        state.albumName = "The everyday collection"
        media = (0..<6).map { MediaItem(id: "demo-\($0)", revision: "1", title: ["Quiet horizons", "A softer morning", "Take the long way", "Little rituals", "Room to breathe", "Golden hour"][$0]) }
        thumbnails = [:]; lastPrepared = 0
        state.posts = Planner.propose(media: media, existing: [], profile: state.profile, start: Date())
        status = "Demo workspace · illustrations only · no photo access or uploads"
        selectedPage = .overview
    }
    func endDemo() {
        guard !busy else { return }
        state = realState ?? LocalState(); destination = realDestination
        realState = nil; realDestination = nil; media = []; thumbnails = [:]; albums = []
        isDemo = false; status = "Connect Photos to refresh your approved album."; selectedPage = .connections
    }
    func connect() async {
        guard !busy, !isDemo else { return }
        busy = true; defer { busy = false }
        do {
            albums = try await PhotosService.connect()
            status = albums.isEmpty ? "Create an album in Apple Photos, add approved images, then reconnect." : "Choose the album you approve for cloud sync."
            if !state.albumID.isEmpty { try refresh() }
        } catch { self.error = error.localizedDescription }
    }
    func chooseAlbum(_ id: String) {
        guard !busy, !isDemo else { return }
        state.albumID = id; state.albumName = albums.first { $0.id == id }?.title ?? ""
        for index in state.posts.indices { state.posts[index].revoke() }
        thumbnails = [:]; lastPrepared = 0
        do { try refresh(); save() } catch { media = []; self.error = error.localizedDescription }
    }
    func refresh() throws {
        let assets = try PhotosService.assets(albumID: state.albumID)
        skippedVideos = assets.filter { $0.mediaType != .image }.count
        media = try PhotosService.snapshot(albumID: state.albumID)
        for index in state.posts.indices {
            if !media.contains(where: { $0.id == state.posts[index].media.id && $0.revision == state.posts[index].media.revision }) {
                state.posts[index].revoke()
            }
        }
        save()
    }
    func chooseDestination() {
        guard !isDemo, !busy else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true; panel.canCreateDirectories = true
        panel.prompt = "Use this folder"
        panel.message = "Choose a folder inside Google Drive → My Drive. Images placed here can upload immediately through Drive for desktop."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SafeFiles.validateDirectory(url)
            state.destinationBookmark = try url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            destination = url; lastPrepared = 0; save()
        } catch { self.error = error.localizedDescription }
    }
    func loadThumbnail(_ item: MediaItem) async {
        guard !isDemo, thumbnails[item.filename] == nil, !state.albumID.isEmpty else { return }
        // Only requested for visible cards; no thumbnail files or source metadata are persisted.
        let albumID = state.albumID
        if let data = try? await PhotosService.imageData(item: item, albumID: albumID, allowNetwork: false, maximumDimension: 900),
           state.albumID == albumID, !isDemo {
            if thumbnails.count >= 120 { thumbnails.removeAll() }
            thumbnails[item.filename] = NSImage(data: data)
        }
    }
    func sync() async {
        guard !busy, !isDemo, let destination else { return }
        busy = true; progress = 0; lastPrepared = 0
        let accessed = destination.startAccessingSecurityScopedResource()
        defer { if accessed { destination.stopAccessingSecurityScopedResource() }; busy = false }
        do {
            try refresh()
            let batch = media
            let root = try SafeFiles.childDirectory("Stillroom-" + state.namespace, in: destination)
            let folder = try SafeFiles.childDirectory("Album", in: root)
            var failures = 0
            for (index, item) in batch.enumerated() {
                do {
                    let file = folder.appendingPathComponent(item.filename)
                    guard file.resolvingSymlinksInPath().path == file.standardizedFileURL.path else { throw WorkflowError.unsafeDestination }
                    if !FileManager.default.fileExists(atPath: file.path) {
                        let data = try await PhotosService.imageData(item: item, albumID: state.albumID, allowNetwork: allowNetwork)
                        guard try PhotosService.snapshot(albumID: state.albumID).contains(where: { $0.id == item.id && $0.revision == item.revision }) else { throw WorkflowError.mediaChanged }
                        try SafeFiles.write(data, name: item.filename, in: folder)
                    }
                    lastPrepared += 1
                } catch { failures += 1; self.error = "\(failures) photo(s) could not be prepared. \(error.localizedDescription)" }
                progress = Double(index + 1) / Double(max(batch.count, 1))
            }
            status = "\(lastPrepared) images prepared · \(failures) failed. Check Google Drive for upload status."
        } catch { self.error = error.localizedDescription }
    }
    func plan() {
        guard !busy else { return }
        do {
            if !isDemo { try refresh() }
            let new = Planner.propose(media: media, existing: state.posts, profile: state.profile, start: Date())
            state.posts.append(contentsOf: new); save(); selectedPage = .planner
            status = new.isEmpty ? "All available images already have drafts. Add more approved photos to plan again." : "\(new.count) drafts created locally. Review every caption before approving."
        } catch { self.error = error.localizedDescription }
    }
    func edit(_ id: UUID, caption: String, date: Date) {
        guard let index = state.posts.firstIndex(where: { $0.id == id }) else { return }
        state.posts[index].edit(caption: caption, date: date); save()
    }
    func approve(_ id: UUID) {
        do {
            if !isDemo { try refresh() }
            guard let index = state.posts.firstIndex(where: { $0.id == id }),
                  media.contains(where: { $0.id == state.posts[index].media.id && $0.revision == state.posts[index].media.revision }) else { throw WorkflowError.mediaChanged }
            try state.posts[index].approve(); save()
        } catch { self.error = error.localizedDescription }
    }
    func revoke(_ id: UUID) {
        guard let index = state.posts.firstIndex(where: { $0.id == id }) else { return }
        state.posts[index].revoke(); save()
    }
    func remove(_ id: UUID) { state.posts.removeAll { $0.id == id }; save() }
    func export(_ id: UUID) async {
        guard !isDemo, !busy, let destination, let post = state.posts.first(where: { $0.id == id }) else { return }
        busy = true
        let accessed = destination.startAccessingSecurityScopedResource()
        defer { if accessed { destination.stopAccessingSecurityScopedResource() }; busy = false }
        do {
            try refresh(); try post.validate(current: media)
            let data = try await PhotosService.imageData(item: post.media, albumID: state.albumID, allowNetwork: allowNetwork)
            try refresh(); try post.validate(current: media)
            guard state.posts.first(where: { $0.id == id }) == post else { throw WorkflowError.approvalRequired }
            let root = try SafeFiles.childDirectory("Stillroom-" + state.namespace, in: destination)
            let exports = try SafeFiles.childDirectory("Ready to publish", in: root)
            let bundle = try SafeFiles.export(post: post, current: media, jpeg: data, to: exports)
            if let index = state.posts.firstIndex(where: { $0.id == id }) { try state.posts[index].markExported(current: media) }
            save(); status = "Approved photo and caption exported. Publish them manually when you are ready."
            NSWorkspace.shared.activateFileViewerSelecting([bundle])
        } catch { self.error = error.localizedDescription }
    }
}

enum Page: String, CaseIterable, Identifiable {
    case overview = "Studio", library = "Approved album", planner = "Weekly plan", approvals = "Review queue", connections = "Connections", profile = "Your voice"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .library: "photo.on.rectangle.angled"
        case .planner: "calendar"
        case .approvals: "checkmark.seal"
        case .connections: "externaldrive.connected.to.line.below"
        case .profile: "slider.horizontal.3"
        }
    }
}
