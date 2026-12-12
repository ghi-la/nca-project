# psf__black-5637

- repo: `psf/black`, created: 2026-10-29, base_commit: `2231c3877d62`
- PR: https://github.com/psf/black/pull/5637
- issue: https://github.com/psf/black/issues/2424
- FAIL_TO_PASS: 3 tests, PASS_TO_PASS: 218 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Have a warning when the user tries to reformat root.
**Is your feature request related to a problem? Please describe.**
The `.` and `/` characters are very close together, and this can lead to accidentally reformatting from the wrong directory.
<!-- A clear and concise description of what the problem is.
e.g. I'm always frustrated when [...] -->

**Describe the solution you'd like**
@ichard26 suggested to have a warning like with `rm -rf /`, and I agree with this suggestion.
<!-- A clear and concise description of what you want to
happen. -->

**Describe alternatives you've considered**

<!-- A clear and concise description of any
alternative solutions or features you've considered. -->

**Additional context**

<!-- Add any other context or screenshots about the feature request
here. -->

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index 01d561df813..247617b153c 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -131,6 +131,9 @@
 
 <!-- Changes to Black's terminal output and error messages -->
 
+- Emit a warning when an explicitly supplied source directory is the filesystem root
+  (#5637)
+
 - Write the content of a file passed through stdin that is excluded with
   `--force-exclude` back unchanged, retaining line endings and non-UTF-8 files (#5530)
 - Fix `--check` passing when formatting multiple files is interrupted with Ctrl+C or
diff --git a/src/black/__init__.py b/src/black/__init__.py
index 1b790638a06..22d227ef1e1 100644
--- a/src/black/__init__.py
+++ b/src/black/__init__.py
@@ -44,6 +44,7 @@
     find_user_pyproject_toml,
     gen_python_files,
     get_gitignore,
+    is_filesystem_root,
     parse_pyproject_toml,
     path_is_excluded,
     resolves_outside_root_or_cannot_stat,
@@ -627,6 +628,15 @@ def main(
     )
     ctx.obj["root"] = root
 
+    if code is None:
+        for source in src:
+            if source != "-" and is_filesystem_root(Path(source)):
+                err(
+                    "Warning: formatting the filesystem root can affect files "
+                    "outside your project."
+                )
+                break
+
     if (
         code is None
         and root is None
diff --git a/src/black/files.py b/src/black/files.py
index a95c820c560..dcdd74eea46 100644
--- a/src/black/files.py
+++ b/src/black/files.py
@@ -77,6 +77,15 @@ def find_project_root(
     return _find_project_root_cached(resolved_srcs)
 
 
+def is_filesystem_root(path: Path) -> bool:
+    """Return whether ``path`` resolves to the root of its filesystem."""
+    try:
+        resolved = path.resolve()
+    except (OSError, RuntimeError):
+        return False
+    return resolved == resolved.parent
+
+
 @lru_cache
 def _find_project_root_cached(srcs: tuple[str, ...]) -> tuple[Path | None, str | None]:
     path_srcs = [Path(src) for src in srcs]
```

## 3. Test patch

```diff
diff --git a/tests/test_black.py b/tests/test_black.py
index e4904804de6..16585418f16 100644
--- a/tests/test_black.py
+++ b/tests/test_black.py
@@ -2156,6 +2156,58 @@ def test_find_project_root_no_common_parent(self) -> None:
                 (None, None),
             )
 
+    def test_is_filesystem_root(self) -> None:
+        root = Path("/").resolve()
+        self.assertTrue(black.files.is_filesystem_root(root))
+        self.assertTrue(black.files.is_filesystem_root(Path("/")))
+        with TemporaryDirectory() as workspace:
+            self.assertFalse(black.files.is_filesystem_root(Path(workspace)))
+            self.assertFalse(
+                black.files.is_filesystem_root(Path(workspace) / "file.py")
+            )
+
+    @pytest.mark.incompatible_with_mypyc
+    def test_is_filesystem_root_error_handling(self) -> None:
+        with patch.object(Path, "resolve", side_effect=OSError("permission denied")):
+            self.assertFalse(black.files.is_filesystem_root(Path("/")))
+        with patch.object(Path, "resolve", side_effect=RuntimeError("symlink loop")):
+            self.assertFalse(black.files.is_filesystem_root(Path("/")))
+
+    @pytest.mark.incompatible_with_mypyc
+    def test_warn_on_reformatting_root(self) -> None:
+        runner = BlackRunner()
+        root_path = str(Path("/").resolve())
+        with patch("black.get_sources", return_value=set()):
+            result = runner.invoke(black.main, [root_path])
+            self.assertIn(
+                "Warning: formatting the filesystem root can affect files outside your"
+                " project.",
+                result.stderr,
+            )
+            result_multi = runner.invoke(black.main, [root_path, root_path])
+            self.assertEqual(
+                result_multi.stderr.count(
+                    "Warning: formatting the filesystem root can affect files outside"
+                    " your project."
+                ),
+                1,
+            )
+
+        with TemporaryDirectory() as workspace:
+            result = runner.invoke(black.main, [workspace])
+            self.assertNotIn(
+                "Warning: formatting the filesystem root can affect files outside your"
+                " project.",
+                result.stderr,
+            )
+
+        result = runner.invoke(black.main, ["-"], input=b"x = 1\n")
+        self.assertNotIn(
+            "Warning: formatting the filesystem root can affect files outside your"
+            " project.",
+            result.stderr,
+        )
+
     @pytest.mark.incompatible_with_mypyc
     @patch("black.files.find_user_pyproject_toml")
     def test_find_pyproject_toml_no_common_parent(
```

## 4. FAIL_TO_PASS tests

- `tests/test_black.py::BlackTestCase::test_is_filesystem_root`
- `tests/test_black.py::BlackTestCase::test_is_filesystem_root_error_handling`
- `tests/test_black.py::BlackTestCase::test_warn_on_reformatting_root`
