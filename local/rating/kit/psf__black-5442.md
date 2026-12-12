# psf__black-5442

- repo: `psf/black`, created: 2026-09-27, base_commit: `939fa93a1327`
- PR: https://github.com/psf/black/pull/5442
- issue: https://github.com/psf/black/issues/3113
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 260 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Black doesn't wrap functions with parameter comments
**Describe the bug**

If a line that exceeds the character limit has parameter comments, the function won't be moved to a new line inside parentheses.
Without parameter comments, Black will move the function inside parentheses.
Black should be consistent with these cases.

**To Reproduce**

For example, take this code:

```python
long_variable_name = long_function_name(
    arg1,
    # comment
    arg2,
)

long_variable_name = (
    long_function_name(
        arg1,
        arg2,
    )
)
```

And run it with these arguments:

```sh
$ black file.py --line-length 30
```

Nothing is changed.

**Expected behavior**

The first function should be placed within parentheses.

```python
long_variable_name = (
    long_function_name(
        arg1,
        # comment
        arg2,
    )
)
```

**Environment**

- Black's version: 22.3.0
- OS and Python version: Windows / Python3.10.4

Also tested on https://black.vercel.app/ on main[@f51e53](https://github.com/psf/black/commit/f51e53)

**Additional context**

[Code snippet on https://black.vercel.app/](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AFUAIVdAD2IimZxl1N_Wl9XM4HukrP-g39s-ct7gm44X4TEKzFl_PrcMuiee_QxALAkx24DaBXFFIE2-IfNKAuQ1DRCCI4lMXtHpFL_ZUzHhCUK9evZAimCnwsljqsr86vzvHc4OWdrqXf8iqetmzMf4IccOz9W979VNSz1vmYZsGWDm728nylV5GAAAAAA3iALWnDefzgAAaEB1QIAAOOiez6xxGf7AgAAAAAEWVo=)

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 7424b3b4b9a..d705103258e 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -34,6 +34,8 @@
   raw strings, which changed their value (#5482)
 - Avoid adding unnecessary parentheses around unbreakable right-hand side expressions in
   assignments (such as annotated assignments or subscript targets) (#5473)
+- Parenthesize expressions with parameter comments when they exceed the line length
+  under `--preview` (#5442)
 - Fix `wrap_long_dict_values_in_parens` dropping the parentheses around a right-hand
   side that contains a dictionary, leaving a line over the length limit (#5492)
 
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 545d0028b4d..8dec9291637 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -69,6 +69,36 @@ Currently, the following features are included in the preview style:
   annotated assignments or subscript targets) when the expression cannot fit within the
   line length even with parentheses.
   ([see below](labels/avoid-parens-for-unbreakable-rhs-in-assignments))
+- `parenthesize_expressions_with_comments`: Parenthesize expressions (such as function
+  calls) that exceed the line length when their parameters contain comments.
+  ([see below](labels/parenthesize-expressions-with-comments))
+
+(labels/parenthesize-expressions-with-comments)=
+
+### Parenthesizing expressions with parameter comments
+
+When an expression in an assignment (such as a function call) exceeds the line length
+and contains parameter comments, Black previously failed to wrap the expression in
+parentheses. With this feature enabled, Black wraps the expression so that the line fits
+within the line length limit:
+
+```python
+# Before (with -l 30)
+long_variable_name = long_function_name(
+    first_parameter,
+    # comment
+    second_parameter,
+)
+
+# After (with --preview -l 30)
+long_variable_name = (
+    long_function_name(
+        first_parameter,
+        # comment
+        second_parameter,
+    )
+)
+```
 
 (labels/avoid-parens-for-unbreakable-rhs-in-assignments)=
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index c18e95581c9..7a67063a421 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -2603,7 +2603,14 @@ def run_transformer(
         # `transform(line)` potentially destroys the line's underlying node
         # structure), then we can't proceed. Doing so would cause the below
         # call to `append_leaves()` to fail.
-        or any(leaf.parent is None for leaf in line.leaves)
+        or any(
+            leaf.parent is None
+            for leaf in line.leaves
+            if (
+                Preview.parenthesize_expressions_with_comments not in mode
+                or leaf.type != STANDALONE_COMMENT
+            )
+        )
     ):
         return result
 
@@ -2613,6 +2620,13 @@ def run_transformer(
     second_opinion = run_transformer(
         line_copy, transform, mode, features_fop, line_str=line_str
     )
-    if all(is_line_short_enough(ln, mode=mode) for ln in second_opinion):
+    if all(
+        is_line_short_enough(ln, mode=mode)
+        for ln in second_opinion
+        if (
+            Preview.parenthesize_expressions_with_comments not in mode
+            or not ln.is_comment
+        )
+    ):
         result = second_opinion
     return result
diff --git a/src/black/mode.py b/src/black/mode.py
index 4ef09d96bbe..82c08804685 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -272,6 +272,7 @@ class Preview(Enum):
     blank_line_after_stub_method = auto()
     keep_commented_expressions_together = auto()
     avoid_parens_for_unbreakable_rhs_in_assignments = auto()
+    parenthesize_expressions_with_comments = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index c1d5df17993..278c0d1d117 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -101,7 +101,8 @@
           "keep_dict_keys_with_operators",
           "blank_line_after_stub_method",
           "keep_commented_expressions_together",
-          "avoid_parens_for_unbreakable_rhs_in_assignments"
+          "avoid_parens_for_unbreakable_rhs_in_assignments",
+          "parenthesize_expressions_with_comments"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_parenthesize_expressions_with_comments.py b/tests/data/cases/preview_parenthesize_expressions_with_comments.py
new file mode 100644
index 00000000000..0bb97a57b79
--- /dev/null
+++ b/tests/data/cases/preview_parenthesize_expressions_with_comments.py
@@ -0,0 +1,75 @@
+# flags: --preview
+# Issue 3113: Expressions with parameter comments should be parenthesized when exceeding line length
+
+long_variable_name_for_testing_purposes_only = some_long_function_name_for_testing_purposes(
+    first_argument,
+    # comment between parameters
+    second_argument,
+)
+
+# Multiple parameter comments
+another_long_variable_name_for_testing_purposes = another_long_function_name_for_testing_calls(
+    # comment before first parameter
+    first_argument,
+    # comment between parameters
+    second_argument,
+    # comment after last parameter
+    third_argument,
+)
+
+# Fits on line without parenthesizing: should not wrap
+short_variable = short_function_name(
+    first_arg,
+    # comment
+    second_arg,
+)
+
+class MyClass:
+    def my_method(self):
+        long_variable_name_for_testing_method = some_long_function_name_for_testing_calls(
+            first_argument,
+            # comment
+            second_argument,
+        )
+
+# output
+
+# Issue 3113: Expressions with parameter comments should be parenthesized when exceeding line length
+
+long_variable_name_for_testing_purposes_only = (
+    some_long_function_name_for_testing_purposes(
+        first_argument,
+        # comment between parameters
+        second_argument,
+    )
+)
+
+# Multiple parameter comments
+another_long_variable_name_for_testing_purposes = (
+    another_long_function_name_for_testing_calls(
+        # comment before first parameter
+        first_argument,
+        # comment between parameters
+        second_argument,
+        # comment after last parameter
+        third_argument,
+    )
+)
+
+# Fits on line without parenthesizing: should not wrap
+short_variable = short_function_name(
+    first_arg,
+    # comment
+    second_arg,
+)
+
+
+class MyClass:
+    def my_method(self):
+        long_variable_name_for_testing_method = (
+            some_long_function_name_for_testing_calls(
+                first_argument,
+                # comment
+                second_argument,
+            )
+        )
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_parenthesize_expressions_with_comments]`
