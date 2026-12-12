# psf__black-5433

- repo: `psf/black`, created: 2026-09-24, base_commit: `f4f6cd9becda`
- PR: https://github.com/psf/black/pull/5433
- issue: https://github.com/psf/black/issues/5174
- FAIL_TO_PASS: 28 tests, PASS_TO_PASS: 159 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Allow cache dir configuration via command-line argument
**Is your feature request related to a problem? Please describe.**

I work with a monorepo, and all my Python-related tools have their cache directories under `python/out/{tool_name}/cache`. I've configured my usages of black with the `BLACK_CACHE_DIR` environment variable appropriately (IDE run configurations, for instance).

Recently, I've added black as a pre-commit hook. Unfortunately, this has made it start writing its cache directory on the project root. I've browsed the issues of pre-commit, and the author seems _pretty adamant_ about **not** introducing an `env` configuration option at the hook level (for some valid reasons, might I add).

**Describe the solution you'd like**

I would like Black to accept the path it should use for its cache directory as a command-line argument. It should probably take precedence over the environment variable, in accordance with how the `BLACK_NUM_WORKERS/--workers` pair currently operates. Additionally, this might make the `--no-cache-dir` option “redundant”, if the new option is configured to interpret an empty path string as “do not attempt to read/write to the cache”.

**Describe alternatives you've considered**

I've conceded to using `--no-cache-dir` as an extra argument when running black as a pre-commit hook. Alternative solutions, such as using a custom binary or maybe altering the git hook that pre-commit runs with, seem either too error-prone or difficult to propagate throughout a team strictly via VCS (but I'm open to suggestions!).

## 2. Gold patch

```diff
diff --git a/CHANGES.md b/CHANGES.md
index ab4cbf6505d..8b9ec926eee 100644
--- a/CHANGES.md
+++ b/CHANGES.md
@@ -28,6 +28,8 @@
 
 <!-- Changes to how Black can be configured -->
 
+- Add `--cache-dir` to configure the cache directory from the command line (#5433)
+
 ### Packaging
 
 <!-- Changes to how Black is packaged, such as dependency requirements -->
diff --git a/docs/usage_and_configuration/file_collection_and_discovery.md b/docs/usage_and_configuration/file_collection_and_discovery.md
index 6d17f4d5413..330e1fef987 100644
--- a/docs/usage_and_configuration/file_collection_and_discovery.md
+++ b/docs/usage_and_configuration/file_collection_and_discovery.md
@@ -22,19 +22,22 @@ run. The file is non-portable. The standard location on common operating systems
 `file-mode` is an int flag that determines whether the file was formatted as 3.6+ only,
 as .pyi, and whether string normalization was omitted.
 
-To override the location of these files on all systems, set the environment variable
-`BLACK_CACHE_DIR` to the preferred location. Alternatively on macOS and Linux, set
-`XDG_CACHE_HOME` to your preferred location. For example, if you want to put the cache
-in the directory you're running _Black_ from, set `BLACK_CACHE_DIR=.cache/black`.
-_Black_ will then write the above files to `.cache/black`. Note that `BLACK_CACHE_DIR`
-will take precedence over `XDG_CACHE_HOME` if both are set.
+To override the location of these files on all systems, pass `--cache-dir` or set the
+environment variable `BLACK_CACHE_DIR` to the preferred location. Alternatively on macOS
+and Linux, set `XDG_CACHE_HOME` to your preferred location. For example, if you want to
+put the cache in the directory you're running _Black_ from, pass
+`--cache-dir=.cache/black` or set `BLACK_CACHE_DIR=.cache/black`. _Black_ will then
+write the above files to `.cache/black`. The command-line option takes precedence over
+`BLACK_CACHE_DIR`, which takes precedence over `XDG_CACHE_HOME`.
 
 ### Disabling the cache with --no-cache
 
 If you need Black to always perform a fresh analysis and not consult or update the
 on-disk cache, use the `--no-cache` flag. When provided, Black will neither read from
 nor write to the per-user cache. This is useful for debugging, for CI runs where you
-want a deterministic fresh run, or when you suspect cache corruption.
+want a deterministic fresh run, or when you suspect cache corruption. If combined with
+`--cache-dir`, `--no-cache` takes precedence and the specified cache directory is not
+created or used.
 
 Example:
 
diff --git a/docs/usage_and_configuration/the_basics.md b/docs/usage_and_configuration/the_basics.md
index 35c5c48f1e7..dfc31f6cab2 100644
--- a/docs/usage_and_configuration/the_basics.md
+++ b/docs/usage_and_configuration/the_basics.md
@@ -235,7 +235,13 @@ Do not consult or update Black's per-user cache during this run. When `--no-cach
 specified, Black will perform fresh analysis for all files and will neither read from
 nor write to the cache. This is helpful for reproducing formatting results from a clean
 run, debugging cache-related issues, or ensuring CI executes a fresh formatting analysis
