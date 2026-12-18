# Swift-KV-JSON

Native, exact, versioned JSON exchange for finite Swift key-value collections.

**Experimental standalone candidate; not a tagged release.** This package
exports `KVJSON`, rather than making Swift-JSON a dependency of the KV core.

- Core: [Swift-KV](https://github.com/ThorFuchs/Swift-KV) at candidate revision
  `468458449d6f92bfd7fec24d10967b7883878571`.
- JSON: [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) **1.13.0**, peeled
  revision `7ee839c95df0f92c93d22e9e26e04f82fd29e83f`.
- Compiler: Swift 6.4.2; declared Apple floors macOS 15 / iOS 18. Actual
  platform admission requires runtime/SDK evidence.

```swift
import KV
import JSON
import KVJSON

let codec = try KVJSONCodec()
var map = KVMap<JSON>()
try map.insert(.null, for: "description")
let bytes = try codec.encode(map)
let restored = try codec.decode(bytes)
```

The versioned exchange profile uses strict UTF-8, exact key identity and JSON
numbers, explicit presence and deterministic semantic serialization. It is
materializing, not streaming or a persisted database; the resource limits are
independent per operation, not a hard aggregate memory limit.

## Candidate consumption

Use an exact reviewed Git revision of this repository, not a version tag.
Consumers that directly import KV and JSON declare those products from their
respective packages as well. Revision-based KV admission is provisional until
the core's own version selection is authorized.

```sh
swift test
python3 -B Tools/qualify.py --output-dir .qualification/native
```

See [normative wire contract](Specification/KV-K1-JSON.md),
[DocC](Sources/KVJSON/KVJSON.docc/KVJSON.md),
[qualification and migration provenance](Evidence/K1-R2/README.md).
The original nested adapter remains frozen historical provenance in the
Swift-KV draft while its pending Apple checks finish; new adapter development
belongs here, not in two maintained copies.
