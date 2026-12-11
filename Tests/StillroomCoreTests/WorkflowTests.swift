import XCTest
@testable import StillroomCore
import ImageIO
import UniformTypeIdentifiers

final class WorkflowTests: XCTestCase {
    private let photo = MediaItem(id: "private-asset-id", revision: "revision-1", title: "Moment 1")
    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }
    func testDraftCannotExport() throws {
        let post = Post(media: photo, date: Date(), caption: "A quiet moment.")
        XCTAssertThrowsError(try post.validate(current: [photo]))
    }
    func testCaptionChangeRevokesApproval() throws {
        var post = Post(media: photo, date: Date(), caption: "Original")
        try post.approve(); XCTAssertTrue(post.hasValidApproval)
        post.edit(caption: "Changed", date: post.date)
        XCTAssertFalse(post.hasValidApproval)
        XCTAssertEqual(post.status, .draft)
    }
    func testDateChangeRevokesApproval() throws {
        var post = Post(media: photo, date: Date(), caption: "Original")
        try post.approve()
        post.edit(caption: post.caption, date: post.date.addingTimeInterval(3600))
        XCTAssertFalse(post.hasValidApproval)
    }
    func testDirectMediaMutationInvalidatesDigest() throws {
        var post = Post(media: photo, date: Date(), caption: "Caption")
        try post.approve(); post.media.revision = "changed"
        XCTAssertFalse(post.hasValidApproval)
    }
    func testRemovedAndChangedAssetsCannotExport() throws {
        var post = Post(media: photo, date: Date(), caption: "Caption")
        try post.approve()
        XCTAssertThrowsError(try post.validate(current: []))
        XCTAssertThrowsError(try post.validate(current: [MediaItem(id: photo.id, revision: "new", title: photo.title)]))
        XCTAssertNoThrow(try post.validate(current: [photo]))
    }
    func testBlankCaptionRejected() {
        var post = Post(media: photo, date: Date(), caption: " \n")
        XCTAssertThrowsError(try post.approve())
    }
    func testPlannerUsesOnlyUniqueAvailableUnplannedAssets() {
        var profile = Profile(); profile.postsPerWeek = 4
        let assets = (0..<8).map { MediaItem(id: "asset-\($0)", revision: "1", title: "Moment") }
        let existing = [Post(media: assets[0], date: Date(), caption: "Existing")]
        let drafts = Planner.propose(media: assets + assets, existing: existing, profile: profile, start: Date())
        XCTAssertEqual(drafts.count, 4)
        XCTAssertEqual(Set(drafts.map { $0.media.id }).count, 4)
        XCTAssertFalse(drafts.contains { $0.media.id == assets[0].id })
        XCTAssertTrue(drafts.allSatisfy { $0.status == .draft })
    }
    func testPlannerDoesNotFabricateMediaToFillWeek() {
        XCTAssertEqual(Planner.propose(media: [photo], existing: [], profile: Profile(), start: Date()).count, 1)
        XCTAssertTrue(Planner.propose(media: [], existing: [], profile: Profile(), start: Date()).isEmpty)
    }
    func testPlanDatesAndTemplate() {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var profile = Profile(); profile.captionTemplate = "My own words."
        let media = (0..<3).map { MediaItem(id: "\($0)", revision: "1", title: "Photo") }
        let posts = Planner.propose(media: media, existing: [], profile: profile, start: start, calendar: calendar)
        XCTAssertEqual(posts.map { calendar.dateComponents([.day], from: start, to: $0.date).day! }, [0, 2, 4])
        XCTAssertTrue(posts.allSatisfy { $0.caption == "My own words." })
    }
    func testRepeatedPlanningContinuesIntoNextWeek() {
        let assets = (0..<9).map { MediaItem(id: "asset-\($0)", revision: "1", title: "Moment") }
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let first = Planner.propose(media: assets, existing: [], profile: Profile(), start: start, calendar: calendar)
        let second = Planner.propose(media: assets, existing: first, profile: Profile(), start: start, calendar: calendar)
        XCTAssertEqual(calendar.dateComponents([.day], from: start, to: second[0].date).day, 7)
    }
    func testOutputFilenameDoesNotExposeAssetID() {
        XCTAssertFalse(photo.filename.contains(photo.id))
        XCTAssertEqual(photo.filename.count, 68)
        XCTAssertEqual(photo.filename, photo.filename)
        XCTAssertNotEqual(photo.filename, MediaItem(id: photo.id, revision: "new", title: "Other").filename)
    }
    func testRejectsRepositoryAndNestedFolders() throws {
        let root = try temporaryFolder()
        try FileManager.default.createDirectory(at: root.appendingPathComponent(".git"), withIntermediateDirectories: false)
        let nested = root.appendingPathComponent("nested")
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: false)
        XCTAssertThrowsError(try SafeFiles.validateDirectory(root))
        XCTAssertThrowsError(try SafeFiles.validateDirectory(nested))
    }
    func testRejectsSymlinkAndTraversal() throws {
        let root = try temporaryFolder()
        let target = try SafeFiles.childDirectory("target", in: root)
        let link = root.appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        XCTAssertThrowsError(try SafeFiles.validateDirectory(link))
        XCTAssertThrowsError(try SafeFiles.write(Data(), name: "../escape", in: target))
        XCTAssertThrowsError(try SafeFiles.childDirectory("../escape", in: target))
        try FileManager.default.createSymbolicLink(at: target.appendingPathComponent("photo.jpg"), withDestinationURL: root.appendingPathComponent("outside"))
        XCTAssertThrowsError(try SafeFiles.write(Data(), name: "photo.jpg", in: target))
    }
    func testApprovedExportCreatesOnlyPublishableFiles() throws {
        let root = try temporaryFolder()
        var post = Post(media: photo, date: Date(), caption: "A moment worth keeping.")
        try post.approve()
        let output = try SafeFiles.export(post: post, current: [photo], jpeg: Data([1, 2, 3]), to: root)
        let names = try FileManager.default.contentsOfDirectory(atPath: output.path)
        XCTAssertEqual(Set(names), ["photo.jpg", "caption.txt", "READ-ME.txt"])
        XCTAssertEqual(try String(contentsOf: output.appendingPathComponent("caption.txt"), encoding: .utf8), post.caption)
        try post.markExported(current: [photo]); XCTAssertEqual(post.status, .exported)
    }
    func testExportRejectsUnapprovedBeforeWriting() throws {
        let root = try temporaryFolder()
        let post = Post(media: photo, date: Date(), caption: "Caption")
        XCTAssertThrowsError(try SafeFiles.export(post: post, current: [photo], jpeg: Data(), to: root))
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
    }
    func testStateRoundTripPreservesApproval() throws {
        var state = LocalState(); var post = Post(media: photo, date: Date(), caption: "Caption")
        try post.approve(); state.posts = [post]
        let decoded = try JSONDecoder().decode(LocalState.self, from: JSONEncoder().encode(state))
        XCTAssertTrue(decoded.posts[0].hasValidApproval)
    }
    func testReencodingStripsGPSAndEXIF() throws {
        let context = CGContext(data: nil, width: 16, height: 8, bitsPerComponent: 8, bytesPerRow: 64, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.setFillColor(CGColor(red: 0.3, green: 0.5, blue: 0.6, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: 16, height: 8))
        let sourceData = NSMutableData()
        let destination = CGImageDestinationCreateWithData(sourceData, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, [
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 42.0, kCGImagePropertyGPSLatitudeRef: "N"],
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:01:01 12:00:00"]
        ] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let clean = try PrivateJPEG.make(from: sourceData as Data, maximumDimension: 8)
        let source = CGImageSourceCreateWithData(clean as CFData, nil)!
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)! as NSDictionary
        XCTAssertNil(properties[kCGImagePropertyGPSDictionary])
        let exif = properties[kCGImagePropertyExifDictionary] as? NSDictionary
        XCTAssertNil(exif?[kCGImagePropertyExifDateTimeOriginal])
        XCTAssertEqual(properties[kCGImagePropertyPixelWidth] as? Int, 8)
    }
    func testInvalidImageFailsClosed() {
        XCTAssertThrowsError(try PrivateJPEG.make(from: Data("not an image".utf8)))
    }
}
