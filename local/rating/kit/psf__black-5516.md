# psf__black-5516

- repo: `psf/black`, created: 2026-10-10, base_commit: `323f2e7d53e4`
- PR: https://github.com/psf/black/pull/5516
- issue: https://github.com/psf/black/issues/4231
- FAIL_TO_PASS: 2 tests, PASS_TO_PASS: 278 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Remove parentheses around simple top-level expressions
```
% cat parens.py 
(x)
(1)
(yield 42)
([])
({})
(a + b)
% black --unstable --diff parens.py
All done! ✨ 🍰 ✨
1 file would be left unchanged.
```
I think all of these parentheses should be removed.

We should keep parentheses around a top-level expression (ast.Expr) only if:
- There is a comment associated with the parentheses
- It's a ternary split into multiple lines
- Possibly other cases I haven't thought of

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 5b5d3123f93..7fb581e3a71 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -30,6 +30,7 @@
 
 <!-- Changes that affect Black's preview style -->
 
+- Remove redundant parentheses around simple top-level expressions (#5516)
 - Merge adjacent short raw string literals with matching prefixes and quotation marks
   when using the unstable `string_processing` feature (#5515)
 - Format long binary operations between collection displays symmetrically when both
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index ddfba3d32ac..8dd40a2d998 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -81,9 +81,36 @@ Currently, the following features are included in the preview style:
   ([see below](labels/keep-trailers-on-bracket-comment-overflow))
 - `remove_redundant_subscript_parentheses`: Remove redundant parentheses in subscripts
   and indexing operators.
+- `remove_redundant_top_level_parentheses`: Remove redundant parentheses around simple
+  top-level expressions. ([see below](labels/remove-redundant-top-level-parentheses))
 - `remove_redundant_list_parentheses`: Remove redundant parentheses around list literals
   and list comprehensions. ([see below](labels/remove-redundant-list-parentheses))
 
+(labels/remove-redundant-top-level-parentheses)=
+
+### Remove parentheses around simple top-level expressions
+
+Redundant outer parentheses are removed from simple top-level expression statements
+(such as `(x)`, `(1)`, `(yield 42)`, `([])`, `({})`, `(a + b)`):
+
+```python
+# Before
+(x)
+(1)
+(yield 42)
+([])
+({})
+(a + b)
+
+# After (with --preview)
+x
+1
+yield 42
+[]
+{}
+a + b
+```
+
 (labels/remove-redundant-list-parentheses)=
 
 ### Redundant list parentheses
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 40d0286313b..025a88ac12a 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -323,8 +323,21 @@ def visit_simple_stmt(self, node: Node) -> Iterator[Line]:
         """Visit a statement without nested statements."""
         prev_type: int | None = None
         for i, child in enumerate(node.children):
-            if (prev_type is None or prev_type == token.SEMI) and is_arith_like(child):
-                wrap_in_parentheses(node, child, visible=False, index=i)
+            if prev_type is None or prev_type == token.SEMI:
+                if is_arith_like(child):
+                    wrap_in_parentheses(node, child, visible=False, index=i)
+                elif (
+                    Preview.remove_redundant_top_level_parentheses in self.mode
+                    and child.type == syms.atom
+                    and not is_walrus_assignment(child)
+                    and not _is_implicitly_concatenated_string(child)
+                ):
+                    maybe_make_parens_invisible_in_atom(
+                        child,
+                        parent=node,
+                        mode=self.mode,
+                        features=self.features,
+                    )
             prev_type = child.type
 
         if node.parent and node.parent.type in STATEMENT:
@@ -1969,6 +1982,23 @@ def _has_redundant_generator_parentheses(node: LN) -> bool:
     return is_generator(middle) or _has_redundant_generator_parentheses(middle)
 
 
+def _is_implicitly_concatenated_string(node: LN) -> bool:
+    """Return True if node wraps implicitly concatenated strings."""
+    if not isinstance(node, Node) or node.type != syms.atom or len(node.children) < 3:
+        return False
+    if not (is_lpar_token(node.children[0]) and is_rpar_token(node.children[-1])):
+        return False
+    middle = node.children[1]
+    if not (isinstance(middle, Node) and middle.type == syms.atom and middle.children):
+        return False
+    first_child = middle.children[0]
+    return (
+        first_child.type == token.STRING
+        or getattr(first_child, "type", None) == syms.fstring
+        or getattr(first_child, "type", None) == getattr(syms, "tstring", 999)
+    )
+
+
 def _has_redundant_list_parentheses(node: LN) -> bool:
     """Whether `node` adds parentheses around a list."""
     if (
@@ -2458,7 +2488,14 @@ def maybe_make_parens_invisible_in_atom(
             and parent.type == syms.with_stmt
             and has_sibling_with_type(node, token.COMMA)
         )
-        or (is_yield(node) and parent.type != syms.expr_stmt)
+        or (
+            is_yield(node)
+            and parent.type != syms.expr_stmt
+            and (
+                parent.type != syms.simple_stmt
+                or Preview.remove_redundant_top_level_parentheses not in mode
+            )
+        )
         or (
             # This condition tries to prevent removing non-optional brackets
             # around a tuple, however, can be a bit overzealous so we provide
@@ -2487,6 +2524,9 @@ def maybe_make_parens_invisible_in_atom(
         or is_tuple_containing_walrus(node)
         or (not allow_star_expr and is_tuple_containing_star(node))
         or (not can_remove_generator_parens and is_generator(node))
+        or (
+            parent.type == syms.simple_stmt and _is_implicitly_concatenated_string(node)
+        )
     ):
         return False
 
@@ -2506,6 +2546,7 @@ def maybe_make_parens_invisible_in_atom(
             # these ones aren't useful to end users, but they do please fuzzers
             syms.for_stmt,
             syms.del_stmt,
+            syms.simple_stmt,
         ]:
             return False
         if (
diff --git a/src/black/mode.py b/src/black/mode.py
index a8f9fcedb34..6716afb55e4 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -284,6 +284,7 @@ class Preview(Enum):
     avoid_parens_for_unbreakable_rhs_in_assignments = auto()
     parenthesize_expressions_with_comments = auto()
     keep_trailers_on_bracket_comment_overflow = auto()
+    remove_redundant_top_level_parentheses = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index f21418ec4f2..2f32e5c9780 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -106,7 +106,8 @@
           "keep_commented_expressions_together",
           "avoid_parens_for_unbreakable_rhs_in_assignments",
           "parenthesize_expressions_with_comments",
-          "keep_trailers_on_bracket_comment_overflow"
+          "keep_trailers_on_bracket_comment_overflow",
+          "remove_redundant_top_level_parentheses"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_redundant_list_parentheses.py b/tests/data/cases/preview_redundant_list_parentheses.py
index 81528654328..070d30b9943 100644
--- a/tests/data/cases/preview_redundant_list_parentheses.py
+++ b/tests/data/cases/preview_redundant_list_parentheses.py
@@ -163,5 +163,5 @@ def g():
 # Parentheses required for tuples containing lists
 ([1, 2],)
 ([1, 2], 3)
-(([1, 2],))
+([1, 2],)
 foo(([1, 2],))
diff --git a/tests/data/cases/preview_top_level_parentheses.py b/tests/data/cases/preview_top_level_parentheses.py
new file mode 100644
index 00000000000..59101f6db41
--- /dev/null
+++ b/tests/data/cases/preview_top_level_parentheses.py
@@ -0,0 +1,235 @@
+# flags: --preview
+
+# Simple top-level expressions
+(x)
+(1)
+(None)
+(...)
+("hello")
+(b"hello")
+(f"hello {x}")
+([])
+({})
+({1, 2})
+(a + b)
+(x.y)
+(x[0])
+(x())
+
+# Nested redundant parentheses
+((x))
+(((x)))
+((1 + 2))
+
+# Semicolon-separated statements
+(x); (y)
+(1); (2); (3)
+
+# Inside blocks
+def func():
+    (x)
+    (1)
+    (yield)
+    (yield 42)
+    (yield from x)
+    ((yield 42))
+
+if True:
+    (x)
+
+# Function call arguments must retain parentheses around yield
+f((yield 42))
+
+# Single-line ternary, lambda, await
+(a if b else c)
+(lambda x: x)
+(await x)
+
+# Walrus assignment expressions must retain statement-level parentheses
+(x := 1)
+((x := 1))
+
+# Tuples must retain parentheses
+()
+(())
+(x,)
+((x,))
+(a, b)
+((a, b))
+
+# Generator expressions must retain parentheses at statement level
+(x for x in y)
+((x for x in y))
+
+# Implicit string concatenation
+("a" "b")
+(f"{a}" "b")
+(("a" "b"))
+
+# Standalone comment inside parentheses preserves parentheses
+(
+    # comment
+    x
+)
+
+# Inline comments become trailing comments when collapsed onto one line
+(  # comment
+    x
+)
+(x  # comment
+)
+(  # comment
+    1 + 2
+)
+
+# Comments outside parentheses
+# leading comment
+(x)
+(x)  # trailing comment
+
+# Multiline ternary split across lines retains parentheses
+(
+    long_ternary_condition_or_value_one
+    if long_ternary_condition_two
+    else long_ternary_alternative_value_three
+)
+
+# Multiline implicitly concatenated string retains parentheses
+(
+    "this is a very long string that will not fit on a single line by itself 1111111"
+    "and this is the second part of the long string that also takes up space 2222222"
+)
+
+# Long expressions split with visible parentheses
+(
+    long_variable_name_one
+    + long_variable_name_two
+    + long_variable_name_three
+    + long_variable_name_four
+)
+
+# Long expressions with comment retain parentheses
+(  # comment
+    long_variable_name_one
+    + long_variable_name_two
+    + long_variable_name_three
+    + long_variable_name_four
+)
+
+# output
+
+# Simple top-level expressions
+x
+1
+None
+...
+"hello"
+b"hello"
+f"hello {x}"
+[]
+{}
+{1, 2}
+a + b
+x.y
+x[0]
+x()
+
+# Nested redundant parentheses
+x
+x
+1 + 2
+
+# Semicolon-separated statements
+x
+y
+1
+2
+3
+
+
+# Inside blocks
+def func():
+    x
+    1
+    yield
+    yield 42
+    yield from x
+    yield 42
+
+
+if True:
+    x
+
+# Function call arguments must retain parentheses around yield
+f((yield 42))
+
+# Single-line ternary, lambda, await
+a if b else c
+lambda x: x
+await x
+
+# Walrus assignment expressions must retain statement-level parentheses
+(x := 1)
+(x := 1)
+
+# Tuples must retain parentheses
+()
+()
+(x,)
+(x,)
+(a, b)
+(a, b)
+
+# Generator expressions must retain parentheses at statement level
+(x for x in y)
+(x for x in y)
+
+# Implicit string concatenation
+("a" "b")
+(f"{a}" "b")
+("a" "b")
+
+# Standalone comment inside parentheses preserves parentheses
+(
+    # comment
+    x
+)
+
+# Inline comments become trailing comments when collapsed onto one line
+x  # comment
+x  # comment
+1 + 2  # comment
+
+# Comments outside parentheses
+# leading comment
+x
+x  # trailing comment
+
+# Multiline ternary split across lines retains parentheses
+(
+    long_ternary_condition_or_value_one
+    if long_ternary_condition_two
+    else long_ternary_alternative_value_three
+)
+
+# Multiline implicitly concatenated string retains parentheses
+(
+    "this is a very long string that will not fit on a single line by itself 1111111"
+    "and this is the second part of the long string that also takes up space 2222222"
+)
+
+# Long expressions split with visible parentheses
+(
+    long_variable_name_one
+    + long_variable_name_two
+    + long_variable_name_three
+    + long_variable_name_four
+)
+
+# Long expressions with comment retain parentheses
+(  # comment
+    long_variable_name_one
+    + long_variable_name_two
+    + long_variable_name_three
+    + long_variable_name_four
+)
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_redundant_list_parentheses]`
- `tests/test_format.py::test_simple_format[preview_top_level_parentheses]`
