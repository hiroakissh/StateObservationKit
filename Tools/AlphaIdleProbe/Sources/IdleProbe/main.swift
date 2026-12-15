import Darwin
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
func holdPopulation(withPositiveControl: Bool) {
    let deadline = Date().addingTimeInterval(3)
    var controlRan = false
    if withPositiveControl {
        Task { @MainActor in
            controlRan = true
        }
    }
    let wakeup = Timer(fire: deadline, interval: 0, repeats: false) { _ in }
    RunLoop.current.add(wakeup, forMode: .default)
    RunLoop.current.run(until: deadline)
    precondition(!withPositiveControl || controlRan)
}

@MainActor
func measure(hold: Bool, positiveControl: Bool) {
    for count in [1, 10, 100, 1000] {
        let before = liveBytes()
        var owners = population(count)
        let retained = liveBytes()
        precondition(owners.count == count && owners.last?.state == count - 1)
        if (hold || positiveControl) && count == 1000 {
            withExtendedLifetime(owners) {
                holdPopulation(withPositiveControl: positiveControl)
            }
        }
        owners.removeAll(keepingCapacity: false)
        let released = liveBytes()
        print(
            "machines=\(count) before=\(before) retained=\(retained) released=\(released) retained_delta=\(retained-before) remaining_delta=\(released-before)")
    }
}

_ = population(32)
measure(
    hold: CommandLine.arguments.contains("--hold"),
    positiveControl: CommandLine.arguments.contains("--positive-control")
)
