# scrapy__scrapy-8454

- repo: `scrapy/scrapy`, created: 2026-11-03, base_commit: `596523da9120`
- PR: https://github.com/scrapy/scrapy/pull/8454
- issue: https://github.com/scrapy/scrapy/issues/8111
- FAIL_TO_PASS: 11 tests, PASS_TO_PASS: 285 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Removing the non-asyncio reactor support
I think it's time to at least open this discussion.

**Pros**: removes a lot of compatibility code and poorly tested alternative code paths from Scrapy, simplifies the docs. Allows us to deprecate `TelnetConsole` in favor of `aioconsole` and/or `ipykernel`.
**Cons**: losing possible performance benefits? Some Windows/asyncio/3.14+ incompatibilities? Losing some platform-specific reactors that are based on different polling mechanisms than `AsyncioSelectorReactor`?

## 2. Gold patch

```diff
diff --git a/docs/faq.rst b/docs/faq.rst
index 7bc8e879ef7..77660ebd0e5 100644
--- a/docs/faq.rst
+++ b/docs/faq.rst
@@ -388,8 +388,7 @@ How to deal with ``<class 'ValueError'>: filedescriptor out of range in select()
 
 This issue `has been reported`_ to appear when running broad crawls in macOS, where the default
 Twisted reactor was :class:`twisted.internet.selectreactor.SelectReactor` at that time.
-If you have switched to this reactor using the :setting:`TWISTED_REACTOR` setting you can switch
-to a different one in the same way.
+If you are using this reactor explicitly, switch to the default one.
 
 
 .. _faq-stop-response-download:
diff --git a/docs/news.rst b/docs/news.rst
index b19033f8b5a..9db7a6a19b1 100644
--- a/docs/news.rst
+++ b/docs/news.rst
@@ -2355,9 +2355,9 @@ Modified requirements
 Backward-incompatible changes
 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 
--   If you set the :setting:`TWISTED_REACTOR` setting to a :ref:`non-asyncio
-    value <disable-asyncio>` at the :ref:`spider level <spider-settings>`, you
-    may now need to set the :setting:`FORCE_CRAWLER_PROCESS` setting to
+-   If you set the ``TWISTED_REACTOR`` setting to a non-asyncio
+    value at the :ref:`spider level <spider-settings>`, you
+    may now need to set the ``FORCE_CRAWLER_PROCESS`` setting to
     ``True`` when running Scrapy via :ref:`its command-line tool
     <topics-commands-crawlerprocess>` to avoid a reactor mismatch exception.
     (:gh:`6845`)
diff --git a/docs/news/2.x.rst b/docs/news/2.x.rst
index 6164b0cbc2b..21647f28806 100644
--- a/docs/news/2.x.rst
+++ b/docs/news/2.x.rst
@@ -205,13 +205,13 @@ Modified requirements
 Backward-incompatible changes
 ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
 
--   The default value of the :setting:`TWISTED_REACTOR` setting was changed
+-   The default value of the ``TWISTED_REACTOR`` setting was changed
     from ``None`` to
     ``"twisted.internet.asyncioreactor.AsyncioSelectorReactor"``. This value
     was used in newly generated projects since Scrapy 2.7.0 but now existing
     projects that don't explicitly set this setting will also use the asyncio
-    reactor. You can :ref:`change this setting in your project
-    <disable-asyncio>` to use a different reactor.
+    reactor. You can change this setting in your project to use a different
+    reactor.
     (:gh:`6659`, :gh:`6713`)
 
 -   The iteration of start requests and items no longer stops once there are
@@ -2460,7 +2460,7 @@ Also fixes the following regressions introduced in 2.6.0:
 -   Installing a Twisted reactor before Scrapy does (e.g. importing
     :mod:`twisted.internet.reactor` somewhere at the module level) no longer
     prevents Scrapy from starting, as long as a different reactor is not
-    specified in :setting:`TWISTED_REACTOR` (:gh:`5525`, :gh:`5528`)
+    specified in ``TWISTED_REACTOR`` (:gh:`5525`, :gh:`5528`)
 
 -   Fixed an exception that was being logged after the spider finished under
     certain conditions (:gh:`5437`, :gh:`5440`)
@@ -2739,7 +2739,7 @@ New features
 Bug fixes
 ~~~~~~~~~
 
--   The :setting:`TWISTED_REACTOR` and :setting:`ASYNCIO_EVENT_LOOP` settings
+-   The ``TWISTED_REACTOR`` and :setting:`ASYNCIO_EVENT_LOOP` settings
     are no longer ignored if defined in :attr:`~scrapy.Spider.custom_settings`.
     (:gh:`4485`, :gh:`5352`)
 
@@ -3914,7 +3914,7 @@ Scrapy 2.0.1 (2020-03-18)
 
 *   Removed top-level :mod:`~twisted.internet.reactor` imports to prevent
     errors about the wrong Twisted reactor being installed when setting a
-    different Twisted reactor using :setting:`TWISTED_REACTOR` (:gh:`4401`,
+    different Twisted reactor using ``TWISTED_REACTOR`` (:gh:`4401`,
     :gh:`4406`)
 
 *   Fixed tests (:gh:`4422`)
@@ -4049,7 +4049,7 @@ New features
     existing soft limit that pauses request downloads when the total response
     data being processed is too high (:gh:`1410`, :gh:`3551`)
 
-*   A new :setting:`TWISTED_REACTOR` setting allows customizing the
+*   A new ``TWISTED_REACTOR`` setting allows customizing the
     :mod:`~twisted.internet.reactor` that Scrapy uses, allowing to
     :doc:`enable asyncio support <topics/asyncio>` or deal with a
     :ref:`common macOS issue <faq-specific-reactor>` (:gh:`2905`,
diff --git a/docs/topics/asyncio.rst b/docs/topics/asyncio.rst
index 643e274ec46..3acc90c6e47 100644
--- a/docs/topics/asyncio.rst
+++ b/docs/topics/asyncio.rst
@@ -4,10 +4,8 @@
 asyncio
 =======
 
-Scrapy supports :mod:`asyncio` natively. New projects created with
-:command:`startproject` have asyncio enabled by default, and you can use
-:mod:`asyncio` and :mod:`asyncio`-powered libraries in any :doc:`coroutine
-<coroutines>`.
+Scrapy supports :mod:`asyncio` natively. You can use :mod:`asyncio` and
+:mod:`asyncio`-powered libraries in any :doc:`coroutine <coroutines>`.
 
 The rest of this page covers advanced topics. If you are starting a new project,
 no additional setup is needed.
@@ -15,28 +13,23 @@ no additional setup is needed.
 
 .. _install-asyncio:
 
-Configuring the asyncio reactor
-===============================
+Installing the asyncio reactor
+==============================
 
-New projects generated with :command:`startproject` have the asyncio
-reactor configured by default. No manual setup is needed.
-
-The :setting:`TWISTED_REACTOR` setting controls which Twisted reactor Scrapy
-uses. Its default value is
-``'twisted.internet.asyncioreactor.AsyncioSelectorReactor'``, which enables
-:mod:`asyncio` support.
-
-If you are using :class:`~scrapy.crawler.AsyncCrawlerRunner` or
-:class:`~scrapy.crawler.CrawlerRunner`, you also need to
-install the :class:`~twisted.internet.asyncioreactor.AsyncioSelectorReactor`
-reactor manually. You can do that using
-:func:`~scrapy.utils.reactor.install_reactor`:
+When Scrapy installs a reactor, it will install the correct one automatically.
+If you are managing the reactor yourself, when using
+:class:`~scrapy.crawler.AsyncCrawlerRunner` or
+:class:`~scrapy.crawler.CrawlerRunner`, you need to install the
+:class:`~twisted.internet.asyncioreactor.AsyncioSelectorReactor` reactor
+manually. You can do that using :func:`~scrapy.utils.reactor.install_reactor`:
 
 .. skip: next
 .. code-block:: python
 
     install_reactor()
 
+.. autofunction:: scrapy.utils.reactor.install_reactor
+
 
 .. _asyncio-preinstalled-reactor:
 
@@ -47,8 +40,7 @@ Handling a pre-installed reactor
 Twisted reactor as a side effect. Once a Twisted reactor is installed, it is
 not possible to switch to a different reactor at run time.
 
-If you :ref:`configure the asyncio Twisted reactor <install-asyncio>` and, at
-run time, Scrapy complains that a different reactor is already installed,
+If at run time Scrapy complains that a different reactor is already installed,
 chances are you have some such imports in your code.
 
 You can usually fix the issue by moving those offending module-level Twisted
@@ -84,21 +76,9 @@ Integrating Deferred code and asyncio code
 ==========================================
 
 Coroutine functions can await on Deferreds by wrapping them into
-:class:`asyncio.Future` objects. Scrapy provides two helpers for this:
+:class:`asyncio.Future` objects. Scrapy provides a helper for this:
 
 .. autofunction:: scrapy.utils.defer.deferred_to_future
-.. autofunction:: scrapy.utils.defer.maybe_deferred_to_future
-
-.. tip:: If you don't need to support reactors other than the default
-         :class:`~twisted.internet.asyncioreactor.AsyncioSelectorReactor`, you
-         can use :func:`~scrapy.utils.defer.deferred_to_future`, otherwise you
-         should use :func:`~scrapy.utils.defer.maybe_deferred_to_future`.
-
-.. tip:: If you need to use these functions in code that aims to be compatible
-         with lower versions of Scrapy that do not provide these functions,
-         down to Scrapy 2.0 (earlier versions do not support
-         :mod:`asyncio`), you can copy the implementation of these functions
-         into your own code.
 
 Coroutines and futures can be wrapped into Deferreds (for example, when a
 Scrapy API requires passing a Deferred to it) using the following helpers:
@@ -110,33 +90,7 @@ The following function helps with a reverse wrapping:
 
 .. autofunction:: scrapy.utils.defer.ensure_awaitable
 
-
-.. _enforce-asyncio-requirement:
-
-Enforcing asyncio as a requirement
-==================================
-
-If you are writing a :ref:`component <topics-components>` that requires asyncio
-to work, use :func:`scrapy.utils.asyncio.is_asyncio_available` to
-:ref:`enforce it as a requirement <enforce-component-requirements>`. For
-example:
-
-.. code-block:: python
-
-    from scrapy.utils.asyncio import is_asyncio_available
-
-
-    class MyComponent:
-        def __init__(self):
-            if not is_asyncio_available():
-                raise ValueError(
-                    f"{MyComponent.__qualname__} requires the asyncio support. "
-                    f"Make sure you have configured the asyncio reactor in the "
-                    f"TWISTED_REACTOR setting. See the asyncio documentation "
-                    f"of Scrapy for more information."
-                )
-
-.. autofunction:: scrapy.utils.asyncio.is_asyncio_available
+.. seealso:: :ref:`asyncio-old-versions`
 
 
 .. _asyncio-without-reactor:
@@ -248,8 +202,9 @@ Here are some examples of APIs and patterns that need a replacement:
   execute code in other threads. You can use :func:`asyncio.to_thread`,
   :meth:`asyncio.loop.call_soon_threadsafe` and related APIs instead.
 * Using :class:`twisted.internet.task.LoopingCall` for scheduling repeated
-  tasks. As there is no direct replacement in the standard library, you may
-  need to write your own one using :func:`asyncio.sleep` in a task.
+  tasks. As there is no direct replacement in the standard library, you can use
+  :class:`scrapy.utils.asyncio.AsyncioLoopingCall` or write your own simple
+  implementation using :func:`asyncio.sleep` in a task.
 * Using Twisted network client and server APIs (:meth:`reactor.connectTCP()
   <twisted.internet.interfaces.IReactorTCP.connectTCP>`,
   :meth:`reactor.listenTCP()
