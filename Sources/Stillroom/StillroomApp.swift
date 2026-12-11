import SwiftUI

@main struct StillroomApp: App {
    @State private var model = AppModel()
    var body: some Scene {
        Window("Stillroom", id: "studio") {
            StudioView(model: model)
                .frame(minWidth: 940, minHeight: 660)
                .tint(.teal)
        }
        .defaultSize(width: 1180, height: 800)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Explore demo") { model.startDemo() }.disabled(model.busy || model.isDemo)
            }
        }
    }
}
