Align Skills extension with updated spec (2026-07-28): directory caching and skill metadata
### Description

Following [ext-skills #157](https://github.com/modelcontextprotocol/ext-skills/pull/157), two gaps remain in the Python SDK:

- `resources/directory/read` results omit `ttlMs` and `cacheScope`, which are now required by the updated specification.
- The `Skill` model does not support optional `_meta`; metadata is discarded during parsing and serialization.

### Expected fixes

- Add `CacheableResult` support to directory-read results and apply the existing protocol-version-aware handling: include cache fields for `2026-07-28` and later, and omit them for older connections.
- Add an optional `meta` field to `Skill`, serialized as `_meta`, and preserve it through list/get operations.
- Add regression tests and update the relevant documentation and examples.

### References

- Original SDK implementation: https://github.com/modelcontextprotocol/python-sdk/pull/3485
- Specification correction: https://github.com/modelcontextprotocol/ext-skills/pull/157
- Original schema inconsistency report: https://github.com/modelcontextprotocol/ext-skills/issues/156
- Skills conformance implementation: https://github.com/modelcontextprotocol/conformance/pull/330

*AI assistance was used to prepare this issue.*
