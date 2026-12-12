# psf__black-5431

- repo: `psf/black`, created: 2026-09-24, base_commit: `e55f32f2c901`
- PR: https://github.com/psf/black/pull/5431
- issue: https://github.com/psf/black/issues/608
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 267 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Redundant parentheses around lists
Operating system: MacOS Mojave
Python version: 3.6.6
*Black* version: 18.9b0
Does also happen on master: did not test

Black normally removes redundant parentheses (e.g. `((1))` -> `1`) but this feature does not work for lists.

`([])` -> `([])` (instead of `[]`)
the same for using function notation
`(list())` -> `list()`

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 7e79d7089a3..1bb90aae3d3 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -19,6 +19,7 @@
 
 - Format long binary operations between collection displays symmetrically when both
   operands fit on their own delimiter-split line (#5259)
+- Remove redundant parentheses around lists and list comprehensions (#5431)
 
 ### Configuration
 
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index a3dea90d492..decf5a9ca60 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -79,6 +79,26 @@ Currently, the following features are included in the preview style:
   indexing or subscripts) onto multiple lines when an earlier bracket split exceeds the
   line length limit only due to a trailing comment.
   ([see below](labels/keep-trailers-on-bracket-comment-overflow))
+- `remove_redundant_list_parentheses`: Remove redundant parentheses around list literals
+  and list comprehensions. ([see below](labels/remove-redundant-list-parentheses))
+
+(labels/remove-redundant-list-parentheses)=
+
+### Redundant list parentheses
+
+Black removes extra parentheses around list literals and list comprehensions:
+
+```python
+# Before
+([])
+([1, 2])
+foo(([1, 2]))
+
+# After (with --preview)
+[]
+[1, 2]
+foo([1, 2])
+```
 
 (labels/keep-trailers-on-bracket-comment-overflow)=
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 099d4262648..55da3c8082c 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -56,6 +56,7 @@
     is_docstring,
     is_empty_tuple,
     is_generator,
+    is_list,
     is_lpar_token,
     is_multiline_string,
     is_name_token,
@@ -606,6 +607,17 @@ def visit_atom(self, node: Node) -> Iterator[Line]:
                 features=self.features,
             )
 
+        if (
+            Preview.remove_redundant_list_parentheses in self.mode
+            and _has_redundant_list_parentheses(node)
+        ):
+            maybe_make_parens_invisible_in_atom(
+                node,
+                parent=node.parent or node,
+                mode=self.mode,
+                features=self.features,
+            )
+
         if len(node.children) == 3:
             first = node.children[0]
             last = node.children[-1]
@@ -1875,6 +1887,20 @@ def _has_redundant_generator_parentheses(node: LN) -> bool:
     return is_generator(middle) or _has_redundant_generator_parentheses(middle)
 
 
