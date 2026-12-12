# psf__black-5473

- repo: `psf/black`, created: 2026-10-03, base_commit: `30664d8f17b2`
- PR: https://github.com/psf/black/pull/5473
- issue: https://github.com/psf/black/issues/3954
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 255 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Wraps long unbreakable strings differently based on whether the LHS has an annotation
**Black v23.10.0**

[Playground link](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AGlAHRdAD2IimZxl1N_WlXnON2nzNApqtITJJdiOCTp9_ohCQ4BOF2vUYgGCjaY6Nw-FJV40LzIZD6pNV_FERMdkFd5CpUqPIKFNJJJhqesoDrzUO5pTAVmFTkq_Ig7jBm1dpA50gBHa2_JfPyEAlB4ELVtjUSqb3kAAFc1rrzBK5UQAAGQAaYDAACuExWJscRn-wIAAAAABFla)

## Options

`--line-length=88`
`--safe`
`--preview`

## Input

```python
class A:
    attr1: str = 'this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long'
    attr2 = 'this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long'

```

## Output

```python
class A:
    attr1: str = (
        "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
    )
    attr2 = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"

```

## Expected

```python
class A:
    attr1: str = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
    attr2 = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
```

Since the string wrapped in parens still can't fit in the line-length, Black won't wrap.

Did a git-bisect and this behavior was introduced in #3899, and it doesn't seem to be an intentional change from that PR.

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 90a373839a1..ca18b05497d 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -17,6 +17,9 @@
 
 <!-- Changes that affect Black's preview style -->
 
+- Avoid adding unnecessary parentheses around unbreakable right-hand side expressions in
+  assignments (such as annotated assignments or subscript targets) (#5473)
+
 ### Configuration
 
 <!-- Changes to how Black can be configured -->
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 92fe066d53c..d3a88538868 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -60,6 +60,46 @@ Currently, the following features are included in the preview style:
 - `keep_dict_keys_with_operators`: Keep dictionary keys containing operators together on
   one line when the value can be wrapped onto a new line.
   ([see below](labels/keep-dict-keys-with-operators))
+- `avoid_parens_for_unbreakable_rhs_in_assignments`: Avoid adding unnecessary
+  parentheses around unbreakable right-hand side expressions in assignments (such as
+  annotated assignments or subscript targets) when the expression cannot fit within the
+  line length even with parentheses.
+  ([see below](labels/avoid-parens-for-unbreakable-rhs-in-assignments))
+
+(labels/avoid-parens-for-unbreakable-rhs-in-assignments)=
+
+### Avoid unnecessary parentheses for unbreakable right-hand side in assignments
+
+When an assignment's target contains type annotations or brackets (e.g.
+`x: str = "long..."` or `x[0] = "long..."`) and the right-hand side is an unbreakable
+expression that exceeds the line length limit regardless, Black previously added outer
+parentheses around the right-hand side expression, creating an inconsistency with
+standard assignments (`x = "long..."`). With this feature enabled, Black avoids adding
+unnecessary parentheses in these cases.
+
+For example:
+
+```python
+# Before
+class A:
+    # Standard assignment was left unparenthesized:
+    raw = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+
+    # But annotated assignment was unnecessarily wrapped:
+    attr: str = (
+        "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+    )
+```
+
+will be formatted consistently:
+
+```python
+# After (with --preview)
+class A:
+    raw = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+
+    attr: str = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
+```
 
 (labels/keep-dict-keys-with-operators)=
 
diff --git a/scripts/diff_shades_gha_helper.py b/scripts/diff_shades_gha_helper.py
index def10dbc874..8518eaf18c7 100644
--- a/scripts/diff_shades_gha_helper.py
+++ b/scripts/diff_shades_gha_helper.py
@@ -31,9 +31,7 @@
 
 COMMENT_FILE: Final = ".pr-comment.md"
 DIFF_STEP_NAME: Final = "Generate HTML diff report"
-DOCS_URL: Final = (
-    "https://black.readthedocs.io/en/latest/contributing/gauging_changes.html#diff-shades"
-)
+DOCS_URL: Final = "https://black.readthedocs.io/en/latest/contributing/gauging_changes.html#diff-shades"  # noqa: B950
 SHA_LENGTH: Final = 10
 GH_API_TOKEN: Final = os.getenv("GITHUB_TOKEN")
 REPO: Final = os.getenv("GITHUB_REPOSITORY", default="psf/black")
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 397b27dffdc..30b73654d8b 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -1222,6 +1222,10 @@ def _maybe_split_omitting_optional_parens(
                     rhs_oop, line, mode, features=features, omit=omit
                 )
                 return
+            elif Preview.avoid_parens_for_unbreakable_rhs_in_assignments in mode:
+                raise CannotSplit(
+                    "Alternative split not preferred, falling back to original RHS"
+                )
 
         except CannotSplit as e:
             # For chained assignments we want to use the previous successful split
diff --git a/src/black/mode.py b/src/black/mode.py
index ca90460904b..dc729d48190 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -270,6 +270,7 @@ class Preview(Enum):
     fix_magic_trailing_comma_trailer_split = auto()
     keep_dict_keys_with_operators = auto()
     blank_line_after_stub_method = auto()
+    avoid_parens_for_unbreakable_rhs_in_assignments = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index 87fbc4819d1..d313bc397c8 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -99,7 +99,8 @@
           "remove_redundant_unpacking_parentheses",
           "fix_magic_trailing_comma_trailer_split",
           "keep_dict_keys_with_operators",
-          "blank_line_after_stub_method"
+          "blank_line_after_stub_method",
+          "avoid_parens_for_unbreakable_rhs_in_assignments"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_avoid_parens_for_unbreakable_rhs_in_assignments]`
