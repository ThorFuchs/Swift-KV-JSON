// SPDX-License-Identifier: Apache-2.0
// Independently compiled public-surface and exact exchange witness.
import KV
import JSON
import KVJSON

func requiresSendable<T: Sendable>(_ value: T) {}

let codec = try KVJSONCodec()
requiresSendable(codec)
let encode: (KVMap<JSON>) throws(KVJSONError) -> [UInt8] = codec.encode
let fromBytes: ([UInt8]) throws(KVJSONError) -> KVMap<JSON> = codec.decode
let fromText: (String) throws(KVJSONError) -> KVMap<JSON> = codec.decode

let input = #"{"format":"swift-kv/1","entries":[["é",{"b":9007199254740993123456789,"a":[-0,1.00]}],["a",false],["e\u0301",null],["A",""]]}"#
let map = try fromText(input)
requiresSendable(map)
let expected = #"{"entries":[["A",""],["a",false],["é",null],["é",{"a":[0,1],"b":9.007199254740993123456789e+24}]],"format":"swift-kv/1"}"#
let bytes = try encode(map)
precondition(bytes == Array(expected.utf8))
let decoded = try fromBytes(bytes)
let textDecoded = try fromText(expected)
let entries = map.entriesInUTF8Order()
precondition(decoded.entriesInUTF8Order() == entries)
precondition(textDecoded.entriesInUTF8Order() == entries)
let nfc = try KVKey("é")
let nfd = try KVKey("e\u{301}")
let absent = try KVKey("missing")
precondition(decoded[nfc] != decoded[nfd])
precondition(decoded[nfd] == .present(.null))
precondition(decoded[absent] == .missing)
for offset in entries.indices {
    var permuted = KVMap<JSON>()
    for i in entries.indices {
        let entry = entries[(i + offset) % entries.count]
        try permuted.insert(entry.value, for: entry.key)
    }
    let reordered = try encode(permuted)
    precondition(reordered == bytes)
}

// Import and export may have independent admission ceilings.
var limits = JSONLimits.balanced
limits[.inputBytes] = 1
let smallInput = try KVJSONCodec(jsonLimits: limits)
let output = try smallInput.encode(map)
precondition(output == bytes)
do throws(KVJSONError) {
    _ = try smallInput.decode(output)
    fatalError("input quota was bypassed")
} catch .json(stage: .parsing, let failure) {
    precondition(failure.resource?.metric == .inputBytes)
}
limits = .balanced
limits[.outputBytes] = 1
let smallOutput = try KVJSONCodec(jsonLimits: limits)
let accepted = try smallOutput.decode(bytes)
precondition(accepted.entriesInUTF8Order() == entries)
do throws(KVJSONError) {
    _ = try smallOutput.encode(map)
    fatalError("output quota was bypassed")
} catch .json(stage: .writing, let failure) {
    precondition(failure.resource?.metric == .outputBytes)
}
precondition(map.entriesInUTF8Order() == entries)
do throws(KVJSONError) {
    _ = try codec.decode(#"{"format":"swift-kv/1","entries":[["x",null],["\u0078",1]]}"#)
    fatalError("duplicate was admitted")
} catch .mapping(index: 1, error: .duplicateKey) {}
let error = KVJSONError.cancelled
requiresSendable(error)
precondition(error == .cancelled)
print("PASS K1R2: typed functions, Sendable, exact golden bytes, permutations, presence, directional quotas, duplicate rejection")