@@ -261,13 +216,10 @@ Here are some examples of APIs and patterns that need a replacement:
   :class:`~scrapy.crawler.AsyncCrawlerProcess` or
   :class:`~scrapy.crawler.AsyncCrawlerRunner` respectively instead.
 
-Scrapy provides unified helpers for some of these examples:
+Scrapy provides this replacement for
+:class:`~twisted.internet.task.LoopingCall`:
 
-.. autofunction:: scrapy.utils.asyncio.sleep
-.. autofunction:: scrapy.utils.asyncio.call_later
-.. autofunction:: scrapy.utils.asyncio.create_looping_call
 .. autoclass:: scrapy.utils.asyncio.AsyncioLoopingCall
-.. autofunction:: scrapy.utils.asyncio.run_in_thread
 
 If your code needs to know whether the reactor is available, you can either
 check for the value of the :setting:`TWISTED_REACTOR_ENABLED` setting (you need
@@ -341,21 +293,85 @@ automatically when installing the asyncio reactor.
 Using custom asyncio loops
 ==========================
 
-You can also use custom asyncio event loops with the asyncio reactor. Set the
-:setting:`ASYNCIO_EVENT_LOOP` setting to the import path of the desired event
-loop class to use it instead of the default asyncio event loop.
+You can use custom asyncio event loops. Set the :setting:`ASYNCIO_EVENT_LOOP`
+setting to the import path of the desired event loop class to use it instead of
+the default asyncio event loop.
+
+
+.. _asyncio-old-versions:
+
+Supporting older Scrapy versions
+================================
+
+Scrapy before 2.13.0 doesn't use the asyncio reactor by default, and users of
+newer versions can opt out of it, so if you have code that uses asyncio APIs
+you should decide which configurations to support.
+
+.. _enforce-asyncio-requirement:
+
+Enforcing asyncio as a requirement
+----------------------------------
+
+If your code requires asyncio to work, or you want to make it simpler, use
+:func:`scrapy.utils.asyncio.is_asyncio_available` to :ref:`enforce asyncio as a
+requirement <enforce-component-requirements>`. For example:
+
+.. code-block:: python
+
+    try:
+        from scrapy.utils.asyncio import is_asyncio_available
+    except ImportError:  # Scrapy < 2.14
+        from scrapy.utils.reactor import (
+            is_asyncio_reactor_installed as is_asyncio_available,
+        )
+
+
+    class MyComponent:
+        def __init__(self):
+            if not is_asyncio_available():
+                raise ValueError(f"{MyComponent.__qualname__} requires asyncio support.")
+
+With this in place you can safely write code that assumes asyncio support, e.g.
+code that calls asyncio APIs, awaits on futures and uses
+:func:`~scrapy.utils.defer.deferred_to_future` to await on Deferreds.
+
+.. autofunction:: scrapy.utils.asyncio.is_asyncio_available
+
+Making asyncio optional
+-----------------------
+
+If, instead, you also want to support configurations where asyncio isn't
+available, you cannot use asyncio-specific APIs directly. This includes
+:func:`~scrapy.utils.defer.deferred_to_future`; you should use the following
+function instead:
+
+.. autofunction:: scrapy.utils.defer.maybe_deferred_to_future
+
+You can also write two branches of the same code for asyncio and non-asyncio
+environments, switching between them using
+:func:`~scrapy.utils.asyncio.is_asyncio_available`.
+
+Additionally, Scrapy provides unified helpers for some useful APIs that
+automatically choose a Twisted-based implementation when asyncio is not
+available:
+
+.. autofunction:: scrapy.utils.asyncio.sleep
+.. autofunction:: scrapy.utils.asyncio.call_later
+.. autofunction:: scrapy.utils.asyncio.create_looping_call
+.. autofunction:: scrapy.utils.asyncio.run_in_thread
 
+Using newer helpers
+-------------------
 
-.. _disable-asyncio:
+Many of the asyncio-related Scrapy helpers are only available in some Scrapy
+versions; in that case their documentation shows the first version where that
+specific helper is available. If you want to use a helper with a Scrapy version
+where it's not available, you can simply copy the relevant code into your
+project.
 
-Switching to a non-asyncio reactor
-==================================
+When you want to check whether the Scrapy version used provides a given helper,
+prefer a ``try ... except ImportError`` approach to comparing the versions
+directly, as future Scrapy versions will drop some of these helpers.
 
-If for some reason your code doesn't work with the asyncio reactor, you can use
-a different reactor by setting the :setting:`TWISTED_REACTOR` setting to its
-import path (e.g. ``'twisted.internet.epollreactor.EPollReactor'``) or to
-``None``, which will use the default reactor for your platform. If you are
-using :class:`~scrapy.crawler.AsyncCrawlerRunner` or
-:class:`~scrapy.crawler.AsyncCrawlerProcess` you also need to switch to their
-Deferred-based counterparts: :class:`~scrapy.crawler.CrawlerRunner` or
-:class:`~scrapy.crawler.CrawlerProcess` respectively.
+You can also :ref:`require a specific minimum Scrapy version
+<enforce-component-requirements>`.
diff --git a/docs/topics/commands.rst b/docs/topics/commands.rst
index 2a8d6779bec..ca221b9360e 100644
--- a/docs/topics/commands.rst
+++ b/docs/topics/commands.rst
@@ -791,29 +791,8 @@ spider or a special internal one:
 * :command:`shell`
 * :command:`view`
 
-They use an internal instance of :class:`scrapy.crawler.AsyncCrawlerProcess` or
-:class:`scrapy.crawler.CrawlerProcess` for this. In most cases, this detail
-shouldn't matter to the user running the command, but when the user :ref:`needs
-a non-default Twisted reactor <disable-asyncio>`, it may be important.
-
-Scrapy decides which of these two classes to use based on the value of the
-:setting:`TWISTED_REACTOR` and :setting:`TWISTED_REACTOR_ENABLED` settings.
-With :setting:`TWISTED_REACTOR_ENABLED` set to ``False`` it will use
-:class:`~scrapy.crawler.AsyncCrawlerProcess`. Otherwise, if the
-:setting:`TWISTED_REACTOR` value is the default one
-(``'twisted.internet.asyncioreactor.AsyncioSelectorReactor'``),
-:class:`~scrapy.crawler.AsyncCrawlerProcess` will be used, otherwise
-:class:`~scrapy.crawler.CrawlerProcess` will be used. The :ref:`spider settings
-<spider-settings>` are not taken into account when doing this, as they are
-loaded after this decision is made. This may cause an error if the
-project-level setting is set to :ref:`the asyncio reactor <install-asyncio>`
-(:ref:`explicitly <project-settings>` or :ref:`by using the Scrapy default
-<default-settings>`) and :ref:`the setting of the spider being run
-<spider-settings>` is set to :ref:`a different one <disable-asyncio>`, because
-:class:`~scrapy.crawler.AsyncCrawlerProcess` only supports the asyncio reactor.
-In this case, you should set the :setting:`FORCE_CRAWLER_PROCESS` setting to
-``True`` (at the project level or via the command line) so that Scrapy uses
-:class:`~scrapy.crawler.CrawlerProcess`, which supports all reactors.
+They use an internal instance of :class:`scrapy.crawler.AsyncCrawlerProcess`
+for this.
 
 .. _custom-commands:
 
@@ -841,9 +820,8 @@ and overriding specific methods. Here's what you need to know:
 * :attr:`~scrapy.commands.ScrapyCommand.requires_project` (bool): If ``True``,
   the command only runs inside a Scrapy project (default: ``False``).
 * :attr:`~scrapy.commands.ScrapyCommand.requires_crawler_process` (bool): If
-  ``True``, a :class:`~scrapy.crawler.AsyncCrawlerProcess` or
-  :class:`~scrapy.crawler.CrawlerProcess` instance will be created by Scrapy
-  when the command runs and made available in the
+  ``True``, a :class:`~scrapy.crawler.AsyncCrawlerProcess` instance will be
+  created by Scrapy when the command runs and made available in the
   :attr:`~scrapy.commands.ScrapyCommand.crawler_process` attribute (default:
   ``True``).
 * :attr:`~scrapy.commands.ScrapyCommand.default_settings` (dict): Settings that
diff --git a/docs/topics/coroutines.rst b/docs/topics/coroutines.rst
index 683fa7751e4..58974c22ada 100644
--- a/docs/topics/coroutines.rst
+++ b/docs/topics/coroutines.rst
@@ -124,21 +124,17 @@ In the future we plan to add support for the ``async def`` syntax to these APIs
 or replace them with other APIs where changing the existing ones isn't
 possible.
 
-These APIs have a coroutine-based implementation and a Deferred-based one:
+These APIs have a coroutine-based implementation and a Deferred-based one, to
+make it easier to write Deferred-based code; the Deferred-based ones will be
+deprecated in a future Scrapy version:
... (752 more lines, see the PR)
```

## 3. Test patch

```diff
diff --git a/conftest.py b/conftest.py
index f7e18ee44e2..d113322fe23 100644
--- a/conftest.py
+++ b/conftest.py
@@ -201,6 +201,12 @@ def pytest_configure(config):
     if config.getoption("--reactor") == "none":
         install_reactor_import_hook()
 
+    if config.getoption("--reactor") == "default":
+        config.addinivalue_line(
+            "filterwarnings",
+            "ignore:Using a Twisted reactor other than:scrapy.exceptions.ScrapyDeprecationWarning",
+        )
+
 
 # Test modules made up mostly of tests that spawn a subprocess per test (see
 # tests/utils/cmdline.py). Collected in file order, they form one contiguous
diff --git a/scrapy/utils/test.py b/scrapy/utils/test.py
index 8f11e70aa09..12c4cc79875 100644
--- a/scrapy/utils/test.py
+++ b/scrapy/utils/test.py
@@ -36,7 +36,7 @@ def get_reactor_settings() -> dict[str, Any]:
 
     ``Crawler._apply_settings()`` checks that the installed reactor matches the
     settings, so tests that run the crawler in the current process may need to
-    pass a correct :setting:`TWISTED_REACTOR` setting value when creating it.
+    pass a correct ``TWISTED_REACTOR`` setting value when creating it.
     """
     settings: dict[str, Any] = {}
     if is_reactor_installed():
diff --git a/tests/CrawlerRunner/install_reactor_select.py b/tests/CrawlerRunner/install_reactor_select.py
new file mode 100644
index 00000000000..3073d996830
--- /dev/null
+++ b/tests/CrawlerRunner/install_reactor_select.py
@@ -0,0 +1,30 @@
+from twisted.internet.task import react
+
+from scrapy import Spider
+from scrapy.crawler import CrawlerRunner
+from scrapy.utils.log import configure_logging
+from scrapy.utils.reactor import install_reactor
+
+
+class NoRequestsSpider(Spider):
+    name = "no_request"
+
+    custom_settings = {
+        "TWISTED_REACTOR": "twisted.internet.selectreactor.SelectReactor",
+    }
+
+    async def start(self):
+        return
+        yield
+
+
+def main(reactor):
+    configure_logging(
+        {"LOG_FORMAT": "%(levelname)s: %(message)s", "LOG_LEVEL": "DEBUG"}
+    )
+    runner = CrawlerRunner()
+    return runner.crawl(NoRequestsSpider)
+
+
+install_reactor("twisted.internet.selectreactor.SelectReactor")
+react(main)
diff --git a/tests/test_command_crawl.py b/tests/test_command_crawl.py
index 1ba6c9fbbba..1e0aea5fecb 100644
--- a/tests/test_command_crawl.py
+++ b/tests/test_command_crawl.py
@@ -199,6 +199,10 @@ async def start(self):
             "Using reactor: twisted.internet.asyncioreactor.AsyncioSelectorReactor"
             not in log
         )
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
         assert "Spider closed (finished)" in log
 
     def test_no_reactor(self, proj_path: Path) -> None:
diff --git a/tests/test_command_runspider.py b/tests/test_command_runspider.py
index 4d809c4f369..51073b99025 100644
--- a/tests/test_command_runspider.py
+++ b/tests/test_command_runspider.py
@@ -244,6 +244,10 @@ def test_asyncio_enabled_false(self, tmp_path: Path) -> None:
             "Using reactor: twisted.internet.asyncioreactor.AsyncioSelectorReactor"
             not in log
         )
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
 
     @pytest.mark.requires_uvloop
     def test_custom_asyncio_loop_enabled_true(self, tmp_path: Path) -> None:
diff --git a/tests/test_commands.py b/tests/test_commands.py
index b0b10b7bc0a..6de1ac66866 100644
--- a/tests/test_commands.py
+++ b/tests/test_commands.py
@@ -482,7 +482,11 @@ def test_project_asyncio_spider_settings_select_forced(
                 "{'TWISTED_REACTOR': 'twisted.internet.selectreactor.SelectReactor'}",
             )
 
-        self._assert_spider_works(self.NORMAL_MSG, proj_path, "sp")
+        _, _, err = proc(self.name, "sp", cwd=proj_path)
+        assert self.NORMAL_MSG in err
+        assert "It works!" in err
+        assert "Spider closed (finished)" in err
+        assert "FORCE_CRAWLER_PROCESS setting is deprecated" in err
         self._assert_spider_asyncio_fail(self.NORMAL_MSG, proj_path, "aiosp")
 
 
diff --git a/tests/test_crawler.py b/tests/test_crawler.py
index 430a98b76ac..6fd861799c5 100644
--- a/tests/test_crawler.py
+++ b/tests/test_crawler.py
@@ -133,6 +133,28 @@ def test_deprecated_spider_attr_ignored(self, attr: str, setting: str) -> None:
             crawler._apply_settings()
         assert crawler.settings.getint(setting) == 3
 
+    @pytest.mark.only_not_asyncio
+    def test_non_asyncio_reactor_deprecated(self) -> None:
+        with pytest.warns(
+            ScrapyDeprecationWarning,
+            match="Using a Twisted reactor other than "
+            "twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated",
+        ):
+            get_crawler()
+
+    @pytest.mark.parametrize("setting", [None, ""])
+    @pytest.mark.only_asyncio
+    @pytest.mark.requires_reactor
+    def test_twisted_reactor_empty_deprecated(self, setting: str | None) -> None:
+        with pytest.warns(
+            ScrapyDeprecationWarning,
+            match='Setting TWISTED_REACTOR to None or "" is deprecated',
+        ) as record:
+            get_crawler(settings_dict={"TWISTED_REACTOR": setting})
+        assert not any(
+            "Using a Twisted reactor other than" in str(w.message) for w in record
+        )
+
     def test_crawler_accepts_dict(self) -> None:
         crawler = get_crawler(DefaultSpider, {"foo": "bar"})
         assert crawler.settings["foo"] == "bar"
diff --git a/tests/test_crawler_subprocess.py b/tests/test_crawler_subprocess.py
index 1ff4de66a47..80b2ca62ad3 100644
--- a/tests/test_crawler_subprocess.py
+++ b/tests/test_crawler_subprocess.py
@@ -98,6 +98,10 @@ def test_asyncio_enabled_reactor(self) -> None:
             in log
         )
         assert "RuntimeError" not in log
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            not in log
+        )
 
     def test_ipv6_default_name_resolver(self) -> None:
         log = self.run_script("default_name_resolver.py")
@@ -321,6 +325,10 @@ def test_reactor_default_twisted_reactor_select(self) -> None:
             # also starts using the select reactor by default in a future
             # version of Twisted), then we will need to rethink this test.
             assert "Spider closed (finished)" in log
+            assert (
+                "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+                in log
+            )
         else:
             assert "Spider closed (finished)" not in log
             assert (
@@ -340,6 +348,10 @@ def test_reactor_select_twisted_reactor_select(self) -> None:
         log = self.run_script("reactor_select_twisted_reactor_select.py")
         assert "Spider closed (finished)" in log
         assert "ReactorAlreadyInstalledError" not in log
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
 
     def test_reactor_select_subclass_twisted_reactor_select(self) -> None:
         log = self.run_script("reactor_select_subclass_twisted_reactor_select.py")
@@ -353,6 +365,11 @@ def test_twisted_reactor_select(self) -> None:
         log = self.run_script("twisted_reactor_select.py")
         assert "Spider closed (finished)" in log
         assert "Using reactor: twisted.internet.selectreactor.SelectReactor" in log
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
+        assert "install_reactor() is deprecated" not in log
 
     @pytest.mark.skipif(
         platform.system() == "Windows", reason="PollReactor is not supported on Windows"
@@ -361,6 +378,10 @@ def test_twisted_reactor_poll(self) -> None:
         log = self.run_script("twisted_reactor_poll.py")
         assert "Spider closed (finished)" in log
         assert "Using reactor: twisted.internet.pollreactor.PollReactor" in log
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
 
     def test_twisted_reactor_asyncio_custom_settings_conflict(self) -> None:
         log = self.run_script("twisted_reactor_custom_settings_conflict.py")
@@ -369,6 +390,10 @@ def test_twisted_reactor_asyncio_custom_settings_conflict(self) -> None:
             "(twisted.internet.selectreactor.SelectReactor) does not match the requested one"
             in log
         )
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
 
     def test_reactorless(self) -> None:
         log = self.run_script("reactorless.py")
@@ -625,6 +650,20 @@ def test_explicit_default_reactor(self) -> None:
             "Using reactor: twisted.internet.asyncioreactor.AsyncioSelectorReactor"
             not in log
         )
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
+
+    def test_install_reactor_select(self) -> None:
+        log = self.run_script("install_reactor_select.py")
+        assert "Spider closed (finished)" in log
+        assert "Using reactor: twisted.internet.selectreactor.SelectReactor" in log
+        assert "Passing a non-asyncio reactor to install_reactor() is deprecated" in log
+        assert (
+            "Using a Twisted reactor other than twisted.internet.asyncioreactor.AsyncioSelectorReactor is deprecated"
+            in log
+        )
 
     def test_response_ip_address(self) -> None:
         log = self.run_script("ip_address.py")
diff --git a/tests/test_feedexport_async.py b/tests/test_feedexport_async.py
index bca51e523f1..d007ab5ae3f 100644
--- a/tests/test_feedexport_async.py
+++ b/tests/test_feedexport_async.py
@@ -30,7 +30,7 @@ async def suspend() -> None:
     """Let other coroutines run before resuming the calling one.
 
     Unlike :func:`asyncio.sleep`, this works with any value of the
-    :setting:`TWISTED_REACTOR` setting.
+    ``TWISTED_REACTOR`` setting.
     """
     d: Deferred[None] = Deferred()
     call_later(0, d.callback, None)
```

## 4. FAIL_TO_PASS tests

- `tests/test_command_crawl.py::TestCrawlCommand::test_default_reactor`
- `tests/test_command_runspider.py::TestRunSpiderCommand::test_asyncio_enabled_false`
- `tests/test_commands.py::TestCommandCrawlerProcess::test_project_asyncio_spider_settings_select_forced`
- `tests/test_crawler.py::TestCrawler::test_twisted_reactor_empty_deprecated[None]`
- `tests/test_crawler.py::TestCrawler::test_twisted_reactor_empty_deprecated[]`
- `tests/test_crawler_subprocess.py::TestCrawlerProcessSubprocess::test_reactor_select_twisted_reactor_select`
- `tests/test_crawler_subprocess.py::TestCrawlerProcessSubprocess::test_twisted_reactor_asyncio_custom_settings_conflict`
- `tests/test_crawler_subprocess.py::TestCrawlerProcessSubprocess::test_twisted_reactor_poll`
- `tests/test_crawler_subprocess.py::TestCrawlerProcessSubprocess::test_twisted_reactor_select`
- `tests/test_crawler_subprocess.py::TestCrawlerRunnerSubprocess::test_explicit_default_reactor`
- `tests/test_crawler_subprocess.py::TestCrawlerRunnerSubprocess::test_install_reactor_select`
