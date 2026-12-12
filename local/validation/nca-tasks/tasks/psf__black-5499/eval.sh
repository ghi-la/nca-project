#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 364941e1c29909e04f933bb0e87f365fc1d4c557
git checkout 364941e1c29909e04f933bb0e87f365fc1d4c557 -- tests/test_black.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/test_black.py b/tests/test_black.py
index 439e6ea349b..b3b6f2f8110 100644
--- a/tests/test_black.py
+++ b/tests/test_black.py
@@ -2988,6 +2988,62 @@ def test_no_cache_when_writeback_diff(self, color: bool) -> None:
                 read_cache.assert_called_once()
                 write_cache.assert_not_called()
 
+    @pytest.mark.parametrize("color", [False, True], ids=["no-color", "with-color"])
+    def test_cache_written_when_writeback_diff_and_unmodified(
+        self, color: bool
+    ) -> None:
+        mode = DEFAULT_MODE
+        with cache_dir() as workspace:
+            src = (workspace / "test.py").resolve()
+            src.write_text('print("hello")\n', encoding="utf-8")
+            cmd = [str(src), "--diff"]
+            if color:
+                cmd.append("--color")
+            invokeBlack(cmd)
+            cache = black.Cache.read(mode, workspace)
+            assert not cache.is_changed(src)
+
+    @pytest.mark.parametrize("color", [False, True], ids=["no-color", "with-color"])
+    def test_cache_used_when_writeback_diff_already_cached(self, color: bool) -> None:
+        mode = DEFAULT_MODE
+        with cache_dir() as workspace:
+            src = (workspace / "test.py").resolve()
+            src.write_text("print('hello')", encoding="utf-8")
+            cache = black.Cache.read(mode, workspace)
+            cache.write([src])
+            cmd = ["--config", str(THIS_DIR / "empty.toml"), str(src), "--diff"]
+            if color:
+                cmd.append("--color")
+            result = BlackRunner().invoke(black.main, cmd)
+            assert result.exit_code == 0
+            assert "1 file would be left unchanged" in result.output
+            assert "@@" not in result.output
+
+    @pytest.mark.parametrize("color", [False, True], ids=["no-color", "with-color"])
+    @event_loop()
+    def test_cache_multiple_files_when_writeback_diff(self, color: bool) -> None:
+        mode = DEFAULT_MODE
+        with (
+            cache_dir() as workspace,
+            patch("concurrent.futures.ProcessPoolExecutor", new=ThreadPoolExecutor),
+        ):
+            one = (workspace / "one.py").resolve()
+            one.write_text('print("hello")\n', encoding="utf-8")
+            two = (workspace / "two.py").resolve()
+            two.write_text("print('world')", encoding="utf-8")
+            cache = black.Cache.read(mode, workspace)
+            cache.write([one])
+            cmd = ["--config", str(THIS_DIR / "empty.toml"), "--diff", str(workspace)]
+            if color:
+                cmd.append("--color")
+            result = BlackRunner().invoke(black.main, cmd)
+            assert result.exit_code == 0
+            expected = "1 file would be reformatted, 1 file would be left unchanged."
+            assert expected in result.output
+            cache = black.Cache.read(mode, workspace)
+            assert not cache.is_changed(one)
+            assert cache.is_changed(two)
+
     @pytest.mark.parametrize("color", [False, True], ids=["no-color", "with-color"])
     @event_loop()
     def test_output_locking_when_writeback_diff(self, color: bool) -> None:
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_black.py
: '>>>>> End Test Output'
git checkout 364941e1c29909e04f933bb0e87f365fc1d4c557 -- tests/test_black.py
