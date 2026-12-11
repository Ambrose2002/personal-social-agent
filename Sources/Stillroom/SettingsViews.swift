import SwiftUI

struct ConnectionsView: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 18) {
                Label("01   Apple Photos", systemImage: "photo.on.rectangle").font(.title2.weight(.medium))
                Text("Create a dedicated album containing only images you approve for cloud upload. Stillroom lists albums, then reads images only from the album you choose.").foregroundStyle(.secondary)
                Button("Connect Apple Photos", systemImage: "photo.badge.checkmark") { Task { await model.connect() } }
                    .buttonStyle(.borderedProminent).disabled(model.busy || model.isDemo)
                if !model.albums.isEmpty {
                    Picker("Approved album", selection: Binding(get: { model.state.albumID }, set: { model.chooseAlbum($0) })) {
                        Text("Choose an album…").tag("")
                        ForEach(model.albums) { album in Text(album.title).tag(album.id) }
                    }.disabled(model.busy)
                }
                Toggle("Allow Photos to download iCloud originals during sync and export", isOn: $model.allowNetwork).disabled(model.busy || model.isDemo)
                Text("Off by default. Preview loading never downloads iCloud originals. Photos permission is requested only when you connect.").font(.caption).foregroundStyle(.secondary)
            }.padding(24).background(.background, in: .rect(cornerRadius: 20))
            VStack(alignment: .leading, spacing: 18) {
                Label("02   Google Drive folder", systemImage: "externaldrive").font(.title2.weight(.medium))
                Text("Install Google Drive for desktop, sign in there, and choose a folder within My Drive. Stillroom prepares files locally; Google Drive handles the upload.").foregroundStyle(.secondary)
                HStack {
                    Button("Choose Drive folder", systemImage: "folder.badge.plus") { model.chooseDestination() }.disabled(model.busy || model.isDemo)
                    if model.destination != nil { Label("Folder selected", systemImage: "checkmark.circle.fill").foregroundStyle(.teal) }
                }
                if let destination = model.destination { Text(destination.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
                Link("Google’s Drive for desktop setup guide ↗", destination: URL(string: "https://support.google.com/drive/answer/10838124")!)
                Text("No paid service is required. Google’s free account storage is shared with Gmail and Photos. When it is full, uploads stop; Stillroom never purchases storage. A selected folder is not proof that Drive is connected—check Drive’s sync status.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(24).background(.background, in: .rect(cornerRadius: 20))
            Label("You approve cloud sync at the album level and publishing exports one post at a time.", systemImage: "lock.shield").font(.callout).foregroundStyle(.secondary)
        }
    }
}
struct ProfileView: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 20) {
                Picker("Your weekly rhythm", selection: $model.state.profile.postsPerWeek) {
                    Text("3 posts · more breathing room").tag(3)
                    Text("4 posts · a little more momentum").tag(4)
                }.pickerStyle(.segmented)
                Text("Caption starting point").font(.headline)
                TextEditor(text: $model.state.profile.captionTemplate).font(.body).frame(height: 100).scrollContentBackground(.hidden).padding(10).background(.quaternary, in: .rect(cornerRadius: 10))
                Text("This exact text starts each new draft. Edit it for the moment you actually captured. The planner does not infer people, places, events, or personal facts from photos.").font(.caption).foregroundStyle(.secondary)
                Text("Your privacy reminders").font(.headline)
                TextEditor(text: $model.state.profile.privacyNotes).font(.body).frame(height: 100).scrollContentBackground(.hidden).padding(10).background(.quaternary, in: .rect(cornerRadius: 10))
                Text("Shown at review time. These are reminders for you, not an automated content filter.").font(.caption).foregroundStyle(.secondary)
            }.padding(24).background(.background, in: .rect(cornerRadius: 20))
            Label("Your profile and drafts stay in this Mac’s Application Support folder.", systemImage: "desktopcomputer").foregroundStyle(.secondary)
        }.onChange(of: model.state.profile) { model.save() }
    }
}
