# celery__celery-10837

- repo: `celery/celery`, created: 2026-10-10, base_commit: `2fa4aa287865`
- PR: https://github.com/celery/celery/pull/10837
- issue: https://github.com/celery/celery/issues/7894
- FAIL_TO_PASS: 9 tests, PASS_TO_PASS: 4 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Celery not configuring flower subcommand for user-defined preload CLI options
Per the [documentation][1], users may add a command-line option that is passed to all sub-commands by adding a Click Option instance to `user_options['preload']`. 

With this option, I've been able to pass an `--ini` cli option to the celery cli and configure my celery app from an ini file containing my application config.

However, because this new option is also passed to all sub-commands, `flower` fails to start as it does not recognize the new argument. Since new user-added options appear to work for other sub-commands like worker, beat, and events, I'm wondering if this is a bug in that celery is not passing this new command option down to flower?

This works for the `worker`, `beat` and `events` subcommands:

    $ celery -A example worker --ini app.ini
    app.ini

But it fails for the `flower` subcommand:

    $ celery -A example flower --ini app.ini

The traceback:

    Traceback (most recent call last):
      File "/usr/local/bin/celery", line 8, in <module>
        sys.exit(main())
      File "/usr/local/lib/python3.8/dist-packages/celery/__main__.py", line 15, in main
        sys.exit(_main())
      File "/usr/local/lib/python3.8/dist-packages/celery/bin/celery.py", line 217, in main
        return celery(auto_envvar_prefix="CELERY")
      File "/usr/local/lib/python3.8/dist-packages/click/core.py", line 1130, in __call__
        return self.main(*args, **kwargs)
      File "/usr/local/lib/python3.8/dist-packages/click/core.py", line 1055, in main
        rv = self.invoke(ctx)
      File "/usr/local/lib/python3.8/dist-packages/click/core.py", line 1657, in invoke
        return _process_result(sub_ctx.command.invoke(sub_ctx))
      File "/usr/local/lib/python3.8/dist-packages/click/core.py", line 1404, in invoke
        return ctx.invoke(self.callback, **ctx.params)
      File "/usr/local/lib/python3.8/dist-packages/click/core.py", line 760, in invoke
        return __callback(*args, **kwargs)
      File "/usr/local/lib/python3.8/dist-packages/click/decorators.py", line 26, in new_func
        return f(get_current_context(), *args, **kwargs)
    TypeError: flower() got an unexpected keyword argument 'ini'


**dependencies:**
* celery==5.2.7
* flower==1.2.0


**example.py**

    from celery import Celery
    from celery import signals
    from click import Option
    
    app = Celery()
    
    ini_option = Option(('-i', '--ini'), help='ini file path to use.')
    
    app.user_options['preload'].add(ini_option)
    
    @signals.user_preload_options.connect
    def on_preload_parsed(options, **kwargs):
        print(options['ini'])
        exit(-1)


  [1]: https://docs.celeryq.dev/en/latest/userguide/extending.html#preload-options

## 2. Gold patch

