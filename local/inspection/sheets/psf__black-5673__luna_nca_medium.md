# psf__black-5673 (luna_nca_medium)

- https://github.com/psf/black/issues/3525
- https://github.com/psf/black/pull/5673 (gold)
- image: `swebench/sweb.eval.x86_64.psf_1776_black-5673:latest`

## 1. Issue

Should Black have an opinion about sequence pattern matching syntax?
**Describe the style change**

<!-- A clear and concise description of how the style can be
improved. -->

In structural pattern matching, for sequence patterns, you can use either parenthesis, brackets, or just comma separated items.

**Examples in the current _Black_ style**

<!-- Think of some short code snippets that show
how the current _Black_ style is not great: -->

Currently Black doesn't have an opinion and you can use any of them:

```python
match actions:
    case ["help", "bracket"]:
        print("use brackets")
    case ("help", "paren"):
        print("use parens")
    case "help", "comma":
        print("just use comma")
    # And for single items:
    case ["exit"]:
        print("bracket exit")
    case ("exit",):
        print("paren exit")
    case "exit",:
        print("naked exit")
```

See [playground](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AH4ANVdAD2IimZxl1N_WmBasjhgIo_mk70rY7sgLapDaz64ijLOWEriNNCOaBZKGPhNVuK6gr-eqHR4zXJFlGVcNV0_ipWlEQtpwM6_W647CH_FIe30Z_p1dZ30R_frXRp2Gp1aeJ-jsmOYXYhArNsugJAxO3EYfYjQ0JuVJn6FebhPkNHbrsARY5ExLJ-y6x0IFlKhXw8vE0yTpUWU4DcKU0oYfcmNig4cWej5sUCaanf9cDpGCnRnzzNAC5DmBiIhNB1T1614hmgAea4qEaFFJW9YKZ-y6NOr7gAAAADTmgdTBzjqngAB8QH5AwAApdDT2bHEZ_sCAAAAAARZWg==).

**Desired style**

At minimum, for single item sequences, Black should change `case "exit",:` to `case ("exit",):` (or `case ["exit"]:`), just like single item tuples.

_Maybe_ Black should also add brackets or parenthesis when they aren't used.

Does any team/project/community have their own preferences over parenthesis v.s. brackets?

<!-- Add any other context about the problem here. -->

## 2. Patch of the agent

```diff
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 5461ab7..ce10af7 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -327,6 +327,30 @@ def visit_match_case(self, node: Node) -> Iterator[Line]:
             node, parens_after=set(), mode=self.mode, features=self.features
         )
 
+        if node.type == syms.case_block and not contains_fmt_directive(
+            node.prefix, FMT_OFF
+        ):
+            for child in node.children:
+                if child.type == syms.atom and len(child.children) == 3:
+                    lpar, patterns, rpar = child.children
+                    if (
+                        lpar.type == token.LPAR
+                        and rpar.type == token.RPAR
+                        and patterns.type == syms.patterns
+                        and len(patterns.children) == 2
+                        and patterns.children[1].type == token.COMMA
+                    ):
+                        ensure_visible(lpar)
+                        ensure_visible(rpar)
+                        break
+                elif (
+                    child.type == syms.patterns
+                    and len(child.children) == 2
+                    and child.children[1].type == token.COMMA
+                ):
+                    wrap_in_parentheses(node, child, visible=True)
+                    break
+
         yield from self.line()
         for child in node.children:
             yield from self.visit(child)
```

## 3. Full test suite (L1)

No test broken, out of 663 that pass with the gold patch.

## 4. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 3a6e22fd972..8c51c9c23a1 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -129,6 +129,8 @@
   fix a crash when one comes right before a lone name, number or string (#5643)
 - Remove redundant parentheses around a `yield` of a tuple, such as `(yield a, b)`
   (#5646)
+- Add parentheses around one-item sequence patterns in `case` statements, such as
+  `case x,:` (#5673)
 
 ### Configuration
 
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 7d8fef4f319..f937ad056a4 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -97,6 +97,8 @@ Currently, the following features are included in the preview style:
 - `end_fmt_off_at_closing_bracket`: Correctly indent `# fmt: off` comments inside
   brackets, such as function calls, and fix a crash when one comes right before a lone
   name, number or string.
+- `parenthesize_one_item_sequence_patterns`: Add parentheses around one-item sequence
+  patterns in `case` statements, such as `case x,:`.
 
 (labels/remove-redundant-top-level-parentheses)=
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 5461ab77b6d..7affa80803e 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -2567,7 +2567,12 @@ def normalize_invisible_parens(
                     child, parent=node, mode=mode, features=features
                 ):
                     wrap_in_parentheses(node, child, visible=False, index=index)
-            elif is_one_tuple(child):
+            elif is_one_tuple(child) or (
+                Preview.parenthesize_one_item_sequence_patterns in mode
+                and child.type == syms.patterns
+                and len(child.children) == 2
+                and child.children[1].type == token.COMMA
+            ):
                 wrap_in_parentheses(node, child, visible=True, index=index)
             elif node.type == syms.import_from:
                 _normalize_import_from(node, child, index)
diff --git a/src/black/mode.py b/src/black/mode.py
index f2b64c3fa14..4f1be8f29e8 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -288,6 +288,7 @@ class Preview(Enum):
     remove_redundant_comparison_parentheses = auto()
     remove_redundant_top_level_parentheses = auto()
     end_fmt_off_at_closing_bracket = auto()
+    parenthesize_one_item_sequence_patterns = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index a2ca4a56903..378e252e7c9 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -110,7 +110,8 @@
           "split_implicit_string_concatenations_at_newlines",
           "remove_redundant_comparison_parentheses",
           "remove_redundant_top_level_parentheses",
-          "end_fmt_off_at_closing_bracket"
+          "end_fmt_off_at_closing_bracket",
+          "parenthesize_one_item_sequence_patterns"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
```

## 5. Test patch (1 fail-to-pass, 314 pass-to-pass tests)

```diff
diff --git a/tests/data/cases/preview_parenthesize_one_item_sequence_patterns.py b/tests/data/cases/preview_parenthesize_one_item_sequence_patterns.py
new file mode 100644
index 00000000000..25628b196d8
--- /dev/null
+++ b/tests/data/cases/preview_parenthesize_one_item_sequence_patterns.py
@@ -0,0 +1,34 @@
+# flags: --preview
+match command:
+    case "exit",:
+        pass
+    case *rest,:
+        pass
+    case "quit" as action,:
+        pass
+    case "help", if verbose:
+        pass
+    case ("exit",):
+        pass
+    case ["exit"]:
+        pass
+    case "help", "comma":
+        pass
+
+
+# output
+match command:
+    case ("exit",):
+        pass
+    case (*rest,):
+        pass
+    case ("quit" as action,):
+        pass
+    case ("help",) if verbose:
+        pass
+    case ("exit",):
+        pass
+    case ["exit"]:
+        pass
+    case "help", "comma":
+        pass
```
