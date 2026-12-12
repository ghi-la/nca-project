#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff fde5a7921281bae12267833c0b5624d5029229f6
git checkout fde5a7921281bae12267833c0b5624d5029229f6 -- tests/client/telemetry/test_client_tracing.py tests/server/telemetry/test_server_tracing.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/client/telemetry/test_client_tracing.py tests/server/telemetry/test_server_tracing.py
: '>>>>> End Test Output'
git checkout fde5a7921281bae12267833c0b5624d5029229f6 -- tests/client/telemetry/test_client_tracing.py tests/server/telemetry/test_server_tracing.py
