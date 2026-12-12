#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 8d5a2d9f49378d7abe2eb632df1601818de8c24e
git checkout 8d5a2d9f49378d7abe2eb632df1601818de8c24e -- tests/data/cases/preview_long_strings__regression.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_long_strings__regression.py b/tests/data/cases/preview_long_strings__regression.py
index 58fe32090e8..9636686ffed 100644
--- a/tests/data/cases/preview_long_strings__regression.py
+++ b/tests/data/cases/preview_long_strings__regression.py
@@ -570,6 +570,14 @@ async def foo(self):
     "which is against the line length rule."
 )  # type: ignore
 
+# Regression test for https://github.com/psf/black/issues/3855.
+# Wrap the whole implicit concatenation in parens, not only its first string.
+some_function_name(argument=r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor" r" incididunt ut labore")
+some_function_name(lambda: r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor" r" incididunt ut labore")
+value = some_value if condition else r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor" r" incididunt"
+# If the first string already fits, split at the concatenation without parens.
+some_function_name(argument=r"Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod " r"tempor incididunt")
+
 
 # output
 
@@ -1267,4 +1275,32 @@ async def foo(self):
     "A very very very very very very very very very very very very long string "
     "annotated with a type ignore pragma gets merged into a single very long line "
     "which is against the line length rule."
-)  # type: ignore
\ No newline at end of file
+)  # type: ignore
+
+# Regression test for https://github.com/psf/black/issues/3855.
+# Wrap the whole implicit concatenation in parens, not only its first string.
+some_function_name(
+    argument=(
+        r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor"
+        r" incididunt ut labore"
+    )
+)
+some_function_name(
+    lambda: (
+        r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor"
+        r" incididunt ut labore"
+    )
+)
+value = (
+    some_value
+    if condition
+    else (
+        r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor"
+        r" incididunt"
+    )
+)
+# If the first string already fits, split at the concatenation without parens.
+some_function_name(
+    argument=r"Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod "
+    r"tempor incididunt"
+)
\ No newline at end of file
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
git checkout 8d5a2d9f49378d7abe2eb632df1601818de8c24e -- tests/data/cases/preview_long_strings__regression.py
