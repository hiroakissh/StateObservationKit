#if canImport(SwiftUI) && canImport(Observation)
import Foundation
import StateObservationKit
import SwiftUI

@MainActor
struct DocumentDemoView: View {
    @State private var workspace = DocumentWorkspace()

    var body: some View {
        let editor = workspace.owner.session()
        NavigationStack {
            Form {
                Section("Editor") {
                    TextField("Text", text: editor.binding(\.document.text, fallback: "", send: DocumentDemo.Intent.edit))
                    HStack {
                        Button("Undo") { editor.send(.undo) }.disabled(!editor.canSend(.undo))
                        Button("Redo") { editor.send(.redo) }.disabled(!editor.canSend(.redo))
                    }
                    .buttonStyle(.bordered)
                }
                Section("Live preview") {
                    Text(editor.state?.document.text ?? "")
                    NavigationLink("Inspect and export") {
                        DocumentInspector(session: workspace.owner.session(), exportURL: workspace.files.exportURL)
                    }
                }
                Section("Temporary file · Reopen discards unsaved edits") {
                    Button("Save") { editor.send(.save) }
                    Button("Reopen") { Task { await workspace.reopen() } }
                    Text(editor.state?.status.rawValue ?? "")
                }
            }
            .disabled(workspace.reopening || workspace.owner.state.busy)
            .navigationTitle("Document")
            .alert(
                "Could not reopen the draft",
                isPresented: Binding(
                    get: { workspace.readFailed },
                    set: { if !$0 { workspace.dismissError() } }
                )
            ) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}

@MainActor
private struct DocumentInspector: View {
    let session: MachineSession<DocumentDemo>
    let exportURL: URL

    var body: some View {
        Form {
            Text(session.state?.document.text ?? "")
            Button("Export text") { session.send(.export) }
                .disabled(!session.canSend(.export))
            Text(session.state?.status.rawValue ?? "")
            if session.state?.status == .exported {
                ShareLink(item: exportURL)
            }
        }
        .navigationTitle("Inspector")
    }
}
#endif
