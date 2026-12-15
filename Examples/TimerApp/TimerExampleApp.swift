import SwiftUI
import StateObservationKit

@main
struct TimerExampleApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                TimerExampleView(duration: 25)
                    .tabItem { Label("Timer", systemImage: "timer") }
                SessionWorkspace()
                    .tabItem { Label("Sessions", systemImage: "square.stack") }
            }
        }
    }
}
