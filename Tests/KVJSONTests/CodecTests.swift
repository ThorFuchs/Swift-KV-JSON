// SPDX-License-Identifier: Apache-2.0
import KV
import JSON
import KVJSON
import Foundation
import Testing

private func snapshot(_ map: KVMap<JSON>) -> [KVEntry<JSON>] { map.entriesInUTF8Order() }

@Test func emptyGolden() throws {
    let codec = try KVJSONCodec()
    let map = KVMap<JSON>()
    let bytes = try codec.encode(map)
    #expect(bytes == Array(#"{"entries":[],"format":"swift-kv/1"}"#.utf8))
    #expect(try codec.decode(bytes).isEmpty)
}

@Test func exactUnicodeNullAndMissing() throws {
    let codec = try KVJSONCodec()
    let wire = #"{"format":"swift-kv/1","entries":[["é",true],["e\u0301",null],["A",""],["a",false],["0",0]]}"#
    let map = try codec.decode(wire)
    #expect(map.count == 5)
    #expect(try map["é"] == .present(.boolean(true)))
    #expect(try map["e\u{301}"] == .present(.null))
    #expect(try map["A"] == .present(.string("")))
    #expect(try map["a"] == .present(.boolean(false)))
    #expect(try map["0"] == .present(.number(0)))
    #expect(try map["missing"] == .missing)
    let bytes = try codec.encode(map)
    #expect(bytes == Array(#"{"entries":[["0",0],["A",""],["a",false],["é",null],["é",true]],"format":"swift-kv/1"}"#.utf8))
    #expect(try snapshot(codec.decode(bytes)) == snapshot(map))
}

