# psf__black-5496

- repo: `psf/black`, created: 2026-10-08, base_commit: `71ddff88a662`
- PR: https://github.com/psf/black/pull/5496
- issue: https://github.com/psf/black/issues/3679
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 278 tests, collection_error: **no**

## 1. Issue (what the agent sees)

(🎁) Remove redundant parenthesis in `getitem`/indexing operator
Given:
```py
[][(1)]
[][(1,)]
[][(1,),]
[][(1, 2)]
[][(1, 2),]
```

# 😢 Current behavior
No modifications

# 😲 Desired behavior
```py
[][1]
[][1,]
[][(1,),]
[][1, 2]
[][(1, 2),]
```

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index d71a47c9319..5ef56f2a083 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -30,6 +30,7 @@
   when using the unstable `string_processing` feature (#5515)
 - Format long binary operations between collection displays symmetrically when both
   operands fit on their own delimiter-split line (#5259)
+- Remove redundant parentheses in subscripts and indexing operators (#5496)
 - Fix unstable formatting when an unpacking target's redundant parentheses are split
   across lines (#5563)
 - Remove redundant parentheses around lists and list comprehensions (#5431)
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 584834be277..ddfba3d32ac 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -79,6 +79,8 @@ Currently, the following features are included in the preview style:
   indexing or subscripts) onto multiple lines when an earlier bracket split exceeds the
   line length limit only due to a trailing comment.
   ([see below](labels/keep-trailers-on-bracket-comment-overflow))
+- `remove_redundant_subscript_parentheses`: Remove redundant parentheses in subscripts
+  and indexing operators.
 - `remove_redundant_list_parentheses`: Remove redundant parentheses around list literals
   and list comprehensions. ([see below](labels/remove-redundant-list-parentheses))
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 08abd6a18e2..fbf2154a378 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -47,6 +47,7 @@
     WHITESPACE,
     Visitor,
     ensure_visible,
+    first_leaf_of,
     fstring_tstring_to_string,
     get_annotation_type,
     has_sibling_with_type,
@@ -384,32 +385,71 @@ def visit_power(self, node: Node) -> Iterator[Line]:
             ):
                 wrap_in_parentheses(node, leaf)
 
-        if Preview.remove_redundant_generator_parentheses in self.mode:
+        remove_generator_parens = (
+            Preview.remove_redundant_generator_parentheses in self.mode
+        )
+        remove_subscript_parens = (
+            Preview.remove_redundant_subscript_parentheses in self.mode
+        )
+        if remove_generator_parens or remove_subscript_parens:
             for child in node.children:
-                if (
-                    child.type == syms.trailer
-                    and len(child.children) == 3
-                    and is_lpar_token(child.children[0])
-                    and (
-                        is_generator(child.children[1])
-                        or _has_redundant_generator_parentheses(child.children[1])
-                    )
-                    and is_rpar_token(child.children[2])
-                ):
-                    maybe_make_parens_invisible_in_atom(
-                        child.children[1],
-                        parent=child,
-                        mode=self.mode,
-                        features=self.features,
-                        remove_generator_parens=True,
-                    )
-                    atom = child.children[1]
-                    if is_atom_with_invisible_parens(atom) and not any(
-                        "#" in leaf.prefix for leaf in atom.leaves()
+                if child.type == syms.trailer and len(child.children) == 3:
+                    if (
+                        remove_generator_parens
+                        and is_lpar_token(child.children[0])
+                        and (
+                            is_generator(child.children[1])
+                            or _has_redundant_generator_parentheses(child.children[1])
+                        )
+                        and is_rpar_token(child.children[2])
+                    ):
+                        maybe_make_parens_invisible_in_atom(
+                            child.children[1],
+                            parent=child,
+                            mode=self.mode,
+                            features=self.features,
+                            remove_generator_parens=True,
+                        )
+                        atom = child.children[1]
+                        if is_atom_with_invisible_parens(atom) and not any(
+                            "#" in leaf.prefix for leaf in atom.leaves()
+                        ):
+                            # Drop the now invisible parens so the generator splits
+                            # the same way as one passed without parentheses.
+                            atom.replace(atom.children[1])
+                    elif (
+                        remove_subscript_parens
+                        and child.children[0].type == token.LSQB
+                        and child.children[2].type == token.RSQB
+                        and child.children[1].type == syms.atom
                     ):
-                        # Drop the now invisible parens so the generator splits
-                        # the same way as one passed without parentheses.
-                        atom.replace(atom.children[1])
+                        atom = child.children[1]
+                        if not is_empty_tuple(atom) and not is_generator(atom):
+                            maybe_make_parens_invisible_in_atom(
+                                atom,
+                                parent=child,
+                                mode=self.mode,
+                                features=self.features,
+                                remove_brackets_around_comma=True,
+                                is_subscript=True,
+                            )
+                            if is_atom_with_invisible_parens(atom):
+                                inner = atom.children[1]
+                                if inner.type == syms.testlist_gexp:
+                                    inner.type = syms.subscriptlist
+                                first_paren = atom.children[0]
+                                last_paren = atom.children[-1]
+                                atom.replace(inner)
+                                if first_paren.prefix.strip():
+                                    first_inner = first_leaf_of(inner)
+                                    if first_inner:
+                                        first_inner.prefix = (
+                                            first_paren.prefix + first_inner.prefix
+                                        )
+                                if last_paren.prefix.strip():
+                                    child.children[-1].prefix = (
+                                        last_paren.prefix + child.children[-1].prefix
+                                    )
 
         remove_await_parens(node, mode=self.mode, features=self.features)
 
@@ -2385,6 +2425,7 @@ def maybe_make_parens_invisible_in_atom(
     remove_brackets_around_comma: bool = False,
     allow_star_expr: bool = False,
     remove_generator_parens: bool = False,
+    is_subscript: bool = False,
 ) -> bool:
     """If it's safe, make the parens in the atom `node` invisible, recursively.
     Additionally, remove repeated, adjacent invisible parens from the atom `node`
@@ -2396,7 +2437,7 @@ def maybe_make_parens_invisible_in_atom(
     if (
         node.type not in (syms.atom, syms.expr)
         or is_empty_tuple(node)
-        or is_one_tuple(node)
+        or (not is_subscript and is_one_tuple(node))
         or (is_tuple(node) and parent.type == syms.asexpr_test)
         or (
             is_tuple(node)
@@ -2481,6 +2522,7 @@ def maybe_make_parens_invisible_in_atom(
             features=features,
             remove_brackets_around_comma=remove_brackets_around_comma,
             remove_generator_parens=remove_generator_parens,
+            is_subscript=is_subscript,
         )
 
         if is_atom_with_invisible_parens(middle):
diff --git a/src/black/mode.py b/src/black/mode.py
index 01ca84bbcab..a8f9fcedb34 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -276,6 +276,7 @@ class Preview(Enum):
     normalize_tstring_prefix = auto()
     remove_redundant_list_parentheses = auto()
     remove_redundant_unpacking_parentheses = auto()
+    remove_redundant_subscript_parentheses = auto()
     fix_magic_trailing_comma_trailer_split = auto()
     keep_dict_keys_with_operators = auto()
     blank_line_after_stub_method = auto()
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index f862f0fa944..f21418ec4f2 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -99,6 +99,7 @@
           "normalize_tstring_prefix",
           "remove_redundant_list_parentheses",
           "remove_redundant_unpacking_parentheses",
+          "remove_redundant_subscript_parentheses",
           "fix_magic_trailing_comma_trailer_split",
           "keep_dict_keys_with_operators",
           "blank_line_after_stub_method",
diff --git a/src/blib2to3/pgen2/conv.py b/src/blib2to3/pgen2/conv.py
index 0cc349a6591..3fd5dae1763 100644
--- a/src/blib2to3/pgen2/conv.py
+++ b/src/blib2to3/pgen2/conv.py
@@ -144,7 +144,7 @@ def parse_graminit_c(self, filename):
                     arcs.append((i, j))
                 lineno, line = lineno + 1, next(f)
                 assert line == "};\n", (lineno, line)
-                allarcs[(n, m)] = arcs
+                allarcs[n, m] = arcs
                 lineno, line = lineno + 1, next(f)
             mo = re.match(r"static state states_(\d+)\[(\d+)\] = {$", line)
             assert mo, (lineno, line)
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_redundant_subscript_parentheses.py b/tests/data/cases/preview_redundant_subscript_parentheses.py
new file mode 100644
index 00000000000..dd7618eca27
--- /dev/null
+++ b/tests/data/cases/preview_redundant_subscript_parentheses.py
@@ -0,0 +1,138 @@
+# flags: --preview
+a[(1)]
+a[(1, 2)]
+a[(1,)]
+a[()]
+a[(x for x in y)]
+a[(*x,)]
+a[(x := 1,)]
+a[((1, 2) + (3, 4))]
+a[
+    (
+        1,
+        2,
+    )
+]
+a[
+    (
+        1,
+        2,
+        3,
+        4,
+        5,
+        6,
+        7,
+        8,
+        9,
+        10,
+        11,
+        12,
+        13,
+        14,
+        15,
+        16,
+    )
+]
+d[(1, 2,)]
+d[
+    (
+        "a",
+        "b",
+        "c",
+        "d",
+        "e",
+        "f",
+        "g",
+    )
+]
+
+# Preserve comments
+a[
+    # comment before paren
+    (1, 2)
+]
+a[
+    (
+        # comment inside paren
+        1,
+        2,
+    )
+]
+a[(1, 2  # comment after 2
+)]
+a[
+    # comment before 1-tuple paren
+    (1,)  # comment after 1-tuple
+]
+
+# We should also handle multidimensional cases
+a[:, (1, 2)]
+a[(1, 2), :]
+a[(1, 2), (3, 4)]
+# output
+a[1]
+a[1, 2]
+a[1,]
+a[()]
+a[(x for x in y)]
+a[(*x,)]
+a[(x := 1,)]
+a[(1, 2) + (3, 4)]
+a[
+    1,
+    2,
+]
+a[
+    1,
+    2,
+    3,
+    4,
+    5,
+    6,
+    7,
+    8,
+    9,
+    10,
+    11,
+    12,
+    13,
+    14,
+    15,
+    16,
+]
+d[
+    1,
+    2,
+]
+d[
+    "a",
+    "b",
+    "c",
+    "d",
+    "e",
+    "f",
+    "g",
+]
+
+# Preserve comments
+a[
+    # comment before paren
+    1,
+    2,
+]
+a[
+    # comment inside paren
+    1,
+    2,
+]
+a[1, 2]  # comment after 2
+a[
+    # comment before 1-tuple paren
+    1,  # comment after 1-tuple
+]
+
+# We should also handle multidimensional cases
+a[:, (1, 2)]
+a[(1, 2), :]
+a[(1, 2), (3, 4)]
+
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_redundant_subscript_parentheses]`
