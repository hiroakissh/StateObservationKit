#if canImport(SwiftUI) && canImport(Observation)
import SwiftUI

@main
struct TimerExampleApp: App {
    @State private var sessionOwners = SessionOwners()
    @State private var submissionService = InMemorySubmissionService()

    var body: some Scene {
        WindowGroup {
            TabView {
                TimerExampleView(duration: 25)
                    .tabItem { Label("Timer", systemImage: "timer") }
                FormSubmissionView(service: submissionService)
                    .tabItem { Label("Form", systemImage: "square.and.pencil") }
                SessionWorkspace(owners: sessionOwners)
                    .tabItem { Label("Sessions", systemImage: "square.stack") }
            }
        }
    }
}
#endif
