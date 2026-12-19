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

    private struct Request {
        let effect: Definition.Effect
        let deliver: @MainActor @Sendable (Definition.Event) -> Void
    }

    private struct Running {
        let job: Task<Void, Never>
        var replacement: Request?
    }

    private let configuration: MachineEffectConfiguration<Definition>
    private var running: [Slot: Running] = [:]
    private var waiting = 0
    private var nextID: UInt64 = 0
    private var closed = false
    #if canImport(Observation)
    var capacityChanged: (() -> Void)?
    private var isDelivering = false
    #endif
    private var idleWaiters: [UInt64: CheckedContinuation<Bool, Never>] = [:]
    private var nextWaiterID: UInt64 = 0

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
        let request = Request(effect: effect, deliver: deliver)
        let changed: Bool
        switch policy {
        case .run:
            nextID &+= 1
            start(request, slot: .independent(nextID))
            changed = true
        case .latest(let key):
            let slot = Slot.latest(key)
            if var active = running[slot] {
                changed = active.replacement == nil
                if changed { waiting += 1 }
                active.replacement = request
                running[slot] = active
                active.job.cancel()
            } else {
                start(request, slot: slot)
                changed = true
            }
        }
        #if canImport(Observation)
        if changed && !isDelivering { capacityChanged?() }
        #endif
    }

    func close() {
        closed = true
        waiting = 0
        for slot in Array(running.keys) {
            running[slot]?.replacement = nil
            running[slot]?.job.cancel()
        }
    }

    var isIdle: Bool { running.isEmpty }

    func waitForIdle() async -> Bool {
        guard !Task.isCancelled else { return false }
        if running.isEmpty { return true }

        nextWaiterID &+= 1
        let id = nextWaiterID
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(returning: false)
                } else if running.isEmpty {
                    continuation.resume(returning: true)
                } else {
                    idleWaiters[id] = continuation
                }
            }
        } onCancel: {
            Task { @MainActor in
                self.idleWaiters.removeValue(forKey: id)?.resume(returning: false)
            }
        }
    }

    private func start(_ request: Request, slot: Slot) {
        let run = configuration.run
        let effect = request.effect
        let deliver = request.deliver
        let job = Task.detached(priority: Task.currentPriority) { [weak self] in
            let result = Task.isCancelled ? nil : await run(effect)
            await self?.finished(slot: slot, result: result, deliver: deliver)
        }
        running[slot] = Running(job: job)
    }

    private func finished(
        slot: Slot,
        result: Definition.Event?,
        deliver: @MainActor @Sendable (Definition.Event) -> Void
    ) {
        guard let active = running.removeValue(forKey: slot) else { return }
        defer { notifyIdleWaiters() }
        guard !closed else { return }
        if let replacement = active.replacement {
            waiting -= 1
            start(replacement, slot: slot)
        } else if let result {
            // Delivery can enqueue another effect. Publish only once, after
            // the completion event and any new reservation are both handled.
            #if canImport(Observation)
            isDelivering = true
            defer { isDelivering = false }
            #endif
            deliver(result)
        }
        #if canImport(Observation)
        capacityChanged?()
        #endif
    }

    private func notifyIdleWaiters() {
        guard running.isEmpty else { return }
        let completed = idleWaiters
        idleWaiters.removeAll()
        for waiter in completed.values {
            waiter.resume(returning: true)
        }
    }
}
