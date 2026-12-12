#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 71ddff88a662a2968ce5e7d21c9572a3acac683d
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_redundant_subscript_parentheses.py b/tests/data/cases/preview_redundant_subscript_parentheses.py
new file mode 100644
index 00000000000..dd7618eca27
--- /dev/null
+++ b/tests/data/cases/preview_redundant_subscript_parentheses.py
@@ -0,0 +1,138 @@
+# flags: --preview
+a[(1)]
+a[(1, 2)]
+a[(1,)]
+a[()]
+a[(x for x in y)]
+a[(*x,)]
+a[(x := 1,)]
+a[((1, 2) + (3, 4))]
+a[
+    (
+        1,
+        2,
+    )
+]
+a[
+    (
+        1,
+        2,
+        3,
+        4,
+        5,
+        6,
+        7,
+        8,
+        9,
+        10,
+        11,
+        12,
+        13,
+        14,
+        15,
+        16,
+    )
+]
+d[(1, 2,)]
+d[
+    (
+        "a",
+        "b",
+        "c",
+        "d",
+        "e",
+        "f",
+        "g",
+    )
+]
+
+# Preserve comments
+a[
+    # comment before paren
+    (1, 2)
+]
+a[
+    (
+        # comment inside paren
+        1,
+        2,
+    )
+]
+a[(1, 2  # comment after 2
+)]
+a[
+    # comment before 1-tuple paren
+    (1,)  # comment after 1-tuple
+]
+
+# We should also handle multidimensional cases
+a[:, (1, 2)]
+a[(1, 2), :]
+a[(1, 2), (3, 4)]
+# output
+a[1]
+a[1, 2]
+a[1,]
+a[()]
+a[(x for x in y)]
+a[(*x,)]
+a[(x := 1,)]
+a[(1, 2) + (3, 4)]
+a[
+    1,
+    2,
+]
+a[
+    1,
+    2,
+    3,
+    4,
+    5,
+    6,
+    7,
+    8,
+    9,
+    10,
+    11,
+    12,
+    13,
+    14,
+    15,
+    16,
+]
+d[
+    1,
+    2,
+]
+d[
+    "a",
+    "b",
+    "c",
+    "d",
+    "e",
+    "f",
+    "g",
+]
+
+# Preserve comments
+a[
+    # comment before paren
+    1,
+    2,
+]
+a[
+    # comment inside paren
+    1,
+    2,
+]
+a[1, 2]  # comment after 2
+a[
+    # comment before 1-tuple paren
+    1,  # comment after 1-tuple
+]
+
+# We should also handle multidimensional cases
+a[:, (1, 2)]
+a[(1, 2), :]
+a[(1, 2), (3, 4)]
+
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
