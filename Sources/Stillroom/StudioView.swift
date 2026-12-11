import SwiftUI
import StillroomCore

struct StudioView: View {
    @Bindable var model: AppModel
    @State private var editing: Post?
    @State private var confirmSync = false
    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 10) {
                    Image(systemName: "square.stack.3d.up.fill").font(.title2).foregroundStyle(.teal)
                    Text("stillroom").font(.system(size: 24, weight: .semibold, design: .rounded))
                }.padding(.horizontal, 18).padding(.top, 24)
                List(Page.allCases, selection: $model.selectedPage) { page in
                    Label(page.rawValue, systemImage: page.symbol).padding(.vertical, 7).tag(page)
                }.listStyle(.sidebar)
                VStack(alignment: .leading, spacing: 8) {
                    Label("Made for your own pace", systemImage: "leaf").font(.caption.weight(.medium))
                    Text("Local planning. Human approval.\nNo subscriptions.").font(.caption).foregroundStyle(.secondary)
                }.padding(20)
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 260)
        } detail: {
            VStack(spacing: 0) {
                if model.isDemo {
                    HStack {
                        Label("DEMO WORKSPACE", systemImage: "sparkles").font(.caption.weight(.semibold))
                        Text("Illustrations only. Nothing leaves your Mac.").font(.caption)
                        Spacer()
                        Button("Use my photos") { model.endDemo() }.buttonStyle(.borderless)
                    }.padding(.horizontal, 28).padding(.vertical, 12).background(.teal.opacity(0.09))
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        heading
                        switch model.selectedPage {
                        case .overview: overview
                        case .library: library
                        case .planner, .approvals: plans
                        case .connections: ConnectionsView(model: model)
                        case .profile: ProfileView(model: model)
                        }
                    }.padding(32).frame(maxWidth: 1200, alignment: .leading).frame(maxWidth: .infinity)
                }
                Divider()
                HStack(spacing: 8) {
                    Image(systemName: model.busy ? "arrow.triangle.2.circlepath" : "lock.shield").foregroundStyle(.teal)
                    Text(model.status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    Spacer()
                    if model.busy { ProgressView().controlSize(.small) }
                }.padding(.horizontal, 24).padding(.vertical, 12)
            }.background(Color(nsColor: .windowBackgroundColor))
        }
        .toolbar {
            if !model.isDemo { Button("Explore demo", systemImage: "play.rectangle") { model.startDemo() }.disabled(model.busy) }
            Button("Create drafts", systemImage: "plus") { model.plan() }.disabled(model.media.isEmpty || model.busy)
        }
        .sheet(item: $editing) { post in PostEditor(model: model, post: post) }
        .alert("Something needs attention", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("OK") { model.error = nil }
        } message: { Text(model.error ?? "") }
        .confirmationDialog("Prepare all images in this approved album for cloud sync?", isPresented: $confirmSync, titleVisibility: .visible) {
            Button("Prepare \(model.media.count) images") { Task { await model.sync() } }
        } message: {
            Text("Images go into your selected folder, where Drive for desktop may upload them immediately. JPEG location metadata is removed; people and private details visible in the image remain. Previously exported files are never automatically deleted.")
        }
    }
    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.selectedPage == .overview ? "A little space to create." : model.selectedPage.rawValue)
                .font(.system(size: 34, weight: .semibold, design: .rounded))
            Text(subtitle).font(.body).foregroundStyle(.secondary)
        }
    }
    private var subtitle: String {
        switch model.selectedPage {
        case .overview: "Keep the moments. Find your words. Share when you’re ready."
        case .library: "Only the album you designate is eligible for cloud sync."
        case .planner: "A thoughtful rhythm of three or four posts. Every draft is yours to shape."
        case .approvals: "Your final say, before anything is prepared for publishing."
        case .connections: "Two connections. No API keys. You stay in control."
        case .profile: "Give your drafts a starting point that sounds like you."
        }
    }
    private var overview: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top, spacing: 28) {
                VStack(alignment: .leading, spacing: 16) {
                    Label("YOUR PERSONAL CONTENT STUDIO", systemImage: "sun.max").font(.caption.weight(.semibold)).foregroundStyle(.teal)
                    Text("Less noise.\nMore you.").font(.system(size: 42, weight: .medium, design: .serif))
                    Text("An intentional home for the things you choose to share. Start with an approved album, then make a plan that leaves room for life.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button(model.media.isEmpty ? "Set up your studio" : "Open your weekly plan", systemImage: "arrow.right") {
                        model.selectedPage = model.media.isEmpty ? .connections : .planner
                    }.buttonStyle(.borderedProminent).controlSize(.large)
                }.frame(maxWidth: .infinity, alignment: .leading)
                DemoArtwork(index: 0).frame(width: 230, height: 250).clipShape(.rect(cornerRadius: 20))
                    .overlay(alignment: .bottomLeading) { Text("A place for possibility").font(.caption).padding(14).foregroundStyle(.white) }
                    .accessibilityLabel("Decorative landscape illustration")
            }.padding(28).background(.background, in: .rect(cornerRadius: 24))
            HStack(spacing: 16) {
                MetricCard(value: "\(model.media.count)", label: "Approved images", symbol: "photo")
                MetricCard(value: "\(model.state.posts.filter { $0.status == .draft }.count)", label: "Drafts to shape", symbol: "pencil.line")
                MetricCard(value: "\(model.state.posts.filter { $0.hasValidApproval }.count)", label: "Personally approved", symbol: "checkmark.seal")
            }
            HStack {
                Text("On your horizon").font(.title2.weight(.semibold))
                Spacer()
                Button("View plan", systemImage: "arrow.right") { model.selectedPage = .planner }.buttonStyle(.borderless)
            }
            if model.state.posts.isEmpty {
                EmptyCard(symbol: "sun.horizon", title: "Your next chapter starts here", detail: "Connect your approved Photos album, or explore the demo to see the full workflow.")
            } else {
                postGrid(Array(model.state.posts.prefix(3)))
            }
        }
    }
    private var library: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.state.albumName.isEmpty ? "No album selected" : model.state.albumName).font(.title2.weight(.medium))
                    Text("\(model.media.count) images · \(model.skippedVideos) unsupported items skipped").foregroundStyle(.secondary).font(.caption)
                }
                Spacer()
                Button("Refresh", systemImage: "arrow.clockwise") {
                    do { try model.refresh() } catch { model.error = error.localizedDescription }
                }.disabled(model.isDemo || model.busy || model.state.albumID.isEmpty)
                Button("Prepare for Drive", systemImage: "externaldrive.badge.plus") { confirmSync = true }
                    .buttonStyle(.borderedProminent).disabled(model.isDemo || model.busy || model.media.isEmpty || model.destination == nil)
            }
            if model.busy { ProgressView(value: model.progress) }
            if model.media.isEmpty {
                EmptyCard(symbol: "photo.badge.plus", title: "A small, intentional collection", detail: "Add the photos you want to share to an album in Apple Photos, then choose it in Connections.")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 18)], spacing: 18) {
                ForEach(model.media) { item in
                    VStack(alignment: .leading, spacing: 10) {
                        MediaPreview(model: model, item: item).frame(height: 180).clipShape(.rect(cornerRadius: 14))
                        Text(item.title).font(.headline)
                        Text(model.isDemo ? "Demo illustration" : "In your approved album").font(.caption).foregroundStyle(.secondary)
                    }.padding(12).background(.background, in: .rect(cornerRadius: 18))
                }
            }
            Label("Still images only. Live Photos export as a still JPEG; videos stay in Photos.", systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
        }
    }
    private var plans: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label("\(model.state.profile.postsPerWeek) posts per plan", systemImage: "calendar").foregroundStyle(.secondary)
                Spacer()
                Button("Create drafts", systemImage: "plus") { model.plan() }.buttonStyle(.borderedProminent).disabled(model.media.isEmpty || model.busy)
            }
            let posts = model.selectedPage == .approvals ? model.state.posts.filter { $0.status != .exported } : model.state.posts
            if posts.isEmpty {
                EmptyCard(symbol: "checklist", title: "Room for your next idea", detail: "Create drafts from your approved album. You’ll review the image, caption, and date before exporting.")
            } else { postGrid(posts) }
            Label("Suggested dates are a plan, not scheduled publishing. Nothing posts automatically.", systemImage: "hand.raised").font(.caption).foregroundStyle(.secondary)
        }
    }
    private func postGrid(_ posts: [Post]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 18)], spacing: 18) {
            ForEach(posts) { post in
                Button { editing = post } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        MediaPreview(model: model, item: post.media).frame(height: 160).clipShape(.rect(cornerRadius: 12))
                        HStack {
                            Text(post.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day()).font(.caption.weight(.semibold))
                            Spacer()
                            Text(post.hasValidApproval ? post.status.rawValue.capitalized : "Draft").font(.caption).foregroundStyle(post.hasValidApproval ? .teal : .secondary)
                        }
                        Text(post.caption).font(.body).lineLimit(2).frame(height: 40, alignment: .topLeading)
                        Label("Review post", systemImage: "arrow.up.right").font(.caption.weight(.medium)).foregroundStyle(.teal)
                    }.padding(12).background(.background, in: .rect(cornerRadius: 18))
                }.buttonStyle(.plain).disabled(model.busy)
            }
        }
    }
}

