# PrefectHQ__fastmcp-6421 (qwen_nca_64k)

- https://github.com/PrefectHQ/fastmcp/issues/6299
- https://github.com/PrefectHQ/fastmcp/pull/6421 (gold)
- image: `swebench/sweb.eval.x86_64.prefecthq_1776_fastmcp-6421:latest`

## 1. Issue

`logging/setLevel` is ignored for `ctx.log()` calls from tools of a mounted server
### What happened?

A server `parent` mounts a server `child`. A tool on `child` logs at `info` and at `error`. A handshake-era client connects to `parent`, sends `logging/setLevel` with `warning`, and calls the tool. The client still receives the `info` message. Connecting to `child` directly with the same steps delivers only the `error` message.

I expected messages below the client's level to be suppressed for mounted tools too. docs/servers/server.mdx (`client_log_level`) says handshake-era clients "can override this per-session using the MCP `logging/setLevel` request". The same happens over stateful streamable HTTP (`fastmcp.utilities.tests.asgi_client(server, mode="legacy", log_handler=on_log)` in place of `Client(...)` prints the same two lines). This is not the shared-level problem in #5898: there is one client per connection here, and the mounted case runs first.

Found with an automated property-based tester. This report was written with AI assistance.

### Example Code

```Python
import asyncio

from fastmcp import Client, Context, FastMCP

child = FastMCP("child")


@child.tool
async def say(ctx: Context) -> str:
    await ctx.log("an info message", level="info")
    await ctx.log("an error message", level="error")
    return "done"


parent = FastMCP("parent")
parent.mount(child)


async def levels_received(server):
    levels = []

    async def on_log(msg):
        levels.append(msg.level)

    async with Client(server, mode="legacy", log_handler=on_log) as client:
        await client.set_logging_level("warning")
        await client.call_tool("say")
    return levels


async def main():
    print("mounted:", await levels_received(parent))
    print("direct: ", await levels_received(child))


asyncio.run(main())
```

Output:

```
mounted: ['info', 'error']
direct:  ['error']
```

### Version Information

```Text
FastMCP version:   4.1.6 (also reproduces on main at f32d524c)
MCP version:       2.3.0
Python version:    3.12.15
Platform:          macOS-26.7-arm64-arm-64bit
```

## 2. Patch of the agent

```diff
diff --git a/fastmcp_slim/fastmcp/server/context.py b/fastmcp_slim/fastmcp/server/context.py
index 4e043b8..72b1c8a 100644
--- a/fastmcp_slim/fastmcp/server/context.py
+++ b/fastmcp_slim/fastmcp/server/context.py
@@ -1361,7 +1361,15 @@ def _get_client_log_level(
         return None
     if connection.session_id is None:
         return connection.state.get(_CONNECTION_LOG_LEVEL_KEY)
-    return server._client_log_levels.get(connection.session_id)
+    # The level is stored on the server that received logging/setLevel, keyed
+    # by session id. When this context belongs to a mounted server, that
+    # server is a parent the client connected to, so its own dict won't hold
+    # the level; fall back to the connection, which the parent and every
+    # mounted server it delegates to share for the life of the connection.
+    level = server._client_log_levels.get(connection.session_id)
+    if level is None:
+        level = connection.state.get(_CONNECTION_LOG_LEVEL_KEY)
+    return level
 
 
 async def _log_to_server_and_client(
diff --git a/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py b/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
index aad3065..9328aef 100644
--- a/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
+++ b/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
@@ -409,9 +409,12 @@ class MCPOperationsMixin:
 
         Stores the requested minimum log level so that subsequent log messages
         below this level are suppressed. v2 sessions are per-request, so the
-        level lives on the FastMCP server keyed by session id, or on the
-        connection itself when it has no session id (stdio, in-memory,
-        stateless HTTP).
+        level lives on the FastMCP server keyed by session id (where it
+        survives a reconnect on a fresh connection with the same session id),
+        or on the connection itself when it has no session id (stdio,
+        in-memory, stateless HTTP). For a handshake-era session it is also
+        mirrored onto the connection so that tools on a mounted (child) server,
+        whose context is bound to the child, can resolve the client's level.
         """
         from fastmcp.server.context import _CONNECTION_LOG_LEVEL_KEY
 
@@ -425,6 +428,12 @@ class MCPOperationsMixin:
                 connection.state[_CONNECTION_LOG_LEVEL_KEY] = params.level
                 return EmptyResult()
             self._client_log_levels[session_id] = params.level
+            # Also mirror the level onto the shared connection so that tools
+            # running on a mounted (child) server — whose context is bound to
+            # the child, not this server — can resolve the client's level.
+            # The server dict above remains the source that survives a
+            # reconnect on a fresh connection with the same session id.
+            connection.state[_CONNECTION_LOG_LEVEL_KEY] = params.level
             cleanup_key = "_fastmcp_log_level_cleanup_registered"
             if not connection.state.get(cleanup_key):
                 connection.exit_stack.callback(
```

