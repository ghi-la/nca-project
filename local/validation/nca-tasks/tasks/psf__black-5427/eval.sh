#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 5f4516d267e705f73a648a713cf1b25cb0c9d019
git checkout 5f4516d267e705f73a648a713cf1b25cb0c9d019 -- tests/data/cases/preview_return_annotation_brackets_string.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/preview_return_annotation_brackets_string.py b/tests/data/cases/preview_return_annotation_brackets_string.py
index 2f937cf54ef..e8f112db34d 100644
--- a/tests/data/cases/preview_return_annotation_brackets_string.py
+++ b/tests/data/cases/preview_return_annotation_brackets_string.py
@@ -3,10 +3,21 @@
 def frobnicate() -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":
     pass
 
-# splitting the string breaks if there's any parameters
+# split the string even when there are parameters
 def frobnicate(a) -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":
     pass
 
+# don't split strings followed by pragmas
+def with_type_ignore(a) -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":  # type: ignore
+    pass
+
+def with_fmt_skip(a) -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":  # fmt: skip
+    pass
+
+# don't try to split strings without spaces
+def with_unsplittable_string(a) -> "ThisIsTrulyUnreasonablyExtremelyLongClassNameWithoutAnySpacesWhatsoeverAndEvenMoreCharacters":
+    pass
+
 # output
 
 # Long string example
@@ -17,8 +28,25 @@ def frobnicate() -> (
     pass
 
 
-# splitting the string breaks if there's any parameters
-def frobnicate(
+# split the string even when there are parameters
+def frobnicate(a) -> (
+    "ThisIsTrulyUnreasonablyExtremelyLongClassName |"
+    " list[ThisIsTrulyUnreasonablyExtremelyLongClassName]"
+):
+    pass
+
+
+# don't split strings followed by pragmas
+def with_type_ignore(a) -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":  # type: ignore
+    pass
+
+
+def with_fmt_skip(a) -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":  # fmt: skip
+    pass
+
+
+# don't try to split strings without spaces
+def with_unsplittable_string(
     a,
-) -> "ThisIsTrulyUnreasonablyExtremelyLongClassName | list[ThisIsTrulyUnreasonablyExtremelyLongClassName]":
+) -> "ThisIsTrulyUnreasonablyExtremelyLongClassNameWithoutAnySpacesWhatsoeverAndEvenMoreCharacters":
     pass
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
git checkout 5f4516d267e705f73a648a713cf1b25cb0c9d019 -- tests/data/cases/preview_return_annotation_brackets_string.py