+def _has_redundant_list_parentheses(node: LN) -> bool:
+    """Whether `node` adds parentheses around a list."""
+    if (
+        node.type != syms.atom
+        or len(node.children) != 3
+        or not is_lpar_token(node.children[0])
+        or not is_rpar_token(node.children[-1])
+    ):
+        return False
+
+    middle = node.children[1]
+    return is_list(middle) or _has_redundant_list_parentheses(middle)
+
+
 def _normalize_unpacking_targets(
     node: LN,
     mode: Mode,
diff --git a/src/black/mode.py b/src/black/mode.py
index 4d22892fff3..809f08e9313 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -267,6 +267,7 @@ class Preview(Enum):
     remove_redundant_generator_parentheses = auto()
     symmetric_collection_operations = auto()
     normalize_tstring_prefix = auto()
+    remove_redundant_list_parentheses = auto()
     remove_redundant_unpacking_parentheses = auto()
     fix_magic_trailing_comma_trailer_split = auto()
     keep_dict_keys_with_operators = auto()
diff --git a/src/black/nodes.py b/src/black/nodes.py
index a6b752ee3ab..f2ed8e002a2 100644
--- a/src/black/nodes.py
+++ b/src/black/nodes.py
@@ -652,6 +652,16 @@ def is_tuple(node: LN) -> bool:
     return True
 
 
+def is_list(node: LN) -> bool:
+    """Return True if `node` holds a list or list comprehension."""
+    return (
+        node.type == syms.atom
+        and len(node.children) >= 2
+        and node.children[0].type == token.LSQB
+        and node.children[-1].type == token.RSQB
+    )
+
+
 def is_tuple_containing_walrus(node: LN) -> bool:
     """Return True if `node` holds a tuple that contains a walrus operator."""
     if node.type != syms.atom:
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index e61000c6b23..f862f0fa944 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -97,6 +97,7 @@
           "remove_redundant_generator_parentheses",
           "symmetric_collection_operations",
           "normalize_tstring_prefix",
+          "remove_redundant_list_parentheses",
           "remove_redundant_unpacking_parentheses",
           "fix_magic_trailing_comma_trailer_split",
           "keep_dict_keys_with_operators",
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_redundant_list_parentheses.py b/tests/data/cases/preview_redundant_list_parentheses.py
new file mode 100644
index 00000000000..81528654328
--- /dev/null
+++ b/tests/data/cases/preview_redundant_list_parentheses.py
@@ -0,0 +1,167 @@
+# flags: --preview
+
+# Simple list literals
+([])
+([1])
+([1, 2])
+([1, 2, 3])
+
+# Nested parentheses
+(([]))
+((([1, 2])))
+
+# List comprehensions
+([x for x in items])
+(([x for x in items]))
+
+# Function call arguments
+foo(([1, 2]))
+foo(([]))
+foo(*([1, 2]))
+
+# Keyword arguments
+foo(items=([1, 2]))
+foo(items=(([])))
+
+# Assignments
+items = ([1, 2])
+items = (([]))
+
+# Operators
+([1, 2]) + ([3, 4])
+not ([1, 2])
+1 in ([1, 2])
+
+# Subscript and attribute access
+([1, 2])[0]
+([1, 2]).append(3)
+([1, 2]).copy()
+
+# Statements
+if ([1, 2]):
+    pass
+
+while ([1, 2]):
+    pass
+
+for item in ([1, 2]):
+    pass
+
+with ([1, 2]):
+    pass
+
+
+def f():
+    return ([1, 2])
+
+
+def g():
+    yield ([1, 2])
+
+
+f = lambda: ([1, 2])
+
+# Containers
+[([1, 2])]
+{"key": ([1, 2])}
+
+# Multiline list
+([
+    1,
+    2,
+])
+
+# Comments
+# leading comment
+([1, 2])
+([1, 2])  # trailing comment
+
+# Parentheses required for tuples containing lists
+([1, 2],)
+([1, 2], 3)
+(([1, 2],))
+foo(([1, 2],))
+
+# output
+
+# Simple list literals
+[]
+[1]
+[1, 2]
+[1, 2, 3]
+
+# Nested parentheses
+[]
+[1, 2]
+
+# List comprehensions
+[x for x in items]
+[x for x in items]
+
+# Function call arguments
+foo([1, 2])
+foo([])
+foo(*[1, 2])
+
+# Keyword arguments
+foo(items=[1, 2])
+foo(items=[])
+
+# Assignments
+items = [1, 2]
+items = []
+
+# Operators
+[1, 2] + [3, 4]
+not [1, 2]
+1 in [1, 2]
+
+# Subscript and attribute access
+[1, 2][0]
+[1, 2].append(3)
+[1, 2].copy()
+
+# Statements
+if [1, 2]:
+    pass
+
+while [1, 2]:
+    pass
+
+for item in [1, 2]:
+    pass
+
+with [1, 2]:
+    pass
+
+
+def f():
+    return [1, 2]
+
+
+def g():
+    yield [1, 2]
+
+
+f = lambda: [1, 2]
+
+# Containers
+[[1, 2]]
+{"key": [1, 2]}
+
+# Multiline list
+[
+    1,
+    2,
+]
+
+# Comments
+# leading comment
+[1, 2]
+[1, 2]  # trailing comment
+
+# Parentheses required for tuples containing lists
+([1, 2],)
+([1, 2], 3)
+(([1, 2],))
+foo(([1, 2],))
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_redundant_list_parentheses]`
