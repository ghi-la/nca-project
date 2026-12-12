#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff eba114d98ecd3986f23af6facb524fc4ac4d8f71
git checkout eba114d98ecd3986f23af6facb524fc4ac4d8f71 -- tests/test_command_shell.py tests/test_engine_lifecycle.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/test_command_shell.py b/tests/test_command_shell.py
index 3550265e837..a483f5abd79 100644
--- a/tests/test_command_shell.py
+++ b/tests/test_command_shell.py
@@ -13,6 +13,7 @@
 from pexpect.popen_spawn import PopenSpawn
 
 from scrapy import Spider
+from scrapy.core.engine import EngineState
 from scrapy.http import Request, Response
 from scrapy.shell import Shell, inspect_response
 from scrapy.utils.reactor import _asyncio_reactor_path
@@ -187,9 +188,22 @@ def create_files(self, proj_path: Path) -> None:
         (proj_path / self.project_name / "spiders" / "myspider.py").write_text(
             """
 import scrapy
+from scrapy.exceptions import CloseSpider
 
 class MySpider(scrapy.Spider):
     name = "myspider"
+
+class ClosingSpider(scrapy.Spider):
+    name = "closing"
+
+    @classmethod
+    def from_crawler(cls, crawler, *args, **kwargs):
+        spider = super().from_crawler(crawler, *args, **kwargs)
+        crawler.signals.connect(spider.spider_opened, scrapy.signals.spider_opened)
+        return spider
+
+    def spider_opened(self):
+        raise CloseSpider("unavailable")
 """,
             encoding="utf-8",
         )
@@ -207,6 +221,22 @@ def test_spider(self, proj_path: Path, mockserver: MockServer) -> None:
         assert ret == 0, err
         assert out.strip() == "myspider"
 
+    def test_spider_closed_on_open(
+        self, proj_path: Path, mockserver: MockServer
+    ) -> None:
+        ret, _, err = proc(
+            "shell",
+            "--spider",
+            "closing",
+            mockserver.url("/text"),
+            "-c",
+            "response",
+            cwd=proj_path,
+        )
+        assert ret == 1
+        assert "Closing spider (unavailable)" in err
+        assert "RuntimeError: Spider 'closing' was closed while opening" in err
+
 
 class TestInteractiveShell:
     # Starting an interactive shell involves an interpreter start-up, Scrapy
@@ -402,6 +432,7 @@ async def test_open_spider_explicit_spider(self) -> None:
         crawler = get_crawler()
         crawler.engine = MagicMock()
         crawler.engine.open_spider_async = AsyncMock()
+        crawler.engine.state = EngineState.SPIDER_OPEN
         shell = Shell(crawler)
         spider = Spider.from_crawler(crawler, "test")
         await shell._open_spider(spider)
diff --git a/tests/test_engine_lifecycle.py b/tests/test_engine_lifecycle.py
index d0a614feca8..456e36f9bdb 100644
--- a/tests/test_engine_lifecycle.py
+++ b/tests/test_engine_lifecycle.py
@@ -10,7 +10,7 @@
 from scrapy import Request, signals
 from scrapy.core.engine import EngineState, ExecutionEngine
 from scrapy.core.scheduler import BaseScheduler