## 3. Full test suite (L1)

No test broken, out of 11019 that pass with the gold patch.

## 4. Gold patch

```diff
diff --git a/fastmcp_slim/fastmcp/server/context.py b/fastmcp_slim/fastmcp/server/context.py
index 4e043b8cc5..9627d2824d 100644
--- a/fastmcp_slim/fastmcp/server/context.py
+++ b/fastmcp_slim/fastmcp/server/context.py
@@ -638,7 +638,7 @@ async def log(
         # falling back to the server's configured default.
         min_level = self.fastmcp.client_log_level
         session = self.session
-        session_min = _get_client_log_level(self.fastmcp, session)
+        session_min = _get_client_log_level(session)
         if session_min is not None:
             min_level = session_min
 
@@ -1340,28 +1340,23 @@ def _detached_request_context(context: Context) -> ServerRequestContext:
     )
 
 
-# `Connection.state` key holding the level a client set with logging/setLevel
-# on a connection that has no session id.
+# `Connection.state` key holding the level a client set with logging/setLevel.
 _CONNECTION_LOG_LEVEL_KEY = "_fastmcp_client_log_level"
 
 
-def _get_client_log_level(
-    server: FastMCP, session: ServerSession
-) -> LoggingLevel | None:
+def _get_client_log_level(session: ServerSession) -> LoggingLevel | None:
     """Return the minimum log level the client set with logging/setLevel, if any.
 
     v2 constructs sessions per-request, so the stable identity is the
-    connection. A handshake-era HTTP session is keyed by its session id on the
-    server. Any other connection (stdio, in-memory, stateless HTTP, 2026-07-28)
-    has no session id, so its level lives in the connection's own state, where
-    no other client can see it and which ends with the connection.
+    connection. The level lives in the connection's own state, where no other
+    client can see it and which ends with the connection. Every server that
+    handles the connection's requests, mounted servers included, reads the same
+    value.
     """
     connection = getattr(session, "_connection", None)
     if connection is None:
         return None
-    if connection.session_id is None:
-        return connection.state.get(_CONNECTION_LOG_LEVEL_KEY)
-    return server._client_log_levels.get(connection.session_id)
+    return connection.state.get(_CONNECTION_LOG_LEVEL_KEY)
 
 
 async def _log_to_server_and_client(
diff --git a/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py b/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
index aad306575b..e627f29267 100644
--- a/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
+++ b/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
@@ -409,9 +409,8 @@ async def _on_set_logging_level(
 
         Stores the requested minimum log level so that subsequent log messages
         below this level are suppressed. v2 sessions are per-request, so the
-        level lives on the FastMCP server keyed by session id, or on the
-        connection itself when it has no session id (stdio, in-memory,
-        stateless HTTP).
+        level lives on the client's connection, where mounted servers handling
+        the same connection also see it.
         """
         from fastmcp.server.context import _CONNECTION_LOG_LEVEL_KEY
 
@@ -419,18 +418,7 @@ async def _on_set_logging_level(
             logger.debug(
                 f"[{self.name}] Handler called: set_logging_level %s", params.level
             )
-            connection = rc.session._connection
-            session_id = connection.session_id
-            if session_id is None:
-                connection.state[_CONNECTION_LOG_LEVEL_KEY] = params.level
-                return EmptyResult()
-            self._client_log_levels[session_id] = params.level
-            cleanup_key = "_fastmcp_log_level_cleanup_registered"
-            if not connection.state.get(cleanup_key):
-                connection.exit_stack.callback(
-                    self._client_log_levels.pop, session_id, None
-                )
-                connection.state[cleanup_key] = True
+            rc.session._connection.state[_CONNECTION_LOG_LEVEL_KEY] = params.level
             return EmptyResult()
 
     async def _on_complete(
diff --git a/fastmcp_slim/fastmcp/server/server.py b/fastmcp_slim/fastmcp/server/server.py
index e2625897af..ea2c678e92 100644
--- a/fastmcp_slim/fastmcp/server/server.py
+++ b/fastmcp_slim/fastmcp/server/server.py
@@ -483,12 +483,6 @@ def __init__(
             else fastmcp.settings.client_log_level
         )
 
-        # Per-session minimum log level requested by clients via logging/setLevel,
-        # keyed by session id. Connections without one (stdio, in-memory,
-        # stateless HTTP) keep theirs in `Connection.state`. v2 sessions are
-        # per-request so this state lives on the server, not the session object.
-        self._client_log_levels: dict[str, mcp_types.LoggingLevel] = {}
-
         self.experimental_capabilities: dict[str, dict[str, Any]] = (
             experimental_capabilities or {}
         )
```

## 5. Test patch (2 fail-to-pass, 54 pass-to-pass tests)

```diff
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
```
