import SwiftUI

@main
struct DocketApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.start() }
        }
        .commands {
            DocketCommands(model: model)
        }
    }
}
