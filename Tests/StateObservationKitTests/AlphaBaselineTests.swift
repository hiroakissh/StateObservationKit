import Dispatch
#if canImport(Darwin)
import Darwin
#endif
import Foundation
import StateObservationKit
import XCTest

final class AlphaBaselineTests: XCTestCase {
    @MainActor
    func testSeededInputIsolation() async {
        for seed in 1...100 {
            let a = Machine(definition: Counter(), initial: 0)
            let b = Machine(definition: Counter(), initial: 0)
            var expectedA = 0
            var expectedB = 0
            var random = UInt64(seed)
            for _ in 0..<1_000 {
                random = random &* 6_364_136_223_846_793_005 &+ 1
                let delta = Int((random >> 32) % 11) - 5
                if random & (1 << 63) == 0 {
                    a.send(delta)
                    expectedA += delta
                } else {
                    b.send(delta)
                    expectedB += delta
                }
            }
            XCTAssertEqual(a.state, expectedA, "seed \(seed)")
            XCTAssertEqual(b.state, expectedB, "seed \(seed)")
        }
    }

    #if canImport(Darwin)
    @MainActor
    func testIdlePopulationResidentMemoryProbe() async throws {
        guard ProcessInfo.processInfo.environment["SOK_ALPHA_BASELINE"] == "1" else {
            throw XCTSkip("Run scripts/run_alpha_baseline.sh to collect Release measurements")
        }
        _ = Machine(definition: Counter(), initial: 0)
        let before = try residentBytes()
        let owners = (0..<1_000).map { Machine(definition: Counter(), initial: $0) }
        let after = try residentBytes()
        XCTAssertEqual(owners.reduce(0) { $0 + $1.state }, 499_500)
        withExtendedLifetime(owners) {}
        print("SOK_BASELINE rss_machines=1000 before=\(before) after=\(after) delta=\(Int64(after) - Int64(before))")
    }

    private func residentBytes() throws -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { throw XCTSkip("Process RSS is unavailable") }
        return info.resident_size
    }
    #endif

    @MainActor
    func testComparableStateUpdateLatency() async throws {
        guard ProcessInfo.processInfo.environment["SOK_ALPHA_BASELINE"] == "1" else {
            throw XCTSkip("Run scripts/run_alpha_baseline.sh to collect Release measurements")
        }
        let clock = DispatchTime.now
        let inputs = 10_000
        let repetitions = 5
        print("SOK_BASELINE os=\(ProcessInfo.processInfo.operatingSystemVersionString) repeats=\(repetitions) inputs=\(inputs)")

        for count in [1, 10, 100, 1_000] {
            var plain = Array(repeating: 0, count: count)
            let legacy = (0..<count).map { _ in
                ObservationDrivenStateMachine<Int, Int>(initial: 0, reducer: { value, delta in value += delta })
            }
            let candidate = (0..<count).map { _ in Machine(definition: Counter(), initial: 0) }

            // Exercise each population before collecting samples.
            for index in 0..<count {
                plain[index] += 1
                await legacy[index].send(1)
                candidate[index].send(1)
            }

            var standardSamples: [UInt64] = []
            var legacySamples: [UInt64] = []
            var currentSamples: [UInt64] = []
            standardSamples.reserveCapacity(inputs * repetitions)
            legacySamples.reserveCapacity(inputs * repetitions)
            currentSamples.reserveCapacity(inputs * repetitions)
            for _ in 0..<repetitions {
                for input in 0..<inputs {
                    let index = input % count
                    let start = clock().uptimeNanoseconds
                    plain[index] += 1
                    standardSamples.append(clock().uptimeNanoseconds - start)
                }
                for input in 0..<inputs {
                    let index = input % count
                    let start = clock().uptimeNanoseconds
                    await legacy[index].send(1)
                    legacySamples.append(clock().uptimeNanoseconds - start)
                }
                for input in 0..<inputs {
                    let index = input % count
                    let start = clock().uptimeNanoseconds
                    candidate[index].send(1)
                    currentSamples.append(clock().uptimeNanoseconds - start)
                }
            }
            XCTAssertEqual(plain, legacy.map(\.state))
            XCTAssertEqual(plain, candidate.map(\.state))
            for (name, samples) in [("swift", standardSamples), ("legacy", legacySamples), ("candidate", currentSamples)] {
                let ordered = samples.sorted()
                let p95 = ordered[(ordered.count * 95 + 99) / 100 - 1]
                let p99 = ordered[(ordered.count * 99 + 99) / 100 - 1]
                print("SOK_BASELINE kind=\(name) machines=\(count) samples=\(samples.count) p95_ns=\(p95) p99_ns=\(p99)")
            }
        }
    }
}

private struct Counter: MachineDefinition {
    func transition(
        from state: Int,
        on input: MachineInput<Int, Never>
    ) -> MachineDecision<Int, Never, Never, Never> {
        switch input {
        case .intent(let delta):
            .commit(state + delta)
        }
    }
}
