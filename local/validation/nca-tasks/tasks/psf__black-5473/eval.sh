#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 30664d8f17b29658aa72e44a1bfe23eede12db99
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_avoid_parens_for_unbreakable_rhs_in_assignments.py b/tests/data/cases/preview_avoid_parens_for_unbreakable_rhs_in_assignments.py
new file mode 100644
index 00000000000..df93e5d8581
--- /dev/null
+++ b/tests/data/cases/preview_avoid_parens_for_unbreakable_rhs_in_assignments.py
@@ -0,0 +1,61 @@
+# flags: --preview
+
+# Unbreakable strings exceeding line limit should not get wrapped in parens
+# for annotated assignments, matching unannotated assignment behavior.
+class A:
+    attr1: str = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    attr2 = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    a[0] = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    attr3: list[str] = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+
+
+# Unbreakable long identifiers exceeding line length should also not get wrapped.
+attr4: int = VERY_LONG_UNBREAKABLE_IDENTIFIER_THAT_EXCEEDS_LINE_LENGTH_AND_CANNOT_BE_SPLIT_BY_ANY_MEANS
+
+# A long assignment whose string fits on the indented line should still be wrapped.
+attr5: str = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
+
+# Splittable expressions on the RHS should still be wrapped and split.
+attr6: str = (
+    "short" + "short" + "short" + "short" + "short" + "short" + "short" + "short" + "short"
+)
+
+# Unnecessary parentheses around an unbreakable string should be stripped.
+attr7: str = (
+    "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+)
+
+# output
+
+# Unbreakable strings exceeding line limit should not get wrapped in parens
+# for annotated assignments, matching unannotated assignment behavior.
+class A:
+    attr1: str = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    attr2 = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    a[0] = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    attr3: list[str] = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+
+
+# Unbreakable long identifiers exceeding line length should also not get wrapped.
+attr4: int = VERY_LONG_UNBREAKABLE_IDENTIFIER_THAT_EXCEEDS_LINE_LENGTH_AND_CANNOT_BE_SPLIT_BY_ANY_MEANS
+
+# A long assignment whose string fits on the indented line should still be wrapped.
+attr5: str = (
+    "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
+)
+
+# Splittable expressions on the RHS should still be wrapped and split.
+attr6: str = (
+    "short"
+    + "short"
+    + "short"
+    + "short"
+    + "short"
+    + "short"
+    + "short"
+    + "short"
+    + "short"
+)
+
+# Unnecessary parentheses around an unbreakable string should be stripped.
+attr7: str = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
