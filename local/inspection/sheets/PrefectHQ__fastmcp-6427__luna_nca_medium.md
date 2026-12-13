# PrefectHQ__fastmcp-6427 (luna_nca_medium)

- https://github.com/PrefectHQ/fastmcp/issues/3886
- https://github.com/PrefectHQ/fastmcp/pull/6427 (gold)
- image: `swebench/sweb.eval.x86_64.prefecthq_1776_fastmcp-6427:latest`

## 1. Issue

OTEL: Fix attribute compliance with MCP semantic conventions
## Summary

FastMCP's OTEL instrumentation has attribute gaps and non-standard attributes compared to the [MCP Semantic Conventions](https://opentelemetry.io/docs/specs/semconv/gen-ai/mcp/). This issue tracks bringing the existing spans into spec compliance — no new spans, just fixing what we emit.

## Missing required/conditionally-required attributes

- [ ] **`gen_ai.tool.name`** — Conditionally required on tool operations. Currently not set. Should use `tool.name` (the public name), not `fastmcp.component.key` (internal registry key).
- [ ] **`gen_ai.prompt.name`** — Conditionally required on prompt operations. Same fix.
- [ ] **`error.type`** — Conditionally required on failure. Spec defines: JSON-RPC error code as string, or `tool_error` when `CallToolResult.isError=true`. Currently not set anywhere.
- [ ] **`jsonrpc.request.id`** — Conditionally required when client executes a request. Not set.
- [ ] **`rpc.response.status_code`** — Conditionally required on error responses. The only `rpc.*` attribute the MCP semconv references. Not set.

## Missing recommended attributes

- [ ] **`mcp.protocol.version`** — Recommended on both CLIENT and SERVER
- [ ] **`jsonrpc.protocol.version`** — Recommended. Should be `"2.0"`
- [ ] **`network.transport`** — Recommended. Should reflect transport type (`pipe`, `tcp`, `inproc`)
- [ ] **`server.address`/`server.port`** — Recommended on CLIENT spans
- [ ] **`mcp.session.id`** on CLIENT spans — Currently only set on SERVER

## Non-standard attributes to remove

