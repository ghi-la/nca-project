# psf__black-5427

- repo: `psf/black`, created: 2026-09-22, base_commit: `5f4516d267e7`
- PR: https://github.com/psf/black/pull/5427
- issue: https://github.com/psf/black/issues/3926
- issue: https://github.com/psf/black/issues/5404
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 245 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Long string in return annotation does not get split if there's parameters
**Describe the bug**
This was first reported in #2699, and thought resolved in #2990, except that only solved the specific case of the function having no parameters. 
<!-- A clear and concise description of what the bug is. -->

**To Reproduce**
Run the test `return_annotation_brackets_string`:

https://github.com/psf/black/blob/3a2d76c7bcf39e852f3b379b76537d7847ed4225/tests/data/preview/return_annotation_brackets_string.py#L1-L23

The second function should be formatted exactly the same as the first one.
Fix long string return annotations when parameters split
Closes #3926.

## Problem

With unstable string processing enabled, a long string return annotation is initially
wrapped in optional parentheses so `StringSplitter` can split it. When the function's
parameters also require a left-hand split, the optional parentheses are removed before
the return annotation reaches `StringSplitter`. The annotation is then left on an
overlong line.

## Changes

- Preserve optional parentheses for plain string return annotations when the parameter
  list is split, allowing the existing string-processing pipeline to split the
  annotation.
- Reuse `StringSplitter`'s breakpoint rules so literals without a legal split remain
  unchanged.
- Keep static-analysis pragma comments attached to their original logical line instead
  of sending them through the string-splitting path.
- Track matching brackets on the tail produced by bracket splitting so the preserved
  pair remains visible to subsequent transformers.
- Keep triple-quoted return annotations unchanged because `StringSplitter` cannot split
  them, with regression coverage for that boundary.

The change is limited to the unstable string-processing path and retains the existing
public API.

## Validation

- `tests/test_format.py`: 236 passed
- `tests/test_trans.py`: 1 passed
- focused `preview_return_annotation_brackets_string` fixture: 1 passed
- `pre-commit run --files src/black/linegen.py src/black/trans.py tests/data/cases/preview_return_annotation_brackets_string.py CHANGES.md`: all hooks passed
- Reproduced the original overlong output on the base commit; the fixed output splits
  the annotation and is stable on a second formatting pass.
- Covered regular, unsplittable, triple-quoted, `# noqa`, and `# type: ignore` return annotations.

## Checklist

- [x] The style change is under the `--unstable`/preview style policy.
- [x] Added a `CHANGES.md` entry.
- [x] Added regression coverage.
- [x] No documentation update is needed for this bug fix.

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index ccb989dd831..6dbeb46e067 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -82,6 +82,8 @@
 
 <!-- Changes that affect Black's preview style -->
 
+- Split long stringified return annotations even when the function has parameters
+  (#5427)
 - Fix crash in stub files when `# fmt: skip` is placed on a function in a group of
   same-name decorated functions, such as `@overload`s or a property setter (#5430)
 - Remove redundant parentheses around individual variables in unpacking targets (for
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 50cbe65b3a5..203863661e8 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -907,9 +907,14 @@ def should_split_funcdef_with_rhs(line: Line, mode: Mode) -> bool:
             track_bracket=id(leaf) in leaves_to_track,
         )
 
-    # we could also return true if the line is too long, and the return type is longer
-    # than the param list. Or if `should_split_rhs` returns True.
-    return result.magic_trailing_comma is not None
+    first_visible_return_leaf = next(
+        (leaf for leaf in return_type_leaves if leaf.value), None
+    )
+    return result.magic_trailing_comma is not None or (
+        first_visible_return_leaf is not None
+        and first_visible_return_leaf.type == token.STRING
+        and not is_line_short_enough(result, mode=mode)
+    )
 
 
 class _BracketSplitComponent(Enum):
diff --git a/src/black/trans.py b/src/black/trans.py
index 1e5fd51a1ca..66b89d216a0 100644
--- a/src/black/trans.py
+++ b/src/black/trans.py
@@ -1972,6 +1972,8 @@ class StringParenWrapper(BaseStringSplitter, CustomSplitMapMixin):
 
         * The line is a return/yield statement, which returns/yields a string.
           OR
+        * The line is a function definition with a stringified return annotation.
+          OR
         * The line is part of a ternary expression (e.g. `x = y if cond else
           z`) such that the line starts with `else <string>`, where <string> is
           some string.
@@ -2030,6 +2032,7 @@ def do_splitter_match(self, line: Line) -> TMatchResult:
 
         string_idx = (
             self._return_match(LL)
+            or self._return_annotation_match(LL)
             or self._else_match(LL)
             or self._assert_match(LL)
             or self._assign_match(LL)
@@ -2088,6 +2091,33 @@ def _return_match(LL: list[Leaf]) -> int | None:
 
         return None
 
+    @staticmethod
+    def _return_annotation_match(LL: list[Leaf]) -> int | None:
+        """Return the string index for a stringified return annotation."""
+        is_valid_index = is_valid_index_factory(LL)
+
+        for i, leaf in enumerate(LL):
+            if leaf.type != token.RARROW:
+                continue
+
+            string_idx = (
+                i + 2 if is_valid_index(i + 1) and is_empty_lpar(LL[i + 1]) else i + 1
+            )
+            if not is_valid_index(string_idx) or LL[string_idx].type != token.STRING:
+                return None
+
+            idx = StringParser().parse(LL, string_idx)
+            if (
+                is_valid_index(idx)
+                and LL[idx].type == token.COLON
+                and idx == len(LL) - 1
+            ):
+                return string_idx
+
+            return None
+
+        return None
+
     @staticmethod
     def _else_match(LL: list[Leaf]) -> int | None:
         """
@@ -2279,6 +2309,13 @@ def do_transform(
         ends_with_comma = False
         if LL[comma_idx].type == token.COMMA:
             ends_with_comma = True
+        return_annotation_arrow_idx = (
+            string_idx - 2 if is_empty_lpar(LL[string_idx - 1]) else string_idx - 1
+        )
+        ends_with_return_annotation = (
+            LL[return_annotation_arrow_idx].type == token.RARROW
+            and LL[-1].type == token.COLON
+        )
 
         leaves_to_steal_comments_from = [LL[string_idx]]
         if ends_with_comma:
@@ -2335,6 +2372,8 @@ def do_transform(
             right_leaves = LL[string_idx + 1 :]
             if ends_with_comma:
                 right_leaves.pop()
+            if ends_with_return_annotation:
+                right_leaves.pop()
 
             if old_parens_exist:
                 assert right_leaves and right_leaves[-1].type == token.RPAR, (
@@ -2382,6 +2421,8 @@ def do_transform(
             comma_leaf = Leaf(token.COMMA, ",")
             replace_child(LL[comma_idx], comma_leaf)
             last_line.append(comma_leaf)
+        if ends_with_return_annotation:
+            append_leaves(last_line, line, [LL[-1]])
 
         if old_rpar_leaf is not None:
             for comment_leaf in line.comments_after(old_rpar_leaf):
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_return_annotation_brackets_string]`
