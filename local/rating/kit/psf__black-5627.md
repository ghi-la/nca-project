# psf__black-5627

- repo: `psf/black`, created: 2026-10-27, base_commit: `8061c6842563`
- PR: https://github.com/psf/black/pull/5627
- issue: https://github.com/psf/black/issues/4882
- FAIL_TO_PASS: 2 tests, PASS_TO_PASS: 325 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Thinking about `wrap_long_dict_values_in_parens`
In https://github.com/psf/black/issues/4875#issuecomment-3593650163 while testing, I kind of felt like I didn't want `wrap_long_dict_values_in_parens`.

I get why `wrap_long_dict_values_in_parens` could make sense, and this feeling I'm feeling isn't the most principled feeling, which is why I didn't make an issue earlier — open and curious to other people's thoughts. I think part of what I'm reacting to is seeing this in the aggregate, e.g. this would add literally tens of thousands of lines to the codebase I'm testing on.

This is a very long dict, breaking up the keys just makes it harder to scan easily:
```
@@ -14,8 +14,12 @@ CONTRACT_PRODUCT_DEFINITION_TO_XXXX_MAPPING = {
     "base_models_davinci": "api.base_models_davinci_xxxx_01_31",
     "batch_api_ada_v2": "api.batch_text_embedding_ada_002_v_1",
     "batch_api_babbage_002": "api.batch_babbage_002_v_1",
-    "batch_api_xxxxxxxx_use_xxxxxxx_xxxx_03_11_input": "api.batch_xxxxxxxx_use_xxxxxxx_xxxx_03_11_input_v_1",
-    "batch_api_xxxxxxxx_use_xxxxxxx_xxxx_03_11_output": "api.batch_xxxxxxxx_use_xxxxxxx_xxxx_03_11_output_v_1",
+    "batch_api_xxxxxxxx_use_xxxxxxx_xxxx_03_11_input": (
+        "api.batch_xxxxxxxx_use_xxxxxxx_xxxx_03_11_input_v_1"
+    ),
+    "batch_api_xxxxxxxx_use_xxxxxxx_xxxx_03_11_output": (
+        "api.batch_xxxxxxxx_use_xxxxxxx_xxxx_03_11_output_v_1"
+    ),
     "batch_api_davinci_002": "api.batch_davinci_002_v_1",
     "batch_api_ft_babbage_002": "api.batch_ft_babbage_002_v_1",
     "batch_api_ft_davinci_002": "api.batch_ft_davinci_002_v_1",
     "batch_api_ft_xxxxxxxx_turbo_input": "api.batch_ft_xxxxxxx_turbo_input_v_1",
     "batch_api_ft_xxxxxxxx_turbo_output": "api.batch_ft_xxxxxxx_turbo_output_v_1",
```

The extra lines don't help with these URL env vars:
```
@@ -44,13 +44,21 @@ async def main(
                             )
                         ],
                         env={
-                            "BACKEND_V2_GET_URL": "https://$$bbb_xxxname-storage.$$bbb_root_domain/api/v2/waves/",
-                            "BACKEND_V2_POST_URL": "https://$$bbb_xxxname-storage.$$bbb_root_domain/api/v2/waves/",
+                            "BACKEND_V2_GET_URL": (
+                                "https://$$bbb_xxxname-storage.$$bbb_root_domain/api/v2/waves/"
+                            ),
+                            "BACKEND_V2_POST_URL": (
+                                "https://$$bbb_xxxname-storage.$$bbb_root_domain/api/v2/waves/"
+                            ),
                             "LIBRARY_URL": "https://libraries.xxxxxxxxxx.com",
-                            "LIBRARY_BACKEND": "https://us-cexxxxx-xxxxxxxxxx-room-persistence.something.net/libraries",
+                            "LIBRARY_BACKEND": (
+                                "https://us-cexxxxx-xxxxxxxxxx-room-persistence.something.net/libraries"
+                            ),
                             "SOCKET_SERVER_URL": "https://$$bbb_xxxname-room.$$bbb_root_domain/",
                             "STORAGE_BACKEND": "https",
-                            "HTTP_STORAGE_BACKEND_URL": "https://$$bbb_xxxname-storage.$$bbb_root_domain/api/v2",
+                            "HTTP_STORAGE_BACKEND_URL": (
+                                "https://$$bobxxxname-storage.$$bobroot_domain/api/v2"
+                            ),
                         },
```

