# psf__black-5425

- repo: `psf/black`, created: 2026-09-22, base_commit: `6aaae16d2fbb`
- PR: https://github.com/psf/black/pull/5425
- issue: https://github.com/psf/black/issues/5185
- issue: https://github.com/psf/black/issues/5424
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 242 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Fix normalize_string_prefix not lowercasing uppercase T t-string prefix
### Description

`normalize_string_prefix` is documented to "make all string prefixes lowercase", and it already normalises `F`→`f` and `B`→`b`. However, when t-string support was added in #4805 the `T`→`t` normalisation was accidentally omitted.

**Bug:** Black leaves `T"..."` unchanged instead of normalising it to `t"..."`:

```python
# Before (Black ≥ 26.5 with --target-version py314)
T"hello"   →   T"hello"   # wrong — should be t"hello"
RT"hello"  →   RT"hello"  # wrong — should be Rt"hello"
rT"hello"  →   rT"hello"  # wrong — should be rt"hello"
```

**Fix:** Add a single `.replace("T", "t")` step to the existing chain in `normalize_string_prefix`.

**Verification:**

```
$ pytest tests/test_format.py -k pep_750 -v
PASSED  tests/test_format.py::test_simple_format[pep_750]
```

> AI-assisted: this PR was prepared with the help of an AI coding tool.

### Checklist - did you ...

- [x] Implement any code style changes under the `--preview` style, following the stability policy?
- [x] Add an entry in `CHANGES.md` if necessary?
- [x] Add / update tests if necessary?
- [x] Add new / update outdated documentation?
Fix normalize_string_prefix not lowercasing uppercase T t-string prefix
`normalize_string_prefix` is documented to "make all string prefixes lowercase", and it already normalises `F`→`f` and `B`→`b`. However, when t-string support was added in #4805 the `T`→`t` normalisation was accidentally omitted.

**Bug:** Black leaves `T"..."` unchanged instead of normalising it to `t"..."`:

```python
# Before (Black ≥ 26.5 with --target-version py314)
T"hello"   →   T"hello"   # wrong — should be t"hello"
RT"hello"  →   RT"hello"  # wrong — should be Rt"hello"
rT"hello"  →   rT"hello"  # wrong — should be rt"hello"
```

**Fix:** Add a single `.replace("T", "t")` step to the existing chain in `normalize_string_prefix`.

_Originally posted by @JSap0914 in https://github.com/psf/black/pull/5185#issue-4681355700_

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 85edf87ef67..76b55c514e0 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -79,6 +79,7 @@
 
 <!-- Changes that affect Black's preview style -->
 
