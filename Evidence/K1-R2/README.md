# K1-R2 standalone migration

Baseline: [Swift-KV K1-R2 review](https://github.com/ThorFuchs/Swift-KV/blob/241857cd50b7cf884523e558ea680ce81e1e2d9f/Documentation/K1-R2-REVIEW.md).
The adapter sources, DocC and tests/fixtures were transferred byte for byte.
See [provenance](provenance.json) and [prior public API inventory](prior-public-api.json).

The standalone manifest is byte-identical to the previously qualified hybrid
candidate and locks the actual HTTPS Core and JSON dependencies. The spec
retains its semantic requirements, adapting repository references and J06
package-distribution text to the standalone root. No production API change.

**Remote HTTPS qualification PASS** at candidate revision
`cf098d8c98d928b035c95fd72ab6e33ace7c3504` (tree
`2b59e80f9af7c036bc59a64a089cb8d0e92f61d3`): fresh GitHub checkout,
strict Swift 6.4.2 Linux x86_64 debug/release 16/16 each, independent
optimized consumer with all three HTTPS package URLs and disabled dependency
cache PASS, actual revisions and candidate tree verified, executable DocC
example PASS, 32 identical public declarations and DocC warnings-as-errors
PASS. [Machine receipt](remote-qualification.json).

Apple native [run 50383000165](https://github.com/ThorFuchs/Swift-KV-JSON/actions/runs/50383000165)
is separately tracked. Core and iOS Apple gates are tracked in
[Swift-KV run 50381625131](https://github.com/ThorFuchs/Swift-KV/actions/runs/50381625131).
No stable release, physical-device execution, unobserved Apple runtime or
K2 admission is claimed. Candidate revision-based distribution (not SemVer)
is the qualified contract.
