import Foundation

/// The lifecycle phase represented by an Observation-driven trace event.
public enum ObservationTracePhase: String, Sendable {
    case enqueued
    case started
    case committed
    case rejected
}

/// An ordered, immutable record of work performed by an Observation-driven machine.
///
/// `state` is the state observed at the phase. For a `.committed` event,
/// `nextState` contains the state produced by the reducer. Other phases leave
/// `nextState` as `nil`.
public struct ObservationTraceEvent<State: Sendable, Action: Sendable>: Sendable {
    public let sequence: UInt64
    public let phase: ObservationTracePhase
    public let action: Action
    public let state: State
    public let nextState: State?
    public let pendingActionCount: Int

    public init(
        sequence: UInt64,
        phase: ObservationTracePhase,
        action: Action,
        state: State,
        nextState: State? = nil,
        pendingActionCount: Int
    ) {
        self.sequence = sequence
        self.phase = phase
        self.action = action
        self.state = state
        self.nextState = nextState
        self.pendingActionCount = pendingActionCount
    }

    /// Lifecycle metadata suitable for logging without formatting application payloads.
    public var message: String {
        "[\(sequence)] \(phase.rawValue) pending=\(pendingActionCount)"
    }
}

/// A thread-safe recorder that retains up to `capacity` recent events.
/// Events contain application values. Keep the recorder local to development and tests.
public final class ObservationTraceRecorder<State: Sendable, Action: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    public let capacity: Int
    private var initialState: State?
    private var events: [ObservationTraceEvent<State, Action>] = []
    private var oldestIndex = 0
    private var discarded = 0

    public convenience init() {
        self.init(capacity: 1_024)
    }

    public init(capacity: Int) {
        self.capacity = max(1, capacity)
    }

    public func recordInitialState(_ state: State) {
        lock.lock()
        defer { lock.unlock() }

        guard initialState == nil else { return }
        initialState = state
    }

    public func record(_ event: ObservationTraceEvent<State, Action>) {
        lock.lock()
        var evicted: ObservationTraceEvent<State, Action>?
        var previousInitialState: State?
        defer {
            lock.unlock()
            // Releasing application values may execute their deinitializers.
            withExtendedLifetime((evicted, previousInitialState)) {}
        }

        if initialState == nil {
            initialState = event.state
        }
        if events.count < capacity {
            events.append(event)
            return
        }
        let oldestEvent = events[oldestIndex]
        evicted = oldestEvent
        if oldestEvent.phase == .committed, let nextState = oldestEvent.nextState {
            previousInitialState = initialState
            initialState = nextState
        }
        events[oldestIndex] = event
        oldestIndex = (oldestIndex + 1) % events.count
        discarded += 1
    }

    /// Number of events overwritten since initialization or the last reset.
    public var discardedEventCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return discarded
    }

    public var snapshot: [ObservationTraceEvent<State, Action>] {
        lock.lock()
        defer { lock.unlock() }
        return orderedEvents
    }

    public var committedEvents: [ObservationTraceEvent<State, Action>] {
        snapshot.filter { $0.phase == .committed }
    }

    public var acceptedActions: [Action] {
        committedEvents.map(\.action)
    }

    /// Last state before the retained events, followed by the retained committed states.
    public var stateSequence: [State] {
        lock.lock()
        defer { lock.unlock() }
        guard let initialState else { return [] }
        return [initialState]
            + orderedEvents.compactMap { event in
                guard event.phase == .committed else { return nil }
                return event.nextState
            }
    }

    public func reset() {
        lock.lock()
        let retired = (initialState, events)
        initialState = nil
        events = []
        oldestIndex = 0
        discarded = 0
        lock.unlock()
        withExtendedLifetime(retired) {}
    }

    private var orderedEvents: [ObservationTraceEvent<State, Action>] {
        guard oldestIndex != 0 else { return events }
        return Array(events[oldestIndex...]) + events[..<oldestIndex]
    }
}

/// Sends formatted trace events to an application-owned logging sink.
/// Keep the sink lightweight because it is invoked on the machine's MainActor.
public struct ObservationTraceLogger: Sendable {
    private let sink: @Sendable (String) -> Void

    public init(sink: @escaping @Sendable (String) -> Void) {
        self.sink = sink
    }

    public func log<State: Sendable, Action: Sendable>(
        _ event: ObservationTraceEvent<State, Action>
    ) {
        sink(event.message)
    }
}

#if canImport(os)
import os

public extension ObservationTraceLogger {
    /// Creates a logger backed by the platform unified logging system.
    init(subsystem: String, category: String) {
        let logger = Logger(subsystem: subsystem, category: category)
        self.init { message in
            logger.debug("\(message, privacy: .public)")
        }
    }
}
#endif

/// The values most useful to a development-only state debug overlay.
public struct ObservationDebugSnapshot<State: Sendable, Action: Sendable>: Sendable {
    public let state: State
    public let pendingActionCount: Int
    public let lastAction: Action?
    public let lastPhase: ObservationTracePhase?

    public init(
        state: State,
        pendingActionCount: Int,
        lastAction: Action?,
        lastPhase: ObservationTracePhase?
    ) {
        self.state = state
        self.pendingActionCount = pendingActionCount
        self.lastAction = lastAction
        self.lastPhase = lastPhase
    }
}