The MCP semconv is standalone under `gen-ai/` and [explicitly recommends against RPC conventions](https://opentelemetry.io/docs/specs/semconv/gen-ai/mcp/):

> "When instrumenting MCP calls, it's RECOMMENDED to follow MCP conventions instead of RPC semantic conventions"

Additionally, `rpc.system` was [renamed to `rpc.system.name`](https://github.com/open-telemetry/semantic-conventions/pull/3176) and deprecated.

- [ ] Remove `rpc.system` = `"mcp"` — deprecated name, not in MCP semconv
- [ ] Remove `rpc.service` — not in any spec, duplicates `fastmcp.server.name`
- [ ] Remove `rpc.method` — redundant with `mcp.method.name`

## Error handling bugs

- [ ] **CLIENT span not marked ERROR on tool failure** — `ToolError` is raised in `_parse_call_tool_result()` (tools.py:393) *after* `client_span` exits (tools.py:162). Span never sees the error.
- [ ] **Exception recorded twice on SERVER span** — `server_span` catches + records, then inner `call_tool` wraps in `ToolError` and re-raises, triggering a second recording.
- [ ] **No status description** — Spec says "status description SHOULD match JSONRPCError.message". Currently never set.

## Methodology

Tested with console OTEL exporter (no vendor SDK) to capture raw spans. Full audit: https://github.com/strawgate/fastmcp-pr-review/blob/main/otel-audit.md

## 2. Patch of the agent

```diff
diff --git a/fastmcp_slim/fastmcp/client/client.py b/fastmcp_slim/fastmcp/client/client.py
index 7472aa6..6ba9092 100644
--- a/fastmcp_slim/fastmcp/client/client.py
+++ b/fastmcp_slim/fastmcp/client/client.py
@@ -861,6 +861,9 @@ class Client(
 
         with catch(get_catch_handlers()):
             async with connection as session:
+                from fastmcp.client.telemetry import instrument_client_session
+
+                instrument_client_session(session)
                 self._session_state.session = session
                 # Initialize the session if auto_initialize is enabled
                 try:
diff --git a/fastmcp_slim/fastmcp/client/mixins/prompts.py b/fastmcp_slim/fastmcp/client/mixins/prompts.py
index 20c7747..fda70f2 100644
--- a/fastmcp_slim/fastmcp/client/mixins/prompts.py
+++ b/fastmcp_slim/fastmcp/client/mixins/prompts.py
@@ -51,6 +51,8 @@ class ClientPromptsMixin:
             "prompts/list",
             "",
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
         ):
             logger.debug(f"[{self.name}] called list_prompts")
 
@@ -143,6 +145,8 @@ class ClientPromptsMixin:
             "prompts/get",
             name,
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
             prompt_name=name,
         ):
             logger.debug(f"[{self.name}] called get_prompt: {name}")
diff --git a/fastmcp_slim/fastmcp/client/mixins/resources.py b/fastmcp_slim/fastmcp/client/mixins/resources.py
index 97e6b9e..8accabd 100644
--- a/fastmcp_slim/fastmcp/client/mixins/resources.py
+++ b/fastmcp_slim/fastmcp/client/mixins/resources.py
@@ -52,6 +52,8 @@ class ClientResourcesMixin:
             "resources/list",
             "",
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
         ):
             logger.debug(f"[{self.name}] called list_resources")
 
@@ -143,6 +145,8 @@ class ClientResourcesMixin:
             "resources/templates/list",
             "",
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
         ):
             logger.debug(f"[{self.name}] called list_resource_templates")
 
@@ -249,6 +253,8 @@ class ClientResourcesMixin:
             "resources/read",
             uri_str,
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
             resource_uri=uri_str,
         ):
             logger.debug(f"[{self.name}] called read_resource: {uri}")
diff --git a/fastmcp_slim/fastmcp/client/mixins/skills.py b/fastmcp_slim/fastmcp/client/mixins/skills.py
index f351290..6d58e3e 100644
--- a/fastmcp_slim/fastmcp/client/mixins/skills.py
+++ b/fastmcp_slim/fastmcp/client/mixins/skills.py
@@ -100,6 +100,8 @@ class ClientSkillsMixin:
             "skills/list",
             "",
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
         ):
 
             async def _send() -> ListSkillsResult:
@@ -189,6 +191,8 @@ class ClientSkillsMixin:
             "skills/get",
             uri,
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
             resource_uri=uri,
         ):
 
diff --git a/fastmcp_slim/fastmcp/client/mixins/tools.py b/fastmcp_slim/fastmcp/client/mixins/tools.py
index d0548ed..e16ed0b 100644
--- a/fastmcp_slim/fastmcp/client/mixins/tools.py
+++ b/fastmcp_slim/fastmcp/client/mixins/tools.py
@@ -58,6 +58,8 @@ class ClientToolsMixin:
             "tools/list",
             "",
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
         ):
             logger.debug(f"[{self.name}] called list_tools")
 
@@ -149,6 +151,7 @@ class ClientToolsMixin:
         progress_handler: ProgressHandler | None = None,
         timeout: datetime.timedelta | float | int | None = None,
         meta: dict[str, Any] | None = None,
+        _raise_on_error: bool = False,
     ) -> mcp_types.CallToolResult:
         """Send a tools/call request and return the complete MCP protocol result.
 
@@ -178,6 +181,8 @@ class ClientToolsMixin:
             "tools/call",
             name,
             session_id=self.transport.get_session_id(),
+            transport=self.transport,
+            protocol_version=self.session.protocol_version,
             tool_name=name,
         ) as span:
             logger.debug(f"[{self.name}] called call_tool: {name}")
@@ -249,6 +254,13 @@ class ClientToolsMixin:
                     description = result.content[0].text
                 span.set_status(Status(StatusCode.ERROR, description))
 
+            if result.is_error and _raise_on_error:
+                if result.content and isinstance(
+                    result.content[0], mcp_types.TextContent
+                ):
+                    raise ToolError(result.content[0].text)
+                raise ToolError(f"Tool '{name}' returned an error")
+
             return result
 
     async def _parse_call_tool_result(
@@ -333,6 +345,7 @@ class ClientToolsMixin:
             timeout=timeout,
             progress_handler=progress_handler,
             meta=request_meta or None,
+            _raise_on_error=raise_on_error,
         )
         return await self._parse_call_tool_result(
             name, result, raise_on_error=raise_on_error
diff --git a/fastmcp_slim/fastmcp/client/telemetry.py b/fastmcp_slim/fastmcp/client/telemetry.py
index 785346b..f0dbe21 100644
--- a/fastmcp_slim/fastmcp/client/telemetry.py
+++ b/fastmcp_slim/fastmcp/client/telemetry.py
@@ -2,12 +2,22 @@
 
 from collections.abc import Generator
 from contextlib import contextmanager
+from contextvars import ContextVar
+from urllib.parse import urlsplit
+from uuid import uuid4
 
 from opentelemetry.trace import Span, SpanKind, Status, StatusCode
 
 from fastmcp.exceptions import ToolError as _ToolError
 from fastmcp.telemetry import get_tracer, restore_dropped_attributes
 
+_active_client_span: ContextVar[Span | None] = ContextVar(
+    "fastmcp_active_client_span", default=None
+)
+_client_span_has_request_id: ContextVar[bool] = ContextVar(
+    "fastmcp_client_span_has_request_id", default=False
+)
+
 
 @contextmanager
 def client_span(
@@ -18,6 +28,8 @@ def client_span(
     resource_uri: str | None = None,
     tool_name: str | None = None,
     prompt_name: str | None = None,
+    transport: object | None = None,
+    protocol_version: str | None = None,
 ) -> Generator[Span, None, None]:
     """Create a CLIENT span with standard MCP attributes.
 
@@ -29,6 +41,12 @@ def client_span(
         # FastMCP-specific attributes
         "fastmcp.component.key": component_key,
     }
+    if transport is not None:
+        attrs["jsonrpc.protocol.version"] = "2.0"
+    if protocol_version is not None:
+        attrs["mcp.protocol.version"] = protocol_version
+    if transport is not None:
+        attrs.update(_transport_span_attributes(transport))
     if session_id is not None:
         attrs["mcp.session.id"] = session_id
     if resource_uri:
@@ -54,17 +72,89 @@ def client_span(
         # an SDK attribute limit that evicted some.
         if span.is_recording():
             restore_dropped_attributes(span, attrs)
+        token = _active_client_span.set(span)
+        request_id_token = _client_span_has_request_id.set(False)
         try:
-            yield span
-        except Exception as e:
-            if span.is_recording():
-                error_type = (
-                    "tool_error" if isinstance(e, _ToolError) else type(e).__qualname__
-                )
-                span.set_attribute("error.type", error_type)
-                span.record_exception(e)
-                span.set_status(Status(StatusCode.ERROR, str(e)))
-            raise
-
-
-__all__ = ["client_span"]
+            try:
+                yield span
+            except Exception as e:
+                if span.is_recording():
+                    code = getattr(e, "code", None)
+                    error_type = (
+                        "tool_error"
+                        if isinstance(e, _ToolError)
+                        else str(code)
+                        if isinstance(code, int | str)
+                        else type(e).__qualname__
+                    )
+                    span.set_attribute("error.type", error_type)
+                    if isinstance(code, int | str):
+                        span.set_attribute("rpc.response.status_code", str(code))
+                    span.record_exception(e)
+                    description = getattr(e, "message", None) or str(e)
+                    span.set_status(Status(StatusCode.ERROR, description))
+                raise
+        finally:
+            _client_span_has_request_id.reset(request_id_token)
+            _active_client_span.reset(token)
+
+
+def instrument_client_session(session: object) -> None:
+    """Capture the actual JSON-RPC request ID on the active FastMCP span.
+
+    The MCP dispatcher chooses IDs below ``ClientSession.send_request``. By
+    supplying an ID through its supported CallOptions, the ID recorded here is
+    also the one put on the wire.
+    """
+    dispatcher = getattr(session, "_dispatcher", None)
+    if dispatcher is None or getattr(dispatcher, "_fastmcp_otel_wrapped", False):
+        return
+    send_raw_request = getattr(dispatcher, "send_raw_request", None)
+    if send_raw_request is None:
+        return
+
+    async def send_with_span_id(
+        method: str, params: object, opts: object = None, **kwargs: object
+    ):
+        options = dict(opts) if isinstance(opts, dict) else {}
+        request_id = options.setdefault("request_id", str(uuid4()))
+        span = _active_client_span.get()
+        if (
+            span is not None
+            and span.is_recording()
+            and not _client_span_has_request_id.get()
+        ):
+            span.set_attribute("jsonrpc.request.id", str(request_id))
+            _client_span_has_request_id.set(True)
+        return await send_raw_request(method, params, options, **kwargs)
+
+    dispatcher.send_raw_request = send_with_span_id
+    dispatcher._fastmcp_otel_wrapped = True
+
+
+def _transport_span_attributes(transport: object) -> dict[str, str]:
+    """Return transport and peer attributes when the transport exposes them."""
+    name = type(transport).__name__.lower()
+    if "stdio" in name:
+        attrs = {"network.transport": "pipe"}
+    elif "memory" in name or "fastmcptransport" in name:
+        attrs = {"network.transport": "inproc"}
+    elif "http" in name or "sse" in name:
+        attrs = {"network.transport": "tcp"}
+    else:
+        attrs = {}
+
+    url = getattr(transport, "url", None)
+    if isinstance(url, str):
+        try:
+            parsed = urlsplit(url)
+            if parsed.hostname:
+                attrs["server.address"] = parsed.hostname
+            if parsed.port is not None:
+                attrs["server.port"] = str(parsed.port)
+        except ValueError:
+            pass
+    return attrs
+
+
+__all__ = ["client_span", "instrument_client_session"]
diff --git a/fastmcp_slim/fastmcp/server/telemetry.py b/fastmcp_slim/fastmcp/server/telemetry.py
index 1226cda..f5ab744 100644
--- a/fastmcp_slim/fastmcp/server/telemetry.py
+++ b/fastmcp_slim/fastmcp/server/telemetry.py
@@ -1,7 +1,7 @@
 """Server-side telemetry helpers."""
 
 from collections.abc import Generator
-from contextlib import contextmanager
+from contextlib import contextmanager, suppress
 from contextvars import ContextVar
 
 from opentelemetry import context as otel_context
@@ -89,9 +89,34 @@ def get_protocol_span_attributes() -> dict[str, str]:
     from fastmcp.server.dependencies import fastmcp_request_ctx
 
     req_ctx = fastmcp_request_ctx.get()
+    attrs: dict[str, str] = {}
+    if req_ctx is not None:
+        attrs["jsonrpc.protocol.version"] = "2.0"
     if req_ctx is not None and req_ctx.protocol_version:
-        return {"mcp.protocol.version": req_ctx.protocol_version}
-    return {}
+        attrs["mcp.protocol.version"] = req_ctx.protocol_version
+    if req_ctx is not None and req_ctx.request_id is not None:
+        attrs["jsonrpc.request.id"] = str(req_ctx.request_id)
+    try:
+        from fastmcp.server.context import _current_transport
+
+        transport = _current_transport.get()
+        transport_kind = {
+            "stdio": "pipe",
+            "http": "tcp",
+            "sse": "tcp",
+            "streamable-http": "tcp",
+            "inproc": "inproc",
+            "memory": "inproc",
+        }.get(transport)
+        if transport_kind is not None:
+            attrs["network.transport"] = transport_kind
+        elif req_ctx is not None:
+            # Requests entering through the in-process MCP transport have no
+            # HTTP/stdio transport context to map.
+            attrs["network.transport"] = "inproc"
+    except (ImportError, LookupError):
+        pass
+    return attrs
 
 
 def _get_parent_trace_context() -> Context | None:
@@ -162,10 +187,24 @@ def _build_server_span_attrs(
 def record_span_exception(span: Span, e: Exception) -> None:
     """Record an exception and error status on a span."""
     if span.is_recording():
-        error_type = "tool_error" if isinstance(e, _ToolError) else type(e).__qualname__
+        if getattr(e, "_fastmcp_otel_recorded", False):
+            return
+        with suppress(AttributeError, TypeError):
+            e._fastmcp_otel_recorded = True  # type: ignore[attr-defined]
+        code = getattr(e, "code", None)
+        error_type = (
+            "tool_error"
+            if isinstance(e, _ToolError)
+            else str(code)
+            if isinstance(code, int | str)
+            else type(e).__qualname__
+        )
         span.set_attribute("error.type", error_type)
+        if isinstance(code, int | str):
+            span.set_attribute("rpc.response.status_code", str(code))
         span.record_exception(e)
-        span.set_status(Status(StatusCode.ERROR, str(e)))
+        description = getattr(e, "message", None) or str(e)
+        span.set_status(Status(StatusCode.ERROR, description))
 
 
 @contextmanager
```

## 3. Full test suite (L1)

No test broken, out of 11021 that pass with the gold patch.

## 4. Gold patch

````diff
diff --git a/docs/servers/telemetry.mdx b/docs/servers/telemetry.mdx
index 6b0c238dc6..253a1ff7d2 100644
--- a/docs/servers/telemetry.mdx
+++ b/docs/servers/telemetry.mdx
@@ -433,7 +433,7 @@ def risky_operation() -> str:
     raise ValueError("Something went wrong")
 ```
 
-The `tools/call risky_operation` server span gets status `ERROR` with the error message as its description, an exception event carrying the stack trace, and an `error.type` attribute. FastMCP wraps exceptions raised by a tool in a `ToolError`, so tool failures report `error.type` as `tool_error`; other failures report the exception class name.
+The `tools/call risky_operation` server span gets status `ERROR` with the error message as its description, an exception event carrying the stack trace, and an `error.type` attribute. FastMCP wraps exceptions raised by a tool in a `ToolError`, so tool failures report `error.type` as `tool_error`. A request rejected with a JSON-RPC error, such as a read of an unknown resource, reports the error code (for example `-32602`) as both `error.type` and `rpc.response.status_code`. Other failures report the exception class name.
 
 ## Attributes Reference
 
@@ -450,10 +450,12 @@ FastMCP implements the [OpenTelemetry MCP semantic conventions](https://opentele
 | `mcp.method.name` | The MCP method being called (`tools/call`, `resources/read`, `prompts/get`, `tasks/get`, etc.) |
 | `mcp.protocol.version` | The negotiated MCP protocol version for the request |
 | `mcp.session.id` | Session identifier for the MCP connection |
+| `jsonrpc.request.id` | JSON-RPC request ID (on server spans for inbound requests) |
 | `mcp.resource.uri` | The resource URI (for resource operations) |
 | `gen_ai.tool.name` | Tool name (on `tools/call` spans) |
 | `gen_ai.prompt.name` | Prompt name (on `prompts/get` spans) |
-| `error.type` | Error classification (`tool_error` for ToolError, otherwise exception class name) |
+| `error.type` | Error classification (the JSON-RPC error code for protocol errors, `tool_error` for ToolError, otherwise exception class name) |
+| `rpc.response.status_code` | JSON-RPC error code (on spans that failed with a protocol error) |
 
 ### Auth Attributes
 
diff --git a/fastmcp_slim/fastmcp/client/telemetry.py b/fastmcp_slim/fastmcp/client/telemetry.py
index 785346ba92..168ce8d80f 100644
--- a/fastmcp_slim/fastmcp/client/telemetry.py
+++ b/fastmcp_slim/fastmcp/client/telemetry.py
@@ -5,8 +5,11 @@
 
 from opentelemetry.trace import Span, SpanKind, Status, StatusCode
 
-from fastmcp.exceptions import ToolError as _ToolError
-from fastmcp.telemetry import get_tracer, restore_dropped_attributes
+from fastmcp.telemetry import (
+    error_span_attributes,
+    get_tracer,
+    restore_dropped_attributes,
+)
 
 
 @contextmanager
@@ -58,10 +61,7 @@ def client_span(
             yield span
         except Exception as e:
             if span.is_recording():
-                error_type = (
-                    "tool_error" if isinstance(e, _ToolError) else type(e).__qualname__
-                )
-                span.set_attribute("error.type", error_type)
+                span.set_attributes(error_span_attributes(e))
                 span.record_exception(e)
                 span.set_status(Status(StatusCode.ERROR, str(e)))
             raise
diff --git a/fastmcp_slim/fastmcp/server/telemetry.py b/fastmcp_slim/fastmcp/server/telemetry.py
index 1226cda642..9765212c4b 100644
--- a/fastmcp_slim/fastmcp/server/telemetry.py
+++ b/fastmcp_slim/fastmcp/server/telemetry.py
@@ -15,8 +15,8 @@
     get_current_span,
 )
 
-from fastmcp.exceptions import ToolError as _ToolError
 from fastmcp.telemetry import (
+    error_span_attributes,
     extract_trace_context,
     get_tracer,
     restore_dropped_attributes,
@@ -80,18 +80,23 @@ def get_session_span_attributes() -> dict[str, str]:
 
 
 def get_protocol_span_attributes() -> dict[str, str]:
-    """Get the negotiated MCP protocol version for the current request.
+    """Get the protocol attributes for the current request.
 
-    Mirrors the `mcp.protocol.version` attribute the SDK's own
-    `OpenTelemetryMiddleware` sets — FastMCP drops that middleware to avoid a
-    duplicate SERVER span, so this restores the attribute on FastMCP's span.
+    Mirrors the `mcp.protocol.version` and `jsonrpc.request.id` attributes the
+    SDK's own `OpenTelemetryMiddleware` sets — FastMCP drops that middleware to
+    avoid a duplicate SERVER span, so this restores them on FastMCP's span.
     """
     from fastmcp.server.dependencies import fastmcp_request_ctx
 
     req_ctx = fastmcp_request_ctx.get()
-    if req_ctx is not None and req_ctx.protocol_version:
-        return {"mcp.protocol.version": req_ctx.protocol_version}
-    return {}
+    attrs: dict[str, str] = {}
+    if req_ctx is None:
+        return attrs
+    if req_ctx.protocol_version:
+        attrs["mcp.protocol.version"] = req_ctx.protocol_version
+    if req_ctx.request_id is not None:
+        attrs["jsonrpc.request.id"] = req_ctx.request_id
+    return attrs
 
 
 def _get_parent_trace_context() -> Context | None:
@@ -162,8 +167,7 @@ def _build_server_span_attrs(
 def record_span_exception(span: Span, e: Exception) -> None:
     """Record an exception and error status on a span."""
     if span.is_recording():
-        error_type = "tool_error" if isinstance(e, _ToolError) else type(e).__qualname__
-        span.set_attribute("error.type", error_type)
+        span.set_attributes(error_span_attributes(e))
         span.record_exception(e)
         span.set_status(Status(StatusCode.ERROR, str(e)))
 
diff --git a/fastmcp_slim/fastmcp/telemetry.py b/fastmcp_slim/fastmcp/telemetry.py
index 61d751fede..ea936078c0 100644
--- a/fastmcp_slim/fastmcp/telemetry.py
+++ b/fastmcp_slim/fastmcp/telemetry.py
@@ -180,6 +180,23 @@ def inject_trace_context(
     return meta
 
 
+def error_span_attributes(exception: BaseException) -> dict[str, str]:
+    """Map an exception to the `error.type` attributes for a failed MCP span.
+
+    Per the MCP semantic conventions, a JSON-RPC error reports its code as
+    both `error.type` and `rpc.response.status_code`; a tool error reports
+    `tool_error`; anything else reports its class name.
+    """
+    from fastmcp.exceptions import MCPError, ToolError
+
+    if isinstance(exception, MCPError):
+        code = str(exception.error.code)
+        return {"error.type": code, "rpc.response.status_code": code}
+    if isinstance(exception, ToolError):
+        return {"error.type": "tool_error"}
+    return {"error.type": type(exception).__qualname__}
+
+
 def record_span_error(span: Span, exception: BaseException) -> None:
     """Record an exception on a span and set error status."""
     span.record_exception(exception)
@@ -305,6 +322,7 @@ def extract_trace_context(meta: dict[str, Any] | None) -> Context:
     "INSTRUMENTATION_NAME",
     "TRACE_PARENT_KEY",
     "TRACE_STATE_KEY",
+    "error_span_attributes",
     "extract_trace_context",
     "get_tracer",
     "inject_trace_context",
````

## 5. Test patch (3 fail-to-pass, 41 pass-to-pass tests)

```diff
diff --git a/tests/client/telemetry/test_client_tracing.py b/tests/client/telemetry/test_client_tracing.py
index 0ca2e8759a..2e266d9150 100644
--- a/tests/client/telemetry/test_client_tracing.py
+++ b/tests/client/telemetry/test_client_tracing.py
@@ -9,7 +9,7 @@
 from opentelemetry.trace import SpanKind, StatusCode
 
 from fastmcp import Client, FastMCP
-from fastmcp.exceptions import ToolError
+from fastmcp.exceptions import MCPError, ToolError
 
 
 class TestClientToolTracing:
@@ -559,6 +559,28 @@ async def test_call_nonexistent_tool_creates_spans(
         # Server span should have ERROR status
         assert server_span.status.status_code == StatusCode.ERROR
 
+    async def test_jsonrpc_error_reports_error_code(
+        self, trace_exporter: InMemorySpanExporter
+    ):
+        """A JSON-RPC error sets `error.type` and `rpc.response.status_code` to
+        the error code, not the exception class name."""
+        server = FastMCP("test-server")
+
+        async with Client(server) as client:
+            with pytest.raises(MCPError) as caught:
+                await client.read_resource("missing://x")
+
+        code = str(caught.value.error.code)
+        client_span = next(
+            s
+            for s in trace_exporter.get_finished_spans()
+            if s.kind == SpanKind.CLIENT and s.name == "resources/read"
+        )
+        assert client_span.status.status_code == StatusCode.ERROR
+        assert client_span.attributes is not None
+        assert client_span.attributes["error.type"] == code
+        assert client_span.attributes["rpc.response.status_code"] == code
+
 
 class TestSessionIdOnSpans:
     """Tests for session ID capture on client and server spans.
diff --git a/tests/server/telemetry/test_server_tracing.py b/tests/server/telemetry/test_server_tracing.py
index 252d92b70c..0fceafa414 100644
--- a/tests/server/telemetry/test_server_tracing.py
+++ b/tests/server/telemetry/test_server_tracing.py
@@ -11,7 +11,7 @@
 
 import fastmcp
 from fastmcp import Client, FastMCP
-from fastmcp.exceptions import NotFoundError, ToolError
+from fastmcp.exceptions import MCPError, NotFoundError, ToolError
 from fastmcp.server.auth import AccessToken
 from fastmcp.server.middleware.middleware import CallNext, Middleware, MiddlewareContext
 
@@ -769,3 +769,51 @@ async def test_seam_span_has_protocol_version(
         version = seam_span.attributes.get("mcp.protocol.version")
         assert isinstance(version, str)
         assert version
+
+    async def test_server_span_has_jsonrpc_request_id(
+        self, trace_exporter: InMemorySpanExporter
+    ):
+        mcp = FastMCP("test-server")
+
+        @mcp.tool()
+        def greet(name: str) -> str:
+            return f"Hello, {name}!"
+
+        async with Client(mcp) as client:
+            await client.call_tool("greet", {"name": "World"})
+
+        spans = trace_exporter.get_finished_spans()
+        server_span = next(
+            s
+            for s in spans
+            if s.kind == SpanKind.SERVER and s.name == "tools/call greet"
+        )
+        sdk_span = next(s for s in spans if s.name == "MCP send tools/call greet")
+        assert server_span.attributes is not None
+        assert sdk_span.attributes is not None
+        assert (
+            server_span.attributes["jsonrpc.request.id"]
+            == sdk_span.attributes["jsonrpc.request.id"]
+        )
+
+    async def test_jsonrpc_error_reports_error_code(
+        self, trace_exporter: InMemorySpanExporter
+    ):
+        """A JSON-RPC error sets `error.type` and `rpc.response.status_code` to
+        the error code, not the exception class name."""
+        mcp = FastMCP("test-server")
+
+        async with Client(mcp) as client:
+            with pytest.raises(MCPError) as caught:
+                await client.read_resource("missing://x")
+
+        code = str(caught.value.error.code)
+        server_span = next(
+            s
+            for s in trace_exporter.get_finished_spans()
+            if s.kind == SpanKind.SERVER and s.name == "resources/read"
+        )
+        assert server_span.status.status_code == StatusCode.ERROR
+        assert server_span.attributes is not None
+        assert server_span.attributes["error.type"] == code
+        assert server_span.attributes["rpc.response.status_code"] == code
```
