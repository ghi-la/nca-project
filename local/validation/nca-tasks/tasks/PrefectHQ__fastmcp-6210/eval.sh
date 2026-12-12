#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 0d7bb12844e9315063e28c68cb5f121f432caca2
git checkout 0d7bb12844e9315063e28c68cb5f121f432caca2 -- tests/fs/test_provider.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/fs/test_extraction_failures.py b/tests/fs/test_extraction_failures.py
new file mode 100644
index 0000000000..e94221b35c
--- /dev/null
+++ b/tests/fs/test_extraction_failures.py
@@ -0,0 +1,103 @@
+"""Component construction failures must remain local to the discovered file."""
+
+from pathlib import Path
+
+import pytest
+
+from fastmcp import Client, FastMCP
+from fastmcp.server.providers import FileSystemProvider
+from fastmcp.server.providers.filesystem_discovery import (
+    discover_and_import,
+    import_module_from_file,
+)
+
+
+@pytest.fixture(
+    params=[
+        (
+            "from fastmcp.tools import tool\n"
+            "@tool\n"
+            "def broken(*args: str) -> str:\n"
+            "    return 'broken'\n",
+            "*args",
+        ),
+        (
+            "from fastmcp.prompts import prompt\n"
+            "@prompt\n"
+            "def broken(*args: str) -> str:\n"
+            "    return 'broken'\n",
+            "*args",
+        ),
+        (
+            "from fastmcp.resources import resource\n"
+            "@resource('data://{key}')\n"
+            "def broken(other: str) -> str:\n"
+            "    return other\n",
+            "key",
+        ),
+    ],
+    ids=["tool", "prompt", "resource-template"],
+)
+def invalid_component(request: pytest.FixtureRequest) -> tuple[str, str]:
+    return request.param
+
+
+def _write_tool(path: Path, name: str) -> None:
+    path.write_text(
+        "from fastmcp.tools import tool\n"
+        "@tool\n"
+        f"def {name}() -> str:\n"
+        f"    return '{name}'\n"
+    )
+
+
+def test_discovery_records_extraction_failure(
+    tmp_path: Path, invalid_component: tuple[str, str]
+) -> None:
+    source, error = invalid_component
+    _write_tool(tmp_path / "a_valid.py", "first")
+    broken_file = tmp_path / "b_invalid.py"
+    _write_tool(broken_file, "a_partial")
+    broken_file.write_text(broken_file.read_text() + source)
+    _write_tool(tmp_path / "c_valid.py", "last")
+
+    # Standalone decorators defer component validation until discovery.
+    module = import_module_from_file(broken_file, provider_root=tmp_path)
+    assert callable(module.broken)
+
+    result = discover_and_import(tmp_path)
+
+    assert [component.name for _, component in result.components] == ["first", "last"]
+    assert set(result.failed_files) == {broken_file}
+    assert error in result.failed_files[broken_file]
+
+
+@pytest.mark.parametrize("reload", [False, True], ids=["startup", "reload"])
+async def test_extraction_failure_keeps_other_tools_callable(
+    tmp_path: Path, invalid_component: tuple[str, str], reload: bool
+) -> None:
+    source, error = invalid_component
+    _write_tool(tmp_path / "a_valid.py", "healthy")
+    broken_file = tmp_path / "b_invalid.py"
+    if not reload:
+        broken_file.write_text(source)
+    provider = FileSystemProvider(tmp_path, reload=reload)
+    if reload:
+        # Introduce the invalid component after a successful initial scan.
+        broken_file.write_text(source)
+
+    server = FastMCP("Discovery failures", providers=[provider])
+    async with Client(server) as client:
+        assert [tool.name for tool in await client.list_tools()] == ["healthy"]
+        assert (await client.call_tool("healthy")).data == "healthy"
+        assert set(provider.failed_files) == {broken_file}
+        assert error in provider.failed_files[broken_file]
+
+        if reload:
+            _write_tool(broken_file, "broken")
+            assert {tool.name for tool in await client.list_tools()} == {
+                "healthy",
+                "broken",
+            }
+            assert (await client.call_tool("broken")).data == "broken"
+            assert provider.failed_files == {}
diff --git a/tests/fs/test_provider.py b/tests/fs/test_provider.py
index 3b3b4ef40c..3a080e3704 100644
--- a/tests/fs/test_provider.py
+++ b/tests/fs/test_provider.py
@@ -275,12 +275,12 @@ async def test_warning_deduplication_same_file(self, tmp_path: Path, capsys):
         # First load - should warn
         captured = capsys.readouterr()
         # Check for warning indicator (rich may truncate long paths)
-        assert "WARNING" in captured.err and "Failed to import" in captured.err
+        assert "WARNING" in captured.err and "Failed to load" in captured.err
 
         # Second load (same file, unchanged) - should NOT warn again
         await provider._list_tools()
         captured = capsys.readouterr()
-        assert "Failed to import" not in captured.err
+        assert "Failed to load" not in captured.err
 
     async def test_warning_on_file_change(self, tmp_path: Path, capsys):
         """Warnings should reappear when a broken file changes."""
@@ -292,7 +292,7 @@ async def test_warning_on_file_change(self, tmp_path: Path, capsys):
         # First load - should warn
         captured = capsys.readouterr()
         # Check for warning indicator (rich may truncate long paths)
-        assert "WARNING" in captured.err and "Failed to import" in captured.err
+        assert "WARNING" in captured.err and "Failed to load" in captured.err
 
         # Modify the file (different error) - need to ensure mtime changes
         time.sleep(0.01)  # Ensure mtime differs
@@ -302,7 +302,7 @@ async def test_warning_on_file_change(self, tmp_path: Path, capsys):
         await provider._list_tools()
         captured = capsys.readouterr()
         # Check for warning indicator (rich may truncate long paths)
-        assert "WARNING" in captured.err and "Failed to import" in captured.err
+        assert "WARNING" in captured.err and "Failed to load" in captured.err
 
     async def test_warning_cleared_when_fixed(self, tmp_path: Path, capsys):
         """Warnings should clear when a file is fixed, and reappear if broken again."""
@@ -314,7 +314,7 @@ async def test_warning_cleared_when_fixed(self, tmp_path: Path, capsys):
         # First load - should warn
         captured = capsys.readouterr()
         # Check for warning indicator (rich may truncate long paths)
-        assert "WARNING" in captured.err and "Failed to import" in captured.err
+        assert "WARNING" in captured.err and "Failed to load" in captured.err
 
         # Fix the file
         time.sleep(0.01)
@@ -331,7 +331,7 @@ def my_tool() -> str:
         # Load again - should NOT warn, file is fixed
         await provider._list_tools()
         captured = capsys.readouterr()
-        assert "Failed to import" not in captured.err
+        assert "Failed to load" not in captured.err
         assert len(provider._components) == 1
 
         # Break it again
@@ -342,7 +342,7 @@ def my_tool() -> str:
         await provider._list_tools()
         captured = capsys.readouterr()
         # Check for warning indicator (rich may truncate long paths)
-        assert "WARNING" in captured.err and "Failed to import" in captured.err
+        assert "WARNING" in captured.err and "Failed to load" in captured.err
 
 
 class TestFileSystemProviderReloadRace:
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/fs/test_extraction_failures.py tests/fs/test_provider.py
: '>>>>> End Test Output'
git checkout 0d7bb12844e9315063e28c68cb5f121f432caca2 -- tests/fs/test_provider.py