-every time.
+every time. If combined with `--cache-dir`, `--no-cache` takes precedence and the
+specified cache directory is not created or used.
+
+#### `--cache-dir`
+
+Store Black's cache in the specified directory. This option takes precedence over the
+`BLACK_CACHE_DIR` environment variable.
 
 #### `--color` / `--no-color`
 
diff --git a/src/black/__init__.py b/src/black/__init__.py
index 16481b84dc9..37cb46f6f50 100644
--- a/src/black/__init__.py
+++ b/src/black/__init__.py
@@ -27,8 +27,9 @@
 from pathspec import GitIgnoreSpec
 from pathspec.patterns.gitignore import GitIgnorePatternError
 
+import black.cache as cache_module
 from _black_version import version as __version__
-from black.cache import Cache
+from black.cache import Cache, get_cache_dir
 from black.comments import normalize_fmt_off
 from black.const import (
     DEFAULT_EXCLUDES,
@@ -79,6 +80,7 @@
     sanitized_lines,
 )
 from black.report import Changed, NothingChanged, Report
+from blib2to3 import pygram
 from blib2to3.pgen2 import token
 from blib2to3.pytree import Leaf, Node
 
@@ -543,12 +545,17 @@ def validate_regex(
     callback=read_pyproject_toml,
     help="Read configuration options from a configuration file.",
 )
+@click.option(
+    "--cache-dir",
+    type=click.Path(file_okay=False, path_type=Path),
+    help="Store the cache in this directory. Takes precedence over BLACK_CACHE_DIR.",
+)
 @click.option(
     "--no-cache",
     is_flag=True,
     help=(
         "Skip reading and writing the cache, forcing Black to reformat all"
-        " included files."
+        " included files. Overrides --cache-dir."
     ),
 )
 @click.pass_context
@@ -582,6 +589,7 @@ def main(
     workers: int | None,
     src: tuple[str, ...],
     config: str | None,
+    cache_dir: Path | None,
     no_cache: bool,
 ) -> None:
     """The uncompromising code formatter."""
