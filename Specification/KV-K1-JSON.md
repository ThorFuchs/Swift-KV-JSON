# KV-K1 — exact JSON exchange profile

Project Editor's Draft, 2026-12-18. Candidate, not a stable wire/API commitment.
Extends [KV-K0](https://github.com/ThorFuchs/Swift-KV/blob/241857cd50b7cf884523e558ea680ce81e1e2d9f/Specification/KV-K0.md) without redefining key identity or mutations.
Swift-JSON 2 is the codec authority; the core stays dependency-free.

## J01 — Document and shape

A document MUST be a single strict UTF-8 JSON text. The root MUST be an object
with exactly two distinct decoded member names, `format` and `entries`.
`format` MUST be the exact string `swift-kv/1`; `entries` MUST be an array.
Each entry MUST be a two-element array, first a JSON string containing a KVKey,
second any admitted JSON value. Unknown fields/versions, missing fields, wrong
types, incorrect tuple arity, duplicate object members (at any depth) and
malformed JSON are rejected. No implicit defaults.

```json
{"entries":[["A",1],["e\u0301",null],["é",{"enabled":true}]],"format":"swift-kv/1"}
```

## J02 — Exact key and presence

Decode each string through KVKey; no case folding, Unicode normalization, path
resolution or numeric conversion. Duplicate decoded UTF-8 keys MUST fail
including duplicates represented with different JSON escapes and duplicates of
present null entries. NFC/NFD are distinct. A present JSON null is a value; a
missing key is not represented by a tuple. Import accepts arbitrary entry
ordering but is failure-atomic (no map returned on failure).

## J03 — Deterministic semantic export

Encode entries in unsigned UTF-8 key order; use Swift-JSON strict compact
JSONWriter with scalar object-key order and normalized exact decimal spelling.
Swift-JSON 2 writes plain decimals, with an exponent only beyond 21 integer digits or
below 10^-6: `1000`, `9.007199254740993123456789e+24`. Swift-JSON 1 wrote `1e3` and
`9007199254740993123456789`. The values are equal, so bytes are only comparable
between the same Swift-JSON major version.
Same admitted semantic map with same limits and writer version MUST yield the
same bytes, independent of insertion order or numeric lexeme; nested objects
are compared by their semantic JSON equality, arrays preserve element order.
For maps admitted by both directional operation profiles, a successful
decode(encode(map)) MUST preserve all exact keys and semantic JSON values,
not whitespace, escape spellings, original decimal lexemes or object member
insertion order. Compare ordered association snapshots, not a KVMap equality
operator; the decoded map receives the codec's mapLimits, not the source map's
resource profile. Encoding success alone does not establish decoding admission
(e.g. inputBytes may be smaller than emitted bytes); decoding success alone does
not establish writing admission (e.g. outputBytes may be smaller). This is not RFC 8785, a cryptographic canonicalization scheme,
a binary64 conversion or a claim that external parsers preserve exact decimals.
Determinism is scoped to the pinned writer and successful operations.

## J04 — Resource contracts

A codec is immutable, Sendable, and holds explicit KVLimits and JSONLimits.
JSONLimits are validated on construction. KVLimits of the codec are independent
of a map's original profile; both encode and decode enforce them. On encode
check entry count against the codec's map limit and JSON arrayItems before
materializing entry snapshots; check each key against the codec key limit.
On decode the strict parser owns document depth, input bytes, text, number,
nodes, retained bytes, work and other limits. Reject entry count before
constructing the result map and then check each imported key. The writer owns
outputBytes and its own admission/work budget. JSON object construction and
writer are separate bounded Swift-JSON calls (not one cumulative upstream meter);
adapter work/snapshots and output-byte copying have additional finite allocation
cost, with entry count capped and upstream document limits applied. No hard RSS,
CPU deadline, streaming, or total composed budget guarantee. Caller-provided
documents/map values may already allocate memory independently. Cancellation is
checked at operation entry and per entry, and by upstream operations; sorting
does not promise a cancellation latency.

## J05 — Typed failure and validation order

The public codec uses typed KVJSONError; stable stage and upstream JSONFailure
metadata are retained without rejected payload. Error reasons include
root/envelope shape, unsupported version, tuple/key shape, KV mapping failures
(with zero-based sequence index when applicable), staging limit, cancellation,
and unexpected upstream error (without arbitrary error payload).
Decode: cancellation, strict JSON parsing, required fields and closed object
shape, format kind/version, entries kind, count, then left-to-right tuple
validity, key validation and insertion. Encode: cancellation, codec entry count
and staging array limit, sorted key checks, JSON envelope construction, strict
writer. Zero-based encode indices refer to sorted output order. Error precedence
inside delegated upstream operations is the pinned dependency's contract. A
failure publishes no partially built result or output bytes.

## J06 — Dependency boundary

KVJSON is separately resolved against the KV core and Swift-JSON 2;
no external dependency in the root KV graph. No implicit Codable contract,
persistence, schema registry, transaction, sync, streaming or release
admission. The standalone KVJSON manifest imports the remote KV and JSON products only. The
original nested package is frozen development provenance, not another maintained
implementation. A source-control dependency on the Swift-KV root alone exposes
KV only; import KVJSON through the standalone Swift-KV-JSON repository. Actual
remote resolution and execution are required before distribution admission.

See [K1 handoff](https://github.com/ThorFuchs/Swift-KV/blob/241857cd50b7cf884523e558ea680ce81e1e2d9f/Handoff/K1-JSON-Adapter.md), foundation witness suite and
adapter conformance tests for executable coverage.
