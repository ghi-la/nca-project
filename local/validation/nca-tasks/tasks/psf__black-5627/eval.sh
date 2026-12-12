#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 8061c6842563cb8300ccd8f722062f8fd421e42f
git checkout 8061c6842563cb8300ccd8f722062f8fd421e42f -- tests/data/cases/preview_long_dict_values.py tests/data/cases/preview_long_strings.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_long_dict_values.py b/tests/data/cases/preview_long_dict_values.py
index 7704a547a5e..870b16c6cbf 100644
--- a/tests/data/cases/preview_long_dict_values.py
+++ b/tests/data/cases/preview_long_dict_values.py
@@ -1,8 +1,6 @@
 # flags: --preview
 x = {
-    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
-        "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
-    )
+    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
 }
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
@@ -19,6 +17,18 @@
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxx"
 }
+{
+    "url": f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    f"FILENAME/download",
+    "url": "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    f"FILENAME/download",
+    "url": f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    "FILENAME/download",
+    "url": "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    "FILENAME/download",
+}
+{"a":"""
+"""}
 
 my_dict = {
     "something_something":
@@ -46,9 +56,7 @@
 
 # Dictionary comprehensions
 tasks = {
-    key_name: (
-        xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
-    )
+    key_name: xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
     for src in sources
 }
 tasks = {key_name: foobar for src in sources}
@@ -125,6 +133,27 @@ def bar():
 }
 
 
+class Foo:
+    def test_apply_nanoseconds(self):
+        tests = [
+            (
+                BusinessHour(),
+                {
+                    Timestamp("2014-07-04 15:00") + Nano(5): Timestamp(
+                        "2014-07-04 16:00"
+                    ) + Nano(5),
+                    Timestamp("2014-07-04 16:00") + Nano(5):Timestamp(
+                         "2014-07-07 09:00"
+                    )+Nano(5),
+                    Timestamp("2014-07-04 16:00") - Nano(5): Timestamp(
+                        "2014-07-04 17:00"
+                    )
+                    - Nano(5),
+                },
+            ),
+        ]
+
+
 class Random:
     def func():
         random_service.status.active_states.inactive = (
@@ -162,9 +191,7 @@ def __init__(self) -> None:
 
 # output
 x = {
-    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
-        "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
-    )
+    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
 }
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
@@ -181,6 +208,28 @@ def __init__(self) -> None:
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxx"
 }
+{
+    "url": (
+        f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        f"FILENAME/download"
+    ),
+    "url": (
+        "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        f"FILENAME/download"
+    ),
+    "url": (
+        f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        "FILENAME/download"
+    ),
+    "url": (
+        "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        "FILENAME/download"
+    ),
+}
+{
+    "a": """
+"""
+}
 
 my_dict = {
     "something_something": (
@@ -209,9 +258,7 @@ def __init__(self) -> None:
 
 # Dictionary comprehensions
 tasks = {
-    key_name: (
-        xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
-    )
+    key_name: xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
     for src in sources
 }
 tasks = {key_name: foobar for src in sources}
@@ -300,6 +347,26 @@ def bar():
 }
 
 
+class Foo:
+    def test_apply_nanoseconds(self):
+        tests = [
+            (
+                BusinessHour(),
+                {
+                    Timestamp("2014-07-04 15:00") + Nano(5): (
+                        Timestamp("2014-07-04 16:00") + Nano(5)
+                    ),
+                    Timestamp("2014-07-04 16:00") + Nano(5): (
+                        Timestamp("2014-07-07 09:00") + Nano(5)
+                    ),
+                    Timestamp("2014-07-04 16:00") - Nano(5): (
+                        Timestamp("2014-07-04 17:00") - Nano(5)
+                    ),
+                },
+            ),
+        ]
+
+
 class Random:
     def func():
         random_service.status.active_states.inactive = (
diff --git a/tests/data/cases/preview_long_strings.py b/tests/data/cases/preview_long_strings.py
index ee1516cdaea..de2d7c89725 100644
--- a/tests/data/cases/preview_long_strings.py
+++ b/tests/data/cases/preview_long_strings.py
@@ -954,9 +954,7 @@ def foo():
     )
 }
 x = {
-    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
-        "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
-    ),
+    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx",
 }
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxx"
diff --git a/tests/data/cases/preview_tstrings.py b/tests/data/cases/preview_tstrings.py
new file mode 100644
index 00000000000..f92e5ad0484
--- /dev/null
+++ b/tests/data/cases/preview_tstrings.py
@@ -0,0 +1,13 @@
+# flags: --preview --minimum-version=3.14
+{
+    "url": t"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    t"FILENAME/download",
+}
+
+# output
+{
+    "url": (
+        t"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        t"FILENAME/download"
+    ),
+}
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
git checkout 8061c6842563cb8300ccd8f722062f8fd421e42f -- tests/data/cases/preview_long_dict_values.py tests/data/cases/preview_long_strings.py
