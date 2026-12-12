[v2] Allow MCPServer to disable subscriptions/listen
### Initial Checks

- [x] I confirm that I'm using the newest release of my line (the latest 2.x, or the latest 1.x if I'm still on v1)
- [x] I confirm that I searched for my issue in https://github.com/modelcontextprotocol/python-sdk/issues before opening this issue

### Release line

2.x (current stable)

### Description

#### What happened?
`MCPServer` always installs a `subscriptions/listen` handler:
```python
on_subscriptions_listen=ListenHandler(self._subscriptions)
```
The constructor exposes `subscriptions: SubscriptionBus | None = None`, but `None` creates an `InMemorySubscriptionBus`; it does not disable subscriptions.

This causes `server/discover` to advertise:
```json
{
  "tools": {"listChanged": true},
  "prompts": {"listChanged": true},
  "resources": {"listChanged": true, "subscribe": true}
}
```
Our MCP server has a static catalog and never publishes change notifications. It runs as a stateless Streamable HTTP server on AWS Lambda.

Claude Code 2.1.235 automatically opened four subscriptions/listen streams during discovery. Each request followed the long-lived SSE path and held a Lambda invocation until timeout.

We currently reject these requests in ASGI middleware. This prevents the timeout, but the server still advertises subscription support, so clients continue attempting the requests.

The low-level Server supports disabling this correctly through:
```python
Server(..., on_subscriptions_listen=None)
```
The high-level `MCPServer` has no equivalent public option. Removing the handler through `_lowlevel_server._request_handlers` works, but relies on private internals.

#### What did you expect?
``MCPServer`` should provide a supported opt-out, for example:
```python
MCPServer(..., subscriptions=False)
```
or:
```python
MCPServer(..., enable_subscriptions=False)
```
When disabled:
- `subscriptions/listen` should not be registered.
- server/discover should advertise the relevant change and subscription capabilities as false.
- An unsolicited subscriptions/listen call should return Method not found.
- Existing behavior should remain the default for compatibility.
This matches SEP-2575’s stateless-first, “pay as you go” design. Long-lived streams should only be enabled when the server uses them.

#### Area
`Server`

#### References
- [SEP-2575](https://github.com/modelcontextprotocol/modelcontextprotocol/blob/main/seps/2575-stateless-mcp.md)
- [Subscription implementation PR #3035](https://github.com/modelcontextprotocol/python-sdk/pull/3035)
- [Capabilities issue #2896](https://github.com/modelcontextprotocol/python-sdk/issues/2896)

AI assistance disclosure: I used an AI coding assistant to inspect the SDK source and help draft this report. I reviewed and verified the contents.

### Example Code

```Python
from mcp.server import MCPServer

server = MCPServer("static-server")

capabilities = server._lowlevel_server.get_capabilities(
    protocol_version="2026-07-28"
)

print(capabilities.model_dump(by_alias=True, exclude_none=True))
```

### Python & MCP Python SDK

```Text
Python 3.11
mcp 2.0.0
AWS Lambda
Streamable HTTP
json_response=True
stateless_http=True
```
