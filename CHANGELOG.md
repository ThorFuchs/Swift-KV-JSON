# Changelog

Until 1.0, a new minor version (0.2.0) can change the API. Patch versions (0.1.1) don't.

## 0.1.0

The first tagged version.

- `KVJSONCodec` writes a `KVMap<JSON>` as versioned JSON (format `swift-kv/1`) and reads it back.
  Keys and numbers stay exact, and a key with JSON null differs from a missing key.
- Limits for entries, key length and JSON apply to each operation.
- `KVJSONError` tells at which stage an operation failed.
- Works with Swift-KV from 0.1.0 and Swift-JSON from 2.0.0.
