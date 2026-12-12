#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff fde5a7921281bae12267833c0b5624d5029229f6
git checkout fde5a7921281bae12267833c0b5624d5029229f6 -- tests/tasks/server/test_task_ttl.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
 
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/tasks/server/test_task_ttl.py
: '>>>>> End Test Output'
git checkout fde5a7921281bae12267833c0b5624d5029229f6 -- tests/tasks/server/test_task_ttl.py
