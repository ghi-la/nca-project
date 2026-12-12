# psf__black-5455

- repo: `psf/black`, created: 2026-09-29, base_commit: `e74a32413083`
- PR: https://github.com/psf/black/pull/5455
- issue: https://github.com/psf/black/issues/3713
- issue: https://github.com/psf/black/issues/4026
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 257 tests, collection_error: **no**

## 1. Issue (what the agent sees)

A comment before a multiplication line inside a func call makes the line unnecessarily explode
<!--
Please make sure that the bug is not already fixed either in newer versions or the
current development version. To confirm this, you have three options:

1. Update Black's version if a newer release exists: `pip install -U black`
2. Use the online formatter at <https://black.vercel.app/?version=main>, which will use
   the latest main branch.
3. Or run _Black_ on your machine:
   - create a new virtualenv (make sure it's the same Python version);
   - clone this repository;
   - run `pip install -e .[d]`;
   - run `pip install -r test_requirements.txt`
   - make sure it's sane by running `python -m pytest`; and
   - run `black` like you did last time.
-->

The following code:

```python
my_func(
    arg1=1,
    arg2=[
        func_call(
            # Comment.
            [MyClass(arg1, arg2)] * 10000
        ),
    ],
)
```

is formatted to:


```python
my_func(
    arg1=1,
    arg2=[
        func_call(
            # Comment.
            [MyClass(arg1, arg2)]
            * 10000
        ),
    ],
)
```

Expected: The line `[MyClass(arg1, arg2)] * 10000` should stay as as. Looks like this is caused by the `# Comment.` line above.

See [playground](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AGFAJldAD2IimZxl1N_WmBpTZzyXdYgGAumRPKEXPYfn_4N-HJ7D9C4s2kaZG9hnVBouN7Huj-bzf1jAoN6qnOh6itAXwY7o81gQldLJ22PbtK_fuvm8IsUsAc-Jr6mvZx4pMXftDbGiD2hsrr5KbrQ5LIxrBDEc24klnyxl34fLpH5H0j69JpScUONClVwQsC7MJ8uheLRVxEhaPAkAgAAAAArzywX4S2zQQABtQGGAwAAFShGfrHEZ_sCAAAAAARZWg==).
Single line with binary operator in commented list causes additional line breaks
<!--
Please make sure that the bug is not already fixed either in newer versions or the
current development version. To confirm this, you have three options:

1. Update Black's version if a newer release exists: `pip install -U black`
2. Use the online formatter at <https://black.vercel.app/?version=main>, which will use
   the latest main branch.
3. Or run _Black_ on your machine:
   - create a new virtualenv (make sure it's the same Python version);
   - clone this repository;
   - run `pip install -e .[d]`;
   - run `pip install -r test_requirements.txt`
   - make sure it's sane by running `python -m pytest`; and
   - run `black` like you did last time.
-->

**Describe the bug**

Inside a list, a comment followed by a single line with division operator causes additional lines breaks before each division operator.

**To Reproduce**

<!--
Minimal steps to reproduce the behavior with source code and Black's configuration.
-->

For example, take this code:

```python
import pathlib

foobar = [
    # comment
    pathlib.Path("foo") / "bar" / "baz",
]

fizzbuzz = [
    # comment
    23 / 7
]
```

And run black on it with the default config.

The resulting formatted code is:

```python
import pathlib

foobar = [
    # comment
    pathlib.Path("foo")
    / "bar"
    / "baz",
]

fizzbuzz = [
    # comment
    23
    / 7
]
```

**Expected behavior**

The formatting doesn't change (apart from maybe the trailing comma).

**Environment**

<!-- Please complete the following information: -->

- Black's version: 23.10.1 (compiled: yes)
- OS and Python version: Fedora Linux 38 / Python 3.11.6

**Additional context**

Formatting does not occur if the expression is enclosed in parentheses, e.g.

```python
(pathlib.Path("foo") / "bar" / "baz")
```

It also doesn't happen any more once additional lines are introduced to the lists.

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index bafc46435d1..28846ef45c0 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -21,6 +21,8 @@
 
 <!-- Changes that affect Black's preview style -->
 
+- Do not split short expressions on delimiters (such as binary operators, comparisons,
+  or comprehensions) inside brackets when preceded by a standalone comment (#5455)
 - Fix the unstable `string_processing` feature removing backslash-newline sequences from
   raw strings, which changed their value (#5482)
 - Avoid adding unnecessary parentheses around unbreakable right-hand side expressions in
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index d3a88538868..545d0028b4d 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -60,6 +60,10 @@ Currently, the following features are included in the preview style:
 - `keep_dict_keys_with_operators`: Keep dictionary keys containing operators together on
   one line when the value can be wrapped onto a new line.
   ([see below](labels/keep-dict-keys-with-operators))
+- `keep_commented_expressions_together`: Do not split expressions on delimiters (such as
+  binary operators, comparisons, or comprehensions) inside brackets when preceded by a
+  standalone comment if the expression fits within the line length limit.
+  ([see below](labels/keep-commented-expressions-together))
 - `avoid_parens_for_unbreakable_rhs_in_assignments`: Avoid adding unnecessary
   parentheses around unbreakable right-hand side expressions in assignments (such as
   annotated assignments or subscript targets) when the expression cannot fit within the
@@ -148,6 +152,31 @@ self.message_user(
 )
 ```
 
+(labels/keep-commented-expressions-together)=
+
+### Keep commented expressions together
+
+Black previously split expressions containing delimiters (such as binary operators,
+comparisons, or comprehensions) across multiple lines when placed after a standalone
+comment inside brackets (such as lists or function calls), even if the expression was
+well within the line length limit:
+
+```python
+# Before
+foobar = [
+    # comment
+    pathlib.Path("foo")
+    / "bar"
+    / "baz",
+]
+
+# After (with --preview)
+foobar = [
+    # comment
+    pathlib.Path("foo") / "bar" / "baz",
+]
+```
+
 (labels/remove-redundant-unpacking-parentheses)=
 
 ### Redundant unpacking parentheses
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 30b73654d8b..d70876fbb04 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -1611,6 +1611,22 @@ def delimiter_split(
         raise CannotSplit("Splitting a single attribute from its owner looks wrong")
 
     rhs: RHSResult | None = None
+    if (
+        Preview.keep_commented_expressions_together in mode
+        and line.contains_standalone_comments()
+        and delimiter_priority != COMMA_PRIORITY
+    ):
+        first_comment_idx = next(
+            i for i, leaf in enumerate(line.leaves) if leaf.type == STANDALONE_COMMENT
+        )
+        first_delimiter_idx = next(
+            i
+            for i, leaf in enumerate(line.leaves)
+            if bt.delimiters.get(id(leaf)) == delimiter_priority
+        )
+        if first_comment_idx < first_delimiter_idx:
+            raise CannotSplit("Standalone comments should be split first")
+
     if (
         Preview.hug_comparator in mode
         and delimiter_priority == COMPARATOR_PRIORITY
diff --git a/src/black/lines.py b/src/black/lines.py
index 3eb29cbc09a..c2593795f86 100644
--- a/src/black/lines.py
+++ b/src/black/lines.py
@@ -100,8 +100,7 @@ def append(
                 # when its opening bracket was split onto an earlier line (for
                 # example by a standalone comment inside the tuple), so verify
                 # against the tree here before dropping the comma.
-                leaf.parent is not None
-                and is_one_tuple(leaf.parent)
+                leaf.parent is not None and is_one_tuple(leaf.parent)
             ):
                 self.remove_trailing_comma()
         if not self.append_comment(leaf):
@@ -1708,9 +1707,7 @@ def can_omit_invisible_parens(
         or (
             # don't use indexing for omitting optional parentheses;
             # it looks weird
-            last.type == token.RSQB
-            and last.parent
-            and last.parent.type != syms.trailer
+            last.type == token.RSQB and last.parent and last.parent.type != syms.trailer
         )
     ):
         if penultimate.type in OPENING_BRACKETS:
diff --git a/src/black/mode.py b/src/black/mode.py
index dc729d48190..4ef09d96bbe 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -270,6 +270,7 @@ class Preview(Enum):
     fix_magic_trailing_comma_trailer_split = auto()
     keep_dict_keys_with_operators = auto()
     blank_line_after_stub_method = auto()
+    keep_commented_expressions_together = auto()
     avoid_parens_for_unbreakable_rhs_in_assignments = auto()
 
 
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index d313bc397c8..00e89bac5d0 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -100,6 +100,7 @@
           "fix_magic_trailing_comma_trailer_split",
           "keep_dict_keys_with_operators",
           "blank_line_after_stub_method",
+          "keep_commented_expressions_together",
           "avoid_parens_for_unbreakable_rhs_in_assignments"
         ]
       },
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_keep_commented_expressions_together.py b/tests/data/cases/preview_keep_commented_expressions_together.py
new file mode 100644
index 00000000000..520c833ebea
--- /dev/null
+++ b/tests/data/cases/preview_keep_commented_expressions_together.py
@@ -0,0 +1,135 @@
+# flags: --preview --line-length=88
+
+# Regression test for https://github.com/psf/black/issues/4026
+# and https://github.com/psf/black/issues/3713
+# When a bracketed collection or call contains a standalone comment before
+# an expression with delimiters (binary operators, comparisons, comprehensions),
+# the expression should not be unnecessarily broken across lines if it fits
+# within the line length limit.
+
+fizzbuzz = [
+    # comment
+    23 / 7
+]
+
+foobar = [
+    # comment
+    pathlib.Path("foo") / "bar" / "baz",
+]
+
+func(
+    # comment
+    a * b
+)
+
+bitwise = [
+    # comment
+    flags | MASK_ONE & ~MASK_TWO,
+]
+
+comprehension = [
+    # comment
+    a for a in []
+]
+
+comparison = [
+    # comment
+    True == False
+]
+
+logical = [
+    # comment
+    a and b
+]
+
+ternary = [
+    # comment
+    a if b else c
+]
+
+multi = [
+    # comment
+    23 / 7,
+    pathlib.Path("a") / "b",
+]
+
+multi_split = [
+    # comment
+    1, 2, 3
+]
+
+long_expr = [
+    # comment
+    pathlib.Path("foo_very_long_path_name_that_exceeds_the_line_length_limit_and_needs_to_be_split") / "bar" / "baz",
+]
+
+# output
+
+# Regression test for https://github.com/psf/black/issues/4026
+# and https://github.com/psf/black/issues/3713
+# When a bracketed collection or call contains a standalone comment before
+# an expression with delimiters (binary operators, comparisons, comprehensions),
+# the expression should not be unnecessarily broken across lines if it fits
+# within the line length limit.
+
+fizzbuzz = [
+    # comment
+    23 / 7
+]
+
+foobar = [
+    # comment
+    pathlib.Path("foo") / "bar" / "baz",
+]
+
+func(
+    # comment
+    a * b
+)
+
+bitwise = [
+    # comment
+    flags | MASK_ONE & ~MASK_TWO,
+]
+
+comprehension = [
+    # comment
+    a for a in []
+]
+
+comparison = [
+    # comment
+    True == False
+]
+
+logical = [
+    # comment
+    a and b
+]
+
+ternary = [
+    # comment
+    a if b else c
+]
+
+multi = [
+    # comment
+    23 / 7,
+    pathlib.Path("a") / "b",
+]
+
+multi_split = [
+    # comment
+    1,
+    2,
+    3,
+]
+
+long_expr = [
+    # comment
+    pathlib.Path(
+        "foo_very_long_path_name_that_exceeds_the_line_length_limit_and_needs_to_be_split"
+    )
+    / "bar"
+    / "baz",
+]
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_keep_commented_expressions_together]`
