import SwiftUI
import StateObservationKit

@main
struct TimerExampleApp: App {
    @State private var sessionOwners = SessionOwners()

    var body: some Scene {
        WindowGroup {
            TabView {
                TimerExampleView(duration: 25)
                    .tabItem { Label("Timer", systemImage: "timer") }
                SessionWorkspace(owners: sessionOwners)
                    .tabItem { Label("Sessions", systemImage: "square.stack") }
            }
        }
    }
}
