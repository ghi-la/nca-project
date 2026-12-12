# psf__black-5533

- repo: `psf/black`, created: 2026-10-13, base_commit: `158aa3c0af7d`
- PR: https://github.com/psf/black/pull/5533
- issue: https://github.com/psf/black/issues/5536
- FAIL_TO_PASS: 2 tests, PASS_TO_PASS: 273 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Lambda becomes a tuple when its default has a standalone comment
**Describe the bug**

black can turn a lambda into a tuple. if a lambda default has a comment on its own line and the lambda sits inside parentheses that have a comment after the opening paren then black adds a comma after the lambda body

**To Reproduce**

For example, take this code:

```python
handler = (  # comment
    lambda x=(
        # comment
        1,
    ): x
)
```

And run it with these arguments:

```sh
$ black file.py
```

The resulting error is:

> cannot format file.py: INTERNAL ERROR: Black 26.10.1 on Python (CPython) 3.12.14 produced code that is not equivalent to the source

with `--fast` the file gets written like this

```python
handler = (  # comment
    lambda x=(
    # comment
    1,
    ): x,
)
```

so `handler` is now a tuple and calling it gives `TypeError: 'tuple' object is not callable`. running `black --check` on that file afterwards says it would be left unchanged so it doesn't get caught later either

**Expected behavior**

no comma after the lambda body so `handler` stays a function

**Environment**

- Black's version: 26.10.1 and main
- OS and Python version: Linux / Python 3.12.14

**Additional context**

the standalone comment splits the line inside the default's brackets and `delimiter_split` then adds a trailing comma at the end of the leftover part of the line which is outside those brackets. this shape started failing in 26.10.0 and the same code with `.__name__` after the closing paren gets the extra comma since 26.3.0 (before that black crashed on it, see #4640)

the same split with `--skip-magic-trailing-comma` also drops the needed comma in a one element subscript like `a[1,]` used as a lambda default

