#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff f65a19b46a356e613d5f8642839f26d47c0dbc8d
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_magic_trailing_comma_trailer_split.py b/tests/data/cases/preview_magic_trailing_comma_trailer_split.py
new file mode 100644
index 00000000000..5cc5fd62f15
--- /dev/null
+++ b/tests/data/cases/preview_magic_trailing_comma_trailer_split.py
@@ -0,0 +1,26 @@
+# flags: --preview
+a = [1,][2]()
+b = [1,][2](3)
+c = foo(1,)[2](3)
+d = foo(1,)[2][3]
+e = foo(1, [2,])(3)
+
+# output
+a = [
+    1,
+][2]()
+b = [
+    1,
+][2](3)
+c = foo(
+    1,
+)[2](3)
+d = foo(
+    1,
+)[2][3]
+e = foo(
+    1,
+    [
+        2,
+    ],
+)(3)
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