@Test func complexExactValuesAndDeterminism() throws {
    let codec = try KVJSONCodec()
    let a = try codec.decode(#"{"format":"swift-kv/1","entries":[["z",{"v":9007199254740993123456789,"a":[-0,0.1000,1e50,null]}],["a","e\u0301"]]}"#)
    let b = try codec.decode(#"{"entries":[["a","é"],["z",{"a":[0,1e-1,10e49,null],"v":9007199254740993123456789.0}]],"format":"swift-kv/1"}"#)
    let bytes = try codec.encode(a)
    #expect(try bytes == codec.encode(b))
    #expect(try snapshot(codec.decode(bytes)) == snapshot(a))
    guard case .present(.object(let z)) = try a["z"] else { Issue.record("missing object"); return }
    #expect(z["v"] == .number(try JSONNumber(parsing: "9007199254740993123456789")))
}

@Test func permutationsAndSourceProfile() throws {
    let codec = try KVJSONCodec(mapLimits: KVLimits(maximumEntries: 3))
    var a = KVMap<JSON>()
    var b = KVMap<JSON>()
    for key in ["é", "a", "e\u{301}"] { try a.insert(.string(key), for: key) }
    for key in ["e\u{301}", "é", "a"] { try b.insert(.string(key), for: key) }
    #expect(try codec.encode(a) == codec.encode(b))
    #expect(try codec.decode(codec.encode(a)).limits == codec.mapLimits)
    #expect(a.limits != codec.mapLimits)
}

@Test func invalidClosedEnvelope() throws {
    let codec = try KVJSONCodec()
    let cases: [(String, KVJSONEnvelopeError)] = [
        ("null", .rootNotObject),
        (#"{"entries":[]}"#, .missingFormat),
        (#"{"format":"swift-kv/1"}"#, .missingEntries),
        (#"{"format":"swift-kv/1","entries":[],"extra":null}"#, .unexpectedMember),
        (#"{"format":1,"entries":[]}"#, .formatNotString),
        (#"{"format":"swift-kv/2","entries":[]}"#, .unsupportedFormat),
        (#"{"format":"swift-kv/1","entries":{}}"#, .entriesNotArray)
    ]
    for (wire, reason) in cases {
        #expect(throws: KVJSONError.envelope(reason)) { try codec.decode(wire) }
    }
}

@Test func invalidTupleAndKeys() throws {
    let codec = try KVJSONCodec()
    #expect(throws: KVJSONError.entry(index: 1, reason: .notPair)) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[["good",0],["bad"]]}"#)
    }
    #expect(throws: KVJSONError.entry(index: 0, reason: .keyNotString)) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[[1,2]]}"#)
    }
    #expect(throws: KVJSONError.mapping(index: 0, error: .emptyKey)) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[["",null]]}"#)
    }
    #expect(throws: KVJSONError.mapping(index: 0, error: .nulInKey)) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[["a\u0000",null]]}"#)
    }
    #expect(throws: KVJSONError.mapping(index: 1, error: .duplicateKey)) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[["a",null],["\u0061",2]]}"#)
    }
}

@Test func malformedParserStage() throws {
    let codec = try KVJSONCodec()
    let inputs: [[UInt8]] = [
        Array(#"{"format":"swift-kv/1","\u0066ormat":"swift-kv/1","entries":[]}"#.utf8),
        Array(#"{"format":"swift-kv/1","entries":[["k",{"a":1,"\u0061":2}]]}"#.utf8),
        Array(#"{"format":"swift-kv/1","entries":[["\uD800",1]]}"#.utf8),
        Array(#"{"format":"swift-kv/1","entries":[]}"#.utf8) + Array(" null".utf8),
        [0x22, 0xC0, 0xAF, 0x22]
    ]
    for bytes in inputs {
        do {
            _ = try codec.decode(bytes)
            Issue.record("malformed input admitted")
        } catch KVJSONError.json(stage: .parsing, failure: _) {
            // Expected strict parser failure.
        } catch { Issue.record("unexpected error classification") }
    }
}

@Test func codecMapLimitsApplyInBothDirections() throws {
    let limits = try KVLimits(maximumEntries: 1, maximumKeyBytes: 2)
    let codec = try KVJSONCodec(mapLimits: limits)
    #expect(throws: KVJSONError.mapping(index: nil, error: .entryLimitExceeded(maximum: 1))) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[["a",0],["b",0]]}"#)
    }
    #expect(throws: KVJSONError.mapping(index: 0, error: .keyTooLong(maximum: 2))) {
        try codec.decode(#"{"format":"swift-kv/1","entries":[["e\u0301",null]]}"#)
    }
    var map = KVMap<JSON>()
    try map.insert(.null, for: "e\u{301}")
    #expect(throws: KVJSONError.mapping(index: 0, error: .keyTooLong(maximum: 2))) { try codec.encode(map) }
    try map.insert(.null, for: "a")
    #expect(throws: KVJSONError.mapping(index: nil, error: .entryLimitExceeded(maximum: 1))) { try codec.encode(map) }
    #expect(try codec.decode(#"{"format":"swift-kv/1","entries":[["é",null]]}"#).count == 1)
    let restricted = try KVJSONCodec(mapLimits: KVLimits(maximumEntries: 0))
    #expect(try restricted.decode(restricted.encode(KVMap<JSON>())).isEmpty)
}

@Test func independentJSONLimitsAndConfiguration() throws {
    var limits = JSONLimits.balanced
    limits[.inputBytes] = 4
    let smallInput = try KVJSONCodec(jsonLimits: limits)
    do { _ = try smallInput.decode(#"{"format":"swift-kv/1","entries":[]}"#); Issue.record("input quota") }
    catch KVJSONError.json(stage: .parsing, let failure) {
        #expect(failure.resource?.metric == .inputBytes)
    }
    limits = .balanced
    limits[.outputBytes] = 1
    let smallOutput = try KVJSONCodec(jsonLimits: limits)
    do { _ = try smallOutput.encode(KVMap()); Issue.record("output quota") }
    catch KVJSONError.json(stage: .writing, let failure) {
        #expect(failure.resource?.metric == .outputBytes)
    }
    limits = .balanced
    limits[.arrayItems] = 0
    var map = KVMap<JSON>(); try map.insert(.null, for: "k")
    let smallArray = try KVJSONCodec(jsonLimits: limits)
    #expect(throws: KVJSONError.stagingArrayLimit(maximum: 0)) { try smallArray.encode(map) }
    limits = .balanced
    limits[.cancellationQuantum] = 0
    do { _ = try KVJSONCodec(jsonLimits: limits); Issue.record("invalid configuration") }
    catch KVJSONError.json(stage: .configuration, let failure) { #expect(failure.code == .invalidLimits) }
}

@Test func explicitDepthAndTextLimits() throws {
    var limits = JSONLimits.balanced
    limits[.maxDepth] = 2
    let codec = try KVJSONCodec(jsonLimits: limits)
    do { _ = try codec.decode(#"{"format":"swift-kv/1","entries":[["k",null]]}"#); Issue.record("depth") }
    catch KVJSONError.json(stage: .parsing, let failure) { #expect(failure.resource?.metric == .maxDepth) }
    var map = KVMap<JSON>()
    try map.insert(.null, for: "k")
    do { _ = try codec.encode(map); Issue.record("depth") }
    catch KVJSONError.json(stage: .construction, let failure) { #expect(failure.resource?.metric == .maxDepth) }
    limits = .balanced
    limits[.stringBytes] = 12 // format marker fits; value does not.
    let textCodec = try KVJSONCodec(jsonLimits: limits)
    do {
        _ = try textCodec.decode(#"{"format":"swift-kv/1","entries":[["k","abcdefghijklmn"]]}"#)
        Issue.record("text quota")
    } catch KVJSONError.json(stage: .parsing, let failure) {
        #expect(failure.resource?.metric == .stringBytes)
    }
}

@Test func cancellationIsTypedAndNoResult() async throws {
    let codec = try KVJSONCodec()
    let task = Task { () -> KVJSONError? in
        // Cancellation wakes the suspended task; no unsafe task handle.
        try? await Task.sleep(for: .seconds(60))
        do throws(KVJSONError) {
            _ = try codec.decode(#"{"format":"swift-kv/1","entries":[]}"#)
            return nil
        } catch { return error }
    }
    task.cancel()
    let result = await task.value
    #expect(result == .cancelled)
}

@Test func independentGoldenCorpus() throws {
    // Fixture is independently authored wire bytes, not generated by KVJSON.
    let url = try #require(Bundle.module.url(forResource: "golden", withExtension: "json", subdirectory: "Fixtures"))
    let expected = Array(try Data(contentsOf: url))
    let codec = try KVJSONCodec()
    let map = try codec.decode(expected)
    #expect(map.count == 4)
    #expect(try codec.encode(map) == expected)
    #expect(try map["nil"] == .present(.null))
    #expect(try map["absent"] == .missing)
    #expect(try map["é"] != map["e\u{301}"])
}
