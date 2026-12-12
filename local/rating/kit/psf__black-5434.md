# psf__black-5434

- repo: `psf/black`, created: 2026-09-24, base_commit: `8d5a2d9f4937`
- PR: https://github.com/psf/black/pull/5434
- issue: https://github.com/psf/black/issues/3855
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 248 tests, collection_error: **no**

## 1. Issue (what the agent sees)

string_processing: Error when re-flowing implicitly concatenated r-strings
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

Trying to format the following input ([playground](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4ABzAE9dAD2IimZxl1N_WlbxpEdAHHbQQCA9z0MPJOXv5O1g1hm2lu7BSR0wvSGjWfn_HWJRU8n9ho5YATiAq6l7AZf1O9lD9ZR2CC2eJ0uoT5MmCgAAANCQ26cKfyqAAAFrdGKy5_EftvN9AQAAAAAEWVo=)) with `black -l 1 --preview` leads to an error:

```python
dict(a=r' ' r'')
```

```
$ black -l 1 --preview foo.py 
error: cannot format foo.py: Cannot parse: 5:4:     r""

Oh no! 💥 💔 💥
1 file failed to reformat.
```

Some additional variants that lead to the same error:

```python
dict(a=r' ' '')
dict(a=r' ' " ")
```

The error does not appear if `--preview` is not used. The file is formatted correctly in that case.

**Environment**

<!-- Please complete the following information: -->

- Black's version: 23.7.0 (compiled: yes)
- OS and Python version: Python 3.8.18 on macOS 12.6.8 (Apple Silicon)

