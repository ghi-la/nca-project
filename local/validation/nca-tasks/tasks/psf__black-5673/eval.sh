#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff b4f1fcae48826790b6f93ca9226d20003bce0eaa
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_parenthesize_one_item_sequence_patterns.py b/tests/data/cases/preview_parenthesize_one_item_sequence_patterns.py
new file mode 100644
index 00000000000..25628b196d8
--- /dev/null
+++ b/tests/data/cases/preview_parenthesize_one_item_sequence_patterns.py
@@ -0,0 +1,34 @@
+# flags: --preview
+match command:
+    case "exit",:
+        pass
+    case *rest,:
+        pass
+    case "quit" as action,:
+        pass
+    case "help", if verbose:
+        pass
+    case ("exit",):
+        pass
+    case ["exit"]:
+        pass
+    case "help", "comma":
+        pass
+
+
+# output
+match command:
+    case ("exit",):
+        pass
+    case (*rest,):
+        pass
+    case ("quit" as action,):
+        pass
+    case ("help",) if verbose:
+        pass
+    case ("exit",):
+        pass
+    case ["exit"]:
+        pass
+    case "help", "comma":
+        pass
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
