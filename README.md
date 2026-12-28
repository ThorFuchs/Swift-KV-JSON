# Swift-KV-JSON

Native, exact, versioned JSON exchange for finite Swift key-value collections.

**Experimental.** Until 1.0, a new minor version can change the API. This package
exports `KVJSON`, rather than making Swift-JSON a dependency of the KV core.

- Core: [Swift-KV](https://github.com/ThorFuchs/Swift-KV) from 0.1.0.
- JSON: [Swift-JSON](https://github.com/ThorFuchs/Swift-JSON) from 2.0.0.
- `Package.resolved` names the versions this repository is tested with.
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

## Use

```
.package(url: "https://github.com/ThorFuchs/Swift-KV-JSON.git", .upToNextMinor(from: "0.1.0"))
```
Consumers that directly import KV and JSON declare those products from their
respective packages as well.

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
