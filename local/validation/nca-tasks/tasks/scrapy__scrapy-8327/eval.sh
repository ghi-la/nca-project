#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff dac85847541aee8669885fd95d7ef6893297a815
git checkout dac85847541aee8669885fd95d7ef6893297a815 -- tests/test_crawler_subprocess.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/AsyncCrawlerProcess/asyncio_enabled_reactor_loop_not_current.py b/tests/AsyncCrawlerProcess/asyncio_enabled_reactor_loop_not_current.py
new file mode 100644
index 00000000000..411ef77c82b
--- /dev/null
+++ b/tests/AsyncCrawlerProcess/asyncio_enabled_reactor_loop_not_current.py
@@ -0,0 +1,22 @@
+import asyncio
+
+from twisted.internet import asyncioreactor
+
+import scrapy
+from scrapy.crawler import AsyncCrawlerProcess
+
+# Twisted doesn't make a loop passed to it the current event loop.
+asyncioreactor.install(asyncio.SelectorEventLoop())
+
+
+class NoRequestsSpider(scrapy.Spider):
+    name = "no_request"
+
+    async def start(self):
+        return
+        yield
+
+
+process = AsyncCrawlerProcess()
+process.crawl(NoRequestsSpider)
+process.start()
diff --git a/tests/AsyncCrawlerRunner/reactorless_loop_not_running.py b/tests/AsyncCrawlerRunner/reactorless_loop_not_running.py
new file mode 100644
index 00000000000..4cc6b3348f5
--- /dev/null
+++ b/tests/AsyncCrawlerRunner/reactorless_loop_not_running.py
@@ -0,0 +1,23 @@
+import asyncio
+
+from scrapy import Spider
+from scrapy.crawler import AsyncCrawlerRunner
+from scrapy.utils.log import configure_logging
+
+
+class NoRequestsSpider(Spider):
+    name = "no_request"
+
+    async def start(self):
+        return
+        yield
+
+
+configure_logging()
+loop = asyncio.new_event_loop()
+asyncio.set_event_loop(loop)
+runner = AsyncCrawlerRunner(
+    settings={"TWISTED_REACTOR_ENABLED": False, "MEMUSAGE_ENABLED": False}
+)
+runner.crawl(NoRequestsSpider)
+loop.run_until_complete(runner.join())
diff --git a/tests/test_crawler_subprocess.py b/tests/test_crawler_subprocess.py
index 057c03f358b..de3d00813be 100644
--- a/tests/test_crawler_subprocess.py
+++ b/tests/test_crawler_subprocess.py
@@ -218,6 +218,11 @@ def test_asyncio_enabled_reactor_different_loop(self) -> None:
             "setting (uvloop.Loop)"
         ) in log
 
+    def test_asyncio_enabled_reactor_loop_not_current(self) -> None:
+        log = self.run_script("asyncio_enabled_reactor_loop_not_current.py")
+        assert "Spider closed (finished)" in log
+        assert "ERROR: " not in log
+
     def test_default_loop_asyncio_deferred_signal(self) -> None:
         log = self.run_script("asyncio_deferred_signal.py")
         assert "Spider closed (finished)" in log
@@ -371,11 +376,6 @@ def test_reactorless(self) -> None:
             in log
         )
 
-    def test_asyncio_enabled_reactor_loop_not_current(self) -> None:
-        log = self.run_script("asyncio_enabled_reactor_loop_not_current.py")
-        assert "Spider closed (finished)" in log
-        assert "ERROR: " not in log
-
 
 class TestAsyncCrawlerProcessSubprocess(TestCrawlerProcessSubprocessBase):
     @property
@@ -672,6 +672,14 @@ def test_reactorless_simple(self) -> None:
         assert log.count("WARNING: AiohttpDownloadHandler is experimental") == 2
         assert log.count("WARNING: ") == 2
 
+    def test_reactorless_loop_not_running(self) -> None:
+        log = self.run_script("reactorless_loop_not_running.py")
+        assert "Spider closed (finished)" in log
+        assert (
+            "Calling AsyncCrawlerRunner.crawl() without a running asyncio event"
+            " loop when TWISTED_REACTOR_ENABLED is False is deprecated"
+        ) in log
+
     def test_reactorless_custom_settings(self) -> None:
         """Setting TWISTED_REACTOR_ENABLED=False in spider settings is not
         currently supported, AsyncCrawlerRunner will expect a reactor installed
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors -n 1 --timeout=60 --timeout-method=thread tests/test_crawler_subprocess.py
: '>>>>> End Test Output'
git checkout dac85847541aee8669885fd95d7ef6893297a815 -- tests/test_crawler_subprocess.py
