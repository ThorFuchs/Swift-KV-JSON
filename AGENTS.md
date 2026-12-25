# Working on Swift-KV-JSON

This is the canonical standalone candidate for the KVJSON adapter, migrated
from ThorFuchs/Swift-KV K1-R2. Read Specification/KV-K1-JSON.md and
Evidence/K1-R2/provenance.json before modifying API, wire format or dependencies.
Core Swift-KV stays independent and Swift-JSON defines exact JSON semantics.
Preserve exact UTF-8 byte identity, present null versus absence, deterministic
semantic serialization, typed failures, finite admission and unchanged
caller-owned data on failure. No normalization, lossy parsing, implicit
Codable conversion, unbounded resource claim, unsafe or unchecked Sendable
implementation. Keep tests and DocC current. Use strict Swift 6.4.2 release
and debug, version ranges up to the next major version with a committed
Package.resolved, actual remote consumers and explicit platform evidence.
No tag, stable release, merge, changes to other package implementations or K2
admission without owner authorization. Raw logs/builds stay outside Git;
commit only compact source-bound receipts. Never infer Apple SDK/runtime pass
from Linux, WASI, or a queued CI job.
