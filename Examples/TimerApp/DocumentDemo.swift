import Foundation
import StateObservationKit
#if canImport(Observation)
import Observation

struct DocumentDemo: MachineDefinition {
    struct Document: Codable, Equatable, Sendable {
        var text = ""
        var past: [String] = []
        var future: [String] = []
    }

    enum Status: String, Sendable {
        case editing = ""
        case saved = "Saved"
        case reopened = "Reopened"
        case exported = "Exported"
        case failed = "Write failed"
    }

    struct State: Equatable, Sendable {
        var document = Document()
        var busy = false
        var status = Status.editing
    }

    enum Intent: Sendable { case edit(String), undo, redo, save, export }
    enum Effect: Sendable { case save(Document), export(String) }
    enum Event: Sendable { case saved, exported, failed }
    enum Rejection: Sendable { case unavailable }

    func transition(from state: State, on input: MachineInput<Intent, Event>) -> MachineDecision<State, Effect, Rejection, Never> {
        var next = state
        switch input {
        case .intent(let intent):
            guard !state.busy else { return .reject(.unavailable) }
            next.status = .editing
            switch intent {
            case .edit(let text):
                guard text != state.document.text else { return .stay() }
                next.document.past = Array((state.document.past + [state.document.text]).suffix(32))
                next.document.text = text
                next.document.future.removeAll()
            case .undo:
                guard let text = next.document.past.popLast() else { return .reject(.unavailable) }
                next.document.future.append(state.document.text)
                next.document.text = text
            case .redo:
                guard let text = next.document.future.popLast() else { return .reject(.unavailable) }
                next.document.past.append(state.document.text)
                next.document.text = text
            case .save:
                next.busy = true
                return .commit(next, effect: .save(state.document))
            case .export:
                next.busy = true
                return .commit(next, effect: .export(state.document.text))
            }
        case .event(let event):
            next.busy = false
            switch event {
            case .saved: next.status = .saved
            case .exported: next.status = .exported
            case .failed: next.status = .failed
            }
        }
        return .commit(next)
    }
}

// One temporary workspace per window. Reopening replaces the owner, not the files.
actor DemoFiles {
    nonisolated let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var draft: URL { directory.appendingPathComponent("draft.json") }
    nonisolated var exportURL: URL { directory.appendingPathComponent("export.txt") }

    func read() throws -> DocumentDemo.Document {
        try JSONDecoder().decode(DocumentDemo.Document.self, from: Data(contentsOf: draft))
    }

    func write(_ effect: DocumentDemo.Effect) -> DocumentDemo.Event {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            switch effect {
            case .save(let document):
                try JSONEncoder().encode(document).write(to: draft, options: .atomic)
                return .saved
            case .export(let text):
                try Data(text.utf8).write(to: exportURL, options: .atomic)
                return .exported
            }
        } catch {
            return .failed
        }
    }
}

@MainActor
@Observable
final class DocumentWorkspace {
    let files: DemoFiles
    private(set) var owner: Machine<DocumentDemo>
    private(set) var reopening = false
    private(set) var readFailed = false

    init() {
        let files = DemoFiles()
        self.files = files
        owner = Self.makeOwner(files, .init())
    }

    private static func makeOwner(_ files: DemoFiles, _ initial: DocumentDemo.State) -> Machine<DocumentDemo> {
        Machine(
            definition: DocumentDemo(), initial: initial,
            effects: .init(limits: .init(running: 1, waiting: 0)) { await files.write($0) }
        )
    }

    func reopen() async {
        guard !reopening, !owner.state.busy else { return }
        reopening = true
        defer { reopening = false }
        let before = owner.state
        do {
            let saved = try await files.read()
            guard !Task.isCancelled, owner.state == before, owner.close() else { return }
            owner = Self.makeOwner(files, .init(document: saved, status: .reopened))
        } catch {
            readFailed = true
        }
    }

    func dismissError() { readFailed = false }
}
#endif
