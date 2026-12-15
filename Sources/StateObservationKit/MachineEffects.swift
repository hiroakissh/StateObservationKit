/// How an effect occupies the machine's execution capacity.
public enum MachineEffectPolicy<Key: Hashable & Sendable>: Sendable {
    case run
    case latest(Key)
}

/// Bounds apply across the whole machine. The shared application service may
/// impose stricter limits across machines.
public struct MachineEffectLimits: Sendable {
    public let running: Int
    public let waiting: Int

    public init(running: Int, waiting: Int) {
        self.running = max(0, running)
        self.waiting = max(0, waiting)
    }
}

public struct MachineEffectConfiguration<Definition: MachineDefinition>: Sendable {
    let limits: MachineEffectLimits
    let policy: @Sendable (Definition.Effect) -> MachineEffectPolicy<Definition.EffectKey>
    let run: @Sendable (Definition.Effect) async -> Definition.Event?

    public init(
        limits: MachineEffectLimits,
        policy: @escaping @Sendable (Definition.Effect) -> MachineEffectPolicy<Definition.EffectKey> = { _ in .run },
        run: @escaping @Sendable (Definition.Effect) async -> Definition.Event?
    ) {
        self.limits = limits
        self.policy = policy
        self.run = run
    }
}

@MainActor
final class MachineEffectQueue<Definition: MachineDefinition> {
    typealias Policy = MachineEffectPolicy<Definition.EffectKey>

    private enum Slot: Hashable, Sendable {
        case independent(UInt64)
        case latest(Definition.EffectKey)
    }

    private struct Running {
        let job: Task<Void, Never>
        var replacement: Definition.Effect?
    }

    private let configuration: MachineEffectConfiguration<Definition>
    private var running: [Slot: Running] = [:]
    private var waiting = 0
    private var nextID: UInt64 = 0
    private var closed = false

    init(configuration: MachineEffectConfiguration<Definition>) {
        self.configuration = configuration
    }

    func policy(for effect: Definition.Effect) -> Policy {
        configuration.policy(effect)
    }

    func canAccept(_ policy: Policy) -> Bool {
        guard !closed else { return false }
        if case .latest(let key) = policy, let active = running[.latest(key)] {
            return active.replacement != nil || waiting < configuration.limits.waiting
        }
        return running.count < configuration.limits.running
    }

    /// Called only after successful preflight, in the same synchronous MainActor section.
    func enqueue(
        _ effect: Definition.Effect,
        policy: Policy,
        deliver: @escaping @MainActor @Sendable (Definition.Event) -> Void
    ) {
        switch policy {
        case .run:
            nextID &+= 1
            start(effect, slot: .independent(nextID), deliver: deliver)
        case .latest(let key):
            let slot = Slot.latest(key)
            if var active = running[slot] {
                if active.replacement == nil { waiting += 1 }
                active.replacement = effect
                running[slot] = active
                active.job.cancel()
            } else {
                start(effect, slot: slot, deliver: deliver)
            }
        }
    }

    func close() {
        closed = true
        waiting = 0
        for slot in Array(running.keys) {
            running[slot]?.replacement = nil
            running[slot]?.job.cancel()
        }
    }

    func waitForIdle() async {
        while let job = running.values.first?.job {
            await job.value
        }
    }

    private func start(
        _ effect: Definition.Effect,
        slot: Slot,
        deliver: @escaping @MainActor @Sendable (Definition.Event) -> Void
    ) {
        let run = configuration.run
        let job = Task.detached(priority: Task.currentPriority) { [weak self] in
            let result = Task.isCancelled ? nil : await run(effect)
            await self?.finished(slot: slot, result: result, deliver: deliver)
        }
        running[slot] = Running(job: job)
    }

    private func finished(
        slot: Slot,
        result: Definition.Event?,
        deliver: @escaping @MainActor @Sendable (Definition.Event) -> Void
    ) {
        guard let active = running.removeValue(forKey: slot), !closed else { return }
        if let replacement = active.replacement {
            waiting -= 1
            start(replacement, slot: slot, deliver: deliver)
        } else if let result {
            deliver(result)
        }
    }
}
