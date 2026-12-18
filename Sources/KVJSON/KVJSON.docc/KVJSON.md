# ``KVJSON``

Versioned, exact JSON exchange for finite Swift key-value collections.

## Overview

``KVJSONCodec`` encodes and decodes complete strict UTF-8 documents with a
versioned association envelope. It uses Swift-JSON's exact value model and
preserves the KV core's byte-exact key and explicit presence contracts.
No database, Codable coercion, streaming or persistence is implicit.
This is an experimental wire profile.

## Topics

### Guides

- <doc:GettingStarted>
- <doc:ExchangeContract>

### Public types

- ``KVJSONCodec``
- ``KVJSONError``
- ``KVJSONStage``
- ``KVJSONEnvelopeError``
- ``KVJSONEntryError``
