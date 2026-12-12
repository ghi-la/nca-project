We hit this exact wall operating a 140-tool MCP server: a full `tools/list` per `tools/call` is ~19 ms of pure overhead per call at that registry size (measured on our side before we started memoizing schema conversion — see PR #2839 for the same class of fix). A by-name fast path (validate against the cached tool map built at registration) plus an opt-out for trusted servers would kill both costs without weakening SEP-2243 conformance. Happy to PR with a benchmark test if a maintainer assigns.

Affiliation: we build Algenta's MCP server and conformance-test against this SDK.

+1 on @0xamlab's by-name fast path and opt-out suggestion.

A few quick implementation details that work cleanly:
- **`MCPServer`**: Can auto-resolve schema via `_tool_manager` out-of-the-box (0 config, 0 `tools/list` calls).
- **Low-level `Server`**: Provide an optional `get_tool_input_schema` hook, falling back to paginated `tools/list` for 100% backward compatibility.
- **Opt-out**: Add `validate_mcp_params: bool = True` to allow trusted gateways to bypass validation entirely.

We have a working branch with unit tests (full test suite + pyright clean). Happy to open a PR or collaborate whenever a maintainer assigns.
+1 from another fan-out gateway on `mcp` 2.2.0 (low-level `Server`, stateless, JSON responses). We hit the same thing, and there is one consequence the issue doesn't mention yet: **failure coupling, not just overhead.**

An aggregating proxy's `tools/list` waits on every backend. When a backend is cold or cache-expired, that means network calls and credential exchanges. Once `tools/call` runs the full listing, a slow or unreachable backend can delay, or fail, a call aimed at a **different**, healthy backend. It also shifts discovery side effects (inventory and drift bookkeeping, token exchanges) onto the call path.

We strip `x-mcp-header` from every schema we expose, so for us the validation never has anything to check.

The `get_tool_input_schema` hook proposed above is exactly what we'd use: we can answer by name from state we already hold. The `validate_mcp_params` opt-out would also do. Until then we answer the listing cheaply ourselves when it is invoked for this validation, which leans on SDK internals we'd rather not depend on.
