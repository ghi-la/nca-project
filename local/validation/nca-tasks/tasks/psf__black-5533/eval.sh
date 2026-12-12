#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 158aa3c0af7d6c1fd189aa58e45b671bb9a4186b
git checkout 158aa3c0af7d6c1fd189aa58e45b671bb9a4186b -- tests/data/cases/comments_in_lambda_default.py tests/data/cases/skip_magic_trailing_comma.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/comments_in_lambda_default.py b/tests/data/cases/comments_in_lambda_default.py
index 9aee769c8f3..35598879cff 100644
--- a/tests/data/cases/comments_in_lambda_default.py
+++ b/tests/data/cases/comments_in_lambda_default.py
@@ -10,13 +10,36 @@
     3,
 ): x)
 
+result = (  # comment
+    lambda x=(
+        # a standalone comment
+        1,
+    ): x
+)
+
+result = (  # comment
+    lambda x=[
+        # a standalone comment
+        1,
+    ]: x
+).__name__
+
+
+def f():
+    return (  # comment
+        lambda x=g(
+            # a standalone comment
+            1,
+        ): x
+    )
+
 # output
 
 help(
     lambda x=(
     # comment
     "bar",
-    ): False,
+    ): False
 )
 
 result = lambda x=(
@@ -25,3 +48,26 @@
     2,
     3,
 ): x
+
+result = (  # comment
+    lambda x=(
+    # a standalone comment
+    1,
+    ): x
+)
+
+result = (  # comment
+    lambda x=[
+    # a standalone comment
+    1,
+    ]: x
+).__name__
+
+
+def f():
+    return (  # comment
+        lambda x=g(
+        # a standalone comment
+        1,
+        ): x
+    )
diff --git a/tests/data/cases/skip_magic_trailing_comma.py b/tests/data/cases/skip_magic_trailing_comma.py
index ebfb0281b30..42c51217c4c 100644
--- a/tests/data/cases/skip_magic_trailing_comma.py
+++ b/tests/data/cases/skip_magic_trailing_comma.py
@@ -27,6 +27,17 @@
     1,
 ): x]
 
+# Same for a single-element subscript, but not for one with more elements.
+foo(lambda x=a[
+    # comment
+    1,
+]: x)
+[lambda x=a[
+    # comment
+    1,
+    2,
+]: x]
+
 # Trailing commas in multiple chained non-nested parens.
 zero(
     one,
@@ -94,6 +105,18 @@
     1,): x
 ]
 
+# Same for a single-element subscript, but not for one with more elements.
+foo(
+    lambda x=a[
+    # comment
+    1,]: x
+)
+[
+    lambda x=a[
+    # comment
+    1, 2]: x
+]
+
 # Trailing commas in multiple chained non-nested parens.
 zero(one).two(three).four(five)
 
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
git checkout 158aa3c0af7d6c1fd189aa58e45b671bb9a4186b -- tests/data/cases/comments_in_lambda_default.py tests/data/cases/skip_magic_trailing_comma.py
