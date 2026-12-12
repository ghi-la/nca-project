#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 994ef7eeb18172178552daa1f36f001d156ad583
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/blank_line_after_stub_method.py b/tests/data/cases/blank_line_after_stub_method.py
new file mode 100644
index 00000000000..379252d84e5
--- /dev/null
+++ b/tests/data/cases/blank_line_after_stub_method.py
@@ -0,0 +1,52 @@
+# flags: --preview
+
+class Foo:
+    def test(): ...
+class Bar:
+    pass
+
+class Protocol:
+    def first(): ...
+    def second(): ...
+@decorator
+class Decorated:
+    def method(): ...
+def outside():
+    pass
+
+class Outer:
+    class Inner:
+        def method(): ...
+    class Sibling:
+        pass
+
+# output
+
+class Foo:
+    def test(): ...
+
+
+class Bar:
+    pass
+
+
+class Protocol:
+    def first(): ...
+    def second(): ...
+
+
+@decorator
+class Decorated:
+    def method(): ...
+
+
+def outside():
+    pass
+
+
+class Outer:
+    class Inner:
+        def method(): ...
+
+    class Sibling:
+        pass
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