@@ -676,6 +684,29 @@ def main(
         ctx.exit(1)
 
     write_back = WriteBack.from_configuration(check=check, diff=diff, color=color)
+    if cache_dir is None:
+        cache_dir = cache_module.CACHE_DIR
+    else:
+        if (
+            not cache_dir.is_absolute()
+            and ctx.get_parameter_source("cache_dir") == ParameterSource.DEFAULT_MAP
+            and config is not None
+        ):
+            cache_dir = Path(config).resolve().parent / cache_dir
+        cache_dir = get_cache_dir(cache_dir)
+    if not no_cache:
+        try:
+            cache_dir.mkdir(parents=True, exist_ok=True)
+        except OSError as e:
+            no_cache = True
+            if verbose:
+                out(
+                    f"Unable to use cache directory `{cache_dir}`: {e}. "
+                    "Disabling the cache.",
+                    fg="blue",
+                )
+    if not no_cache:
+        pygram.initialize(cache_dir)
     if target_version:
         versions = set(target_version)
     else:
@@ -766,6 +797,7 @@ def main(
                 report=report,
                 lines=lines,
                 no_cache=no_cache,
+                cache_dir=cache_dir,
             )
         else:
             from black.concurrency import reformat_many
@@ -781,6 +813,7 @@ def main(
                 report=report,
                 workers=workers,
                 no_cache=no_cache,
+                cache_dir=cache_dir,
             )
 
     if verbose or not quiet:
@@ -944,6 +977,7 @@ def reformat_one(
     *,
     lines: Collection[tuple[int, int]] = (),
     no_cache: bool = False,
+    cache_dir: Path | None = None,
 ) -> None:
     """Reformat a single file under `src` without spawning child processes.
 
@@ -973,7 +1007,12 @@ def reformat_one(
             ):
                 changed = Changed.YES
         else:
-            cache = None if no_cache else Cache.read(mode)
+            if no_cache:
+                cache = None
+            elif cache_dir is None:
+                cache = Cache.read(mode)
+            else:
+                cache = Cache.read(mode, cache_dir)
             if cache is not None and write_back not in (
                 WriteBack.DIFF,
                 WriteBack.COLOR_DIFF,
diff --git a/src/black/cache.py b/src/black/cache.py
index 39d6cb3eb55..2d28769f561 100644
--- a/src/black/cache.py
+++ b/src/black/cache.py
@@ -28,19 +28,20 @@ class FileData(NamedTuple):
     hash: str
 
 
-def get_cache_dir() -> Path:
+def get_cache_dir(cache_dir: Path | None = None) -> Path:
     """Get the cache directory used by black.
 
-    Users can customize this directory on all systems using `BLACK_CACHE_DIR`
-    environment variable. By default, the cache directory is the user cache directory
-    under the black application.
+    Users can customize this directory directly or, on all systems, using the
+    `BLACK_CACHE_DIR` environment variable. By default, the cache directory is the
+    user cache directory under the black application.
 
     This result is immediately set to a constant `black.cache.CACHE_DIR` as to avoid
     repeated calls.
     """
     # NOTE: Function mostly exists as a clean way to test getting the cache directory.
     default_cache_dir = user_cache_dir("black")
-    cache_dir = Path(os.environ.get("BLACK_CACHE_DIR", default_cache_dir))
+    if cache_dir is None:
+        cache_dir = Path(os.environ.get("BLACK_CACHE_DIR", default_cache_dir))
     cache_dir = cache_dir / __version__
     return cache_dir
 
@@ -48,8 +49,8 @@ def get_cache_dir() -> Path:
 CACHE_DIR = get_cache_dir()
 
 
-def get_cache_file(mode: Mode) -> Path:
-    return CACHE_DIR / f"cache.{mode.get_cache_key()}.pickle"
+def get_cache_file(mode: Mode, cache_dir: Path) -> Path:
+    return cache_dir / f"cache.{mode.get_cache_key()}.pickle"
 
 
 @dataclass
@@ -59,13 +60,13 @@ class Cache:
     file_data: dict[str, FileData] = field(default_factory=dict)
 
     @classmethod
-    def read(cls, mode: Mode) -> Self:
+    def read(cls, mode: Mode, cache_dir: Path = CACHE_DIR) -> Self:
         """Read the cache if it exists and is well-formed.
 
         If it is not well-formed, the call to write later should
         resolve the issue.
         """
-        cache_file = get_cache_file(mode)
+        cache_file = get_cache_file(mode, cache_dir)
         try:
             exists = cache_file.exists()
         except OSError as e:
@@ -142,7 +143,7 @@ def write(self, sources: Iterable[Path]) -> None:
             **{str(src.resolve()): Cache.get_file_data(src) for src in sources}
         )
         try:
-            CACHE_DIR.mkdir(parents=True, exist_ok=True)
+            self.cache_file.parent.mkdir(parents=True, exist_ok=True)
             with tempfile.NamedTemporaryFile(
                 dir=str(self.cache_file.parent), delete=False
             ) as f:
diff --git a/src/black/concurrency.py b/src/black/concurrency.py
index 198dbbd2189..9953030cf04 100644
--- a/src/black/concurrency.py
+++ b/src/black/concurrency.py
@@ -86,6 +86,7 @@ def reformat_many(
     report: Report,
     workers: int | None,
     no_cache: bool = False,
+    cache_dir: Path | None = None,
 ) -> None:
     """Reformat multiple files using a ProcessPoolExecutor."""
 
@@ -143,6 +144,7 @@ def reformat_many(
                 loop=loop,
                 executor=executor,
                 no_cache=no_cache,
+                cache_dir=cache_dir,
             )
         )
     finally:
@@ -163,6 +165,7 @@ async def schedule_formatting(
     loop: asyncio.AbstractEventLoop,
     executor: Executor,
     no_cache: bool = False,
+    cache_dir: Path | None = None,
 ) -> None:
     """Run formatting of `sources` in parallel using the provided `executor`.
 
@@ -171,7 +174,12 @@ async def schedule_formatting(
     `write_back`, `fast`, and `mode` options are passed to
     :func:`format_file_in_place`.
     """
-    cache = None if no_cache else Cache.read(mode)
+    if no_cache:
+        cache = None
+    elif cache_dir is None:
+        cache = Cache.read(mode)
+    else:
+        cache = Cache.read(mode, cache_dir)
     if cache is not None and write_back not in (
         WriteBack.DIFF,
         WriteBack.COLOR_DIFF,
diff --git a/src/black/nodes.py b/src/black/nodes.py
index 43cf850209d..1c140586638 100644
--- a/src/black/nodes.py
+++ b/src/black/nodes.py
@@ -7,14 +7,14 @@
 
 from mypy_extensions import mypyc_attr
 
-from black.cache import CACHE_DIR
 from black.mode import Mode, Preview
 from black.strings import get_string_prefix, has_triple_quotes
 from blib2to3 import pygram
 from blib2to3.pgen2 import token
 from blib2to3.pytree import NL, Leaf, Node, type_repr
 
-pygram.initialize(CACHE_DIR)
+# The CLI cache directory is not known until Click parses the command line.
+pygram.initialize(save=False)
 syms: Final = pygram.python_symbols
 
 
diff --git a/src/black/resources/black.schema.json b/src/black/resources/black.schema.json
index d313bc397c8..09dedf0965e 100644
--- a/src/black/resources/black.schema.json
+++ b/src/black/resources/black.schema.json
@@ -160,9 +160,13 @@
       "description": "Emit messages about files that were not changed or were ignored due to exclusion patterns. If Black is using a configuration file, a message detailing which one it is using will be emitted.",
       "default": false
     },
+    "cache-dir": {
+      "type": "string",
+      "description": "Store the cache in this directory. Takes precedence over BLACK_CACHE_DIR."
+    },
     "no-cache": {
       "type": "boolean",
-      "description": "Skip reading and writing the cache, forcing Black to reformat all included files.",
+      "description": "Skip reading and writing the cache, forcing Black to reformat all included files. Overrides --cache-dir.",
       "default": false
     }
   }
diff --git a/src/blib2to3/pgen2/driver.py b/src/blib2to3/pgen2/driver.py
index 104294cd8da..0a684f43453 100644
--- a/src/blib2to3/pgen2/driver.py
+++ b/src/blib2to3/pgen2/driver.py
@@ -294,14 +294,14 @@ def _newer(a: str, b: str) -> bool:
 
 
 def load_packaged_grammar(
-    grammar_source: str, cache_dir: Path | None = None
+    grammar_source: str, cache_dir: Path | None = None, *, save: bool = True
 ) -> grammar.Grammar:
     """Loads a grammar by doing `load_grammar(grammar_source)`.
     This facilitates using a packaged grammar file when needed but preserves
     load_grammar's automatic regeneration behavior when possible.
     """
     gp = _generate_pickle_name(grammar_source, cache_dir) if cache_dir else None
-    return load_grammar(grammar_source, gp=gp)
+    return load_grammar(grammar_source, gp=gp, save=save)
 
 
 def main(*args: str) -> bool:
diff --git a/src/blib2to3/pygram.py b/src/blib2to3/pygram.py
index 29a2c3f5e9a..810f6a1ca28 100644
--- a/src/blib2to3/pygram.py
+++ b/src/blib2to3/pygram.py
@@ -167,7 +167,9 @@ class _pattern_symbols(Symbols):
 pattern_symbols: _pattern_symbols
 
 
-def initialize(cache_dir: Union[str, "os.PathLike[str]", None] = None) -> None:
+def initialize(
+    cache_dir: Union[str, "os.PathLike[str]", None] = None, *, save: bool = True
+) -> None:
     global python_grammar
     global python_grammar_async_keywords
     global python_grammar_soft_keywords
@@ -181,7 +183,7 @@ def initialize(cache_dir: Union[str, "os.PathLike[str]", None] = None) -> None:
         os.path.dirname(__file__), "PatternGrammar.txt"
     )
 
-    python_grammar = driver.load_packaged_grammar(_GRAMMAR_FILE, cache_dir)
+    python_grammar = driver.load_packaged_grammar(_GRAMMAR_FILE, cache_dir, save=save)
     assert "print" not in python_grammar.keywords
     assert "exec" not in python_grammar.keywords
 
@@ -203,5 +205,7 @@ def initialize(cache_dir: Union[str, "os.PathLike[str]", None] = None) -> None:
     python_grammar_soft_keywords.soft_keywords = soft_keywords
     python_grammar_soft_keywords.version = (3, 10)
 
-    pattern_grammar = driver.load_packaged_grammar(_PATTERN_GRAMMAR_FILE, cache_dir)
+    pattern_grammar = driver.load_packaged_grammar(
+        _PATTERN_GRAMMAR_FILE, cache_dir, save=save
+    )
     pattern_symbols = _pattern_symbols(pattern_grammar)
```

## 3. Test patch

```diff
diff --git a/tests/test_black.py b/tests/test_black.py
index 97c216f09f8..3fe4afdc32d 100644
--- a/tests/test_black.py
+++ b/tests/test_black.py
@@ -10,6 +10,7 @@
 import os
 import pickle
 import re
+import subprocess
 import sys
 import textwrap
 import types
@@ -1333,9 +1334,9 @@ def test_single_file_force_pyi(self) -> None:
             self.invokeBlack([str(path), "--pyi"])
             actual = path.read_text(encoding="utf-8")
             # verify cache with --pyi is separate
-            pyi_cache = black.Cache.read(pyi_mode)
+            pyi_cache = black.Cache.read(pyi_mode, workspace)
             assert not pyi_cache.is_changed(path)
-            normal_cache = black.Cache.read(DEFAULT_MODE)
+            normal_cache = black.Cache.read(DEFAULT_MODE, workspace)
             assert normal_cache.is_changed(path)
         self.assertFormatEqual(expected, actual)
         black.assert_equivalent(contents, actual)
@@ -1358,8 +1359,8 @@ def test_multi_file_force_pyi(self) -> None:
                 actual = path.read_text(encoding="utf-8")
                 self.assertEqual(actual, expected)
             # verify cache with --pyi is separate
-            pyi_cache = black.Cache.read(pyi_mode)
-            normal_cache = black.Cache.read(reg_mode)
+            pyi_cache = black.Cache.read(pyi_mode, workspace)
+            normal_cache = black.Cache.read(reg_mode, workspace)
             for path in paths:
                 assert not pyi_cache.is_changed(path)
                 assert normal_cache.is_changed(path)
@@ -1383,9 +1384,9 @@ def test_single_file_force_py36(self) -> None:
             self.invokeBlack([str(path), *PY36_ARGS])
             actual = path.read_text(encoding="utf-8")
             # verify cache with --target-version is separate
-            py36_cache = black.Cache.read(py36_mode)
+            py36_cache = black.Cache.read(py36_mode, workspace)
             assert not py36_cache.is_changed(path)
-            normal_cache = black.Cache.read(reg_mode)
+            normal_cache = black.Cache.read(reg_mode, workspace)
             assert normal_cache.is_changed(path)
         self.assertEqual(actual, expected)
 
@@ -1406,8 +1407,8 @@ def test_multi_file_force_py36(self) -> None:
                 actual = path.read_text(encoding="utf-8")
                 self.assertEqual(actual, expected)
             # verify cache with --target-version is separate
-            pyi_cache = black.Cache.read(py36_mode)
-            normal_cache = black.Cache.read(reg_mode)
+            pyi_cache = black.Cache.read(py36_mode, workspace)
+            normal_cache = black.Cache.read(reg_mode, workspace)
             for path in paths:
                 assert not pyi_cache.is_changed(path)
                 assert normal_cache.is_changed(path)
@@ -2643,6 +2644,131 @@ def test_get_cache_dir(
         monkeypatch.setenv("BLACK_CACHE_DIR", str(workspace2))
         assert get_cache_dir().parent == workspace2
 
+        # An explicit directory takes precedence over BLACK_CACHE_DIR.
+        workspace3 = tmp_path / "ws3"
+        assert get_cache_dir(workspace3).parent == workspace3
+
+    @pytest.mark.parametrize("multiple_files", [False, True])
+    def test_cache_dir_option(
+        self,
+        tmp_path: Path,
+        monkeypatch: pytest.MonkeyPatch,
+        multiple_files: bool,
+    ) -> None:
+        env_cache_dir = tmp_path / "env-cache"
+        cli_cache_dir = tmp_path / "cli-cache"
+        source_dir = tmp_path / "src"
+        source_dir.mkdir()
+        sources = [source_dir / "one.py"]
+        if multiple_files:
+            sources.append(source_dir / "two.py")
+        for source in sources:
+            source.write_text("print('hello')", encoding="utf-8")
+
+        monkeypatch.setenv("BLACK_CACHE_DIR", str(env_cache_dir))
+        target = source_dir if multiple_files else sources[0]
+        with patch("concurrent.futures.ProcessPoolExecutor", new=ThreadPoolExecutor):
+            invokeBlack([str(target), "--cache-dir", str(cli_cache_dir)])
+
+        cli_cache_file = get_cache_file(DEFAULT_MODE, get_cache_dir(cli_cache_dir))
+        env_cache_file = get_cache_file(DEFAULT_MODE, get_cache_dir())
+        assert cli_cache_file.exists()
+        assert any(cli_cache_file.parent.glob("Grammar*.pickle"))
+        assert any(cli_cache_file.parent.glob("PatternGrammar*.pickle"))
+        assert not env_cache_file.exists()
+
+    def test_cache_dir_option_does_not_write_grammar_cache_to_env(
+        self, tmp_path: Path
+    ) -> None:
+        env_cache_dir = tmp_path / "env-cache"
+        cli_cache_dir = tmp_path / "cli-cache"
+        env_version_dir = get_cache_dir(env_cache_dir)
+        env_version_dir.mkdir(parents=True)
+        source = tmp_path / "source.py"
+        source.write_text("print('hello')", encoding="utf-8")
+        env = os.environ.copy()
+        env["BLACK_CACHE_DIR"] = str(env_cache_dir)
+
+        subprocess.run(
+            [
+                sys.executable,
+                "-m",
+                "black",
+                str(source),
+                "--cache-dir",
+                str(cli_cache_dir),
+            ],
+            env=env,
+            check=True,
+            capture_output=True,
+        )
+
+        assert not list(env_version_dir.glob("*Grammar*.pickle"))
+        cli_version_dir = get_cache_dir(cli_cache_dir)
+        assert any(cli_version_dir.glob("Grammar*.pickle"))
+        assert any(cli_version_dir.glob("PatternGrammar*.pickle"))
+
+    def test_cache_dir_option_with_no_cache_does_not_create_directory(
+        self, tmp_path: Path
+    ) -> None:
+        cli_cache_dir = tmp_path / "cli-cache"
+        source = tmp_path / "source.py"
+        source.write_text("print('hello')", encoding="utf-8")
+
+        invokeBlack([str(source), "--cache-dir", str(cli_cache_dir), "--no-cache"])
+
+        assert not cli_cache_dir.exists()
+
+    def test_relative_cache_dir_from_config_is_relative_to_config(
+        self, tmp_path: Path
+    ) -> None:
+        project = tmp_path / "project"
+        project.mkdir()
+        source = project / "source.py"
+        source.write_text("print('hello')", encoding="utf-8")
+        config = project / "pyproject.toml"
+        config.write_text(
+            '[tool.black]\ncache-dir = ".black-cache"\n', encoding="utf-8"
+        )
+
+        with change_directory(tmp_path):
+            result = BlackRunner().invoke(black.main, [str(source)])
+
+        assert result.exit_code == 0
+        project_cache_dir = get_cache_dir(project / ".black-cache")
+        assert get_cache_file(DEFAULT_MODE, project_cache_dir).exists()
+        assert not (tmp_path / ".black-cache").exists()
+
+    def test_cache_dir_creation_error_disables_cache(self, tmp_path: Path) -> None:
+        blocked_parent = tmp_path / "blocked-parent"
+        blocked_parent.write_text("not a directory", encoding="utf-8")
+        blocked_cache_dir = blocked_parent / "cache"
+        source = tmp_path / "source.py"
+        source.write_text("print('hello')", encoding="utf-8")
+
+        with (
+            patch.object(black.Cache, "read") as read_cache,
+            patch.object(black.pygram, "initialize") as initialize_grammar,
+        ):
+            result = BlackRunner().invoke(
+                black.main,
+                [
+                    "--verbose",
+                    "--config",
+                    str(THIS_DIR / "empty.toml"),
+                    str(source),
+                    "--cache-dir",
+                    str(blocked_cache_dir),
+                ],
+                catch_exceptions=False,
+            )
+
+        assert result.exit_code == 0
+        assert "Unable to use cache directory" in result.stderr
+        assert "Disabling the cache" in result.stderr
+        read_cache.assert_not_called()
+        initialize_grammar.assert_not_called()
+
     def test_cache_file_length(self) -> None:
         cases = [
             DEFAULT_MODE,
@@ -2660,7 +2786,7 @@ def test_cache_file_length(self) -> None:
             ),
         ]
         for case in cases:
-            cache_file = get_cache_file(case)
+            cache_file = get_cache_file(case, Path())
             # Some common file systems enforce a maximum path length
             # of 143 (issue #4174). We can't do anything if the directory
             # path is too long, but ensure the name of the cache file itself
@@ -2670,7 +2796,7 @@ def test_cache_file_length(self) -> None:
     def test_cache_file_path_ignores_python_cell_magic_separators(self) -> None:
         mode = replace(DEFAULT_MODE, python_cell_magics={"../../../tmp/pwned"})
         with cache_dir() as workspace:
-            cache_file = get_cache_file(mode)
+            cache_file = get_cache_file(mode, workspace)
             assert cache_file.parent == workspace
             assert "/" not in cache_file.name
             assert ".." not in cache_file.name
@@ -2679,28 +2805,28 @@ def test_cache_file_path_ignores_python_cell_magic_separators(self) -> None:
     def test_cache_broken_file(self) -> None:
         mode = DEFAULT_MODE
         with cache_dir() as workspace:
-            cache_file = get_cache_file(mode)
+            cache_file = get_cache_file(mode, workspace)
             cache_file.write_text("this is not a pickle", encoding="utf-8")
-            assert black.Cache.read(mode).file_data == {}
+            assert black.Cache.read(mode, workspace).file_data == {}
             src = (workspace / "test.py").resolve()
             src.write_text("print('hello')", encoding="utf-8")
             invokeBlack([str(src)])
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             assert not cache.is_changed(src)
 
     def test_cache_empty_file(self) -> None:
         mode = DEFAULT_MODE
-        with cache_dir():
-            cache_file = get_cache_file(mode)
+        with cache_dir() as workspace:
+            cache_file = get_cache_file(mode, workspace)
             cache_file.touch()
-            assert black.Cache.read(mode).file_data == {}
+            assert black.Cache.read(mode, workspace).file_data == {}
 
     def test_cache_single_file_already_cached(self) -> None:
         mode = DEFAULT_MODE
         with cache_dir() as workspace:
             src = (workspace / "test.py").resolve()
             src.write_text("print('hello')", encoding="utf-8")
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             cache.write([src])
             invokeBlack([str(src)])
             assert src.read_text(encoding="utf-8") == "print('hello')"
@@ -2716,12 +2842,12 @@ def test_cache_multiple_files(self) -> None:
             one.write_text("print('hello')", encoding="utf-8")
             two = (workspace / "two.py").resolve()
             two.write_text("print('hello')", encoding="utf-8")
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             cache.write([one])
             invokeBlack([str(workspace)])
             assert one.read_text(encoding="utf-8") == "print('hello')"
             assert two.read_text(encoding="utf-8") == 'print("hello")\n'
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             assert not cache.is_changed(one)
             assert not cache.is_changed(two)
 
@@ -2740,7 +2866,7 @@ def test_no_cache_when_writeback_diff(self, color: bool) -> None:
                 if color:
                     cmd.append("--color")
                 invokeBlack(cmd)
-                cache_file = get_cache_file(mode)
+                cache_file = get_cache_file(mode, workspace)
                 assert cache_file.exists() is False
                 read_cache.assert_called_once()
                 write_cache.assert_not_called()
@@ -2765,12 +2891,12 @@ def test_output_locking_when_writeback_diff(self, color: bool) -> None:
 
     def test_no_cache_when_stdin(self) -> None:
         mode = DEFAULT_MODE
-        with cache_dir():
+        with cache_dir() as workspace:
             result = BlackRunner().invoke(
                 black.main, ["-"], input=BytesIO(b"print('hello')")
             )
             assert not result.exit_code
-            cache_file = get_cache_file(mode)
+            cache_file = get_cache_file(mode, workspace)
             assert not cache_file.exists()
 
     def test_no_cache_flag_prevents_writes(self) -> None:
@@ -2779,7 +2905,7 @@ def test_no_cache_flag_prevents_writes(self) -> None:
         with cache_dir() as workspace:
             src = (workspace / "test.py").resolve()
             src.write_text("print('hello')", encoding="utf-8")
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             # Pre-populate cache so the file is considered cached
             cache.write([src])
             with (
@@ -2802,7 +2928,7 @@ def test_no_cache_with_multiple_files(self) -> None:
             two.write_text("print('hello')", encoding="utf-8")
 
             # Pre-populate cache for `one` so it would normally be skipped
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             cache.write([one])
 
             with (
@@ -2822,17 +2948,17 @@ def test_no_cache_with_multiple_files(self) -> None:
 
     def test_read_cache_no_cachefile(self) -> None:
         mode = DEFAULT_MODE
-        with cache_dir():
-            assert black.Cache.read(mode).file_data == {}
+        with cache_dir() as workspace:
+            assert black.Cache.read(mode, workspace).file_data == {}
 
     def test_write_cache_read_cache(self) -> None:
         mode = DEFAULT_MODE
         with cache_dir() as workspace:
             src = (workspace / "test.py").resolve()
             src.touch()
-            write_cache = black.Cache.read(mode)
+            write_cache = black.Cache.read(mode, workspace)
             write_cache.write([src])
-            read_cache = black.Cache.read(mode)
+            read_cache = black.Cache.read(mode, workspace)
             assert not read_cache.is_changed(src)
 
     @pytest.mark.incompatible_with_mypyc
@@ -2904,7 +3030,7 @@ def test_write_cache_creates_directory_if_needed(self) -> None:
         mode = DEFAULT_MODE
         with cache_dir(exists=False) as workspace:
             assert not workspace.exists()
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             cache.write([])
             assert workspace.exists()
 
@@ -2920,14 +3046,14 @@ def test_failed_formatting_does_not_get_cached(self) -> None:
             clean = (workspace / "clean.py").resolve()
             clean.write_text('print("hello")\n', encoding="utf-8")
             invokeBlack([str(workspace)], exit_code=123)
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             assert cache.is_changed(failing)
             assert not cache.is_changed(clean)
 
     def test_write_cache_write_fail(self) -> None:
         mode = DEFAULT_MODE
-        with cache_dir():
-            cache = black.Cache.read(mode)
+        with cache_dir() as workspace:
+            cache = black.Cache.read(mode, workspace)
             with patch.object(Path, "open") as mock:
                 mock.side_effect = OSError
                 cache.write([])
@@ -2938,11 +3064,11 @@ def test_read_cache_line_lengths(self) -> None:
         with cache_dir() as workspace:
             path = (workspace / "file.py").resolve()
             path.touch()
-            cache = black.Cache.read(mode)
+            cache = black.Cache.read(mode, workspace)
             cache.write([path])
-            one = black.Cache.read(mode)
+            one = black.Cache.read(mode, workspace)
             assert not one.is_changed(path)
-            two = black.Cache.read(short_mode)
+            two = black.Cache.read(short_mode, workspace)
             assert two.is_changed(path)
 
     def test_cache_key(self) -> None:
```

## 4. FAIL_TO_PASS tests

- `tests/test_black.py::BlackTestCase::test_multi_file_force_py36`
- `tests/test_black.py::BlackTestCase::test_multi_file_force_pyi`
- `tests/test_black.py::BlackTestCase::test_single_file_force_py36`
- `tests/test_black.py::BlackTestCase::test_single_file_force_pyi`
- `tests/test_black.py::TestCaching::test_cache_broken_file`
- `tests/test_black.py::TestCaching::test_cache_dir_creation_error_disables_cache`
- `tests/test_black.py::TestCaching::test_cache_dir_option[False]`
- `tests/test_black.py::TestCaching::test_cache_dir_option[True]`
- `tests/test_black.py::TestCaching::test_cache_dir_option_does_not_write_grammar_cache_to_env`
- `tests/test_black.py::TestCaching::test_cache_dir_option_with_no_cache_does_not_create_directory`
- `tests/test_black.py::TestCaching::test_cache_empty_file`
- `tests/test_black.py::TestCaching::test_cache_file_length`
- `tests/test_black.py::TestCaching::test_cache_file_path_ignores_python_cell_magic_separators`
- `tests/test_black.py::TestCaching::test_cache_multiple_files`
- `tests/test_black.py::TestCaching::test_cache_single_file_already_cached`
- `tests/test_black.py::TestCaching::test_failed_formatting_does_not_get_cached`
- `tests/test_black.py::TestCaching::test_get_cache_dir`
- `tests/test_black.py::TestCaching::test_no_cache_flag_prevents_writes`
- `tests/test_black.py::TestCaching::test_no_cache_when_stdin`
- `tests/test_black.py::TestCaching::test_no_cache_when_writeback_diff[no-color]`
- `tests/test_black.py::TestCaching::test_no_cache_when_writeback_diff[with-color]`
- `tests/test_black.py::TestCaching::test_no_cache_with_multiple_files`
- `tests/test_black.py::TestCaching::test_read_cache_line_lengths`
- `tests/test_black.py::TestCaching::test_read_cache_no_cachefile`
- `tests/test_black.py::TestCaching::test_relative_cache_dir_from_config_is_relative_to_config`
- `tests/test_black.py::TestCaching::test_write_cache_creates_directory_if_needed`
- `tests/test_black.py::TestCaching::test_write_cache_read_cache`
- `tests/test_black.py::TestCaching::test_write_cache_write_fail`
