# psf__black-5439 (luna_nca_full)

- https://github.com/psf/black/issues/4420
- https://github.com/psf/black/pull/5439 (gold)
- image: `swebench/sweb.eval.x86_64.psf_1776_black-5439:latest`

## 1. Issue

Newlines between classes do not get added when the last method of one ends with ellipses
**Describe the style change**

<!-- A clear and concise description of how the style can be
improved. -->
Add two newlines between classes

**Examples in the current _Black_ style**

<!-- Think of some short code snippets that show
how the current _Black_ style is not great: -->

```python
class Foo:
    def test(): ...
class Bar:
    pass
```

**Desired style**

<!-- How do you think _Black_ should format the above snippets: -->

```python
class Foo:
    def test(): ...


class Bar:
    pass
```

**Additional context**

<!-- Add any other context about the problem here. -->
`black` version
```
black, 24.4.2 (compiled: yes)
Python (CPython) 3.12.4
```

## 2. Patch of the agent

```diff
diff --git a/src/black/lines.py b/src/black/lines.py
index 3f4f4df..12053d2 100644
--- a/src/black/lines.py
+++ b/src/black/lines.py
@@ -1311,7 +1311,11 @@ def _maybe_empty_lines_for_class_or_def(
             newlines = 1 if current_line.depth else 2
             # If a user has left no space after a dummy implementation, don't insert
             # new lines. This is useful for instance for @overload or Protocols.
-            if self.previous_line.is_stub_def and not user_had_newline:
+            if (
+                self.previous_line.is_stub_def
+                and current_line.depth >= self.previous_line.depth
+                and not user_had_newline
+            ):
                 newlines = 0
         if comment_to_add_newlines is not None:
             previous_block = comment_to_add_newlines.previous_block
```

## 3. Full test suite (L1)

No test broken, out of 510 that pass with the gold patch.

## 4. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 54cdb6b34a6..1f6fec9d53c 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -88,6 +88,8 @@
 
 ### Preview style
 
+- Add missing blank lines after classes whose last method has an ellipsis body (#5439)
+
 <!-- Changes that affect Black's preview style -->
 
 - Split only the brackets holding a magic trailing comma when more trailers follow them,
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index 0cfe81bb893..92fe066d53c 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -13,6 +13,8 @@ experimental, feedback and issue reports are highly encouraged!
 
 Currently, the following features are included in the preview style:
 
+- `blank_line_after_stub_method`: Add the usual blank lines after a class whose last
+  method has an ellipsis body, while keeping consecutive stub methods together.
 - `normalize_tstring_prefix`: Lowercase the `T` prefix of t-strings (for example,
   `T"hello"` becomes `t"hello"`).
 - `wrap_comprehension_in`: Wrap the `in` clause of list and dictionary comprehensions
diff --git a/src/black/lines.py b/src/black/lines.py
index 3f4f4df348c..10071958177 100644
--- a/src/black/lines.py
+++ b/src/black/lines.py
@@ -1311,7 +1311,14 @@ def _maybe_empty_lines_for_class_or_def(
             newlines = 1 if current_line.depth else 2
             # If a user has left no space after a dummy implementation, don't insert
             # new lines. This is useful for instance for @overload or Protocols.
-            if self.previous_line.is_stub_def and not user_had_newline:
+            if (
+                self.previous_line.is_stub_def
+                and not user_had_newline
+                and (
+                    Preview.blank_line_after_stub_method not in self.mode
+                    or self.previous_line.depth == current_line.depth
+                )
+            ):
                 newlines = 0
         if comment_to_add_newlines is not None:
             previous_block = comment_to_add_newlines.previous_block
diff --git a/src/black/mode.py b/src/black/mode.py
index f40053e6785..ca90460904b 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -269,6 +269,7 @@ class Preview(Enum):
     remove_redundant_unpacking_parentheses = auto()
     fix_magic_trailing_comma_trailer_split = auto()
     keep_dict_keys_with_operators = auto()
+    blank_line_after_stub_method = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index 862fea02bc9..87fbc4819d1 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -98,7 +98,8 @@
           "normalize_tstring_prefix",
           "remove_redundant_unpacking_parentheses",
           "fix_magic_trailing_comma_trailer_split",
-          "keep_dict_keys_with_operators"
+          "keep_dict_keys_with_operators",
+          "blank_line_after_stub_method"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
```

## 5. Test patch (1 fail-to-pass, 253 pass-to-pass tests)

```diff
diff --git a/tests/data/cases/blank_line_after_stub_method.py b/tests/data/cases/blank_line_after_stub_method.py
new file mode 100644
index 00000000000..379252d84e5
--- /dev/null
+++ b/tests/data/cases/blank_line_after_stub_method.py
@@ -0,0 +1,52 @@
+# flags: --preview
+
+class Foo:
+    def test(): ...
+class Bar:
+    pass
+
+class Protocol:
+    def first(): ...
+    def second(): ...
+@decorator
+class Decorated:
+    def method(): ...
+def outside():
+    pass
+
+class Outer:
+    class Inner:
+        def method(): ...
+    class Sibling:
+        pass
+
+# output
+
+class Foo:
+    def test(): ...
+
+
+class Bar:
+    pass
+
+
+class Protocol:
+    def first(): ...
+    def second(): ...
+
+
+@decorator
+class Decorated:
+    def method(): ...
+
+
+def outside():
+    pass
+
+
+class Outer:
+    class Inner:
+        def method(): ...
+
+    class Sibling:
+        pass
```
