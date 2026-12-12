# psf__black-5448

- repo: `psf/black`, created: 2026-09-28, base_commit: `f65a19b46a35`
- PR: https://github.com/psf/black/pull/5448
- issue: https://github.com/psf/black/issues/3268
- FAIL_TO_PASS: 1 tests, PASS_TO_PASS: 251 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Trailing comma gives newline on wrong expressions
**Describe the bug**

Black in some cases put the wrong parts on separate lines when having a trailing comma.

For example this:

```python
assert foo(1, 2, 3,)[
    0
] == {'bar': 'baz'}
```

Expected result was something like:

```python
assert foo( 
   1,
   2,
   3,
)[0] == {'bar': 'baz'}
```

**To Reproduce**

Minimal example:
```python
a = [1,][2]()
b = [1,][2](3)
```

Expected:
```python
a = [
    1,
][2]()
b = [
    1,
][2](3)
```

Actual result:
```python
a = [
    1,
][2]()
b = [1,][
    2
](3)
```

**Environment**

- Black's version: 22.8.0 (and main)
- OS and Python version: Mac

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 87b2c79c228..c5fc692d58c 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -88,6 +88,8 @@
 
 <!-- Changes that affect Black's preview style -->
 
+- Split only the brackets holding a magic trailing comma when more trailers follow them,
+  so `[1,][2](3)` no longer also splits inside `[2]` (#5448)
 - Keep dictionary keys containing operators together on one line when the value can be
   wrapped onto a new line (#5435)
 - Split long stringified return annotations even when the function has parameters
diff --git a/docs/the_black_code_style/future_style.md b/docs/the_black_code_style/future_style.md
index b0f8d800f13..0cfe81bb893 100644
--- a/docs/the_black_code_style/future_style.md
+++ b/docs/the_black_code_style/future_style.md
@@ -52,6 +52,9 @@ Currently, the following features are included in the preview style:
 - `remove_redundant_unpacking_parentheses`: Remove redundant parentheses around
   individual variables in unpacking targets.
   ([see below](labels/remove-redundant-unpacking-parentheses))
+- `fix_magic_trailing_comma_trailer_split`: When a magic trailing comma forces a line to
+  split, split only at the brackets holding that comma. Trailers after them, such as
+  `[1,][2](3)`, stay on the closing line.
 - `keep_dict_keys_with_operators`: Keep dictionary keys containing operators together on
   one line when the value can be wrapped onto a new line.
   ([see below](labels/keep-dict-keys-with-operators))
diff --git a/src/black/linegen.py b/src/black/linegen.py
index e7a1da6546b..b7d7b501bbf 100644
--- a/src/black/linegen.py
+++ b/src/black/linegen.py
@@ -1021,6 +1021,7 @@ def right_hand_split_with_omits(
     content), meaning the trailers get glued together to split on another
     bracket pair instead.
     """
+    fallback_omit: set[LeafID] | None = None
     for omit in generate_trailers_to_omit(line, mode.line_length):
         lines = list(right_hand_split(line, mode, features, omit=omit))
         # Note: this check is only able to figure out if the first line of the
@@ -1030,9 +1031,24 @@ def right_hand_split_with_omits(
         if is_line_short_enough(lines[0], mode=mode) or (
             omit and _over_length_only_due_to_subscript_comment(lines[0], mode)
         ):
+            if (
+                Preview.fix_magic_trailing_comma_trailer_split in mode
+                and line.magic_trailing_comma
+                and lines[0].magic_trailing_comma
+            ):
+                # The head still has to explode on its magic trailing comma, so
+                # splitting this trailer too is wasted. Prefer a later omit that
+                # splits on the magic trailing comma's own brackets.
+                if fallback_omit is None:
+                    fallback_omit = set(omit)
+                continue
             yield from lines
             return
 
+    if fallback_omit is not None:
+        yield from right_hand_split(line, mode, features, omit=fallback_omit)
+        return
+
     # All splits failed, best effort split with no omits.
     # This mostly happens to multiline strings that are by definition
     # reported as not fitting a single line, as well as lines that contain
diff --git a/src/black/mode.py b/src/black/mode.py
index 1201fc7b303..f40053e6785 100644
--- a/src/black/mode.py
+++ b/src/black/mode.py
@@ -267,6 +267,7 @@ class Preview(Enum):
     remove_redundant_generator_parentheses = auto()
     normalize_tstring_prefix = auto()
     remove_redundant_unpacking_parentheses = auto()
+    fix_magic_trailing_comma_trailer_split = auto()
     keep_dict_keys_with_operators = auto()
 
 
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index 110bd7054cf..862fea02bc9 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -97,6 +97,7 @@
           "remove_redundant_generator_parentheses",
           "normalize_tstring_prefix",
           "remove_redundant_unpacking_parentheses",
+          "fix_magic_trailing_comma_trailer_split",
           "keep_dict_keys_with_operators"
         ]
       },
```

## 3. Test patch

```diff
diff --git a/tests/data/cases/preview_magic_trailing_comma_trailer_split.py b/tests/data/cases/preview_magic_trailing_comma_trailer_split.py
new file mode 100644
index 00000000000..5cc5fd62f15
--- /dev/null
+++ b/tests/data/cases/preview_magic_trailing_comma_trailer_split.py
@@ -0,0 +1,26 @@
+# flags: --preview
+a = [1,][2]()
+b = [1,][2](3)
+c = foo(1,)[2](3)
+d = foo(1,)[2][3]
+e = foo(1, [2,])(3)
+
+# output
+a = [
+    1,
+][2]()
+b = [
+    1,
+][2](3)
+c = foo(
+    1,
+)[2](3)
+d = foo(
+    1,
+)[2][3]
+e = foo(
+    1,
+    [
+        2,
+    ],
+)(3)
```

## 4. FAIL_TO_PASS tests

- `tests/test_format.py::test_simple_format[preview_magic_trailing_comma_trailer_split]`