Also fails in the playground using the current `main` version (see above).

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 67b3ee859c7..7b94a0646a8 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -119,6 +119,9 @@
   and Black failed its own equivalence check (#5271)
 - Fix a crash when `# type: ignore` is lost during formatting of a long parenthesized
   string (#5329)
+- Fix `string_processing` producing invalid code by wrapping only the first part of an
+  implicitly concatenated string it cannot merge (such as `r"..." r"..."`) in
+  parentheses. The whole concatenation is now wrapped instead (#5434)
 
 ### Configuration
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 92ec856f218..2125845384f 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -837,6 +837,11 @@ def transform_line(
                     string_paren_wrap,
                     right_hand_split_with_omits,
                 ]
+                if _is_implicit_concatenation_value(line):
+                    # Wrap the whole concatenation in parens instead of
+                    # splitting it apart first (#3855).
+                    transformers.remove(string_paren_wrap)
+                    transformers.insert(3, string_paren_wrap)
             else:
                 transformers = [
                     string_merge,
@@ -883,6 +888,23 @@ def transform_line(
             yield line
 
 
+def _is_implicit_concatenation_value(line: Line) -> bool:
+    """Is `line` something like `a=STRING STRING`, where the only delimiters are
+    between the implicitly concatenated strings?"""
+    if line.leaves[0].type == token.STRING:
+        return False
+
+    exclude = set()
+    if line.leaves[-1].type == token.COMMA:
+        exclude.add(id(line.leaves[-1]))
+    try:
+        max_priority = line.bracket_tracker.max_delimiter_priority(exclude=exclude)
+    except ValueError:
+        return False
+
+    return max_priority == STRING_PRIORITY
+
+
 def should_split_funcdef_with_rhs(line: Line, mode: Mode) -> bool:
     """If a funcdef has a magic trailing comma in the return type, then we should first
     split the line with rhs to respect the comma.
diff --git a/src/black/trans.py b/src/black/trans.py
index 66b89d216a0..ced00ee0a28 100644
--- a/src/black/trans.py
+++ b/src/black/trans.py
@@ -12,7 +12,7 @@
 from mypy_extensions import trait
 
 from black.comments import contains_pragma_comment
-from black.lines import Line, append_leaves
+from black.lines import Line, append_leaves, line_to_string
 from black.mode import Feature, Mode
 from black.nodes import (
     CLOSING_BRACKETS,
@@ -2046,6 +2046,34 @@ def do_splitter_match(self, line: Line) -> TMatchResult:
             string_idx = self._prefer_paren_wrap_match(LL)
 
         if string_idx is not None:
+            # If the string is implicitly concatenated with a string on another
+            # line (e.g. raw strings, which StringMerger leaves alone), wrapping
+            # it in parens on its own would produce invalid code.
+            next_sibling = LL[string_idx].next_sibling
+            if next_sibling is not None and next_sibling.type == token.STRING:
+                if not any(leaf is next_sibling for leaf in LL):
+                    return TErr(
+                        "Cannot wrap a string that is implicitly concatenated with a"
+                        " string on another line."
+                    )
+
+                # Wrapping would move the first string's comments to the LPAR.
+                if line.comments:
+                    return TErr(
+                        "Cannot wrap an implicit concatenation that has comments."
+                    )
+
+                # If the first string fits on the line, splitting at the
+                # concatenation is enough.
+                tail = "".join(str(leaf) for leaf in LL[string_idx + 1 :])
+                if str_width(line_to_string(line)) - str_width(tail) <= (
+                    self.line_length
+                ):
+                    return TErr(
+                        "The first string of the implicit concatenation fits on"
+                        " the line."
+                    )
+
             string_value = line.leaves[string_idx].value
             # If the string has neither spaces nor East Asian stops...
             if not any(
@@ -2208,9 +2236,15 @@ def _assign_match(LL: list[Leaf]) -> int | None:
                     if is_valid_index(idx) and LL[idx].type == token.STRING:
                         string_idx = idx
 
+                        # Skip any strings implicitly concatenated with it.
+                        while (
+                            is_valid_index(idx + 1) and LL[idx + 1].type == token.STRING
+                        ):
+                            idx += 1
+
                         # Skip the string trailer, if one exists.
                         string_parser = StringParser()
-                        idx = string_parser.parse(LL, string_idx)
+                        idx = string_parser.parse(LL, idx)
 
                         # The next leaf MAY be a comma iff this line is a part
                         # of a function argument...
@@ -2252,9 +2286,15 @@ def _dict_or_lambda_match(LL: list[Leaf]) -> int | None:
                     if is_valid_index(idx) and LL[idx].type == token.STRING:
                         string_idx = idx
 
+                        # Skip any strings implicitly concatenated with it.
+                        while (
+                            is_valid_index(idx + 1) and LL[idx + 1].type == token.STRING
+                        ):
+                            idx += 1
+
                         # Skip the string trailer, if one exists.
                         string_parser = StringParser()
-                        idx = string_parser.parse(LL, string_idx)
+                        idx = string_parser.parse(LL, idx)
 
                         # That string MAY be followed by a comma...
                         if is_valid_index(idx) and LL[idx].type == token.COMMA:
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_long_strings__regression.py b/tests/data/cases/preview_long_strings__regression.py
index 58fe32090e8..9636686ffed 100644
--- a/tests/data/cases/preview_long_strings__regression.py
+++ b/tests/data/cases/preview_long_strings__regression.py
@@ -570,6 +570,14 @@ async def foo(self):
     "which is against the line length rule."
 )  # type: ignore
 
+# Regression test for https://github.com/psf/black/issues/3855.
+# Wrap the whole implicit concatenation in parens, not only its first string.
+some_function_name(argument=r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor" r" incididunt ut labore")
+some_function_name(lambda: r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor" r" incididunt ut labore")
+value = some_value if condition else r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor" r" incididunt"
+# If the first string already fits, split at the concatenation without parens.
+some_function_name(argument=r"Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod " r"tempor incididunt")
+
 
 # output
 
@@ -1267,4 +1275,32 @@ async def foo(self):
     "A very very very very very very very very very very very very long string "
     "annotated with a type ignore pragma gets merged into a single very long line "
     "which is against the line length rule."
-)  # type: ignore
\ No newline at end of file
+)  # type: ignore
+
+# Regression test for https://github.com/psf/black/issues/3855.
+# Wrap the whole implicit concatenation in parens, not only its first string.
+some_function_name(
+    argument=(
+        r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor"
+        r" incididunt ut labore"
+    )
+)
+some_function_name(
+    lambda: (
+        r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor"
+        r" incididunt ut labore"
+    )
+)
+value = (
+    some_value
+    if condition
+    else (
+        r"Lorem ipsum dolor sit amet, consectetur adipiscing elit sed do eiusmod tempor"
+        r" incididunt"
+    )
+)
+# If the first string already fits, split at the concatenation without parens.
+some_function_name(
+    argument=r"Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod "
+    r"tempor incididunt"
+)
\ No newline at end of file
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_long_strings__regression]`