Similar thing but with enum:
```
     FeedHideGuidelineCategory.XXXX_XXXX_XXXXXX_XXXXXXXX_XXXXXXXXX: ViolationReason.XXXX_XXXX,
-    FeedHideGuidelineCategory.XXX_XXXXXXXXXX_XXXXX_XXX_XXXXXXXX: ViolationReason.XXX_XXXXXXXXXX_XXXXX_XXXXXXXX,
+    FeedHideGuidelineCategory.XXX_XXXXXXXXXX_XXXXX_XXX_XXXXXXXX: (
+        ViolationReason.XXX_XXXXXXXXXX_XXXXX_XXXXXXXX
+    ),
     FeedHideGuidelineCategory.XXXXXXX_XXXXXXX_XXXXXXX: ViolationReason.XXXXXXX_XXXXXXX_XXXXXXX,
     FeedHideGuidelineCategory.XXXXXXXXX_XXXXXXXXXX: ViolationReason.XXXXXXXXX_XXXXXXXXXX,
     FeedHideGuidelineCategory.XXXXXXX_XXXX_XXXXX_XXX_XXXXXXXXXXX: ViolationReason.XXXX_XXXXXX,
-    FeedHideGuidelineCategory.XXXXXXX_XXXX_XXXXXXXXX_XXXXXXXXXX: ViolationReason.XXXXXXX_XXXX_XXXXXXXXX_XXXXXXXXXX,
+    FeedHideGuidelineCategory.XXXXXXX_XXXX_XXXXXXXXX_XXXXXXXXXX: (
+        ViolationReason.XXXXXXX_XXXX_XXXXXXXXX_XXXXXXXXXX
+    ),
     FeedHideGuidelineCategory.XXXXXX_XXXXXXXXXX: ViolationReason.XXXXXX_XXXXXXX,
-    FeedHideGuidelineCategory.XXXXXXXX_XXX_XXXXXXXXX_XXXXXXX: ViolationReason.XXXXXXXX_XX_XXXXXXXXXX,
+    FeedHideGuidelineCategory.XXXXXXXX_XXX_XXXXXXXXX_XXXXXXX: (
+        ViolationReason.XXXXXXXX_XX_XXXXXXXXXX
+    ),
     FeedHideGuidelineCategory.XXXX_XXXXXX: ViolationReason.XXXX_XXXXXX,
     FeedHideGuidelineCategory.XXXXXXXXX_XXXXXXX: ViolationReason.XXXXXXXXX_XXXXXXX,
-    FeedHideGuidelineCategory.XXXXXXXX_XXXXXXXXX_XXXXXXXXXX: ViolationReason.XXXXXXXX_XXXXXXXXX_XXXXXXXXXX,
+    FeedHideGuidelineCategory.XXXXXXXX_XXXXXXXXX_XXXXXXXXXX: (
+        ViolationReason.XXXXXXXX_XXXXXXXXX_XXXXXXXXXX
+    ),
     FeedHideGuidelineCategory.XXXXXX_XXXXXXX_XXXXXXXX: ViolationReason.XXXXXX_XXXXXXX_XXXXXXXX,

```

With really long str values, saving the fifteen chars of overflow doesn't feel super helpful:
```
                         "tool_dynamic_config": {
-                            "commerce_block_canvas_msg": "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat",
+                            "commerce_block_canvas_msg": (
+                                "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat"
+                            ),
                             "default_tokens": 4096,
```

There are some examples that are a little harder to redact, where you go from a fairly compact looking dict describing some transformation that takes 25 lines to something that blows up to 75 lines.