+- Normalize uppercase `T` prefixes on t-strings to lowercase under `--preview` (#5425)
 - Remove redundant parentheses around generator expressions (#5304)
 - Preserve two blank lines before a top-level class starting inside a `# fmt: off` block
   after an import (#5238)
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index b02694c5cbc..f36d1e2c0f5 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -13,6 +13,8 @@ experimental, feedback and issue reports are highly encouraged!
 
 Currently, the following features are included in the preview style:
 
+- `normalize_tstring_prefix`: Lowercase the `T` prefix of t-strings (for example,
+  `T"hello"` becomes `t"hello"`).
 - `wrap_comprehension_in`: Wrap the `in` clause of list and dictionary comprehensions
   across lines if it would otherwise exceed the maximum line length.
   ([see below](labels/wrap-comprehension-in))
diff --git a/src/black/linegen.py b/src/black/linegen.py
index 20f85dc8d59..2b995b596d2 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -513,7 +513,7 @@ def visit_STRING(self, leaf: Leaf) -> Iterator[Line]:
             # We're ignoring docstrings with backslash newline escapes because changing
             # indentation of those changes the AST representation of the code.
             if self.mode.string_normalization:
-                docstring = normalize_string_prefix(leaf.value)
+                docstring = normalize_string_prefix(leaf.value, self.mode)
                 # We handle string normalization at the end of this method, but since
                 # what we do right now acts differently depending on quote style (ex.
                 # see padding logic below), there's a possibility for unstable
@@ -590,7 +590,7 @@ def visit_STRING(self, leaf: Leaf) -> Iterator[Line]:
                 leaf.value = prefix + quote + docstring + quote
 
         if self.mode.string_normalization and leaf.type == token.STRING:
-            leaf.value = normalize_string_prefix(leaf.value)
+            leaf.value = normalize_string_prefix(leaf.value, self.mode)
             leaf.value = normalize_string_quotes(leaf.value)
         yield from self.visit_default(leaf)
 
@@ -682,7 +682,7 @@ def visit_tstring(self, node: Node) -> Iterator[Line]:
         # )
 
         # if not is_docstring(node, self.mode):
-        #     prefix = normalize_string_prefix(prefix)
+        #     prefix = normalize_string_prefix(prefix, self.mode)
 
         # assert quote == fstring_end.value
 
diff --git a/src/black/mode.py b/src/black/mode.py
index 4860274ea3e..e5e62415790 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -265,6 +265,7 @@ class Preview(Enum):
     parenthesize_tuple_in_yield = auto()
     fmt_off_class_blank_lines = auto()
     remove_redundant_generator_parentheses = auto()
+    normalize_tstring_prefix = auto()
 
 
 UNSTABLE_FEATURES: set[Preview] = {
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index acf5bb0f62a..155ead0ef22 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -94,7 +94,8 @@
           "hug_comparator",
           "parenthesize_tuple_in_yield",
           "fmt_off_class_blank_lines",
-          "remove_redundant_generator_parentheses"
+          "remove_redundant_generator_parentheses",
+          "normalize_tstring_prefix"
         ]
       },
       "description": "Enable specific features included in the `--unstable` style. Requires `--preview`. No compatibility guarantees are provided on the behavior or existence of any unstable features."
diff --git a/src/black/strings.py b/src/black/strings.py
index 4ce21c5345f..a47728464b2 100644
--- a/src/black/strings.py
+++ b/src/black/strings.py
@@ -9,6 +9,7 @@
 from typing import Final
 
 from black._width_table import WIDTH_TABLE
+from black.mode import Mode, Preview
 from blib2to3.pytree import Leaf
 
 STRING_PREFIX_CHARS: Final = "fturbFTURB"  # All possible string prefix characters.
@@ -142,7 +143,7 @@ def assert_is_leaf_string(string: str) -> None:
     ), f"{set(string[:quote_idx])} is NOT a subset of {set(STRING_PREFIX_CHARS)}."
 
 
-def normalize_string_prefix(s: str) -> str:
+def normalize_string_prefix(s: str, mode: Mode) -> str:
     """Make all string prefixes lowercase."""
     match = STRING_PREFIX_RE.match(s)
     assert match is not None, f"failed to match string {s!r}"
@@ -154,6 +155,8 @@ def normalize_string_prefix(s: str) -> str:
         .replace("u", "")
     )
 
+    if Preview.normalize_tstring_prefix in mode:
+        new_prefix = new_prefix.replace("T", "t")
     # Python syntax guarantees max 2 prefixes and that one of them is "r"
     if len(new_prefix) == 2 and new_prefix[0].lower() != "r":
         new_prefix = new_prefix[::-1]
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/tstring_prefix_preview.py b/tests/data/cases/tstring_prefix_preview.py
new file mode 100644
index 00000000000..213c16a8de3
--- /dev/null
+++ b/tests/data/cases/tstring_prefix_preview.py
@@ -0,0 +1,23 @@
+# flags: --minimum-version=3.14 --preview
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
+
+# output
+x = t"Text {name}"
+x = t"Text {name}"
+x = Rt"Text {name}"
+x = Rt"Text {name}"
+x = rt"Text {name}"
+x = rt"Text {name}"
+x = Rt"Text {name}"
+x = Rt"Text {name}"
+x = rt"Text {name}"
+x = rt"Text {name}"
diff --git a/tests/data/cases/tstring_prefix_skip.py b/tests/data/cases/tstring_prefix_skip.py
new file mode 100644
index 00000000000..2c3ae5ac22a
--- /dev/null
+++ b/tests/data/cases/tstring_prefix_skip.py
@@ -0,0 +1,23 @@
+# flags: --minimum-version=3.14 --preview --skip-string-normalization
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
+
+# output
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
diff --git a/tests/data/cases/tstring_prefix_stable.py b/tests/data/cases/tstring_prefix_stable.py
new file mode 100644
index 00000000000..2f7698c8012
--- /dev/null
+++ b/tests/data/cases/tstring_prefix_stable.py
@@ -0,0 +1,23 @@
+# flags: --minimum-version=3.14
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = TR"Text {name}"
+x = tR"Text {name}"
+x = Tr"Text {name}"
+x = tr"Text {name}"
+
+# output
+x = T"Text {name}"
+x = t"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
+x = RT"Text {name}"
+x = Rt"Text {name}"
+x = rT"Text {name}"
+x = rt"Text {name}"
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[tstring_prefix_preview]`