related to #4640 and #4296. I opened #5533 with a fix

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index cffe8927aea..f1501f733a2 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -21,6 +21,10 @@
   (#5559)
 - Fix crash when `# fmt: skip` on an opening bracket is followed by more code after the
   closing bracket, such as `x = [  # fmt: skip` ... `] + [3]` (#5538)
+- Fix a parenthesized lambda being turned into a tuple when a standalone comment sits in
+  one of its parameter defaults (#5533)
+- Fix `--skip-magic-trailing-comma` dropping the trailing comma from a split one-element
+  subscript (`a[x,]`) used as a lambda parameter default (#5533)
 
 ### Preview style
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 08abd6a18e2..4e311af5b31 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -1557,6 +1557,18 @@ def _can_add_trailing_comma(leaf: Leaf, features: Collection[Feature]) -> bool:
     return True
 
 
+def _has_unmatched_closing_bracket(line: Line) -> bool:
+    depth = 0
+    for leaf in line.leaves:
+        if leaf.type in OPENING_BRACKETS:
+            depth += 1
+        elif leaf.type in CLOSING_BRACKETS:
+            if depth == 0:
+                return True
+            depth -= 1
+    return False
+
+
 def _safe_add_trailing_comma(safe: bool, delimiter_priority: int, line: Line) -> Line:
     if (
         safe
@@ -1714,7 +1726,9 @@ def delimiter_split(
         mode=line.mode, depth=line.depth, inside_brackets=line.inside_brackets
     )
     lowest_depth = sys.maxsize
-    trailing_comma_safe = True
+    # If the opening bracket was split onto an earlier line, this line isn't a whole
+    # collection and a trailing comma at its end would land outside of it.
+    trailing_comma_safe = not _has_unmatched_closing_bracket(line)
 
     def append_to_line(leaf: Leaf) -> Iterator[Line]:
         """Append `leaf` to current line or to new line if appending impossible."""
diff --git a/src/black/lines.py b/src/black/lines.py
index 123b4894372..4a2a8270ea6 100644
--- a/src/black/lines.py
+++ b/src/black/lines.py
@@ -21,6 +21,7 @@
     is_generator,
     is_import,
     is_multiline_string,
+    is_one_element_subscript,
     is_one_sequence_between,
     is_one_tuple,
     is_tuple,
@@ -98,13 +99,14 @@ def append(
                 if self.has_magic_trailing_comma(leaf):
                     self.magic_trailing_comma = leaf
             elif self.has_magic_trailing_comma(leaf) and not (
-                # A one-element tuple's trailing comma is syntactically required,
-                # not magic, so it must never be removed. This is normally caught
-                # by has_magic_trailing_comma, but that check misses the tuple
-                # when its opening bracket was split onto an earlier line (for
-                # example by a standalone comment inside the tuple), so verify
-                # against the tree here before dropping the comma.
-                leaf.parent is not None and is_one_tuple(leaf.parent)
+                # The trailing comma of a one-element tuple or subscript is
+                # syntactically required, not magic, so it must never be removed.
+                # This is normally caught by has_magic_trailing_comma, but that
+                # check misses it when the opening bracket was split onto an
+                # earlier line (for example by a standalone comment inside the
+                # brackets), so verify against the tree here before dropping it.
+                leaf.parent is not None
+                and (is_one_tuple(leaf.parent) or is_one_element_subscript(leaf.parent))
             ):
                 self.remove_trailing_comma()
         if not self.append_comment(leaf):
diff --git a/src/black/nodes.py b/src/black/nodes.py
index f2ed8e002a2..237619edb21 100644
--- a/src/black/nodes.py
+++ b/src/black/nodes.py
@@ -641,6 +641,16 @@ def is_one_tuple(node: LN) -> bool:
     )
 
 
+def is_one_element_subscript(node: LN) -> bool:
+    """Return True if `node` is a subscript trailer with one element, like `[x,]`."""
+    return (
+        node.type == syms.trailer
+        and node.children[1].type == syms.subscriptlist
+        and len(node.children[1].children) == 2
+        and node.children[1].children[1].type == token.COMMA
+    )
+
+
 def is_tuple(node: LN) -> bool:
     """Return True if `node` holds a tuple."""
     if node.type != syms.atom:
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/comments_in_lambda_default.py b/tests/data/cases/comments_in_lambda_default.py
index 9aee769c8f3..35598879cff 100644
--- a/tests/data/cases/comments_in_lambda_default.py
+++ b/tests/data/cases/comments_in_lambda_default.py
@@ -10,13 +10,36 @@
     3,
 ): x)
 
+result = (  # comment
+    lambda x=(
+        # a standalone comment
+        1,
+    ): x
+)
+
+result = (  # comment
+    lambda x=[
+        # a standalone comment
+        1,
+    ]: x
+).__name__
+
+
+def f():
+    return (  # comment
+        lambda x=g(
+            # a standalone comment
+            1,
+        ): x
+    )
+
 # output
 
 help(
     lambda x=(
     # comment
     "bar",
-    ): False,
+    ): False
 )
 
 result = lambda x=(
@@ -25,3 +48,26 @@
     2,
     3,
 ): x
+
+result = (  # comment
+    lambda x=(
+    # a standalone comment
+    1,
+    ): x
+)
+
+result = (  # comment
+    lambda x=[
+    # a standalone comment
+    1,
+    ]: x
+).__name__
+
+
+def f():
+    return (  # comment
+        lambda x=g(
+        # a standalone comment
+        1,
+        ): x
+    )
diff --git a/tests/data/cases/skip_magic_trailing_comma.py b/tests/data/cases/skip_magic_trailing_comma.py
index ebfb0281b30..42c51217c4c 100644
--- a/tests/data/cases/skip_magic_trailing_comma.py
+++ b/tests/data/cases/skip_magic_trailing_comma.py
@@ -27,6 +27,17 @@
     1,
 ): x]
 
+# Same for a single-element subscript, but not for one with more elements.
+foo(lambda x=a[
+    # comment
+    1,
+]: x)
+[lambda x=a[
+    # comment
+    1,
+    2,
+]: x]
+
 # Trailing commas in multiple chained non-nested parens.
 zero(
     one,
@@ -94,6 +105,18 @@
     1,): x
 ]
 
+# Same for a single-element subscript, but not for one with more elements.
+foo(
+    lambda x=a[
+    # comment
+    1,]: x
+)
+[
+    lambda x=a[
+    # comment
+    1, 2]: x
+]
+
 # Trailing commas in multiple chained non-nested parens.
 zero(one).two(three).four(five)
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[comments_in_lambda_default]`
- `tests/test_format.py::test_simple_format[skip_magic_trailing_comma]`
