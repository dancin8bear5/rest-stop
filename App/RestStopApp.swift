import SwiftUI

@main
struct RestStopApp: App {
    @StateObject private var model = TilesModel()

    var body: some Scene {
        WindowGroup {
            TilesView(model: model)
                .preferredColorScheme(.dark)
                .onAppear {
                    UIApplication.shared.isIdleTimerDisabled = true // keep screen on while driving
                    model.start()
                }
        }
    }
}
