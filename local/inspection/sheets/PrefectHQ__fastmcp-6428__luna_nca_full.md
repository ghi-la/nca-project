# PrefectHQ__fastmcp-6428 (luna_nca_full)

- https://github.com/PrefectHQ/fastmcp/issues/3802
- https://github.com/PrefectHQ/fastmcp/pull/6428 (gold)
- image: `swebench/sweb.eval.x86_64.prefecthq_1776_fastmcp-6428:latest`

## 1. Issue

Allow background task result TTL to be configured via environment variable
### Enhancement

  # Problem

  FastMCP exposes several Docket worker settings via `FASTMCP_DOCKET_*` environment variables, but the result TTL is not among them.
  Operators running long-duration background tasks have no way to extend how long results are retained in Redis without modifying installed package code.

  # Use case

  A server runs multi-hour background tasks. The default 15-minute TTL means results may expire before clients retrieve them. There's currently no supported way to increase retention to match the actual task duration.

 # Expected behavior

Something like FASTMCP_DOCKET_EXECUTION_TTL that controls how long completed task results are kept, consistent with how other Docket settings are already configurable.

## 2. Patch of the agent

```diff
diff --git a/fastmcp_tasks/fastmcp_tasks/extension.py b/fastmcp_tasks/fastmcp_tasks/extension.py
index 6c9488e..0e71e33 100644
--- a/fastmcp_tasks/fastmcp_tasks/extension.py
+++ b/fastmcp_tasks/fastmcp_tasks/extension.py
@@ -102,6 +102,7 @@ class TasksExtension(ServerExtension):
         url: str | None = None,
         name: str | None = None,
         worker_name: str | None = None,
+        execution_ttl: timedelta | None = None,
         concurrency: int | None = None,
         redelivery_timeout: timedelta | None = None,
         reconnection_delay: timedelta | None = None,
@@ -122,6 +123,7 @@ class TasksExtension(ServerExtension):
             "url": url,
             "name": name,
             "worker_name": worker_name,
+            "execution_ttl": execution_ttl,
             "concurrency": concurrency,
             "redelivery_timeout": redelivery_timeout,
             "reconnection_delay": reconnection_delay,
diff --git a/fastmcp_tasks/fastmcp_tasks/lifespan.py b/fastmcp_tasks/fastmcp_tasks/lifespan.py
index 0e90b3a..fd56552 100644
--- a/fastmcp_tasks/fastmcp_tasks/lifespan.py
+++ b/fastmcp_tasks/fastmcp_tasks/lifespan.py
@@ -72,7 +72,10 @@ async def docket_lifespan(
         return
 
     async with Docket(
-        name=settings.name, url=settings.url, credential_provider=credential_provider
+        name=settings.name,
+        url=settings.url,
+        execution_ttl=settings.execution_ttl,
+        credential_provider=credential_provider,
     ) as docket:
         server._docket = docket
         for component in task_components:
diff --git a/fastmcp_tasks/fastmcp_tasks/settings.py b/fastmcp_tasks/fastmcp_tasks/settings.py
index 8dcc965..f40ec41 100644
--- a/fastmcp_tasks/fastmcp_tasks/settings.py
+++ b/fastmcp_tasks/fastmcp_tasks/settings.py
@@ -62,6 +62,18 @@ class DocketSettings(BaseSettings):
         ),
     ] = "memory://"
 
+    execution_ttl: Annotated[
+        timedelta,
+        Field(
+            description=inspect.cleandoc(
+                """
+                How long completed task results are retained by Docket.
+                Configure with FASTMCP_DOCKET_EXECUTION_TTL as an ISO-8601 duration (for example, PT1H).
+                """
+            ),
+        ),
+    ] = timedelta(minutes=15)
+
     worker_name: Annotated[
         str | None,
         Field(
```

## 3. Full test suite (L1)

No test broken, out of 11020 that pass with the gold patch.

## 4. Gold patch

```diff
diff --git a/docs/servers/tasks.mdx b/docs/servers/tasks.mdx
index 4c95cafd7c..5e07c8b860 100644
--- a/docs/servers/tasks.mdx
+++ b/docs/servers/tasks.mdx
@@ -168,6 +168,7 @@ mcp.add_extension(TasksExtension(url="redis://localhost:6379/0", concurrency=20)
 | `FASTMCP_DOCKET_URL` | `memory://` | Backend URL (`memory://` or `redis://host:port/db`) |
 | `FASTMCP_DOCKET_NAME` | `fastmcp` | Queue name. Servers and workers sharing a name and URL share a queue. |
 | `FASTMCP_DOCKET_CONCURRENCY` | `10` | Maximum concurrent tasks per worker. |
