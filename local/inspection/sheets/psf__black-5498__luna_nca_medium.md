# psf__black-5498 (luna_nca_medium)

- https://github.com/psf/black/issues/3681
- https://github.com/psf/black/pull/5498 (gold)
- image: `swebench/sweb.eval.x86_64.psf_1776_black-5498:latest`

## 1. Issue

Addition of type ignore causes undesirable splitting on another line
This is the original version of the code:

[Playground](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AFlAI1dAD2IimZxl1N_WlbvK5V-4TOOTEdOqAzokKcIiCYE4SkA8_BWwcuAEjZSCkicnQDow8pXx7hp-LE-DxjWNNechA1T_CODnwNkpQimr37VUPG6qmhTn-3CvimV1uyH3mVBjMo-f6FgiL3D1IoqQBNizFKgjNcMr0ZH5A_d6K7QZ5AuqsB7cVXzIS3rupF_AwAAAACwUmG9N3_IcAABqQHmAgAAwXe2MLHEZ_sCAAAAAARZWg==)
```
def one():
    def two():
        def three():
            _zzzzzzz_zzzz_zzzz_zzzz(
                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(
                    "zzzzzzz_zzzz_zzz"
                )[0]
            )
```
Black is quite content with this.

However, if you add a `# type: ignore` on line 5:

[Playground](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AF1AJpdAD2IimZxl1N_WlbvK5V-4TOOTEdOqAzokKcIiCYE4SkA8_BWwcuAEjZSCkicnQDo9Dh3IGeGxoicckyOJzGKmdFYtXPQnfK6biGjP71vfCrzpduGMpSfk_6Pllfg6_Y9nU6ZN-MYPAxncmnJY-BqGEWvvL80hXLMWR9hj3jTnv_gIVmJlU7XGNtZdMG5WK6mDctoN1ofKObg-KAAAADBjLlfLX5xZwABtgH2AgAAEJAvkrHEZ_sCAAAAAARZWg==)
```
def one():
    def two():
        def three():
            _zzzzzzz_zzzz_zzzz_zzzz(
                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
                    "zzzzzzz_zzzz_zzz"
                )[0]
            )
```
Black suddenly wants to split line 7:
```
def one():
    def two():
        def three():
            _zzzzzzz_zzzz_zzzz_zzzz(
                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
                    "zzzzzzz_zzzz_zzz"
                )[
                    0
                ]
            )
```

## 2. Patch of the agent