struct MetricCard: View {
    let value: String; let label: String; let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Image(systemName: symbol).foregroundStyle(.teal); Spacer(); Text(value).font(.system(size: 28, weight: .medium, design: .rounded)) }
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: .rect(cornerRadius: 18))
    }
}
struct EmptyCard: View {
    let symbol: String; let title: String; let detail: String
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 34, weight: .light)).foregroundStyle(.teal)
            Text(title).font(.title3.weight(.medium))
            Text(detail).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 460)
        }.padding(36).frame(maxWidth: .infinity).background(.background, in: .rect(cornerRadius: 20))
    }
}
struct MediaPreview: View {
    var model: AppModel
    let item: MediaItem
    var fit = false
    var body: some View {
        Group {
            if model.isDemo { DemoArtwork(index: Int(item.id.suffix(1)) ?? 0) }
            else if let image = model.thumbnails[item.filename] {
                GeometryReader { geometry in
                    Image(nsImage: image).resizable().aspectRatio(contentMode: fit ? .fit : .fill).frame(width: geometry.size.width, height: geometry.size.height).clipped()
                }
            } else {
                ZStack { Color.teal.opacity(0.06); Label("Preview unavailable", systemImage: "photo").foregroundStyle(.secondary).font(.caption) }
            }
        }.accessibilityLabel(model.isDemo ? "Demo illustration: \(item.title)" : item.title)
            .task(id: item.filename) { await model.loadThumbnail(item) }
    }
}
struct DemoArtwork: View {
    let index: Int
    private var palettes: [[Color]] { [[Color(red: 0.82, green: 0.88, blue: 0.83), Color(red: 0.15, green: 0.38, blue: 0.36)], [.orange.opacity(0.25), .brown], [.cyan.opacity(0.2), .indigo], [.pink.opacity(0.2), .brown], [.mint.opacity(0.3), .teal], [.orange.opacity(0.4), .purple]] }
    var body: some View {
        GeometryReader { g in
            let colors = palettes[index % palettes.count]
            ZStack {
                colors[0]
                Circle().fill(.white.opacity(0.7)).frame(width: g.size.width * 0.25).position(x: g.size.width * 0.72, y: g.size.height * 0.28)
                Ellipse().fill(colors[1].opacity(0.45)).frame(width: g.size.width * 1.5, height: g.size.height * 0.8).position(x: g.size.width * 0.25, y: g.size.height * 0.88)
                Ellipse().fill(colors[1]).frame(width: g.size.width * 1.7, height: g.size.height * 0.8).position(x: g.size.width * 0.85, y: g.size.height * 1.05)
            }.clipped()
        }
    }
}
