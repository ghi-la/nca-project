#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 596523da9120f115042ecbfbccfc895a1d052b13
git checkout 596523da9120f115042ecbfbccfc895a1d052b13 -- conftest.py scrapy/utils/test.py tests/test_command_crawl.py tests/test_command_runspider.py tests/test_commands.py tests/test_crawler.py tests/test_crawler_subprocess.py tests/test_feedexport_async.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/test_command_crawl.py tests/test_command_runspider.py tests/test_commands.py tests/test_crawler.py tests/test_crawler_subprocess.py tests/test_feedexport_async.py
: '>>>>> End Test Output'
git checkout 596523da9120f115042ecbfbccfc895a1d052b13 -- conftest.py scrapy/utils/test.py tests/test_command_crawl.py tests/test_command_runspider.py tests/test_commands.py tests/test_crawler.py tests/test_crawler_subprocess.py tests/test_feedexport_async.py
