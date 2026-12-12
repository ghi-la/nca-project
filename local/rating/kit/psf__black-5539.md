# psf__black-5539

- repo: `psf/black`, created: 2026-10-14, base_commit: `92494b594b0b`
- PR: https://github.com/psf/black/pull/5539
- issue: https://github.com/psf/black/issues/2581
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 280 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Removal of redundant parenthesis causes surprising formatting
Using Black 21.9b0

**Describe the style change**

This code is successfully formatted and accepted by Black:
```python
assert name.rfc4514_string(
    {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
) == ("CommonName=Santa Claus,E=santa@northpole.fi")
#    ^                                             ^
```

The parenthesis on the last line are redundant and can be removed. I wouldn't expect the formatting to be changed by Black.

**However, with this input:**

```python
assert name.rfc4514_string(
    {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
) == "CommonName=Santa Claus,E=santa@northpole.fi"
```

**The result is**
```python
assert (
    name.rfc4514_string(
        {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
    )
    == "CommonName=Santa Claus,E=santa@northpole.fi"
)
```

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index d33c93527b4..f81fd3328a9 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -39,6 +39,7 @@
 - Fix unstable formatting when an unpacking target's redundant parentheses are split
   across lines (#5563)
 - Remove redundant parentheses around lists and list comprehensions (#5431)
+- Remove redundant parentheses around operands in comparison expressions (#5539)
 - Avoid adding redundant parentheses around unsplittable strings when string processing
   is enabled (#5544)
 - Fix unstable formatting of a call whose sole argument is a generator in redundant
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 8dd40a2d998..dd3387ec6bd 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -85,6 +85,9 @@ Currently, the following features are included in the preview style:
   top-level expressions. ([see below](labels/remove-redundant-top-level-parentheses))
 - `remove_redundant_list_parentheses`: Remove redundant parentheses around list literals
   and list comprehensions. ([see below](labels/remove-redundant-list-parentheses))
+- `remove_redundant_comparison_parentheses`: Remove redundant parentheses around
+  operands in comparison expressions.
+  ([see below](labels/remove-redundant-comparison-parentheses))
 
 (labels/remove-redundant-top-level-parentheses)=
 
@@ -129,6 +132,26 @@ foo(([1, 2]))
 foo([1, 2])
 ```
 
+(labels/remove-redundant-comparison-parentheses)=
+
+### Redundant comparison parentheses
+
+Black removes redundant parentheses around operands in comparison expressions:
+
+```python
+# Before
+assert name == ("CommonName")
+x = (1) < (2) <= (3)
+if (foo()) == (bar()):
+    pass
+
+# After (with --preview)
+assert name == "CommonName"
+x = 1 < 2 <= 3
+if foo() == bar():
+    pass
+```
+
 (labels/keep-trailers-on-bracket-comment-overflow)=
 
 ### Keep trailers when earlier bracket split exceeds length due to comments
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 025a88ac12a..21dadf17f23 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -8,7 +8,7 @@
 from dataclasses import replace
 from enum import Enum, auto
 from functools import partial, wraps
-from typing import Union, cast
+from typing import Final, Union, cast
 
 from black.brackets import (
     COMMA_PRIORITY,
@@ -210,6 +210,11 @@ def visit_test(self, node: Node) -> Iterator[Line]:
 
         yield from self.visit_default(node)
 
+    def visit_comparison(self, node: Node) -> Iterator[Line]:
+        if Preview.remove_redundant_comparison_parentheses in self.mode:
+            _normalize_comparison_operands(node, mode=self.mode, features=self.features)
+        yield from self.visit_default(node)
+
     def visit_INDENT(self, node: Leaf) -> Iterator[Line]:
         """Increase indentation level, maybe yield a line."""
         # In blib2to3 INDENT never holds comments.
@@ -2045,6 +2050,76 @@ def _normalize_unpacking_targets(
                 _normalize_unpacking_targets(child, mode=mode, features=features)
 
 
+_DISALLOWED_COMPARISON_INNER_TYPES: Final = {
+    syms.comparison,
+    syms.not_test,
+    syms.and_test,
+    syms.or_test,
+    syms.test,
+    syms.lambdef,
+    syms.namedexpr_test,
+    syms.testlist_gexp,
+    syms.yield_expr,
+    syms.old_lambdef,
+    syms.old_test,
+}
+
+_BINARY_OP_TYPES: Final = {
+    syms.arith_expr,
+    syms.term,
+    syms.expr,
+    syms.xor_expr,
+    syms.and_expr,
+    syms.shift_expr,
+}
+
+
+def _is_binary_power(node: LN) -> bool:
+    """Whether node is an exponentiation expression (e.g. `a ** b`)."""
+    return (
+        isinstance(node, Node)
+        and node.type == syms.power
+        and any(child.type == token.DOUBLESTAR for child in node.children)
+    )
+
+
+def _is_parenthesized_atom(node: LN) -> bool:
+    """Whether node is an atom enclosed in parentheses."""
+    return (
+        node.type == syms.atom
+        and len(node.children) == 3
+        and is_lpar_token(node.children[0])
+        and is_rpar_token(node.children[-1])
+    )
+
+
+def _is_disallowed_comparison_operand(node: LN) -> bool:
+    """Whether atom `node` encloses an expression that must retain parens in
+    comparison.
+    """
+    if not _is_parenthesized_atom(node):
+        return False
+
+    middle = node.children[1]
+    return (
+        middle.type in _DISALLOWED_COMPARISON_INNER_TYPES
+        or middle.type in _BINARY_OP_TYPES
+        or _is_binary_power(middle)
+    )
+
+
+def _normalize_comparison_operands(
+    node: Node, mode: Mode, features: Collection[Feature]
+) -> None:
+    """Remove redundant parentheses around operands in a comparison expression."""
+    for i in range(0, len(node.children), 2):
+        operand = node.children[i]
+        if operand.type == syms.atom and not _is_atom_multiline(operand):
+            maybe_make_parens_invisible_in_atom(
+                operand, parent=node, mode=mode, features=features
+            )
+
+
 def normalize_invisible_parens(
     node: Node, parens_after: set[str], *, mode: Mode, features: Collection[Feature]
 ) -> None:
@@ -2524,6 +2599,7 @@ def maybe_make_parens_invisible_in_atom(
         or is_tuple_containing_walrus(node)
         or (not allow_star_expr and is_tuple_containing_star(node))
         or (not can_remove_generator_parens and is_generator(node))
+        or (parent.type == syms.comparison and _is_disallowed_comparison_operand(node))
         or (
             parent.type == syms.simple_stmt and _is_implicitly_concatenated_string(node)
         )
@@ -2532,6 +2608,7 @@ def maybe_make_parens_invisible_in_atom(
 
     if is_walrus_assignment(node):
         if parent.type in [
+            syms.comparison,
             syms.annassign,
             syms.expr_stmt,
             syms.assert_stmt,
diff --git a/src/black/mode.py b/src/black/mode.py
index 6716afb55e4..b9d4c386576 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -284,6 +284,7 @@ class Preview(Enum):
     avoid_parens_for_unbreakable_rhs_in_assignments = auto()
     parenthesize_expressions_with_comments = auto()
     keep_trailers_on_bracket_comment_overflow = auto()
+    remove_redundant_comparison_parentheses = auto()
     remove_redundant_top_level_parentheses = auto()
 
 
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index 3ed807df5d0..360c43f13db 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -107,6 +107,7 @@
           "avoid_parens_for_unbreakable_rhs_in_assignments",
           "parenthesize_expressions_with_comments",
           "keep_trailers_on_bracket_comment_overflow",
+          "remove_redundant_comparison_parentheses",
           "remove_redundant_top_level_parentheses"
         ]
       },
diff --git a/src/black/trans.py b/src/black/trans.py
index d3338baeb55..6241b3b859f 100644
--- a/src/black/trans.py
+++ b/src/black/trans.py
@@ -2121,8 +2121,9 @@ def do_splitter_match(self, line: Line) -> TMatchResult:
                 # If the first string fits on the line, splitting at the
                 # concatenation is enough.
                 tail = "".join(str(leaf) for leaf in LL[string_idx + 1 :])
-                if str_width(line_to_string(line)) - str_width(tail) <= (
-                    self.line_length
+                if (
+                    str_width(line_to_string(line)) - str_width(tail)
+                    <= self.line_length
                 ):
                     return TErr(
                         "The first string of the implicit concatenation fits on"
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_redundant_comparison_parentheses.py b/tests/data/cases/preview_redundant_comparison_parentheses.py
new file mode 100644
index 00000000000..1ea2a06aa4e
--- /dev/null
+++ b/tests/data/cases/preview_redundant_comparison_parentheses.py
@@ -0,0 +1,204 @@
+# flags: --preview
+
+# Issue #2581 exact repro
+assert name.rfc4514_string(
+    {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
+) == ("CommonName=Santa Claus,E=santa@northpole.fi")
+
+# Literals
+assert a == ("str")
+assert ("str") == a
+assert ("a") == ("b")
+assert (1) == (2)
+assert (1.5) == (2.5)
+assert (True) == (False)
+assert (None) is (None)
+x = (1) < (2) <= (3)
+
+# Identifiers
+assert (a) == (b)
+
+# Attribute access, calls, subscripts
+assert (obj.attr) == (other.attr)
+assert (fn()) == (other_fn())
+assert (obj[0]) == (other[1])
+assert (obj.method(x)) == (other.method(y))
+assert (await fn()) == (await other())
+
+# Container displays
+assert ([1, 2]) == ([3, 4])
+assert ({"a": 1}) == ({"b": 2})
+assert ({1, 2}) == ({3, 4})
+
+# Unary operators
+assert (-1) == (-2)
+assert (+x) == (~y)
+
+# Nested parentheses
+assert ((a)) == ((b))
+assert (((x))) == (((y)))
+
+# Chained comparisons
+assert (1) < (2) < (3) < (4)
+if (foo()) == (bar()) != (baz()):
+    pass
+
+# Different comparison operators
+assert (a) != (b)
+assert (a) <= (b)
+assert (a) >= (b)
+assert (a) is (b)
+assert (a) is not (b)
+assert (a) in (b)
+assert (a) not in (b)
+
+# MUST BE PRESERVED
+# Tuples
+assert (1, 2) == (3, 4)
+assert (1,) == (2,)
+assert () == ()
+assert ((1, 2)) == ((3, 4))
+
+# Generators
+assert (x for x in y) == z
+
+# Binary operators
+assert (a + b) == (c - d)
+assert (a * b) == (c / d)
+assert (a % b) == (c // d)
+assert (a | b) == (c & d)
+assert (a ^ b) == (c << d)
+assert (a >> b) == (c ** d)
+assert ((a + b)) == (c)
+
+# Lower precedence
+assert (a and b) == (c or d)
+assert (not a) == b
+assert (a if b else c) == d
+assert (lambda x: x) == fn
+assert (x := 1) == 2
+assert (a < b) == (c < d)
+
+# Comments
+assert (
+    # comment
+    a
+) == b
+assert a == (
+    # comment
+    b
+)
+
+# Multiline operands
+assert (
+    await metadata_verify(_verify_mirror_config(tmp_path), Args())  # type: ignore[arg-type]
+) == 0
+assert ifd.tobytes() == (
+    # number of tags == 1
+    b"\x01\x00"
+    # tag id (2 bytes), type (2 bytes), count (4 bytes), value (4 bytes)
+    b"\x11\x01\x04\x00\x02\x00\x00\x00\x12\x00\x00\x00"
+)
+
+# output
+
+# Issue #2581 exact repro
+assert (
+    name.rfc4514_string({NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"})
+    == "CommonName=Santa Claus,E=santa@northpole.fi"
+)
+
+# Literals
+assert a == "str"
+assert "str" == a
+assert "a" == "b"
+assert 1 == 2
+assert 1.5 == 2.5
+assert True == False
+assert None is None
+x = 1 < 2 <= 3
+
+# Identifiers
+assert a == b
+
+# Attribute access, calls, subscripts
+assert obj.attr == other.attr
+assert fn() == other_fn()
+assert obj[0] == other[1]
+assert obj.method(x) == other.method(y)
+assert await fn() == await other()
+
+# Container displays
+assert [1, 2] == [3, 4]
+assert {"a": 1} == {"b": 2}
+assert {1, 2} == {3, 4}
+
+# Unary operators
+assert -1 == -2
+assert +x == ~y
+
+# Nested parentheses
+assert a == b
+assert x == y
+
+# Chained comparisons
+assert 1 < 2 < 3 < 4
+if foo() == bar() != baz():
+    pass
+
+# Different comparison operators
+assert a != b
+assert a <= b
+assert a >= b
+assert a is b
+assert a is not b
+assert a in b
+assert a not in b
+
+# MUST BE PRESERVED
+# Tuples
+assert (1, 2) == (3, 4)
+assert (1,) == (2,)
+assert () == ()
+assert (1, 2) == (3, 4)
+
+# Generators
+assert (x for x in y) == z
+
+# Binary operators
+assert (a + b) == (c - d)
+assert (a * b) == (c / d)
+assert (a % b) == (c // d)
+assert (a | b) == (c & d)
+assert (a ^ b) == (c << d)
+assert (a >> b) == (c**d)
+assert (a + b) == c
+
+# Lower precedence
+assert (a and b) == (c or d)
+assert (not a) == b
+assert (a if b else c) == d
+assert (lambda x: x) == fn
+assert (x := 1) == 2
+assert (a < b) == (c < d)
+
+# Comments
+assert (
+    # comment
+    a
+) == b
+assert a == (
+    # comment
+    b
+)
+
+# Multiline operands
+assert (
+    await metadata_verify(_verify_mirror_config(tmp_path), Args())  # type: ignore[arg-type]
+) == 0
+assert ifd.tobytes() == (
+    # number of tags == 1
+    b"\x01\x00"
+    # tag id (2 bytes), type (2 bytes), count (4 bytes), value (4 bytes)
+    b"\x11\x01\x04\x00\x02\x00\x00\x00\x12\x00\x00\x00"
+)
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_redundant_comparison_parentheses]`
