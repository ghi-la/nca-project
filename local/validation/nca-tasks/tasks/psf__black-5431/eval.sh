#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff e55f32f2c9016aad7f5e8f2266804937365ccce0
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_redundant_list_parentheses.py b/tests/data/cases/preview_redundant_list_parentheses.py
new file mode 100644
index 00000000000..81528654328
--- /dev/null
+++ b/tests/data/cases/preview_redundant_list_parentheses.py
@@ -0,0 +1,167 @@
+# flags: --preview
+
+# Simple list literals
+([])
+([1])
+([1, 2])
+([1, 2, 3])
+
+# Nested parentheses
+(([]))
+((([1, 2])))
+
+# List comprehensions
+([x for x in items])
+(([x for x in items]))
+
+# Function call arguments
+foo(([1, 2]))
+foo(([]))
+foo(*([1, 2]))
+
+# Keyword arguments
+foo(items=([1, 2]))
+foo(items=(([])))
+
+# Assignments
+items = ([1, 2])
+items = (([]))
+
+# Operators
+([1, 2]) + ([3, 4])
+not ([1, 2])
+1 in ([1, 2])
+
+# Subscript and attribute access
+([1, 2])[0]
+([1, 2]).append(3)
+([1, 2]).copy()
+
+# Statements
+if ([1, 2]):
+    pass
+
+while ([1, 2]):
+    pass
+
+for item in ([1, 2]):
+    pass
+
+with ([1, 2]):
+    pass
+
+
+def f():
+    return ([1, 2])
+
+
+def g():
+    yield ([1, 2])
+
+
+f = lambda: ([1, 2])
+
+# Containers
+[([1, 2])]
+{"key": ([1, 2])}
+
+# Multiline list
+([
+    1,
+    2,
+])
+
+# Comments
+# leading comment
+([1, 2])
+([1, 2])  # trailing comment
+
+# Parentheses required for tuples containing lists
+([1, 2],)
+([1, 2], 3)
+(([1, 2],))
+foo(([1, 2],))
+
+# output
+
+# Simple list literals
+[]
+[1]
+[1, 2]
+[1, 2, 3]
+
+# Nested parentheses
+[]
+[1, 2]
+
+# List comprehensions
+[x for x in items]
+[x for x in items]
+
+# Function call arguments
+foo([1, 2])
+foo([])
+foo(*[1, 2])
+
+# Keyword arguments
+foo(items=[1, 2])
+foo(items=[])
+
+# Assignments
+items = [1, 2]
+items = []
+
+# Operators
+[1, 2] + [3, 4]
+not [1, 2]
+1 in [1, 2]
+
+# Subscript and attribute access
+[1, 2][0]
+[1, 2].append(3)
+[1, 2].copy()
+
+# Statements
+if [1, 2]:
+    pass
+
+while [1, 2]:
+    pass
+
+for item in [1, 2]:
+    pass
+
+with [1, 2]:
+    pass
+
+
+def f():
+    return [1, 2]
+
+
+def g():
+    yield [1, 2]
+
+
+f = lambda: [1, 2]
+
+# Containers
+[[1, 2]]
+{"key": [1, 2]}
+
+# Multiline list
+[
+    1,
+    2,
+]
+
+# Comments
+# leading comment
+[1, 2]
+[1, 2]  # trailing comment
+
+# Parentheses required for tuples containing lists
+([1, 2],)
+([1, 2], 3)
+(([1, 2],))
+foo(([1, 2],))
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
