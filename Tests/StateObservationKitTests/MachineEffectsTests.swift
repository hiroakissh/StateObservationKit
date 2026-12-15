import StateObservationKit
import StateObservationKitTesting
import XCTest

final class MachineEffectsTests: XCTestCase {
    @MainActor
    func testLatestRetainsOneReplacementAndRejectsGlobalOverflowBeforeCommit() async {
        let firstStarted = expectation(description: "original request starts")
        let latestStarted = expectation(description: "latest replacement starts")
        let service = ControlledService(starts: [1: firstStarted, 3: latestStarted])
        let owner = makeMachine(service)
        let test = TestMachine(machine: owner)

        XCTAssertEqual(test.send(.request(1, key: 1)).receipt, .committed)
        guard await XCTWaiter.fulfillment(of: [firstStarted], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Original effect did not start")
        }

        XCTAssertEqual(test.send(.request(2, key: 1)).receipt, .committed)
        XCTAssertEqual(test.send(.request(3, key: 1)).receipt, .committed)
        XCTAssertFalse(owner.canSend(.request(4, key: 2)))
        let overflow = test.send(.request(4, key: 2))
        XCTAssertEqual(overflow.receipt, .effectCapacityExceeded)
        XCTAssertEqual(overflow.before, overflow.after)
        XCTAssertEqual(overflow.after, .requested(3))

        await service.finish(1, with: .finished(1))
        guard await XCTWaiter.fulfillment(of: [latestStarted], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Latest replacement did not start")
        }
        XCTAssertEqual(owner.state, .requested(3))
        await service.finish(3, with: .failed(3))
        await test.waitForEffects()
        let requests = await service.requests
        XCTAssertEqual(requests, [1, 3])
        XCTAssertEqual(owner.state, .failed(3))
    }

    @MainActor
    func testCloseDiscardsDelayedResultAndPendingReplacement() async {
        let started = expectation(description: "effect starts")
        let service = ControlledService(starts: [1: started])
        let owner = makeMachine(service)
        let test = TestMachine(machine: owner)

        XCTAssertEqual(test.send(.request(1, key: 1)).receipt, .committed)
        guard await XCTWaiter.fulfillment(of: [started], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Effect did not start")
        }
        XCTAssertEqual(test.send(.request(2, key: 1)).receipt, .committed)
        XCTAssertTrue(owner.close())
        await service.finish(1, with: .finished(1))
        await test.waitForEffects()

        let requests = await service.requests
        XCTAssertEqual(requests, [1])
        XCTAssertEqual(owner.state, .requested(2))
        XCTAssertEqual(test.send(.request(3, key: 1)).receipt, .closed)
    }

    @MainActor
    private func makeMachine(_ service: ControlledService) -> Machine<EffectSpec> {
        Machine(
            definition: EffectSpec(),
            initial: .idle,
            effects: MachineEffectConfiguration(
                limits: .init(running: 1, waiting: 1),
                policy: { .latest($0.key) },
                run: { await service.run($0.id) }
            )
        )
    }
}

private struct EffectSpec: MachineDefinition {
    enum State: Equatable, Sendable { case idle, requested(Int), finished(Int), failed(Int) }
    enum Intent: Sendable { case request(Int, key: Int) }
    enum Event: Sendable { case finished(Int), failed(Int) }
    struct Effect: Sendable {
        let id: Int
        let key: Int
    }
    typealias EffectKey = Int

    func transition(
        from state: State,
        on input: MachineInput<Intent, Event>
    ) -> MachineDecision<State, Effect, Never, Never> {
        switch input {
        case .intent(.request(let id, let key)):
            .commit(.requested(id), effect: .init(id: id, key: key))
        case .event(.finished(let id)):
            .commit(.finished(id))
        case .event(.failed(let id)):
            .commit(.failed(id))
        }
    }
}

private actor ControlledService {
    let starts: [Int: XCTestExpectation]
    private var completions: [Int: CheckedContinuation<EffectSpec.Event?, Never>] = [:]
    private(set) var requests: [Int] = []

    init(starts: [Int: XCTestExpectation]) { self.starts = starts }

    func run(_ id: Int) async -> EffectSpec.Event? {
        requests.append(id)
        return await withCheckedContinuation { continuation in
            completions[id] = continuation
            starts[id]?.fulfill()
        }
    }

    func finish(_ id: Int, with event: EffectSpec.Event) {
        completions.removeValue(forKey: id)?.resume(returning: event)
    }

    func finishAll() {
        let pending = completions.values
        completions.removeAll()
        for continuation in pending { continuation.resume(returning: nil) }
    }
}
