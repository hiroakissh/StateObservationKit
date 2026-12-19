import Foundation
#if canImport(Observation)
import Observation
#endif
import StateObservationKit
import StateObservationKitTesting
import XCTest

final class MachineEffectsTests: XCTestCase {
    @MainActor
    func testLatestRetainsOneReplacementAndRejectsGlobalOverflowBeforeCommit() async throws {
        let firstStarted = expectation(description: "original request starts")
        let latestStarted = expectation(description: "latest replacement starts")
        let service = ControlledService(starts: [1: firstStarted, 3: latestStarted])
        let trace = MachineTraceRecorder(maxRecords: 16, maxBytes: 4_096)
        let owner = makeMachine(service, trace: .init(label: 5, sink: trace.record))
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
        let cancellations = await service.cancellations
        XCTAssertEqual(cancellations, [1])
        XCTAssertEqual(owner.state, .failed(3))
        let records = try trace.jsonLines().split(separator: 0x0a).map {
            try JSONDecoder().decode(MachineTraceRecord.self, from: Data($0))
        }
        XCTAssertEqual(records.last?.cause, 3)
        XCTAssertEqual(records.compactMap(\.cause), [3])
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
    func testDeadlineReturnsWhileUncooperativeServiceIsStillRunning() async {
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

        let expired = await test.waitForEffects(until: .now)
        XCTAssertEqual(expired, .timedOut)

        let sibling = Task {
            await test.waitForEffects(until: ContinuousClock.now.advanced(by: .seconds(10)))
        }
        let deadlineReturned = expectation(description: "deadline returns before releasing the service")
        let wait = Task {
            let result = await test.waitForEffects(until: ContinuousClock.now.advanced(by: .milliseconds(50)))
            deadlineReturned.fulfill()
            return result
        }
        guard await XCTWaiter.fulfillment(of: [deadlineReturned], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            _ = await wait.value
            _ = await sibling.value
            return XCTFail("The test driver waited for an uncooperative service after its deadline")
        }

        let timeout = await wait.value
        XCTAssertEqual(timeout, .timedOut)
        XCTAssertEqual(owner.state, .requested(1))

        await service.finish(1, with: .finished(1))
        let drained = await test.waitForEffects(until: ContinuousClock.now.advanced(by: .seconds(5)))
        XCTAssertEqual(drained, .idle)
        let siblingResult = await sibling.value
        XCTAssertEqual(siblingResult, .idle)
        XCTAssertEqual(owner.state, .finished(1))
        let cancellations = await service.cancellations
        XCTAssertTrue(cancellations.isEmpty)
        let idle = await test.waitForEffects(until: .now)
        XCTAssertEqual(idle, .idle)
    }

    @MainActor
    func testTenThousandLatestInputsStayBoundedAcrossKeys() async {
        let first = expectation(description: "first key is active")
        let second = expectation(description: "second key is active")
        let latest = expectation(description: "final replacement starts")
        let service = ControlledService(starts: [1: first, 2: second, 10_002: latest])
        let owner = Machine(
            definition: EffectSpec(),
            initial: .idle,
            effects: MachineEffectConfiguration(
                limits: .init(running: 2, waiting: 1),
                policy: { .latest($0.key) },
                run: { await service.run($0.id) }
            )
        )
        let test = TestMachine(machine: owner)
        owner.send(.request(1, key: 1))
        owner.send(.request(2, key: 2))
        guard await XCTWaiter.fulfillment(of: [first, second], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Initial slots did not become active")
        }
        for id in 3...10_002 {
            XCTAssertEqual(owner.send(.request(id, key: 1)), .committed)
        }
        XCTAssertEqual(owner.send(.request(10_003, key: 2)), .effectCapacityExceeded)
        XCTAssertEqual(owner.state, .requested(10_002))
        await service.finish(1, with: .finished(1))
        guard await XCTWaiter.fulfillment(of: [latest], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Final replacement did not start")
        }
        await service.finish(2, with: .finished(2))
        await service.finish(10_002, with: .finished(10_002))
        await test.waitForEffects()
        let requests = await service.requests
        XCTAssertEqual(requests.sorted(), [1, 2, 10_002])
    }

    #if canImport(Observation)
    @MainActor
    func testCanSendObservesCapacityReleasedWithoutAStateCommit() async {
        let started = expectation(description: "effect starts")
        let service = ControlledService(starts: [1: started])
        let owner = makeMachine(service)
        let session = owner.session()
        let siblingOwner = makeMachine(service)
        let sibling = siblingOwner.session()
        let capacityChanges = ChangeFlag()
        let stateChanges = ChangeFlag()
        let siblingChanges = ChangeFlag()
        let reentryRejected = ChangeFlag()
        XCTAssertEqual(session.send(.request(1, key: 1)), .committed)
        guard await XCTWaiter.fulfillment(of: [started], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Effect did not start")
        }

        let next = EffectSpec.Intent.request(2, key: 2)
        XCTAssertFalse(
            withObservationTracking {
                session.canSend(next)
            } onChange: {
                capacityChanges.set()
                MainActor.assumeIsolated {
                    if session.send(next) == .reentrant { reentryRejected.set() }
                }
            })
        withObservationTracking {
            _ = session.state
        } onChange: {
            stateChanges.set()
        }
        XCTAssertTrue(
            withObservationTracking {
                sibling.canSend(next)
            } onChange: {
                siblingChanges.set()
            })

        await service.finishAll()
        await TestMachine(machine: owner).waitForEffects()
        XCTAssertTrue(session.canSend(next))
        XCTAssertTrue(capacityChanges.isSet)
        XCTAssertTrue(reentryRejected.isSet)
        XCTAssertFalse(stateChanges.isSet)
        XCTAssertFalse(siblingChanges.isSet)
        XCTAssertEqual(owner.state, .requested(1))
    }

    @MainActor
    func testCanSendObservesLatestPromotionButNotReplacementOverwrite() async {
        let first = expectation(description: "first effect starts")
        let second = expectation(description: "second effect starts")
        let promoted = expectation(description: "replacement starts")
        let service = ControlledService(starts: [1: first, 2: second, 4: promoted])
        let owner = Machine(
            definition: EffectSpec(),
            initial: .idle,
            effects: MachineEffectConfiguration(
                limits: .init(running: 2, waiting: 1),
                policy: { .latest($0.key) },
                run: { await service.run($0.id) }
            )
        )
        let session = owner.session()
        XCTAssertEqual(session.send(.stayRequest(1, key: 1)), .stayed)
        XCTAssertEqual(session.send(.stayRequest(2, key: 2)), .stayed)
        guard await XCTWaiter.fulfillment(of: [first, second], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Initial effects did not start")
        }
        XCTAssertEqual(session.send(.stayRequest(3, key: 1)), .stayed)
        let changes = ChangeFlag()
        let next = EffectSpec.Intent.stayRequest(5, key: 2)
        XCTAssertFalse(
            withObservationTracking {
                session.canSend(next)
            } onChange: {
                changes.set()
            })
        XCTAssertEqual(session.send(.stayRequest(4, key: 1)), .stayed)
        XCTAssertFalse(changes.isSet, "Overwriting the same waiting slot does not change admission")

        await service.finish(1, with: .finished(1))
        guard await XCTWaiter.fulfillment(of: [promoted], timeout: 5) == .completed else {
            owner.close()
            await service.finishAll()
            return XCTFail("Replacement did not start")
        }
        XCTAssertTrue(changes.isSet)
        XCTAssertTrue(session.canSend(next))
        XCTAssertFalse(session.canSend(.stayRequest(6, key: 3)), "Both running slots remain occupied")
        XCTAssertEqual(session.state, .idle)
        await service.finishAll()
        await TestMachine(machine: owner).waitForEffects()
    }

    @MainActor
    func testDetachedEffectStartsAfterStateChangeNotification() async {
        let notification = ChangeFlag()
        let reads = ChangeFlag()
        let owner = Machine(
            definition: EffectSpec(),
            initial: .idle,
            effects: MachineEffectConfiguration(
                limits: .init(running: 1, waiting: 0),
                run: { _ in
                    if notification.isSet { reads.set() }
                    return nil
                }
            )
        )
        withObservationTracking {
            _ = owner.state
        } onChange: {
            notification.set()
        }
        XCTAssertEqual(owner.send(.request(1, key: 1)), .committed)
        await TestMachine(machine: owner).waitForEffects()
        XCTAssertTrue(reads.isSet)
    }
    #endif

    @MainActor
    private func makeMachine(_ service: ControlledService, trace: MachineTraceOptions? = nil) -> Machine<EffectSpec> {
        Machine(
            definition: EffectSpec(),
            initial: .idle,
            effects: MachineEffectConfiguration(
                limits: .init(running: 1, waiting: 1),
                policy: { .latest($0.key) },
                run: { await service.run($0.id) }
            ),
            trace: trace
        )
    }
}

private struct EffectSpec: MachineDefinition {
    enum State: Equatable, Sendable { case idle, requested(Int), finished(Int), failed(Int) }
    enum Intent: Sendable { case request(Int, key: Int), stayRequest(Int, key: Int) }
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
        case .intent(.stayRequest(let id, let key)):
            .stay(effect: .init(id: id, key: key))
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
    private(set) var cancellations: [Int] = []

    init(starts: [Int: XCTestExpectation]) { self.starts = starts }

    func run(_ id: Int) async -> EffectSpec.Event? {
        requests.append(id)
        let result: EffectSpec.Event? = await withCheckedContinuation { continuation in
            completions[id] = continuation
            starts[id]?.fulfill()
        }
        if Task.isCancelled { cancellations.append(id) }
        return result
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

#if canImport(Observation)
private final class ChangeFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    var isSet: Bool { lock.withLock { flag } }
    func set() { lock.withLock { flag = true } }
}
#endif
