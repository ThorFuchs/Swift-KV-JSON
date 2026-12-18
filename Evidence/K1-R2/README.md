# K1-R2 standalone migration

Baseline: [Swift-KV K1-R2 review](https://github.com/ThorFuchs/Swift-KV/blob/241857cd50b7cf884523e558ea680ce81e1e2d9f/Documentation/K1-R2-REVIEW.md).
The adapter sources, DocC and tests/fixtures were transferred byte for byte.
See [provenance](provenance.json) and [prior public API inventory](prior-public-api.json).

The standalone manifest is byte-identical to the previously qualified hybrid
candidate and locks the actual HTTPS Core and JSON dependencies. The spec
retains its semantic requirements, adapting repository references and J06
package-distribution text to the standalone root. No production API change.

Actual remote qualification is a separate gate; use the replay harness and
require a fresh consumer of the exact published candidate revision. No
platform or stable release is claimed from migration alone.
