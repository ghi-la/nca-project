The docstring saying "not a closed set" while the model silently drops unknown keys is the bug in one line, and the `_serialize` sieving makes it worse because even a correct handler result loses the extra capability before it reaches the wire. Fixing one without the other will leave the second failure mode in place.

The workaround you found is the right shape but it should not be necessary. Editing the serialized result in middleware means the capability is present on the wire while the server's own type model says it is not, so anything that introspects `ServerCapabilities` locally (health checks, capability reflection, tests) will disagree with what the client sees. That divergence is the thing to eliminate, not just the symptom.

The fix is a single behavioral decision applied in two places: `ServerCapabilities` should model the known keys and permit extras, and `_serialize` should pass through keys it does not recognize instead of sieving to the schema. Once both are true, a server can advertise an extension like `events` with a typed field for the known keys and an open tail for the rest, and local introspection matches the wire.

On the ordering you listed: option 1 is the right default and it is also the smallest change, because "not a closed set" is already the documented contract, so the implementation is the thing that is wrong. Typing `events` explicitly is a good second step, but it should not gate the pass-through, otherwise every future extension re-opens the same gap.

The reason this is worth fixing even though a workaround exists: an extension protocol only works if a server can advertise it without patching internals. If advertising requires middleware, then only servers willing to reach into SDK internals can support the extension, and the ecosystem fragments by implementation detail rather than by capability.

The pattern generalizes to any extension mechanism: keep the known fields typed, keep the container open, and let the negotiated capability set decide behavior. We ended up on that model wiring multiple upstream APIs behind one MCP server (corpusiq.io) precisely because new capabilities kept arriving faster than the schema could type them.

Reproduced on main `2118f14f` with mcp/mcp-types 2.3.0. The public capability models discard unknown keys, and the generated wire model discards them again through `ServerRunner._serialize` → `serialize_server_result`.

I prepared a [fork candidate](https://github.com/epistemedeus/python-sdk/commit/f0201a733a39c9aaf4e1f5d598d563d94b8bf27c) that preserves unknown keys only on `ClientCapabilities` and `ServerCapabilities`, including their generated schema-era models. Known fields still validate; nested known capability objects stay closed. The wire sieve still removes cross-era `tasks` on 2026-07-28 and `extensions` on older versions. This is not a hardcoded `events` field.

The regression checks actual Streamable HTTP discover bytes, modern and legacy SDK consumers, another unknown capability key, malformed known fields and an ordinary tools call. Independent remote replay passes the full pytest suite and the strict 100% coverage gate, plus the edited-test Ruff/Pyright checks.

This is a fork patch, not an upstream release or complete Events implementation. It does not register `events/*` methods, verify callbacks or deliver subscriptions; your middleware remains the workaround for installed releases without this fix. Prepared with AI assistance and independently reviewed/tested. No new PR is being opened or the automatically closed draft reopened.
Thanks for this. I tested it against [mcp-webhook-events](https://github.com/s1980amber-commits/mcp-webhook-events), which currently relies on the middleware workaround.

Setup: mcp and mcp-types 2.3.0 from PyPI, with the mcp-types part of your change applied (it applies cleanly to the 2.3.0 release). A real `MCPServer` with the library installed, our middleware removed, and `events` added through the low-level server's `get_capabilities`, the same way as your test. Checked with an actual `server/discover` call over Streamable HTTP (2026-07-28).

- Stock 2.3.0: capabilities come back as `prompts`, `resources`, `tools`. No `events`.
- 2.3.0 with your fix: `events`, `prompts`, `resources`, `tools`.
- With your fix and our middleware still in place: no clash, a single `events` key, and all 33 of our tests pass, including the HTTP ones.

So once something like this lands, servers can advertise `events` without any middleware, and I'll switch the library over to the `get_capabilities` route. It would be good to see it upstream.
Thanks, I independently replayed the published 2.3.0 wheels with the four-file types patch and your library at [`2a5a005`](https://github.com/s1980amber-commits/mcp-webhook-events/commit/2a5a00540ecb96509752537a0a4de575f0b3d183). All 33 library tests pass with both stock and patched packages. The stock pass uses your existing middleware; it does not mean the unpatched `get_capabilities` path works.

The patched no-middleware path advertises `events: {"listChanged": false}` over Streamable HTTP. With both enabled, your middleware's `capabilities["events"] = {}` wins after serialization, without a duplicate key. A second custom capability, including a nested null, survives too. Malformed known fields still fail validation and ordinary tools calls work.

This second replay used Python 3.14.8/Pydantic 2.13.5; the earlier replay used Python 3.12.3. The installed runner is unchanged. The [types-only fork change](https://github.com/epistemedeus/python-sdk/commit/f0201a733a39c9aaf4e1f5d598d563d94b8bf27c) remains a release-specific compatibility patch, not an upstream release or an Events method implementation. Prepared with AI assistance and independently replayed.
Thanks for taking the time to replay all that, it's really appreciated. Good to know the patched route works without the middleware and that the two don't clash. If the change lands upstream I'll switch the library over to `get_capabilities` and keep the middleware for older SDK versions.