```diff
diff --git a/celery/bin/base.py b/celery/bin/base.py
index be3999236bc..4250de14d80 100644
--- a/celery/bin/base.py
+++ b/celery/bin/base.py
@@ -1,4 +1,5 @@
 """Click customizations for Celery."""
+import inspect
 import json
 import numbers
 from collections import OrderedDict
@@ -140,24 +141,91 @@ def handle_remote_command_error(command: str, exc: Exception) -> None:
     ) from exc
 
 
+def _preload_option_names(app):
+    return [option.name for option in app.user_options.get('preload', ())]
+
+
+def _callback_accepts_keyword(fun, name):
+    """Whether ``fun`` can take ``name`` without raising ``TypeError``."""
+    try:
+        parameters = inspect.signature(fun).parameters.values()
+    except (TypeError, ValueError):
+        return False
+    for parameter in parameters:
+        if parameter.kind is inspect.Parameter.VAR_KEYWORD:
+            return True
+        if parameter.kind is inspect.Parameter.POSITIONAL_ONLY:
+            continue
+        if parameter.name == name:
+            return True
+    return False
+
+
+def _take_preload_options(app, kwargs, fun):
+    """Copy preload values and drop only those ``fun`` cannot accept."""
+    taken = {}
+    for name in _preload_option_names(app):
+        if name not in kwargs:
+            continue
+        taken[name] = kwargs[name]
+        if not _callback_accepts_keyword(fun, name):
+            kwargs.pop(name)
+    return taken
+
+
+def _handles_preload_options(fun):
+    seen = set()
+    while fun is not None and id(fun) not in seen:
+        seen.add(id(fun))
+        if getattr(fun, '_handles_preload_options', False):
+            return True
+        fun = getattr(fun, '__wrapped__', None)
+    return False
+
+
+def _mark_preload_handler(wrapper, wrapped):
+    wrapper = update_wrapper(wrapper, wrapped)
+    wrapper._handles_preload_options = True
+    return wrapper
+
+
 def handle_preload_options(f):
     """Extract preload options and return a wrapped callable."""
+    if _handles_preload_options(f):
+        return f
+
     def caller(ctx, *args, **kwargs):
         app = ctx.obj.app
+        options = _take_preload_options(app, kwargs, f)
+        if options:
+            user_preload_options.send(sender=f, app=app, options=options)
+        return f(ctx, *args, **kwargs)
 
-        preload_options = [o.name for o in app.user_options.get('preload', [])]
+    return _mark_preload_handler(caller, f)
 
-        if preload_options:
-            user_options = {
-                preload_option: kwargs[preload_option]
-                for preload_option in preload_options
-            }
 
-            user_preload_options.send(sender=f, app=app, options=user_options)
+def consume_preload_options(fun):
+    """Deliver preload options and drop only values the callback cannot accept.
 
-        return f(ctx, *args, **kwargs)
+    Preload options are added to every sub-command, including commands
+    installed through the ``celery.commands`` entry-point group. Click
+    forwards them as keyword arguments. A callback with no ``**kwargs``
+    and no matching parameter then raises ``TypeError``. Those values are
+    delivered through ``user_preload_options`` instead. A callback that can
+    accept the name, including ``worker``, ``beat``, and ``events``, keeps it.
+    """
+    if fun is None or _handles_preload_options(fun):
+        return fun
+
+    def caller(*args, **kwargs):
+        ctx = click.get_current_context()
+        app = ctx.obj.app
+        options = _take_preload_options(app, kwargs, fun)
+        if options:
+            user_preload_options.send(sender=fun, app=app, options=options)
+        return fun(*args, **kwargs)
 
-    return update_wrapper(caller, f)
+    return _mark_preload_handler(caller, fun)
 
 
 class CeleryOption(click.Option):
diff --git a/celery/bin/celery.py b/celery/bin/celery.py
index e1fae1a7761..77033d8a394 100644
--- a/celery/bin/celery.py
+++ b/celery/bin/celery.py
@@ -13,7 +13,7 @@
 from celery import VERSION_BANNER
 from celery.app.utils import find_app
 from celery.bin.amqp import amqp
-from celery.bin.base import CeleryCommand, CeleryOption, CLIContext
+from celery.bin.base import CeleryCommand, CeleryOption, CLIContext, consume_preload_options
 from celery.bin.beat import beat
 from celery.bin.call import call
 from celery.bin.control import control, inspect, status
@@ -159,8 +159,13 @@ def celery(ctx, app, broker, result_backend, loader, config, workdir,
     beat.params.extend(ctx.obj.app.user_options.get('beat', []))
     events.params.extend(ctx.obj.app.user_options.get('events', []))
 
+    # Plugin callbacks such as Flower do not declare these options. Take
+    # them off the keyword arguments before Click calls the callback (#7894).
+    preload_options = ctx.obj.app.user_options.get('preload', ())
     for command in celery.commands.values():
-        command.params.extend(ctx.obj.app.user_options.get('preload', []))
+        command.params.extend(preload_options)
+        if preload_options:
+            command.callback = consume_preload_options(command.callback)
 
 
 @celery.command(cls=CeleryCommand)
diff --git a/docs/userguide/extending.rst b/docs/userguide/extending.rst
index beb1caec88f..5061622cfa2 100644
--- a/docs/userguide/extending.rst
+++ b/docs/userguide/extending.rst
@@ -782,6 +782,16 @@ Preload options
 The :program:`celery` umbrella command supports the concept of 'preload
 options'.  These are special options passed to all sub-commands.
 
+.. versionchanged:: 5.7
+
+    Preload options now work with commands installed through the
+    ``celery.commands`` entry point (e.g. Flower). A callback that cannot
+    accept an option receives it only through ``user_preload_options``.
+    The signal is now sent for every sub-command. Built-in commands that
+    never used ``handle_preload_options``, such as :program:`report`, send
+    ``user_preload_options`` too, because ``consume_preload_options`` wraps
+    every command. That is the intended behavior.
+
 You can add new preload options, for example to specify a configuration
 template:
```

