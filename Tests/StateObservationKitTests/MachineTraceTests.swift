import Foundation
import StateObservationKit
import StateObservationKitTesting
import XCTest

final class MachineTraceTests: XCTestCase {
    @MainActor
    func testJSONLStoresMetadataAndCausalIDsWithoutPayload() async throws {
        let recorder = MachineTraceRecorder(maxRecords: 8, maxBytes: 4_096)
        let owner = Machine(
            definition: TraceDefinition(), initial: "secret state",
            effects: .init(limits: .init(running: 1, waiting: 0), run: { .result($0) }),
            trace: .init(label: 7, sink: recorder.record)
        )
        owner.send(.request("private input"))
        await TestMachine(machine: owner).waitForEffects()

        let data = recorder.jsonLines()
        let string = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(string.contains("private input"))
        XCTAssertFalse(string.contains("secret state"))
        let records = try data.split(separator: 0x0a).map {
            try JSONDecoder().decode(MachineTraceRecord.self, from: Data($0))
        }
        XCTAssertEqual(records.map(\.sequence), [1, 2])
        XCTAssertEqual(records.map(\.cause), [nil, 1])
        XCTAssertEqual(records.map(\.label), [7, 7])
        XCTAssertEqual(records.map(\.outcome), [.stayed, .committed])
        XCTAssertEqual(records.first?.machine, records.last?.machine)
        XCTAssertEqual(owner.state, "private input")
    }

    @MainActor
    func testLocalTraceExampleDistinguishesRetentionFromSinkFailure() async throws {
        let exportDirectory = ProcessInfo.processInfo.environment["SOK_TRACE_EXAMPLE_DIR"].flatMap {
            $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true)
        }
        for example in TraceExample.allCases {
            let recorder = MachineTraceRecorder(maxRecords: example == .truncated ? 1 : 8, maxBytes: 4_096)
            let machine = Machine(
                definition: TraceDefinition(), initial: "",
                effects: .init(limits: .init(running: 1, waiting: 0), run: { .result($0) }),
                trace: .init(label: 7) { event in
                    if example == .sinkFailure && event.sequence == 1 { throw TraceFailure() }
                    try recorder.record(event)
                }
            )
            XCTAssertEqual(machine.send(.request("synthetic payload")), .stayed)
            let drain = await TestMachine(machine: machine).waitForEffects(until: .now.advanced(by: .seconds(5)))
            XCTAssertEqual(drain, .idle, example.rawValue)
            XCTAssertEqual(machine.state, "synthetic payload")

            let jsonLines = recorder.jsonLines()
            let records = try jsonLines.split(separator: 0x0a).map {
                try JSONDecoder().decode(MachineTraceRecord.self, from: Data($0))
            }
            XCTAssertEqual(records.map(\.sequence), example == .complete ? [1, 2] : [2])
            XCTAssertEqual(records.last?.cause, 1)
            XCTAssertEqual(records.last?.outcome, .committed)
            XCTAssertEqual(recorder.retainedBytes, jsonLines.count)
            XCTAssertEqual(recorder.droppedRecords, example == .truncated ? 1 : 0)
            XCTAssertEqual(machine.traceSinkFailureCount, example == .sinkFailure ? 1 : 0)

            if let exportDirectory {
                try jsonLines.write(to: exportDirectory.appendingPathComponent("\(example.rawValue).jsonl"), options: .atomic)
                print(
                    "TRACE_EXAMPLE \(example.rawValue) retainedBytes=\(recorder.retainedBytes) "
                        + "droppedRecords=\(recorder.droppedRecords) sinkFailures=\(machine.traceSinkFailureCount)"
                )
            }
        }
    }

    @MainActor
    func testSharedRecorderEnforcesBothLimitsAndReportsDrops() async throws {
        let recorder = MachineTraceRecorder(maxRecords: 2, maxBytes: 280)
        let a = Machine(definition: TraceDefinition(), initial: "", trace: .init(label: 1, sink: recorder.record))
        let b = Machine(definition: TraceDefinition(), initial: "", trace: .init(label: 2, sink: recorder.record))
        a.send(.set("first"))
        b.send(.set("second"))
        a.send(.set("third"))

        XCTAssertEqual(recorder.count, 2)
        XCTAssertEqual(recorder.droppedRecords, 1)
        XCTAssertLessThanOrEqual(recorder.retainedBytes, 280)
        let records = try recorder.jsonLines().split(separator: 0x0a).map {
            try JSONDecoder().decode(MachineTraceRecord.self, from: Data($0))
        }
        XCTAssertEqual(records.map(\.label), [2, 1])
        XCTAssertNotEqual(records.first?.machine, records.last?.machine)

        let small = MachineTraceRecorder(maxRecords: 10, maxBytes: 1)
        if let event = records.first { try small.record(event) }
        XCTAssertTrue(small.jsonLines().isEmpty)
        XCTAssertEqual(small.droppedRecords, 1)
    }

    @MainActor
    func testThrowingSinkAndReentryLeaveCommittedStateIntact() async {
        var session: MachineSession<TraceDefinition>?
        var nested: MachineReceipt<Never>?
        let owner = Machine(
            definition: TraceDefinition(), initial: "",
            trace: .init(label: 1) { _ in
                nested = session?.send(.set("should not commit"))
                throw TraceFailure()
            }
        )
        session = owner.session()

        XCTAssertEqual(owner.send(.set("committed")), .committed)
        XCTAssertEqual(nested, .reentrant)
        XCTAssertEqual(owner.state, "committed")
        XCTAssertEqual(owner.traceSinkFailureCount, 1)
    }
}

private enum TraceExample: String, CaseIterable {
    case complete
    case truncated
    case sinkFailure = "sink-failure"
}

private struct TraceFailure: Error {}

private struct TraceDefinition: MachineDefinition {
    enum Intent: Sendable { case request(String), set(String) }
    enum Event: Sendable { case result(String) }
    typealias Effect = String

    func transition(
        from state: String,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<String, String, Never, Never> {
        switch input {
        case .intent(.request(let request)): .stay(effect: request)
        case .intent(.set(let value)), .event(.result(let value)): .commit(value)
        }
    }
}