-from scrapy.exceptions import ScrapyDeprecationWarning
+from scrapy.exceptions import CloseSpider, ScrapyDeprecationWarning
 from scrapy.utils.defer import (
     _schedule_coro,
     deferred_from_coro,
@@ -37,6 +37,7 @@ def __init__(self, crawler: Crawler) -> None:
         self.crawler = crawler
         self.calls: list[tuple[str, EngineState]] = []
         self.close_reasons: list[str] = []
+        self.close_errors: list[bool] = []
         # Keep strong references to the handlers: signal connections are weak.
         self._handlers = [self._make_handler(name) for name in self.SIGNALS]
         for name, handler in zip(self.SIGNALS, self._handlers, strict=True):
@@ -48,6 +49,7 @@ def handler(**kwargs: Any) -> None:
             self.calls.append((name, self.crawler.engine.state))
             if name == "spider_closed":
                 self.close_reasons.append(kwargs["reason"])
+                self.close_errors.append(kwargs["error"])
 
         return handler
 
@@ -82,6 +84,11 @@ def close(self, reason: str) -> Deferred[None]:
         return self.unblock_close
 
 
+class ClosingPipeline:
+    def open_spider(self) -> None:
+        raise CloseSpider("early", error=True)
+
+
 def make_engine(crawler: Crawler) -> ExecutionEngine:
     """Create the engine of *crawler* as Crawler.crawl_async() (and scrapy
     shell) would, without opening or starting anything."""
@@ -404,6 +411,89 @@ def closed(error: bool, **kwargs: Any) -> None:
         assert_state(engine, EngineState.STOPPED)
         assert errors == [True]
 
+    @coroutine_test
+    async def test_close_spider_exception_from_component(self) -> None:
+        """CloseSpider raised by a component while the spider is opening
+        closes the spider once it is open, instead of being raised."""
+        crawler = get_crawler(
+            DefaultSpider, settings_dict={"ITEM_PIPELINES": {ClosingPipeline: 1}}
+        )
+        recorder = SignalRecorder(crawler)
+        engine = make_engine(crawler)
+        await engine.open_spider_async()
+        assert_state(engine, EngineState.STOPPED)
+        assert recorder.names == NEVER_STARTED_SIGNAL_ORDER
+        assert recorder.close_reasons == ["early"]
+        assert recorder.close_errors == [True]
+
+    @coroutine_test
+    async def test_close_spider_exception_from_spider_opened(self) -> None:
+        """CloseSpider raised by a spider_opened handler closes the spider
+        once it is open, instead of being raised."""
+        crawler = get_crawler(DefaultSpider)
+        recorder = SignalRecorder(crawler)
+        engine = make_engine(crawler)
+
+        def close(**kwargs: Any) -> None:
+            raise CloseSpider("early", error=True)
+
+        crawler.signals.connect(close, signals.spider_opened)
+        await engine.open_spider_async()
+        assert_state(engine, EngineState.STOPPED)
+        assert recorder.names == NEVER_STARTED_SIGNAL_ORDER
+        assert recorder.close_reasons == ["early"]
+        assert recorder.close_errors == [True]
+
+    @coroutine_test
+    async def test_close_spider_call_wins_over_exception(self) -> None:
+        """The first close requested while the spider is opening wins, and a
+        CloseSpider raised by a spider_opened handler only counts as requested
+        once all spider_opened handlers have finished."""
+        crawler = get_crawler(DefaultSpider)
+        recorder = SignalRecorder(crawler)
+        engine = make_engine(crawler)
+
+        def raise_close_spider(**kwargs: Any) -> None:
+            raise CloseSpider("exception")
+
+        async def call_close_spider(**kwargs: Any) -> None:
+            await engine.close_spider_async(reason="call")
+
+        crawler.signals.connect(raise_close_spider, signals.spider_opened)
+        crawler.signals.connect(call_close_spider, signals.spider_opened)
+        await engine.open_spider_async()
+        assert_state(engine, EngineState.STOPPED)
+        assert recorder.close_reasons == ["call"]
+
+    @coroutine_test
+    async def test_close_spider_during_failed_open(self) -> None:
+        """A close requested while the spider is opening is performed even if
+        opening the spider then fails."""
+        opening: Deferred[None] = Deferred()
+        fail_open: Deferred[None] = Deferred()
+
+        class FailingPipeline:
+            async def open_spider(self) -> None:
+                opening.callback(None)
+                await maybe_deferred_to_future(fail_open)
+                raise ValueError("open failed")
+
+        crawler = get_crawler(
+            DefaultSpider, settings_dict={"ITEM_PIPELINES": {FailingPipeline: 1}}
+        )
+        recorder = SignalRecorder(crawler)
+        crawl_dfd = deferred_from_coro(crawler.crawl_async())
+        await maybe_deferred_to_future(opening)
+        engine = crawler.engine
+        assert engine is not None
+        await engine.close_spider_async(reason="early", error=True)
+        fail_open.callback(None)
+        with pytest.raises(ValueError, match="open failed"):
+            await maybe_deferred_to_future(crawl_dfd)
+        assert_state(engine, EngineState.STOPPED)
+        assert recorder.close_reasons == ["early"]
+        assert recorder.close_errors == [True]
+
     @coroutine_test
     async def test_stop_during_open(self) -> None:
         """stop_async() while the spider is opening is performed once the
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/test_command_shell.py tests/test_engine_lifecycle.py
: '>>>>> End Test Output'
git checkout eba114d98ecd3986f23af6facb524fc4ac4d8f71 -- tests/test_command_shell.py tests/test_engine_lifecycle.py
