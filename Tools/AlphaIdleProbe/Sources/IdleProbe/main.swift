import Darwin
import Dispatch
import Foundation
import StateObservationKit

struct Counter: MachineDefinition {
    func transition(
        from state: Int,
        on input: MachineInput<Int, Never>
    ) -> MachineDecision<Int, Int, Never, Never> {
        switch input {
        case .intent(let delta): .commit(state + delta)
        }
    }
}

@MainActor
func liveBytes() -> Int {
    var stats = malloc_statistics_t()
    malloc_zone_statistics(nil, &stats)
    return stats.size_in_use
}

@MainActor
func population(_ count: Int) -> [Machine<Counter>] {
    (0..<count).map {
        Machine(
            definition: Counter(),
            initial: $0,
            effects: .init(limits: .init(running: 1, waiting: 1)) { _ in nil }
        )
    }
}

@MainActor
func measure(_ hold: Bool) {
    for count in [1, 10, 100, 1000] {
        let before = liveBytes()
        var owners = population(count)
        let retained = liveBytes()
        precondition(owners.count == count && owners.last?.state == count - 1)
        if hold && count == 1000 { Thread.sleep(forTimeInterval: 3) }
        owners.removeAll(keepingCapacity: false)
        let released = liveBytes()
        print(
            "machines=\(count) before=\(before) retained=\(retained) released=\(released) retained_delta=\(retained-before) remaining_delta=\(released-before)")
    }
}

_ = population(32)
measure(CommandLine.arguments.contains("--hold"))

if CommandLine.arguments.contains("--positive-control") {
    let finished = DispatchSemaphore(value: 0)
    Task.detached {
        try? await Task.sleep(for: .milliseconds(250))
        finished.signal()
    }
    precondition(finished.wait(timeout: .now() + 3) == .success)
}
