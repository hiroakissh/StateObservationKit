import Foundation

/// Metadata only. Runtime trace never renders state, intent, output, or service errors.
public struct MachineTraceRecord: Codable, Sendable {
    public enum Outcome: String, Codable, Sendable {
        case committed
        case stayed
        case rejected
        case unavailable
        case capacityExceeded
        case closed
    }

    public let machine: UUID
    public let label: UInt16
    public let sequence: UInt64
    public let cause: UInt64?
    public let outcome: Outcome
}

/// Use a constant numeric application label assigned to a feature.
public struct MachineTraceOptions: Sendable {
    let label: UInt16
    let sink: @MainActor @Sendable (MachineTraceRecord) throws -> Void

    public init(label: UInt16, sink: @escaping @MainActor @Sendable (MachineTraceRecord) throws -> Void) {
        self.label = label
        self.sink = sink
    }
}

/// Shared, bounded JSON Lines storage. The byte limit includes line delimiters.
@MainActor
public final class MachineTraceRecorder {
    public let maxRecords: Int
    public let maxBytes: Int
    public private(set) var droppedRecords = 0
    public private(set) var retainedBytes = 0

    private var lines: [Data?] = []
    private var first = 0
    private let encoder = JSONEncoder()

    public init(maxRecords: Int, maxBytes: Int) {
        self.maxRecords = max(0, maxRecords)
        self.maxBytes = max(0, maxBytes)
    }

    public var count: Int { lines.count - first }

    public func record(_ event: MachineTraceRecord) throws {
        var line = try encoder.encode(event)
        line.append(0x0a)
        guard maxRecords > 0, line.count <= maxBytes else {
            droppedRecords += 1
            return
        }
        while count >= maxRecords || retainedBytes > maxBytes - line.count {
            if let old = lines[first] { retainedBytes -= old.count }
            lines[first] = nil
            first += 1
            droppedRecords += 1
        }
        if first > 0 && first >= count {
            lines.removeFirst(first)
            first = 0
        }
        lines.append(line)
        retainedBytes += line.count
    }

    public func jsonLines() -> Data {
        var data = Data()
        data.reserveCapacity(retainedBytes)
        for case let line? in lines[first...] { data.append(line) }
        return data
    }
}