## 3. Test patch

```diff
diff --git a/t/unit/app/test_preload_cli.py b/t/unit/app/test_preload_cli.py
index 1b83073ec74..adf9be238d9 100644
--- a/t/unit/app/test_preload_cli.py
+++ b/t/unit/app/test_preload_cli.py
@@ -1,11 +1,15 @@
 import contextlib
+from types import SimpleNamespace
 from typing import Tuple
 from unittest.mock import patch
 
+import click
 import pytest
 from click.testing import CliRunner
 
+from celery.bin.base import handle_preload_options
 from celery.bin.celery import celery
+from celery.signals import user_preload_options
 
 
 @pytest.fixture(autouse=True)
@@ -55,3 +59,399 @@ def test_preload_options(subcommand_with_params: Tuple[str, ...], isolated_cli_r
     )
 
     assert res_with_preload.exit_code == 0, res_with_preload.output
+
+
+@contextlib.contextmanager
+def _temporary_command(command):
+    """Register a Click command for one CLI invoke, then put the group back."""
+    original_callbacks = {
+        name: existing.callback for name, existing in celery.commands.items()
+    }
+    celery.add_command(command)
+    try:
+        yield
+    finally:
+        for name, callback in original_callbacks.items():
+            existing = celery.commands.get(name)
+            if existing is not None:
+                existing.callback = callback
+        celery.commands.pop(command.name, None)
+
+
+def _on_preload(received):
+    def _receive(sender=None, app=None, options=None, **kwargs):
+        received.append(dict(options))
+
+    return _receive
+
+
+def test_plugin_command_accepts_preload_options():
+    """Preload options reach plugin commands that have no ``**kwargs`` (#7894).
+
+    ``celery.commands`` entry points such as Flower are not defined here.
+    Celery still adds every preload option to those commands, and Click then
+    passes the values into the callback. The documented receiver is
+    ``user_preload_options``.
+    """
+    entered = []
+    received = []
+
+    @click.command("plugin-without-kwargs")
+    @click.pass_context
+    def plugin_without_kwargs(ctx):
+        entered.append(True)
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(plugin_without_kwargs):
+            result = CliRunner().invoke(
+                celery,
+                [
+                    "-A",
+                    "t.unit.bin.proj.pyramid_celery_app",
+                    "plugin-without-kwargs",
+                    "--ini",
+                    "some_ini.ini",
+                ],
+                catch_exceptions=False,
+            )
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert result.exit_code == 0, result.output
+    assert entered == [True]
+    assert len(received) == 1
+    assert received[0]["ini"] == "some_ini.ini"
+
+
+def test_decorated_command_accepts_preload_options_without_var_keyword():
+    """In-tree commands using ``handle_preload_options`` must not require ``**kwargs``."""
+    entered = []
+    received = []
+
+    @click.command("decorated-without-kwargs")
+    @click.pass_context
+    @handle_preload_options
+    def decorated_without_kwargs(ctx):
+        entered.append(True)
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(decorated_without_kwargs):
+            result = CliRunner().invoke(
+                celery,
+                [
+                    "-A",
+                    "t.unit.bin.proj.pyramid_celery_app",
+                    "decorated-without-kwargs",
+                    "--ini",
+                    "some_ini.ini",
+                ],
+                catch_exceptions=False,
+            )
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert result.exit_code == 0, result.output
+    assert entered == [True]
+    assert len(received) == 1
+    assert received[0]["ini"] == "some_ini.ini"
+
+
+def test_plugin_command_without_preload_options_still_runs():
+    entered = []
+
+    @click.command("plugin-without-kwargs")
+    @click.pass_context
+    def plugin_without_kwargs(ctx):
+        entered.append(True)
+
+    with _temporary_command(plugin_without_kwargs):
+        result = CliRunner().invoke(
+            celery,
+            ["-A", "t.unit.bin.proj.app", "plugin-without-kwargs"],
+            catch_exceptions=False,
+        )
+
+    assert result.exit_code == 0, result.output
+    assert entered == [True]
+
+
+def test_command_option_survives_preload_option():
+    """Pop only preload names; leave the command's own options in place."""
+    entered = []
+    received = []
+
+    @click.command("decorated-with-own-option")
+    @click.option("--force", is_flag=True)
+    @click.pass_context
+    @handle_preload_options
+    def decorated_with_own_option(ctx, force):
+        entered.append(force)
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(decorated_with_own_option):
+            result = CliRunner().invoke(
+                celery,
+                [
+                    "-A",
+                    "t.unit.bin.proj.pyramid_celery_app",
+                    "decorated-with-own-option",
+                    "--force",
+                    "--ini",
+                    "some_ini.ini",
+                ],
+                catch_exceptions=False,
+            )
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert result.exit_code == 0, result.output
+    assert entered == [True]
+    assert len(received) == 1
+    assert received[0]["ini"] == "some_ini.ini"
+
+
+def test_preload_wrapper_is_applied_once():
+    """A second CLI invoke must not deliver the same preload options twice."""
+    received = []
+
+    @click.command("plugin-without-kwargs")
+    @click.pass_context
+    def plugin_without_kwargs(ctx):
+        return None
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(plugin_without_kwargs):
+            original_params = {
+                name: list(command.params)
+                for name, command in celery.commands.items()
+            }
+            args = [
+                "-A",
+                "t.unit.bin.proj.pyramid_celery_app",
+                "plugin-without-kwargs",
+                "--ini",
+                "some_ini.ini",
+            ]
+            first = CliRunner().invoke(celery, args, catch_exceptions=False)
+            for name, params in original_params.items():
+                celery.commands[name].params[:] = params
+            second = CliRunner().invoke(celery, args, catch_exceptions=False)
+            depth = _preload_wrapper_depth(
+                celery.commands["plugin-without-kwargs"].callback
+            )
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert first.exit_code == 0, first.output
+    assert second.exit_code == 0, second.output
+    assert len(received) == 2
+    assert depth == 1
+
+
+def test_handle_preload_options_ignores_missing_values():
+    """A direct call that did not receive a preload kwarg must not KeyError."""
+    from t.unit.bin.proj.pyramid_celery_app import app as pyramid_app
+
+    called = []
+    received = []
+
+    @handle_preload_options
+    def command(ctx):
+        called.append(True)
+
+    ctx = SimpleNamespace(obj=SimpleNamespace(app=pyramid_app))
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        command(ctx)
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert called == [True]
+    assert received == []
+
+
+def _preload_wrapper_depth(fun):
+    depth = 0
+    seen = set()
+    while fun is not None and id(fun) not in seen:
+        seen.add(id(fun))
+        if getattr(fun, "_handles_preload_options", False):
+            depth += 1
+        fun = getattr(fun, "__wrapped__", None)
+    return depth
+
+
+def test_var_keyword_callback_keeps_preload_options_it_can_accept():
+    """A callback with ``**kwargs`` still receives the preload values.
+
+    ``worker``, ``beat``, and ``events`` take ``**kwargs``. Dropping every
+    preload name removed values those commands used to see. Only a callback
+    that cannot accept the name loses it.
+    """
+    seen = {}
+    received = []
+
+    @click.command("plugin-with-kwargs")
+    @click.pass_context
+    def plugin_with_kwargs(ctx, **kwargs):
+        seen.update(kwargs)
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(plugin_with_kwargs):
+            result = CliRunner().invoke(
+                celery,
+                [
+                    "-A",
+                    "t.unit.bin.proj.pyramid_celery_app",
+                    "plugin-with-kwargs",
+                    "--ini",
+                    "some_ini.ini",
+                    "--ini-var",
+                    "a=b",
+                ],
+                catch_exceptions=False,
+            )
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert result.exit_code == 0, result.output
+    assert seen["ini"] == "some_ini.ini"
+    assert seen["ini_var"] == "a=b"
+    assert len(received) == 1
+    assert received[0]["ini"] == "some_ini.ini"
+    assert received[0]["ini_var"] == "a=b"
+
+
+def test_explicit_parameter_is_kept_and_unknown_preload_is_dropped():
+    seen = {}
+    received = []
+
+    @click.command("plugin-with-one-preload-name")
+    @click.pass_context
+    def plugin_with_one_preload_name(ctx, ini):
+        seen["ini"] = ini
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(plugin_with_one_preload_name):
+            result = CliRunner().invoke(
+                celery,
+                [
+                    "-A",
+                    "t.unit.bin.proj.pyramid_celery_app",
+                    "plugin-with-one-preload-name",
+                    "--ini",
+                    "some_ini.ini",
+                    "--ini-var",
+                    "a=b",
+                ],
+                catch_exceptions=False,
+            )
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert result.exit_code == 0, result.output
+    assert seen["ini"] == "some_ini.ini"
+    assert len(received) == 1
+    assert received[0]["ini"] == "some_ini.ini"
+    assert received[0]["ini_var"] == "a=b"
+
+
+def test_report_accepts_preload_option():
+    result = CliRunner().invoke(
+        celery,
+        [
+            "-A",
+            "t.unit.bin.proj.pyramid_celery_app",
+            "report",
+            "--ini",
+            "some_ini.ini",
+        ],
+        catch_exceptions=False,
+    )
+
+    assert result.exit_code == 0, result.output
+
+
+def test_handle_preload_options_applied_twice_sends_once():
+    from t.unit.bin.proj.pyramid_celery_app import app as pyramid_app
+
+    called = []
+    received = []
+
+    @handle_preload_options
+    @handle_preload_options
+    def command(ctx):
+        called.append(True)
+
+    ctx = SimpleNamespace(obj=SimpleNamespace(app=pyramid_app))
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        command(ctx, ini="some_ini.ini", ini_var=None)
+    finally:
+        user_preload_options.disconnect(receiver)
+
+    assert called == [True]
+    assert len(received) == 1
+    assert received[0]["ini"] == "some_ini.ini"
+    assert _preload_wrapper_depth(command) == 1
+
+
+def test_preload_defaults_flags_and_empty_values_reach_the_signal():
+    from t.unit.bin.proj.pyramid_celery_app import app as pyramid_app
+
+    extra = (
+        click.Option(("--template",), default="default"),
+        click.Option(("--debug-preload",), is_flag=True),
+    )
+    for option in extra:
+        pyramid_app.user_options["preload"].add(option)
+
+    entered = []
+    received = []
+
+    @click.command("plugin-without-kwargs")
+    @click.pass_context
+    def plugin_without_kwargs(ctx):
+        entered.append(True)
+
+    receiver = _on_preload(received)
+    user_preload_options.connect(receiver)
+    try:
+        with _temporary_command(plugin_without_kwargs):
+            result = CliRunner().invoke(
+                celery,
+                [
... (20 more lines, see the PR)
```

## 4. FAIL_TO_PASS tests

- `t/unit/app/test_preload_cli.py::test_command_option_survives_preload_option`
- `t/unit/app/test_preload_cli.py::test_decorated_command_accepts_preload_options_without_var_keyword`
- `t/unit/app/test_preload_cli.py::test_explicit_parameter_is_kept_and_unknown_preload_is_dropped`
- `t/unit/app/test_preload_cli.py::test_handle_preload_options_applied_twice_sends_once`
- `t/unit/app/test_preload_cli.py::test_handle_preload_options_ignores_missing_values`
- `t/unit/app/test_preload_cli.py::test_plugin_command_accepts_preload_options`
- `t/unit/app/test_preload_cli.py::test_preload_defaults_flags_and_empty_values_reach_the_signal`
- `t/unit/app/test_preload_cli.py::test_preload_wrapper_is_applied_once`
- `t/unit/app/test_preload_cli.py::test_var_keyword_callback_keeps_preload_options_it_can_accept`
