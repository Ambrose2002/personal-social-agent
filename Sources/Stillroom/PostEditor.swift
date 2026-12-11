import SwiftUI
import StillroomCore

struct PostEditor: View {
    @Bindable var model: AppModel
    let post: Post
    @Environment(\.dismiss) private var dismiss
    @State private var caption: String
    @State private var date: Date
    @State private var privacyChecked = false
    @State private var accuracyChecked = false
    init(model: AppModel, post: Post) {
        self.model = model; self.post = post
        _caption = State(initialValue: post.caption)
        _date = State(initialValue: post.date)
    }
    private var current: Post { model.state.posts.first { $0.id == post.id } ?? post }
    private var changed: Bool { caption != current.caption || date != current.date }
    private var canApprove: Bool {
        privacyChecked && accuracyChecked && !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (model.isDemo || model.thumbnails[post.media.filename] != nil)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Make it yours.").font(.system(size: 28, weight: .semibold, design: .rounded))
                Spacer()
                Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).disabled(model.busy)
            }
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    MediaPreview(model: model, item: post.media, fit: true).frame(width: 260, height: 320).clipShape(.rect(cornerRadius: 18))
                    Label(model.isDemo ? "Demo illustration" : "Approved album image", systemImage: "photo").font(.caption).foregroundStyle(.secondary)
                    Text("Exports contain a JPEG and caption for manual publishing.").font(.caption).foregroundStyle(.secondary).frame(width: 260, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text("Your caption").font(.headline)
                    TextEditor(text: $caption).font(.body).frame(height: 140).padding(8).background(.quaternary, in: .rect(cornerRadius: 10)).accessibilityLabel("Post caption")
                    DatePicker("Suggested date", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    Divider()
                    Text(model.state.profile.privacyNotes).font(.caption).foregroundStyle(.secondary)
                    Toggle("I checked the image for private details and permission to share.", isOn: $privacyChecked)
                    Toggle("This caption is accurate and sounds like me.", isOn: $accuracyChecked)
                    Text("Changes to the caption or date require fresh approval.").font(.caption).foregroundStyle(.secondary)
                }.frame(width: 380)
            }
            Divider()
            HStack {
                Button("Delete draft", role: .destructive) { model.remove(post.id); dismiss() }
                Spacer()
                Button("Save draft") { model.edit(post.id, caption: caption, date: date); dismiss() }
                if current.hasValidApproval && !changed {
                    Button("Revoke approval") { model.revoke(post.id) }
                    Button("Export approved post", systemImage: "square.and.arrow.up") { Task { await model.export(post.id); if model.error == nil { dismiss() } } }
                        .buttonStyle(.borderedProminent).disabled(model.isDemo || model.destination == nil)
                } else {
                    Button("Approve this version", systemImage: "checkmark.seal") {
                        model.edit(post.id, caption: caption, date: date); model.approve(post.id)
                    }.buttonStyle(.borderedProminent).disabled(!canApprove)
                }
            }
            if model.isDemo { Text("Demo approvals are temporary. Export is disabled.").font(.caption).foregroundStyle(.secondary) }
            if let error = model.error { Text(error).font(.caption).foregroundStyle(.red) }
        }.padding(28).disabled(model.busy)
            .onChange(of: caption) { privacyChecked = false; accuracyChecked = false }
            .onChange(of: date) { privacyChecked = false; accuracyChecked = false }
    }
}
