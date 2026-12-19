// SPDX-License-Identifier: Apache-2.0
import KV
import JSON

/// A stage at which Swift-JSON failed to admit or serialize a document.
public enum KVJSONStage: Sendable, Equatable {
    /// Codec configuration validation.
    case configuration
    /// Strict document parse.
    case parsing
    /// Checked construction of the versioned envelope.
    case construction
    /// Strict deterministic serialization.
    case writing
}

/// Structural failures of the versioned document envelope.
public enum KVJSONEnvelopeError: Sendable, Equatable {
    /// The root is not an object.
    case rootNotObject
    /// The required format field is absent.
    case missingFormat
    /// The required entries field is absent.
    case missingEntries
    /// A member other than format or entries exists.
    case unexpectedMember
    /// The format value is not a JSON string.
    case formatNotString
    /// The format identifier is not supported.
    case unsupportedFormat
    /// Entries is not a JSON array.
    case entriesNotArray
}

/// Structural failures of a single association.
public enum KVJSONEntryError: Sendable, Equatable {
    /// The entry is not an array of exactly two values.
    case notPair
    /// The first value is not a JSON string.
    case keyNotString
}

/// A bounded exchange failure. No rejected caller payload is retained.
public enum KVJSONError: Error, Sendable, Equatable {
    /// Swift-JSON's structured failure and the operation stage.
    case json(stage: KVJSONStage, failure: JSONFailure)
    /// An unexpected upstream error, without retaining its payload.
    case unexpectedJSONFailure(stage: KVJSONStage)
    /// The document does not conform to the closed envelope.
    case envelope(KVJSONEnvelopeError)
    /// An association is structurally invalid at the zero-based input index.
    case entry(index: Int, reason: KVJSONEntryError)
    /// The key/map contract failed; index is nil for map-wide failure.
    case mapping(index: Int?, error: KVError)
    /// The entry snapshot would exceed the JSON array item ceiling.
    case stagingArrayLimit(maximum: UInt64)
    /// The operation was cancelled.
    case cancelled
}

/// A versioned, exact JSON exchange codec for finite KV maps.
///
/// Keys are unsigned UTF-8 byte identities; the JSON dependency provides
/// strict syntax and exact semantic values. The format is experimental.
/// This value owns no store and has no implicit Codable or sync behavior.
public struct KVJSONCodec: Sendable {
    /// The initial wire profile identifier.
    public static let format = "swift-kv/1"

    /// Limits enforced on both imported and exported maps.
    public let mapLimits: KVLimits
    /// Limits independently applied to each Swift-JSON operation.
    public let jsonLimits: JSONLimits

    /// Constructs a codec with explicit finite map and JSON profiles.
    public init(mapLimits: KVLimits = .default, jsonLimits: JSONLimits = .balanced)
        throws(KVJSONError) {
        try Self.json(stage: .configuration) { try jsonLimits.validate() }
        self.mapLimits = mapLimits
        self.jsonLimits = jsonLimits
    }

    /// Imports one strict UTF-8 JSON document into a new mapping.
    ///
    /// The parser rejects duplicate object members, invalid UTF-8 and trailing
    /// data; the KV layer rejects duplicate decoded byte-exact association keys.
    public func decode(_ bytes: [UInt8]) throws(KVJSONError) -> KVMap<JSON> {
        try Self.checkCancellation()
        let root = try Self.json(stage: .parsing) {
            try JSONParser(options: .init(limits: jsonLimits)).parse(bytes)
        }
        return try importDocument(root)
    }

    /// Imports text without a lossy transcoding or a separate parsing path.
    public func decode(_ text: String) throws(KVJSONError) -> KVMap<JSON> {
        try Self.checkCancellation()
        let root = try Self.json(stage: .parsing) {
            try JSONParser(options: .init(limits: jsonLimits)).parse(text)
        }
        return try importDocument(root)
    }

    /// Exports one complete deterministic UTF-8 document.
    ///
    /// The codec emits ordered associations, compact scalar-ordered JSON and
    /// exact normalized decimals. It is not a cryptographic canonical writer.
    public func encode(_ map: KVMap<JSON>) throws(KVJSONError) -> [UInt8] {
        try Self.checkCancellation()
        try checkCount(map.count)
        guard UInt64(map.count) <= jsonLimits[.arrayItems] else {
            throw .stagingArrayLimit(maximum: jsonLimits[.arrayItems])
        }

        // The count limits precede sorted snapshot materialization.
        var pairs: [JSON] = []
        for (index, entry) in map.entriesInUTF8Order().enumerated() {
            try Self.checkCancellation()
            guard entry.key.utf8.count <= mapLimits.maximumKeyBytes else {
                throw .mapping(index: index, error: .keyTooLong(maximum: mapLimits.maximumKeyBytes))
            }
            pairs.append(.array([.string(entry.key.string), entry.value]))
        }

        let root: JSON = try Self.json(stage: .construction) {
            .object(try JSONObject(members: [
                JSONMember("format", value: .string(Self.format)),
                JSONMember("entries", value: .array(pairs))
            ], limits: jsonLimits))
        }
        let bytes = try Self.json(stage: .writing) {
            try JSONWriter(options: .init(limits: jsonLimits, indentation: nil,
                                          keyOrder: .scalar, numberStyle: .normalized)).write(root)
        }
        return Array(bytes)
    }

    private func importDocument(_ root: JSON) throws(KVJSONError) -> KVMap<JSON> {
        try Self.checkCancellation()
        guard case .object(let object) = root else { throw .envelope(.rootNotObject) }
        guard let format = object["format"] else { throw .envelope(.missingFormat) }
        guard let entries = object["entries"] else { throw .envelope(.missingEntries) }
        guard object.count == 2 else { throw .envelope(.unexpectedMember) }
        guard case .string(let version) = format else { throw .envelope(.formatNotString) }
        guard version.utf8.elementsEqual(Self.format.utf8) else { throw .envelope(.unsupportedFormat) }
        guard case .array(let pairs) = entries else { throw .envelope(.entriesNotArray) }
        try checkCount(pairs.count)

        var map = KVMap<JSON>(limits: mapLimits)
        for (index, entry) in pairs.enumerated() {
            try Self.checkCancellation()
            guard case .array(let pair) = entry, pair.count == 2 else {
                throw .entry(index: index, reason: .notPair)
            }
            guard case .string(let text) = pair[0] else {
                throw .entry(index: index, reason: .keyNotString)
            }
            do throws(KVError) {
                try map.insert(pair[1], for: KVKey(text))
            } catch {
                throw .mapping(index: index, error: error)
            }
        }
        return map
    }

    private func checkCount(_ count: Int) throws(KVJSONError) {
        guard count <= mapLimits.maximumEntries else {
            throw .mapping(index: nil, error: .entryLimitExceeded(maximum: mapLimits.maximumEntries))
        }
    }

    private static func checkCancellation() throws(KVJSONError) {
        guard !Task.isCancelled else { throw .cancelled }
    }

    private static func json<T>(stage: KVJSONStage, _ operation: () throws -> T)
        throws(KVJSONError) -> T {
        do { return try operation() }
        catch let failure as JSONFailure { throw .json(stage: stage, failure: failure) }
        catch is CancellationError { throw .cancelled }
        catch { throw .unexpectedJSONFailure(stage: stage) }
    }
}