```diff
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 6437517..d90cf4c 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -1067,7 +1067,7 @@ def right_hand_split_with_omits(
         # for simple cases.  All others require running more transforms via
         # `transform_line()`.  This check doesn't know if those would succeed.
         if is_line_short_enough(lines[0], mode=mode) or (
-            omit and _over_length_only_due_to_subscript_comment(lines[0], mode)
+            omit and _over_length_only_due_to_bracket_comment(lines[0], mode)
         ):
             if (
                 Preview.fix_magic_trailing_comma_trailer_split in mode
@@ -2517,16 +2517,17 @@ def generate_trailers_to_omit(line: Line, line_length: int) -> Iterator[set[Leaf
                 closing_bracket = leaf
 
 
-def _over_length_only_due_to_subscript_comment(line: Line, mode: Mode) -> bool:
+def _over_length_only_due_to_bracket_comment(line: Line, mode: Mode) -> bool:
     """Return True if `line` only exceeds `mode.line_length` because of an inline
-    comment attached to a subscript opening bracket (`[`).
-
-    This is the shape produced by the original of the issue #4733 reproducer:
-    a comment inside the annotation's subscript brackets renders at the end of
-    the head line after Black splits the statement, pushing it past the limit.
-    Taking the FORCE_OPTIONAL_PARENTHESES "second opinion" in that case wraps
-    the annotation in extra parens and migrates the comment outside the
-    subscript, which then oscillates on the next formatter pass.
+    comment attached to a subscript opening bracket, or because of a `type: ignore`
+    attached to a call's opening bracket.
+
+    A comment inside a bracketed expression can render at the end of the head
+    line after Black splits the statement, pushing it past the limit. Taking the
+    FORCE_OPTIONAL_PARENTHESES "second opinion" in that case can migrate the
+    comment outside its bracketed expression, which then oscillates on the next
+    formatter pass. A call's `type: ignore` should also not force a subsequent
+    subscript trailer to split apart.
     """
     if not line.leaves:
         return False
@@ -2543,7 +2544,15 @@ def _over_length_only_due_to_subscript_comment(line: Line, mode: Mode) -> bool:
         if not comments:
             continue
         leaf = next((lf for lf in line.leaves if id(lf) == leaf_id), None)
-        if leaf is None or leaf.type != token.LSQB:
+        if leaf is None or (
+            leaf.type != token.LSQB
+            and not (
+                leaf.type == token.LPAR
+                and any(
+                    is_type_ignore_comment(comment, mode=mode) for comment in comments
+                )
+            )
+        ):
             return False
     return True
 
@@ -2584,11 +2593,10 @@ def run_transformer(
         or result[0].contains_unsplittable_type_ignore()
         or is_line_short_enough(result[0], mode=mode)
         # result[0] only exceeds the length because of a comment attached to a
-        # subscript opening bracket.  Taking the FORCE_OPTIONAL_PARENTHESES
-        # "second opinion" wraps the annotation in extra invisible parens and
-        # migrates the comment outside the subscript, which then oscillates with
-        # a deeper-bracket split on the next formatter pass (issue #4733).
-        or _over_length_only_due_to_subscript_comment(result[0], mode)
+        # subscript opening bracket or a type ignore on a call's opening bracket.
+        # Taking the FORCE_OPTIONAL_PARENTHESES "second opinion" can migrate the
+        # comment outside its expression, which then oscillates on the next pass.
+        or _over_length_only_due_to_bracket_comment(result[0], mode)
         # If any leaves have no parents (which _can_ occur since
         # `transform(line)` potentially destroys the line's underlying node
         # structure), then we can't proceed. Doing so would cause the below
```

## 3. Full test suite (L1)

No test broken, out of 561 that pass with the gold patch.

## 4. Gold patch

````diff
diff --git a/CHANGES.md b/CHANGES.md
index 33387a072f6..ca5ae33b241 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -43,6 +43,8 @@
 - Fix the unstable `string_processing` feature adding a space after `*` or `**` in a PEP
   695 type parameter (`* Ts = ...`) when it splits a string in the parameter's default
   (#5504)
+- Avoid unnecessary line splits of trailers (such as indexing/subscripts) when an
+  earlier bracket split exceeds the line length only due to a trailing comment (#5498)
 
 ### Configuration
 
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 8dec9291637..2435209702c 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -72,6 +72,39 @@ Currently, the following features are included in the preview style:
 - `parenthesize_expressions_with_comments`: Parenthesize expressions (such as function
   calls) that exceed the line length when their parameters contain comments.
   ([see below](labels/parenthesize-expressions-with-comments))
+- `keep_trailers_on_bracket_comment_overflow`: Avoid splitting trailers (such as
+  indexing or subscripts) onto multiple lines when an earlier bracket split exceeds the
+  line length limit only due to a trailing comment.
+  ([see below](labels/keep-trailers-on-bracket-comment-overflow))
+
+(labels/keep-trailers-on-bracket-comment-overflow)=
+
+### Keep trailers when earlier bracket split exceeds length due to comments
+
+When an expression containing trailers (such as indexing or subscripts like `[0]`) is
+split at an opening bracket, but the line ending with that opening bracket exceeds the
+maximum line length solely because of a trailing comment (such as `# type: ignore`),
+Black previously rejected omitting the trailers and pointlessly exploded them across
+multiple lines even though the earlier line could not be shortened. With this feature
+enabled, Black keeps those trailers intact:
+
+```python
+# Before
+_zzzzzzz(
+    zzz.get_data("key")[0].get_nested(  # type: ignore
+        "nested_key"
+    )[
+        0
+    ]
+)
+
+# After (with --preview)
+_zzzzzzz(
+    zzz.get_data("key")[0].get_nested(  # type: ignore
+        "nested_key"
+    )[0]
+)
+```
 
 (labels/parenthesize-expressions-with-comments)=
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 64375171817..d50c94e8746 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -1067,7 +1067,12 @@ def right_hand_split_with_omits(
         # for simple cases.  All others require running more transforms via
         # `transform_line()`.  This check doesn't know if those would succeed.
         if is_line_short_enough(lines[0], mode=mode) or (
-            omit and _over_length_only_due_to_subscript_comment(lines[0], mode)
+            omit
+            and (
+                _over_length_only_due_to_bracket_comment(lines[0], mode)
+                if Preview.keep_trailers_on_bracket_comment_overflow in mode
+                else _over_length_only_due_to_subscript_comment(lines[0], mode)
+            )
         ):
             if (
                 Preview.fix_magic_trailing_comma_trailer_split in mode
@@ -2517,16 +2522,18 @@ def generate_trailers_to_omit(line: Line, line_length: int) -> Iterator[set[Leaf
                 closing_bracket = leaf
 
 
-def _over_length_only_due_to_subscript_comment(line: Line, mode: Mode) -> bool:
+def _over_length_only_due_to_bracket_comment(
+    line: Line, mode: Mode, allowed_brackets: Collection[int] = OPENING_BRACKETS
+) -> bool:
     """Return True if `line` only exceeds `mode.line_length` because of an inline
-    comment attached to a subscript opening bracket (`[`).
-
-    This is the shape produced by the original of the issue #4733 reproducer:
-    a comment inside the annotation's subscript brackets renders at the end of
-    the head line after Black splits the statement, pushing it past the limit.
-    Taking the FORCE_OPTIONAL_PARENTHESES "second opinion" in that case wraps
-    the annotation in extra parens and migrates the comment outside the
-    subscript, which then oscillates on the next formatter pass.
+    comment attached to an opening bracket.
+
+    This is the shape produced by issues #4733 and #3681:
+    a comment inside brackets renders at the end of the head line after Black
+    splits the statement, pushing it past the limit. If the line without the
+    comment fits within `mode.line_length`, rejecting an omit-based split does
+    not prevent the line from exceeding the limit and causes unnecessary
+    splitting of other trailers (issue #3681).
     """
     if not line.leaves:
         return False
@@ -2538,16 +2545,22 @@ def _over_length_only_due_to_subscript_comment(line: Line, mode: Mode) -> bool:
     text_without_comments += "".join(str(leaf) for leaf in leaves_iter)
     if str_width(text_without_comments) > mode.line_length:
         return False
-    # And the comment must be attached to a subscript opening bracket.
+    # And the comment must be attached to an opening bracket.
     for leaf_id, comments in line.comments.items():
         if not comments:
             continue
         leaf = next((lf for lf in line.leaves if id(lf) == leaf_id), None)
-        if leaf is None or leaf.type != token.LSQB:
+        if leaf is None or leaf.type not in allowed_brackets:
             return False
     return True
 
 
+def _over_length_only_due_to_subscript_comment(line: Line, mode: Mode) -> bool:
+    return _over_length_only_due_to_bracket_comment(
+        line, mode, allowed_brackets={token.LSQB}
+    )
+
+
 def run_transformer(
     line: Line,
     transform: Transformer,
diff --git a/src/black/mode.py b/src/black/mode.py
index 82c08804685..cdcb6e713eb 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -273,6 +273,7 @@ class Preview(Enum):
     keep_commented_expressions_together = auto()
     avoid_parens_for_unbreakable_rhs_in_assignments = auto()
     parenthesize_expressions_with_comments = auto()
+    keep_trailers_on_bracket_comment_overflow = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index 278c0d1d117..d17495205f7 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -102,7 +102,8 @@
           "blank_line_after_stub_method",
           "keep_commented_expressions_together",
           "avoid_parens_for_unbreakable_rhs_in_assignments",
-          "parenthesize_expressions_with_comments"
+          "parenthesize_expressions_with_comments",
+          "keep_trailers_on_bracket_comment_overflow"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
````

## 5. Test patch (1 fail-to-pass, 262 pass-to-pass tests)

```diff
diff --git a/tests/data/cases/preview_keep_trailers_on_bracket_comment_overflow.py b/tests/data/cases/preview_keep_trailers_on_bracket_comment_overflow.py
new file mode 100644
index 00000000000..48a2e6d3ed5
--- /dev/null
+++ b/tests/data/cases/preview_keep_trailers_on_bracket_comment_overflow.py
@@ -0,0 +1,39 @@
+# flags: --preview
+# Regression test for https://github.com/psf/black/issues/3681.
+def one():
+    def two():
+        def three():
+            _zzzzzzz_zzzz_zzzz_zzzz(
+                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+                    "zzzzzzz_zzzz_zzz"
+                )[0]
+            )
+
+
+def four():
+    def five():
+        def six():
+            _zzzzzzz_zzzz_zzzz_zzzz(zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+"zzzzzzz_zzzz_zzz")[0])
+
+# output
+
+# Regression test for https://github.com/psf/black/issues/3681.
+def one():
+    def two():
+        def three():
+            _zzzzzzz_zzzz_zzzz_zzzz(
+                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+                    "zzzzzzz_zzzz_zzz"
+                )[0]
+            )
+
+
+def four():
+    def five():
+        def six():
+            _zzzzzzz_zzzz_zzzz_zzzz(
+                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
+                    "zzzzzzz_zzzz_zzz"
+                )[0]
+            )
```
