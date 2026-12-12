#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff cafa33b3530b0af2e4a8467d11f92bc1cb00368e
git checkout cafa33b3530b0af2e4a8467d11f92bc1cb00368e -- tests/docs_src/test_header_parameters.py tests/server/test_streamable_http_modern.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/docs_src/test_header_parameters.py b/tests/docs_src/test_header_parameters.py
index 5466dba9d6..225c3a59f9 100644
--- a/tests/docs_src/test_header_parameters.py
+++ b/tests/docs_src/test_header_parameters.py
@@ -2,7 +2,7 @@
 
 from collections.abc import AsyncIterator
 from contextlib import asynccontextmanager
-from typing import Annotated, Literal
+from typing import Annotated, Any, Literal
 
 import httpx2
 import pytest
@@ -10,10 +10,11 @@
 from pydantic import Field, WithJsonSchema
 from starlette.applications import Starlette
 
-from docs_src.header_parameters import tutorial001, tutorial002
+from docs_src.header_parameters import tutorial001, tutorial002, tutorial003
 from mcp import Client
 from mcp.client.streamable_http import streamable_http_client
 from mcp.server import MCPServer, Server, ServerRequestContext
+from mcp.server.context import CallNext, HandlerResult
 from mcp.server.mcpserver.exceptions import InvalidSignature
 
 # See test_index.py for why this is a per-module mark and not a conftest hook.
@@ -140,3 +141,35 @@ async def list_tools(ctx: ServerRequestContext, params: PaginatedRequestParams |
     async with Client(server) as modern:
         assert modern.protocol_version == "2026-07-28"
         assert (await modern.list_tools()).tools == []
+
+
+@pytest.mark.parametrize(
+    ("server", "expected"),
+    [(tutorial002.server, ["tools/list", "tools/call"]), (tutorial003.server, ["tools/call"])],
+    ids=["tutorial002", "tutorial003"],
+)
+async def test_a_call_runs_the_list_handler_unless_the_server_looks_schemas_up_by_name(
+    server: Server, expected: list[str], monkeypatch: pytest.MonkeyPatch
+) -> None:
+    """tutorial002 and tutorial003: the client's own `tools/call`, replayed, dispatches a `tools/list` first
+    on the server without `get_tool_input_schema` and only itself on the server with it."""
+    dispatched: list[str] = []
+
+    async def record(ctx: ServerRequestContext[Any, Any], call_next: CallNext) -> HandlerResult:
+        dispatched.append(ctx.method)
+        return await call_next(ctx)
+
+    monkeypatch.setattr(server, "middleware", [*server.middleware, record])
+    async with check_stock_over_http(server.streamable_http_app()) as (http, call):
+        dispatched.clear()
+        replayed = await http.post(URL, content=call.content, headers=call.headers)
+    assert replayed.status_code == 200
+    assert dispatched == expected
+
+
+async def test_the_schema_the_lookup_returns_is_the_one_the_header_is_checked_against() -> None:
+    """tutorial003: the client's own request, replayed with a different `Mcp-Param-Region`, is a 400."""
+    async with check_stock_over_http(tutorial003.app) as (http, call):
+        tampered = await http.post(URL, content=call.content, headers={**call.headers, "mcp-param-region": "us"})
+    assert tampered.status_code == 400
+    assert tampered.json()["error"]["code"] == HEADER_MISMATCH
diff --git a/tests/server/test_streamable_http_modern.py b/tests/server/test_streamable_http_modern.py
index 2558872545..5d473550b9 100644
--- a/tests/server/test_streamable_http_modern.py
+++ b/tests/server/test_streamable_http_modern.py
@@ -9,7 +9,7 @@
 import json
 import logging
 from collections.abc import Callable
-from typing import Any
+from typing import Annotated, Any
 
 import anyio
 import httpx2
@@ -40,6 +40,7 @@
     Tool,
 )
 from mcp_types.version import LATEST_MODERN_VERSION, MODERN_PROTOCOL_VERSIONS
+from pydantic import Field
 from starlette.types import Message, Receive, Scope, Send
 from trio.testing import MockClock
 
@@ -49,6 +50,8 @@
     _to_jsonrpc_response,
     handle_modern_request,
 )
+from mcp.server.context import CallNext, HandlerResult
+from mcp.server.mcpserver import MCPServer
 from mcp.server.subscriptions import InMemorySubscriptionBus, ListenHandler, ServerEvent
 from mcp.server.transport_security import TransportSecuritySettings
 from mcp.shared.exceptions import MCPError, NoBackChannelError
