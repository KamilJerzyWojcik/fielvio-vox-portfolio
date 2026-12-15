import Foundation

public enum LiveMode: String, Codable, CaseIterable, Sendable {
    case captions, translatedCaptions = "translated_captions", lector
    public var key: MobileStringKey {
        switch self { case .captions: .captions; case .translatedCaptions: .translatedCaptions; case .lector: .lector }
    }
}
public enum MobileFailure: Error, Equatable, Sendable {
    case staleSession, alreadyActive, unsupportedPair, invalidTranscript, unavailable, timeout
}
public struct LiveSelection: Equatable, Sendable {
    public var mode: LiveMode
    public var source: String
    public var target: String?
    public init(mode: LiveMode, source: String, target: String?) { self.mode = mode; self.source = source; self.target = target }
    public func validate(codes: Set<String>) throws {
        if mode == .captions {
            guard (source == "auto" || codes.contains(source)) && target == nil else { throw MobileFailure.unsupportedPair }
        } else {
            guard let target, codes.contains(source), codes.contains(target), source != target else { throw MobileFailure.unsupportedPair }
        }
    }
}
public struct SessionIdentity: Equatable, Sendable {
    public let session: String
    public let epoch: String
    public init(session: String = UUID().uuidString, epoch: String = UUID().uuidString) { self.session = session; self.epoch = epoch }
}
public struct SessionGate: Sendable {
    public enum Phase: String, Sendable { case idle, preparing, running, stopping, finished }
    public private(set) var identity: SessionIdentity?
    public private(set) var phase: Phase = .idle
    public init() {}
    public mutating func begin() throws -> SessionIdentity {
        guard phase == .idle || phase == .finished else { throw MobileFailure.alreadyActive }
        let value = SessionIdentity(); identity = value; phase = .preparing; return value
    }
    public mutating func connected(_ value: SessionIdentity) throws {
        guard identity == value, phase == .preparing else { throw MobileFailure.staleSession }
        phase = .running
    }
    public mutating func stopping() { if identity != nil { phase = .stopping } }
    public mutating func finish(_ value: SessionIdentity) { if identity == value { phase = .finished } }
    public func acceptsAudio(_ value: SessionIdentity) -> Bool { identity == value && phase == .running }
    public func acceptsText(_ value: SessionIdentity) -> Bool { identity == value && (phase == .running || phase == .stopping) }
}

public struct SourceLedger: Sendable {
    public private(set) var text = ""
    private var seen: [String: String] = [:]
    private var sequence: Int = -1
    private var turns = Set<String>()
    private var boundary = false
    public init() {}
    public mutating func turnEnded(id: String) {
        guard !id.isEmpty, turns.insert(id).inserted else { return }
        if !text.isEmpty { boundary = true }
    }
    public mutating func append(id: String, text value: String, sequence next: Int?) throws {
        guard !id.isEmpty, value.utf8.count <= 65536 else { throw MobileFailure.invalidTranscript }
        if let old = seen[id] {
            guard old == value else { throw MobileFailure.invalidTranscript }
            if let next {
                guard next <= sequence + 1 else { throw MobileFailure.invalidTranscript }
                if next == sequence + 1 { sequence = next }
            }
            return
        }
        if let next { guard next == sequence + 1 else { throw MobileFailure.invalidTranscript } }
        guard seen.count < 100_000, text.utf8.count + value.utf8.count < 4_000_000 else { throw MobileFailure.invalidTranscript }
        if let next { sequence = next }
        seen[id] = value
        if boundary && !text.isEmpty { text += "\n" }
        boundary = false; text += value
    }
}
public struct TranslationLedger: Sendable {
    private var completed: [String] = []
    private var current = ""
    private var seenChunks: [String: String] = [:]
    private var seenTurns: [String: String] = [:]
    private var completedBytes = 0
    public var text: String { (completed + (current.isEmpty ? [] : [current])).joined(separator: "\n") }
    public init() {}
    @discardableResult public mutating func delta(_ value: String, id: String? = nil) -> Bool {
        if let id, let old = seenChunks[id] { return old == value }
        guard completedBytes + current.utf8.count + value.utf8.count < 4_000_000, seenChunks.count < 100_000 else { return false }
        if let id { seenChunks[id] = value }
        current += value; return true
    }
    @discardableResult public mutating func final(_ value: String, turnID: String) -> Bool {
        if let old = seenTurns[turnID] { return old == value }
        guard !turnID.isEmpty, completedBytes + value.utf8.count < 4_000_000 else { return false }
        seenTurns[turnID] = value
        if !value.isEmpty { completed.append(value); completedBytes += value.utf8.count }
        current = ""; return true
    }
}

public enum JSONValue: Codable, Equatable, Sendable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let x = try? c.decode(Bool.self) { self = .bool(x) }
        else if let x = try? c.decode(String.self) { self = .string(x) }
        else if let x = try? c.decode(Double.self) { self = .number(x) }
        else if let x = try? c.decode([String: JSONValue].self) { self = .object(x) }
        else { self = .array(try c.decode([JSONValue].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self { case .string(let x): try c.encode(x); case .number(let x): try c.encode(x); case .bool(let x): try c.encode(x); case .object(let x): try c.encode(x); case .array(let x): try c.encode(x); case .null: try c.encodeNil() }
    }
    public var string: String? { if case .string(let x) = self { return x }; return nil }
    public var object: [String: JSONValue]? { if case .object(let x) = self { return x }; return nil }
    public var integer: Int? { if case .number(let x) = self, x.isFinite, x.rounded() == x, abs(x) < 9e15 { return Int(x) }; return nil }
    public var boolean: Bool? { if case .bool(let x) = self { return x }; return nil }
}

public enum CloseEvidence {
    public static func isComplete(_ receipt: [String: JSONValue], inputDrained: Bool) -> Bool {
        inputDrained && receipt["providerClosed"]?.boolean == true && receipt["captureComplete"]?.boolean == true
            && receipt["openTurnCount"]?.integer == 0 && receipt["wireIncomplete"]?.boolean == false
    }
}

/// Session-scoped events are fenced; process-wide failures must still reach the owner.
public enum RuntimeSignal: Equatable, Sendable {
    case ignore, failure(String), closed([String: JSONValue]), payload([String: JSONValue])
    public static func route(_ event: [String: JSONValue], for identity: SessionIdentity) -> Self {
        let kind = event["event"]?.string
        let scoped = event["session_id"] != nil || event["epoch_id"] != nil
        if !scoped, kind == "runtime_error" {
            return .failure(event["error"]?.object?["code"]?.string ?? "RUNTIME_FAILED")
        }
        guard event["session_id"]?.string == identity.session, event["epoch_id"]?.string == identity.epoch else { return .ignore }
        switch kind {
        case "live_error", "runtime_error": return .failure("LIVE_PROVIDER_FAILED")
        case "live_closed": return .closed(event["receipt"]?.object ?? [:])
        default: if let payload = event["payload"]?.object { return .payload(payload) }; return .ignore
        }
    }
}
