#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff fde5a7921281bae12267833c0b5624d5029229f6
git checkout fde5a7921281bae12267833c0b5624d5029229f6 -- tests/client/test_logs.py tests/server/http/test_session_idle_timeout.py tests/tasks/server/test_context_background_task.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/client/test_logs.py b/tests/client/test_logs.py
index 0e35da0e53..f31806a391 100644
--- a/tests/client/test_logs.py
+++ b/tests/client/test_logs.py
@@ -7,7 +7,7 @@
 
 from fastmcp import Client, Context, FastMCP
 from fastmcp.client.logging import LogMessage, create_log_callback
-from fastmcp.utilities.tests import asgi_server
+from fastmcp.utilities.tests import asgi_client, asgi_server
 
 
 class LogHandler:
@@ -235,6 +235,28 @@ async def test_level_does_not_outlive_its_connection(self, fastmcp_server: FastM
 
         assert [log.data["msg"] for log in log_handler.logs] == ["info msg"]
 
+    @pytest.mark.parametrize("transport", ["memory", "http"])
+    async def test_level_applies_to_mounted_server_tools(
+        self, fastmcp_server: FastMCP, transport: Literal["memory", "http"]
+    ):
+        """setLevel sent to a parent filters logs from its mounted servers' tools."""
+        parent = FastMCP("parent")
+        parent.mount(fastmcp_server)
+        log_handler = LogHandler()
+        connect = (
+            asgi_client(parent, mode="legacy", log_handler=log_handler.handle_log)
+            if transport == "http"
+            else Client(parent, mode="legacy", log_handler=log_handler.handle_log)
+        )
+        async with connect as client:
+            await client.set_logging_level("warning")
+            await client.call_tool("echo_log", {"message": "info msg", "level": "info"})
+            await client.call_tool(
+                "echo_log", {"message": "error msg", "level": "error"}
+            )
+
+        assert [log.data["msg"] for log in log_handler.logs] == ["error msg"]
+
     @pytest.mark.parametrize("other_mode", ["legacy", "auto"])
     async def test_stateless_http_level_does_not_reach_other_clients(
         self, fastmcp_server: FastMCP, other_mode: Literal["legacy", "auto"]
diff --git a/tests/server/http/test_session_idle_timeout.py b/tests/server/http/test_session_idle_timeout.py
index 01ba8c32f5..3199e0254a 100644
--- a/tests/server/http/test_session_idle_timeout.py
+++ b/tests/server/http/test_session_idle_timeout.py
@@ -204,42 +204,3 @@ def test_idle_session_is_terminated_after_timeout(use_http_app: bool):
             json={"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}},
         )
         assert response.status_code == 404
-
-
-def test_idle_session_cleanup_removes_legacy_log_level():
-    """A legacy session's logging preference is released when it expires."""
-    server = FastMCP(name="IdleLogLevelServer")
-    with temporary_settings(http_session_idle_timeout=1.0):
-        app = server.http_app(path="/mcp")
-
-    with TestClient(app, base_url="http://127.0.0.1") as client:
-        response = client.post("/mcp", headers=MCP_HEADERS, json=INITIALIZE_REQUEST)
-        assert response.status_code == 200
-        session_id = response.headers["mcp-session-id"]
-
-        session_headers = {
-            **MCP_HEADERS,
-            "mcp-session-id": session_id,
-            "mcp-protocol-version": "2024-11-05",
-        }
-        response = client.post(
-            "/mcp",
-            headers=session_headers,
-            json={
-                "jsonrpc": "2.0",
-                "id": 2,
-                "method": "logging/setLevel",
-                "params": {"level": "warning"},
-            },
-        )
-        assert response.status_code == 200
-        assert server._client_log_levels[session_id] == "warning"
-
-        sm = _find_session_manager(app)
-        assert sm is not None
-        deadline = time.monotonic() + 4.0
-        while session_id in sm._server_instances and time.monotonic() < deadline:
-            time.sleep(0.02)
-
-        assert session_id not in sm._server_instances
-        assert session_id not in server._client_log_levels
diff --git a/tests/tasks/server/test_context_background_task.py b/tests/tasks/server/test_context_background_task.py
index 85257a9f42..64972ad6af 100644
--- a/tests/tasks/server/test_context_background_task.py
+++ b/tests/tasks/server/test_context_background_task.py
@@ -36,7 +36,7 @@
 from fastmcp import FastMCP
 from fastmcp.exceptions import ToolError
 from fastmcp.server.auth import AccessToken
-from fastmcp.server.context import Context
+from fastmcp.server.context import _CONNECTION_LOG_LEVEL_KEY, Context
 from fastmcp.server.dependencies import get_access_token
 from fastmcp_tasks import TasksExtension
 from tests.tasks.task_helpers import (
@@ -192,6 +192,7 @@ def _make_task_context(
         class MockConnection:
             def __init__(self, session_id: str) -> None:
                 self.session_id = session_id
+                self.state: dict[str, Any] = {}
 
         class MockSession:
             def __init__(self, session_id: str) -> None:
@@ -211,9 +212,9 @@ async def test_background_task_honors_session_level(self):
         its logs, so sub-threshold messages are not sent to the client."""
         mcp = FastMCP("test")
         session_id = "session-abc"
-        mcp._client_log_levels[session_id] = "error"
 
         ctx, send_log_message = self._make_task_context(mcp, session_id)
+        ctx.session._connection.state[_CONNECTION_LOG_LEVEL_KEY] = "error"
         assert ctx.is_background_task is True
         assert ctx.request_context is None
 
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/client/test_logs.py tests/server/http/test_session_idle_timeout.py tests/tasks/server/test_context_background_task.py
: '>>>>> End Test Output'
git checkout fde5a7921281bae12267833c0b5624d5029229f6 -- tests/client/test_logs.py tests/server/http/test_session_idle_timeout.py tests/tasks/server/test_context_background_task.py
