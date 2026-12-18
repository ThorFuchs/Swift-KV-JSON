# Exchange contract

The initial closed exchange profile uses a fixed format marker and ordered
key/value pairs.

```json
{"entries":[["A",1],["e\u0301",null],["é",{"enabled":true}]],"format":"swift-kv/1"}
```

Import accepts arbitrary association order and rejects unknown envelope fields,
wrong kinds, missing values, invalid keys and duplicates. Export sorts entries
by exact unsigned UTF-8 bytes; nested objects use Swift-JSON scalar key order
and normalized exact decimals. Semantic value equality is preserved; original
lexical spellings and member insertion order are not promised.

Map and JSON limits are independent. Each Swift-JSON operation owns its finite
budget, not one shared cumulative budget across the adapter. Sorting,
intermediate snapshots and copying result bytes carry additional finite
allocation cost. The API does not promise streaming, hard RSS, or a time limit.
Errors expose stable categories and entry indices without rejected content.

The round-trip assertion compares exact sorted associations, not original
map limits: decode creates a map configured with the codec's map limits.
It applies when both directional operations succeed. A tighter input ceiling
can reject a successful export; a tighter output ceiling can reject a
successfully imported map. Neither direction silently changes the value.
