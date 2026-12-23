#if canImport(SwiftUI) && canImport(Observation)
import SwiftUI

@main
struct TimerExampleApp: App {
    @State private var sessionOwners = SessionOwners()

    var body: some Scene {
        WindowGroup {
            TabView {
                TimerExampleView(duration: 25)
                    .tabItem { Label("Timer", systemImage: "timer") }
                FormSubmissionView(service: PreviewSubmissionService())
                    .tabItem { Label("Form", systemImage: "square.and.pencil") }
                SessionWorkspace(owners: sessionOwners)
                    .tabItem { Label("Sessions", systemImage: "square.stack") }
                DocumentDemoView()
                    .tabItem { Label("Document", systemImage: "doc.text") }
            }
        }
    }
}
#endif
