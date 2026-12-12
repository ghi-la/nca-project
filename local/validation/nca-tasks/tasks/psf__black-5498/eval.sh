#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 4fb2897a7ac539cc14d993e3697469e2529a265e
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_keep_trailers_on_bracket_comment_overflow.py b/tests/data/cases/preview_keep_trailers_on_bracket_comment_overflow.py
new file mode 100644
index 00000000000..48a2e6d3ed5
--- /dev/null
+++ b/tests/data/cases/preview_keep_trailers_on_bracket_comment_overflow.py
@@ -0,0 +1,39 @@
+# flags: --preview
+# Regression test for https://github.com/psf/black/issues/3681.
+def one():
+    def two():
+        def three():
+            _zzzzzzz_zzzz_zzzz_zzzz(
+                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+                    "zzzzzzz_zzzz_zzz"
+                )[0]
+            )
+
+
+def four():
+    def five():
+        def six():
+            _zzzzzzz_zzzz_zzzz_zzzz(zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+"zzzzzzz_zzzz_zzz")[0])
+
+# output
+
+# Regression test for https://github.com/psf/black/issues/3681.
+def one():
+    def two():
+        def three():
+            _zzzzzzz_zzzz_zzzz_zzzz(
+                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+                    "zzzzzzz_zzzz_zzz"
+                )[0]
+            )
+
+
+def four():
+    def five():
+        def six():
+            _zzzzzzz_zzzz_zzzz_zzzz(
+                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+                    "zzzzzzz_zzzz_zzz"
+                )[0]
+            )
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
