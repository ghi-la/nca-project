#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff e74a32413083a97bb7a96588708423be0c880227
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_keep_commented_expressions_together.py b/tests/data/cases/preview_keep_commented_expressions_together.py
new file mode 100644
index 00000000000..520c833ebea
--- /dev/null
+++ b/tests/data/cases/preview_keep_commented_expressions_together.py
@@ -0,0 +1,135 @@
+# flags: --preview --line-length=88
+
+# Regression test for https://github.com/psf/black/issues/4026
+# and https://github.com/psf/black/issues/3713
+# When a bracketed collection or call contains a standalone comment before
+# an expression with delimiters (binary operators, comparisons, comprehensions),
+# the expression should not be unnecessarily broken across lines if it fits
+# within the line length limit.
+
+fizzbuzz = [
+    # comment
+    23 / 7
+]
+
+foobar = [
+    # comment
+    pathlib.Path("foo") / "bar" / "baz",
+]
+
+func(
+    # comment
+    a * b
+)
+
+bitwise = [
+    # comment
+    flags | MASK_ONE & ~MASK_TWO,
+]
+
+comprehension = [
+    # comment
+    a for a in []
+]
+
+comparison = [
+    # comment
+    True == False
+]
+
+logical = [
+    # comment
+    a and b
+]
+
+ternary = [
+    # comment
+    a if b else c
+]
+
+multi = [
+    # comment
+    23 / 7,
+    pathlib.Path("a") / "b",
+]
+
+multi_split = [
+    # comment
+    1, 2, 3
+]
+
+long_expr = [
+    # comment
+    pathlib.Path("foo_very_long_path_name_that_exceeds_the_line_length_limit_and_needs_to_be_split") / "bar" / "baz",
+]
+
+# output
+
+# Regression test for https://github.com/psf/black/issues/4026
+# and https://github.com/psf/black/issues/3713
+# When a bracketed collection or call contains a standalone comment before
+# an expression with delimiters (binary operators, comparisons, comprehensions),
+# the expression should not be unnecessarily broken across lines if it fits
+# within the line length limit.
+
+fizzbuzz = [
+    # comment
+    23 / 7
+]
+
+foobar = [
+    # comment
+    pathlib.Path("foo") / "bar" / "baz",
+]
+
+func(
+    # comment
+    a * b
+)
+
+bitwise = [
+    # comment
+    flags | MASK_ONE & ~MASK_TWO,
+]
+
+comprehension = [
+    # comment
+    a for a in []
+]
+
+comparison = [
+    # comment
+    True == False
+]
+
+logical = [
+    # comment
+    a and b
+]
+
+ternary = [
+    # comment
+    a if b else c
+]
+
+multi = [
+    # comment
+    23 / 7,
+    pathlib.Path("a") / "b",
+]
+
+multi_split = [
+    # comment
+    1,
+    2,
+    3,
+]
+
+long_expr = [
+    # comment
+    pathlib.Path(
+        "foo_very_long_path_name_that_exceeds_the_line_length_limit_and_needs_to_be_split"
+    )
+    / "bar"
+    / "baz",
+]
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
