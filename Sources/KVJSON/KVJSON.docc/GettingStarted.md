# Getting started

Import the three explicit products in a consumer of the separate adapter package.
Export admits the full document and returns UTF-8 bytes; import returns a fresh
mapping. The following complete example is independently executed as a SwiftPM
consumer.

```swift
import KV
import JSON
import KVJSON

let codec = try KVJSONCodec()
var map = KVMap<JSON>()
try map.insert(.number(try JSONNumber(parsing: "9007199254740993123456789")), for: "é")
try map.insert(.null, for: "e\u{301}")
let bytes = try codec.encode(map)
let restored = try codec.decode(bytes)

let composed = try KVKey("é")
let decomposed = try KVKey("e\u{301}")
let absent = try KVKey("missing")
precondition(restored[composed] == map[composed])
precondition(restored[decomposed] == .present(.null))
precondition(restored[absent] == .missing)
precondition(restored.count == 2)
let again = try codec.encode(restored)
precondition(again == bytes)

do {
    _ = try codec.decode(#"{"format":"swift-kv/1","entries":[["a",null],["\u0061",2]]}"#)
    fatalError("duplicate must fail")
} catch KVJSONError.mapping(index: 1, error: .duplicateKey) {}
print("PASS KVJSONConsumerWitness: exact decimal, Unicode, null/presence, deterministic bytes and duplicate rejection")
```

A JSON null is a present value; a missing association does not occur in the
wire representation. Keys with canonically equivalent Unicode spellings remain
distinct. This example also rejects an escape-equivalent duplicate.
