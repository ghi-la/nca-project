#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 6aaae16d2fbb9bc321a7f52ca1882e63fe6f6e3a
: no existing test files to reset
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/tstring_prefix_preview.py b/tests/data/cases/tstring_prefix_preview.py
new file mode 100644
index 00000000000..213c16a8de3
--- /dev/null
+++ b/tests/data/cases/tstring_prefix_preview.py
@@ -0,0 +1,23 @@
+# flags: --minimum-version=3.14 --preview
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
+
+# output
+x = t"Text {name}"
+x = t"Text {name}"
+x = Rt"Text {name}"
+x = Rt"Text {name}"
+x = rt"Text {name}"
+x = rt"Text {name}"
+x = Rt"Text {name}"
+x = Rt"Text {name}"
+x = rt"Text {name}"
+x = rt"Text {name}"
diff --git a/tests/data/cases/tstring_prefix_skip.py b/tests/data/cases/tstring_prefix_skip.py
new file mode 100644
index 00000000000..2c3ae5ac22a
--- /dev/null
+++ b/tests/data/cases/tstring_prefix_skip.py
@@ -0,0 +1,23 @@
+# flags: --minimum-version=3.14 --preview --skip-string-normalization
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
+
+# output
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
diff --git a/tests/data/cases/tstring_prefix_stable.py b/tests/data/cases/tstring_prefix_stable.py
new file mode 100644
index 00000000000..2f7698c8012
--- /dev/null
+++ b/tests/data/cases/tstring_prefix_stable.py
@@ -0,0 +1,23 @@
+# flags: --minimum-version=3.14
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
+
+# output
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
: no existing test files to reset
