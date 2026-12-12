#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 50a2d75be090a4b09c473cae3008445b56b3690d
git checkout 50a2d75be090a4b09c473cae3008445b56b3690d -- tests/data/cases/format_unicode_escape_seq.py tests/data/cases/pep_701.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/data/cases/format_unicode_escape_seq.py b/tests/data/cases/format_unicode_escape_seq.py
index 3440696c303..6da15c04cb7 100644
--- a/tests/data/cases/format_unicode_escape_seq.py
+++ b/tests/data/cases/format_unicode_escape_seq.py
@@ -13,6 +13,7 @@
 x = "\N{CYRILLIC small LETTER BYELORUSSIAN-UKRAINIAN I}"
 x = b"\x1Fdon't byte"
 x = rb"\x1Fdon't format"
+x = f"foo \xFF {1}"
 
 # output
 
@@ -31,3 +32,4 @@
 x = "\N{CYRILLIC SMALL LETTER BYELORUSSIAN-UKRAINIAN I}"
 x = b"\x1fdon't byte"
 x = rb"\x1Fdon't format"
+x = f"foo \xff {1}"
diff --git a/tests/data/cases/pep_701.py b/tests/data/cases/pep_701.py
index 6f86988f0fb..feb74444147 100644
--- a/tests/data/cases/pep_701.py
+++ b/tests/data/cases/pep_701.py
@@ -130,6 +130,15 @@
 
 f"{'\''}"
 f"{f'\''}"
+f"{'\xFF'}"
+f"{r'\xFF'}"
+f"{'\xFF'=}"
+f"outside \xAA {'\xBB'}"
+rf"outside \xAA {'\xBB'}"
+f"{f'hello \xEE'}"
+f"{'\N{ox}'}"
+f"{'\uFaCe'}"
+f"{'\U0001F60E'}"
 
 f'{1}\{{'
 f'{2} foo \{{[\}}'
@@ -269,6 +278,15 @@
 
 f"{'\''}"
 f"{f'\''}"
+f"{'\xff'}"
+f"{r'\xFF'}"
+f"{'\xFF'=}"
+f"outside \xaa {'\xbb'}"
+rf"outside \xAA {'\xbb'}"
+f"{f'hello \xee'}"
+f"{'\N{OX}'}"
+f"{'\uface'}"
+f"{'\U0001f60e'}"
 
 f"{1}\{{"
 f"{2} foo \{{[\}}"
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors --run-optional no_jupyter tests/test_format.py
: '>>>>> End Test Output'
git checkout 50a2d75be090a4b09c473cae3008445b56b3690d -- tests/data/cases/format_unicode_escape_seq.py tests/data/cases/pep_701.py