+| `FASTMCP_DOCKET_EXECUTION_TTL` | `PT15M` | How long task state and results are kept, reported to clients as `ttlMs`. Accepts an ISO 8601 duration or seconds. |
 | `FASTMCP_TASKS_ENCRYPTION_KEY` | (unset) | Encrypts [task context snapshots at rest](#credentials-at-rest). Every server and worker sharing a queue must set the same key. |
 
 ## Backends
diff --git a/fastmcp_tasks/fastmcp_tasks/extension.py b/fastmcp_tasks/fastmcp_tasks/extension.py
index 6c9488e90c..62a836b105 100644
--- a/fastmcp_tasks/fastmcp_tasks/extension.py
+++ b/fastmcp_tasks/fastmcp_tasks/extension.py
@@ -106,6 +106,7 @@ def __init__(
         redelivery_timeout: timedelta | None = None,
         reconnection_delay: timedelta | None = None,
         minimum_check_interval: timedelta | None = None,
+        execution_ttl: timedelta | None = None,
     ) -> None:
         if credential_provider is not None:
             from redis.credentials import StreamingCredentialProvider
@@ -126,6 +127,7 @@ def __init__(
             "redelivery_timeout": redelivery_timeout,
             "reconnection_delay": reconnection_delay,
             "minimum_check_interval": minimum_check_interval,
+            "execution_ttl": execution_ttl,
         }
         self._settings = DocketSettings(
             **{k: v for k, v in overrides.items() if v is not None}
diff --git a/fastmcp_tasks/fastmcp_tasks/lifespan.py b/fastmcp_tasks/fastmcp_tasks/lifespan.py
index 0e90b3aba5..fd56552d85 100644
--- a/fastmcp_tasks/fastmcp_tasks/lifespan.py
+++ b/fastmcp_tasks/fastmcp_tasks/lifespan.py
@@ -72,7 +72,10 @@ async def docket_lifespan(
         return
 
     async with Docket(
-        name=settings.name, url=settings.url, credential_provider=credential_provider
+        name=settings.name,
+        url=settings.url,
+        execution_ttl=settings.execution_ttl,
+        credential_provider=credential_provider,
     ) as docket:
         server._docket = docket
         for component in task_components:
diff --git a/fastmcp_tasks/fastmcp_tasks/settings.py b/fastmcp_tasks/fastmcp_tasks/settings.py
index 8dcc965046..a179c1e88c 100644
--- a/fastmcp_tasks/fastmcp_tasks/settings.py
+++ b/fastmcp_tasks/fastmcp_tasks/settings.py
@@ -125,6 +125,20 @@ class DocketSettings(BaseSettings):
         ),
     ] = timedelta(milliseconds=50)
 
+    execution_ttl: Annotated[
+        timedelta,
+        Field(
+            description=inspect.cleandoc(
+                """
+                How long a task's state and result are kept in the Docket
+                backend. Clients see this as the task's ttlMs. Raise it for
+                tasks that run, or whose results are retrieved, after more
+                than the default 15 minutes.
+                """
+            ),
+        ),
+    ] = timedelta(minutes=15)
+
 
 docket_settings = DocketSettings()
```

## 5. Test patch (2 fail-to-pass, 6 pass-to-pass tests)

```diff
diff --git a/tests/tasks/server/test_task_ttl.py b/tests/tasks/server/test_task_ttl.py
index 6eb64a4ad1..e55a3de7a4 100644
--- a/tests/tasks/server/test_task_ttl.py
+++ b/tests/tasks/server/test_task_ttl.py
@@ -8,6 +8,7 @@
 from __future__ import annotations
 
 import asyncio
+from datetime import timedelta
 
 from fastmcp import FastMCP
 from fastmcp_tasks import TasksExtension
@@ -71,6 +72,28 @@ async def test_default_ttl_when_unspecified():
         assert got.ttl_ms == DEFAULT_TTL_MS
 
 
+async def test_configured_execution_ttl_reported():
+    """A configured execution TTL reaches Docket and is reported as ttlMs."""
+    mcp = FastMCP("ttl-config-test")
+    mcp.add_extension(TasksExtension(execution_ttl=timedelta(hours=2)))
+
+    @mcp.tool(task=True)
+    async def quick_task(value: int) -> int:
+        return value * 2
+
+    async with running_task_server(mcp):
+        created = await submit_task(mcp, "quick_task", {"value": 1})
+        assert created.ttl_ms == 2 * 60 * 60 * 1000
+        final = await wait_for_task(mcp, created.task_id)
+        assert final.ttl_ms == 2 * 60 * 60 * 1000
+
+
+def test_execution_ttl_reads_from_env(monkeypatch):
+    """FASTMCP_DOCKET_EXECUTION_TTL configures the execution TTL."""
+    monkeypatch.setenv("FASTMCP_DOCKET_EXECUTION_TTL", "PT2H")
+    assert TasksExtension().docket_settings.execution_ttl == timedelta(hours=2)
+
+
 async def test_poll_refreshes_routing_key_ttl():
     """A poll extends the current-leg pointer's TTL (sliding expiration).
```