@@ -1007,6 +1010,101 @@ async def recording_list(ctx: ServerRequestContext, params: PaginatedRequestPara
     assert seen[0].client_info.name == "raw"
 
 
+async def test_modern_tools_call_on_mcpserver_validates_mcp_param_headers_without_listing() -> None:
+    """SDK-defined: `MCPServer` reads the called tool's schema from its registry, so the spec's
+    `Mcp-Param-*` verdicts hold while no `tools/list` runs for a `tools/call`. Raw HTTP because
+    a `Client` cannot send a mismatched header and issues listings of its own."""
+    dispatched: list[str] = []
+
+    async def record(ctx: ServerRequestContext[Any, Any], call_next: CallNext) -> HandlerResult:
+        dispatched.append(ctx.method)
+        return await call_next(ctx)
+
+    mcp = MCPServer("test", middleware=[record])
+
+    @mcp.tool()
+    def search(region: Annotated[str, Field(json_schema_extra={"x-mcp-header": "Region"})]) -> str:
+        return region
+
+    body = _tool_call_body({"region": "eu"})
+    async with _asgi_client(mcp._lowlevel_server) as http:
+        matched = await http.post("/mcp", json=body, headers=_TOOL_CALL_HEADERS | {"mcp-param-region": "eu"})
+        mismatched = await http.post("/mcp", json=body, headers=_TOOL_CALL_HEADERS | {"mcp-param-region": "us"})
+        missing = await http.post("/mcp", json=body, headers=_TOOL_CALL_HEADERS)
+        unknown = await http.post(
+            "/mcp",
+            json=_tool_call_body({"region": "eu"}, name="unregistered"),
+            headers={MCP_METHOD_HEADER: "tools/call", MCP_NAME_HEADER: "unregistered", "mcp-param-region": "us"},
+        )
+
+    assert matched.status_code == 200
+    assert matched.json()["result"]["structuredContent"] == {"result": "eu"}
+    assert (mismatched.status_code, mismatched.json()["error"]["code"]) == (400, HEADER_MISMATCH)
+    assert (missing.status_code, missing.json()["error"]["code"]) == (400, HEADER_MISMATCH)
+    # An unregistered tool has no schema to validate against; dispatch owns the unknown-tool answer.
+    assert unknown.status_code == 200
+    assert unknown.json()["result"]["isError"] is True
+    assert dispatched == ["tools/call", "tools/call"]
+
+
+async def test_modern_tools_call_asks_get_tool_input_schema_instead_of_listing() -> None:
+    """SDK-defined: a low-level server that passes `get_tool_input_schema` is asked for the called
+    tool's schema by name, so the spec's `Mcp-Param-*` verdicts hold while its `tools/list` handler
+    never runs for a `tools/call`."""
+    dispatched: list[str] = []
+
+    async def record(ctx: ServerRequestContext[Any, Any], call_next: CallNext) -> HandlerResult:
+        dispatched.append(ctx.method)
+        return await call_next(ctx)
+
+    async def list_tools(ctx: ServerRequestContext, params: PaginatedRequestParams | None) -> ListToolsResult:
+        raise NotImplementedError
+
+    schemas = {_REGION_TOOL.name: _REGION_TOOL.input_schema}
+    server: Server[Any] = Server(
+        "gateway", on_list_tools=list_tools, on_call_tool=_ok_call_tool, get_tool_input_schema=schemas.get
+    )
+    server.middleware.append(record)
+
+    body = _tool_call_body({"region": "eu"})
+    async with _asgi_client(server) as http:
+        matched = await http.post("/mcp", json=body, headers=_TOOL_CALL_HEADERS | {"mcp-param-region": "eu"})
+        mismatched = await http.post("/mcp", json=body, headers=_TOOL_CALL_HEADERS | {"mcp-param-region": "us"})
+        missing = await http.post("/mcp", json=body, headers=_TOOL_CALL_HEADERS)
+        unknown = await http.post(
+            "/mcp",
+            json=_tool_call_body({"region": "eu"}, name="unregistered"),
+            headers={MCP_METHOD_HEADER: "tools/call", MCP_NAME_HEADER: "unregistered", "mcp-param-region": "us"},
+        )
+
+    assert matched.status_code == 200
+    assert (mismatched.status_code, mismatched.json()["error"]["code"]) == (400, HEADER_MISMATCH)
+    assert (missing.status_code, missing.json()["error"]["code"]) == (400, HEADER_MISMATCH)
+    # `None` from the lookup means nothing to validate; the mismatched header is ignored.
+    assert unknown.status_code == 200
+    assert dispatched == ["tools/call", "tools/call"]
+
+
+async def test_modern_tools_call_skips_validation_when_get_tool_input_schema_raises(
+    caplog: pytest.LogCaptureFixture,
+) -> None:
+    """A raising `get_tool_input_schema` fails open like a raising listing: the call is served and the skip logged."""
+
+    def unavailable(name: str) -> dict[str, Any] | None:
+        raise RuntimeError("catalog unavailable")
+
+    server: Server[Any] = Server("gateway", on_call_tool=_ok_call_tool, get_tool_input_schema=unavailable)
+    with caplog.at_level(logging.ERROR, logger=_streamable_http_modern.__name__):
+        async with _asgi_client(server) as http:
+            response = await http.post(
+                "/mcp",
+                json=_tool_call_body({"region": "us"}),
+                headers=_TOOL_CALL_HEADERS | {"mcp-param-region": "eu"},
+            )
+    assert response.status_code == 200
+    assert "Mcp-Param header validation skipped: get_tool_input_schema raised" in caplog.text
+
+
 async def test_modern_tools_call_leaves_mis_shaped_name_and_arguments_to_dispatch() -> None:
     """A missing `name` or non-mapping `arguments` is dispatch's INVALID_PARAMS, never a header mismatch."""
     async with _asgi_client(_x_mcp_server()) as http:
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors -p no:pretty tests/docs_src/test_header_parameters.py tests/server/test_streamable_http_modern.py
: '>>>>> End Test Output'
git checkout cafa33b3530b0af2e4a8467d11f92bc1cb00368e -- tests/docs_src/test_header_parameters.py tests/server/test_streamable_http_modern.py
