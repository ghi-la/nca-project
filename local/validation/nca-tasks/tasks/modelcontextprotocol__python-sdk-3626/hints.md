I had this exact issue yesterday as well. Bump! ^^
Wow! Coincidentally I have the exact same issue! Would really love this resolved, cause leads to some confusing situations
Might actually be better off mirroring the Go SDK here and passing `ServerCapabilities` as a parameter instead of `enable_subscriptions=False`. `Server` doesn't currently take capabilities as param, but this should be an easy fix. 
Independent reproduction of the same problem, same stack (stateless Streamable HTTP on AWS Lambda, clients = Claude Code 2.1.2xx and a hosted connector). Details, a Lambda-free reproduction script and production numbers are in #3493 — filed before I found this issue, so treat #3357 as the primary and #3493 as supporting data:

- 19 of 19 `subscriptions/listen` POSTs in a 30-minute sample never completed (ack event, then the stream stays open); every other method completed in milliseconds.
- ~1,300–1,800 invocations/day ran to the 900 s Lambda timeout because of this — 99% of the function's billed GB-seconds — and clients re-sent listen immediately after each timeout, so the streams were permanently occupied.
- `server/discover` advertised `listChanged: true` / `subscribe: true` for a server that never publishes anything.

Our workaround (works on 2.1.1 and 2.2.0, but relies on private attributes): `mcp._lowlevel_server._request_handlers.pop("subscriptions/listen")`. With the handler gone, `get_capabilities()` flips to `listChanged: false / subscribe: false` and a listen POST gets the standard `404` + `-32601`; the TypeScript client treats that as a soft error and the connection keeps working.

+1 to a public knob. Either an explicit flag or a `ServerCapabilities` parameter (as suggested above) would do, as long as `get_capabilities()` follows it.

Independent verification from XBSTACK on 2026-09-20 confirms the same behavior on both `mcp==2.1.1` and `mcp==2.2.0` with a minimal local Streamable HTTP harness (no Lambda required).

Observed:

- `server/discover` advertises `listChanged/subscribe=true` by default.
- `subscriptions/listen` stays open beyond the test window when no disconnect is propagated.
- Removing the private `subscriptions/listen` handler flips the advertised subscription capability off and the same listen call returns `-32601 Method not found` immediately.
- The containment works, but it depends on `_lowlevel_server._request_handlers`, so it is not a supported long-term solution.

Repro, logs, and version matrix:
https://github.com/xbstack/mcp-subscriptions-listen-serverless-repro

Related deployment notes:
https://www.xbstack.com/ai/mcp-streamable-http-deployment/?utm_source=github&utm_medium=referral&utm_campaign=mcp_subscriptions_listen_serverless&utm_content=issue_reply&ref=github

This supports the request for a public capability/opt-out surface rather than relying on middleware rejection or private handler mutation.
I had this exact issue yesterday as well. Bump! ^^