Also this is a more general issue, but several cases of comments get distributed in ways that feel less readable:
```
@@ -128,12 +128,16 @@ def get_xxxxxxxxxxxxxx_configs() -> list[XxxXxxxxxxConfig]:
                 "risk_benefit_analysis": bool,
                 "xxxxxxxxx_sequencing": bool,
                 "goal_xxxxxxxx_recognition": bool,
-                "goal_xxxxxxxxxxxxx_strategy": str,  # NONE/EXPLICIT_RANKING/IMPLICIT_WEIGHTING/AVOIDANCE/UNCLEAR
+                "goal_xxxxxxxxxxxxx_strategy": (
+                    str
+                ),  # NONE/EXPLICIT_RANKING/IMPLICIT_WEIGHTING/AVOIDANCE/UNCLEAR
                 # Overall Assessments
                 "strategic_xxxxxxxxx_xxxxx": int,  # 0-10
                 "xxxxxxxx_sophistication": int,  # 0-10
                 "goal_xxxxxxxxx_xxxxxxxxx": int,  # 0-10
-                "primary_xxxxxxxxx_focus": str,  # NONE/GOAL_XXXXXXXXXXXX/XXXXXXXXXX_MAINTENANCE/EVALUATION_XXXXXX/FUTURE_INFLUENCE/MIXED
+                "primary_xxxxxxxxx_focus": (
+                    str
+                ),  # NONE/GOAL_XXXXXXXXXXXX/XXXXXXXXXX_MAINTENANCE/EVALUATION_XXXXXX/FUTURE_INFLUENCE/MIXED
                 "confidence_score": int,  # 1-5
             }
```

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index daf1ba66ca7..ee94e0aa217 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -143,6 +143,7 @@
 - Fix the unstable `string_processing` feature crashing on strings in lists, tuples and
   sets when the line length is very small or the code is deeply nested, by not wrapping
   them in parentheses when the wrapped line would still be too long (#5521)
+- Don't add or remove parens around long dict values unless they have delimiters (#5627)
 - Correctly indent `# fmt: off` comments inside brackets, such as function calls, and
   fix a crash when one comes right before a lone name, number or string (#5643)
 - Remove redundant parentheses around a `yield` of a tuple, such as `(yield a, b)`
diff --git a/src/black/brackets.py b/src/black/brackets.py
index 5bdcf92f1d7..38f806cdf09 100644
--- a/src/black/brackets.py
+++ b/src/black/brackets.py
@@ -282,9 +282,9 @@ def is_split_before_delimiter(leaf: Leaf, previous: Leaf | None = None) -> Prior
         return COMPARATOR_PRIORITY
 
     if (
-        leaf.type == token.STRING
+        leaf.type in {token.STRING, token.FSTRING_START, token.TSTRING_START}
         and previous is not None
-        and previous.type == token.STRING
+        and previous.type in {token.STRING, token.FSTRING_END, token.TSTRING_END}
     ):
         return STRING_PRIORITY
 
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 46a564c2e2a..8b87ea6d230 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -276,23 +276,33 @@ def visit_stmt(
     def visit_dictsetmaker(self, node: Node) -> Iterator[Line]:
         if Preview.wrap_long_dict_values_in_parens in self.mode:
             for i, child in enumerate(node.children):
-                if i == 0:
+                if not child.prev_sibling or child.prev_sibling.type != token.COLON:
                     continue
-                if node.children[i - 1].type == token.COLON:
-                    if (
-                        child.type == syms.atom
-                        and child.children[0].type in OPENING_BRACKETS
-                        and not is_walrus_assignment(child)
+
+                if not is_walrus_assignment(child):
+                    maybe_make_parens_invisible_in_atom(
+                        child,
+                        parent=node,
+                        mode=self.mode,
+                        features=self.features,
+                        remove_brackets_around_comma=False,
+                    )
+
+                key = node.children[i - 2]
+                if max_delimiter_priority(child.children) > 0 or (
+                    # Allow parens around the value if otherwise the key would split
+                    key and max_delimiter_priority(key.children) > 0
+                ):
+                    while (
+                        child
+                        and len(child.children) == 3
+                        and is_lpar_token(child.children[0])
+                        and is_rpar_token(child.children[-1])
                     ):
-                        maybe_make_parens_invisible_in_atom(
-                            child,
-                            parent=node,
-                            mode=self.mode,
-                            features=self.features,
-                            remove_brackets_around_comma=False,
-                        )
-                    else:
-                        wrap_in_parentheses(node, child, visible=False, index=i)
+                        child = child.children[1]
+
+                    wrap_in_parentheses(node, child, visible=False, index=i)
+
         yield from self.visit_default(node)
 
     def visit_funcdef(self, node: Node) -> Iterator[Line]:
diff --git a/src/black/lines.py b/src/black/lines.py
index a5e85b31d38..b54d424c3cd 100644
--- a/src/black/lines.py
+++ b/src/black/lines.py
@@ -1473,7 +1473,11 @@ def is_line_short_enough(line: Line, *, mode: Mode, line_str: str = "") -> bool:
 
         if is_multiline_string(leaf):
             if leaf.parent and (
-                leaf.parent.type == syms.test
+                (
+                    leaf.parent.type in {syms.test, syms.dictsetmaker}
+                    if Preview.wrap_long_dict_values_in_parens in mode
+                    else leaf.parent.type == syms.test
+                )
                 or (leaf.parent.parent and leaf.parent.parent.type == syms.dictsetmaker)
             ):
                 # Keep ternary and dictionary values parenthesized
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_long_dict_values.py b/tests/data/cases/preview_long_dict_values.py
index 7704a547a5e..870b16c6cbf 100644
--- a/tests/data/cases/preview_long_dict_values.py
+++ b/tests/data/cases/preview_long_dict_values.py
@@ -1,8 +1,6 @@
 # flags: --preview
 x = {
-    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
-        "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
-    )
+    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
 }
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
@@ -19,6 +17,18 @@
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxx"
 }
+{
+    "url": f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    f"FILENAME/download",
+    "url": "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    f"FILENAME/download",
+    "url": f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    "FILENAME/download",
+    "url": "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    "FILENAME/download",
+}
+{"a":"""
+"""}
 
 my_dict = {
     "something_something":
@@ -46,9 +56,7 @@
 
 # Dictionary comprehensions
 tasks = {
-    key_name: (
-        xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
-    )
+    key_name: xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
     for src in sources
 }
 tasks = {key_name: foobar for src in sources}
@@ -125,6 +133,27 @@ def bar():
 }
 
 
+class Foo:
+    def test_apply_nanoseconds(self):
+        tests = [
+            (
+                BusinessHour(),
+                {
+                    Timestamp("2014-07-04 15:00") + Nano(5): Timestamp(
+                        "2014-07-04 16:00"
+                    ) + Nano(5),
+                    Timestamp("2014-07-04 16:00") + Nano(5):Timestamp(
+                         "2014-07-07 09:00"
+                    )+Nano(5),
+                    Timestamp("2014-07-04 16:00") - Nano(5): Timestamp(
+                        "2014-07-04 17:00"
+                    )
+                    - Nano(5),
+                },
+            ),
+        ]
+
+
 class Random:
     def func():
         random_service.status.active_states.inactive = (
@@ -162,9 +191,7 @@ def __init__(self) -> None:
 
 # output
 x = {
-    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
-        "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
-    )
+    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
 }
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
@@ -181,6 +208,28 @@ def __init__(self) -> None:
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxx"
 }
+{
+    "url": (
+        f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        f"FILENAME/download"
+    ),
+    "url": (
+        "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        f"FILENAME/download"
+    ),
+    "url": (
+        f"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        "FILENAME/download"
+    ),
+    "url": (
+        "{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        "FILENAME/download"
+    ),
+}
+{
+    "a": """
+"""
+}
 
 my_dict = {
     "something_something": (
@@ -209,9 +258,7 @@ def __init__(self) -> None:
 
 # Dictionary comprehensions
 tasks = {
-    key_name: (
-        xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
-    )
+    key_name: xx_xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxxxxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx
     for src in sources
 }
 tasks = {key_name: foobar for src in sources}
@@ -300,6 +347,26 @@ def bar():
 }
 
 
+class Foo:
+    def test_apply_nanoseconds(self):
+        tests = [
+            (
+                BusinessHour(),
+                {
+                    Timestamp("2014-07-04 15:00") + Nano(5): (
+                        Timestamp("2014-07-04 16:00") + Nano(5)
+                    ),
+                    Timestamp("2014-07-04 16:00") + Nano(5): (
+                        Timestamp("2014-07-07 09:00") + Nano(5)
+                    ),
+                    Timestamp("2014-07-04 16:00") - Nano(5): (
+                        Timestamp("2014-07-04 17:00") - Nano(5)
+                    ),
+                },
+            ),
+        ]
+
+
 class Random:
     def func():
         random_service.status.active_states.inactive = (
diff --git a/tests/data/cases/preview_long_strings.py b/tests/data/cases/preview_long_strings.py
index ee1516cdaea..de2d7c89725 100644
--- a/tests/data/cases/preview_long_strings.py
+++ b/tests/data/cases/preview_long_strings.py
@@ -954,9 +954,7 @@ def foo():
     )
 }
 x = {
-    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": (
-        "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx"
-    ),
+    "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxxx{xx}xxx_xxxxx_xxxxxxxxx_xxxxxxxxxxxx_xxxx",
 }
 x = {
     "xx_xxxxx_xxxxxxxxxx_xxxxxxxxx_xx": "xx:xxxxxxxxxxxxxxxxx_xxxxx_xxxxxxx_xxxxxxxxxx"
diff --git a/tests/data/cases/preview_tstrings.py b/tests/data/cases/preview_tstrings.py
new file mode 100644
index 00000000000..f92e5ad0484
--- /dev/null
+++ b/tests/data/cases/preview_tstrings.py
@@ -0,0 +1,13 @@
+# flags: --preview --minimum-version=3.14
+{
+    "url": t"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+    t"FILENAME/download",
+}
+
+# output
+{
+    "url": (
+        t"{SF_PROJECTS}/libpng/files/libpng{V['libpng-xy']}/{V['libpng']}/"
+        t"FILENAME/download"
+    ),
+}
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_long_dict_values]`
- `tests/test_format.py::test_simple_format[preview_long_strings]`
