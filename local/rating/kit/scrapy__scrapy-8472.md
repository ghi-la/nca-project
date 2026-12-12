# scrapy__scrapy-8472

- repo: `scrapy/scrapy`, created: 2026-11-07, base_commit: `1bc0473909e4`
- PR: https://github.com/scrapy/scrapy/pull/8472
- issue: https://github.com/scrapy/scrapy/issues/8447
- FAIL_TO_PASS: 3 tests, PASS_TO_PASS: 9 tests, collection_error: **no**

## 1. Issue (what the agent sees)

MetaCopyDetectionMiddleware warns on requests created by get_retry_request()
`get_retry_request()` is meant to be called from spider callbacks, but `MetaCopyDetectionMiddleware` warns that the spider “copied” response.meta: ['cache_timestamp', 'download_latency', 'retry_times'].

## 2. Gold patch

```diff
diff --git a/docs/topics/spider-middleware.rst b/docs/topics/spider-middleware.rst
index bf87a904915..049f45d4dd6 100644
--- a/docs/topics/spider-middleware.rst
+++ b/docs/topics/spider-middleware.rst
@@ -328,6 +328,11 @@ MetaCopyDetectionMiddleware
    should not be copied from :attr:`response.meta <scrapy.http.Response.meta>`
    into new requests. See :attr:`~scrapy.http.Request.meta` to learn why.
 
+   Requests built with
+   :func:`~scrapy.downloadermiddlewares.retry.get_retry_request` are not
+   checked, since a retry carries the meta of the request it retries on
+   purpose.
+
    Only 1 warning is emitted per crawl.
 
    MetaCopyDetectionMiddleware settings
diff --git a/scrapy/downloadermiddlewares/retry.py b/scrapy/downloadermiddlewares/retry.py
index 778426eab5e..314ed8ceaa8 100644
--- a/scrapy/downloadermiddlewares/retry.py
+++ b/scrapy/downloadermiddlewares/retry.py
@@ -11,6 +11,7 @@
 
 from logging import Logger, getLevelNamesMapping, getLogger
 from typing import TYPE_CHECKING, Self
+from weakref import WeakSet
 
 from scrapy.exceptions import NotConfigured
 from scrapy.utils.decorators import _warn_spider_arg
@@ -28,6 +29,11 @@
 
 retry_logger = getLogger(__name__)
 
+# Requests built by get_retry_request(), which carry the meta of the request
+# they retry on purpose, so that MetaCopyDetectionMiddleware does not warn
+# about them.
+_retry_requests: WeakSet[Request] = WeakSet()
+
 
 def get_retry_request(
     request: Request,
@@ -106,6 +112,7 @@ def parse(self, response):
         new_request: Request = request.copy()
         new_request.meta["retry_times"] = retry_times
         new_request.meta["skip_dupefilter_once"] = True
+        _retry_requests.add(new_request)
         if priority_adjust is None:
             priority_adjust = settings.getint("RETRY_PRIORITY_ADJUST")
         new_request.priority = request.priority + priority_adjust
diff --git a/scrapy/spidermiddlewares/metacopy.py b/scrapy/spidermiddlewares/metacopy.py
index a46e8209fd2..e74195abf53 100644
--- a/scrapy/spidermiddlewares/metacopy.py
+++ b/scrapy/spidermiddlewares/metacopy.py
@@ -3,6 +3,7 @@
 import logging
 from typing import TYPE_CHECKING
 
+from scrapy.downloadermiddlewares.retry import _retry_requests
 from scrapy.spidermiddlewares.base import BaseSpiderMiddleware
 
 if TYPE_CHECKING:
@@ -47,7 +48,7 @@ def get_processed_request(
         if response is None:
             return request
 
-        if not self._warned:
+        if not self._warned and request not in _retry_requests:
             found = self._keys & request.meta.keys()
             if found:
                 spider_name = type(self.crawler.spider).__name__
```

## 3. Test patch

```diff
diff --git a/tests/test_spidermiddleware_metacopy.py b/tests/test_spidermiddleware_metacopy.py
index bd66f3e34c0..48ec552e0df 100644
--- a/tests/test_spidermiddleware_metacopy.py
+++ b/tests/test_spidermiddleware_metacopy.py
@@ -1,10 +1,11 @@
 from __future__ import annotations
 
-from logging import WARNING
+from logging import WARNING, LogRecord
 from typing import TYPE_CHECKING
 
 import pytest
 
+from scrapy.downloadermiddlewares.retry import get_retry_request
 from scrapy.http import Request, Response
 from scrapy.spidermiddlewares.metacopy import MetaCopyDetectionMiddleware
 from scrapy.spiders import Spider
@@ -132,3 +133,94 @@ def test_no_warning_for_start_requests(
     with caplog.at_level(WARNING):
         list(mw.process_spider_output(None, [req]))
     assert not caplog.records
+
+
+def warnings(caplog: pytest.LogCaptureFixture) -> list[LogRecord]:
+    """Return the captured warnings, leaving out e.g. the debug message that
+    get_retry_request() logs."""
+    return [record for record in caplog.records if record.levelno >= WARNING]
+
+
+def make_downloaded_response(url: str = "https://example.com") -> Response:
+    """Return a response whose request has the meta keys that Scrapy
+    components set while downloading it."""
+    request = Request(
+        url,
+        meta={
+            "cache_timestamp": 1700000000,
+            "download_latency": 0.5,
+            "redirect_times": 1,
+            "redirect_urls": ["https://example.com/old"],
+        },
+    )
+    return Response(url, request=request)
+
+
+def test_no_warning_for_retry_request(
+    crawler: Crawler,
+    mw: MetaCopyDetectionMiddleware,
+    caplog: pytest.LogCaptureFixture,
+) -> None:
+    crawler.spider = crawler._create_spider("foo")
+    response = make_downloaded_response()
+    assert response.request is not None
+    req = get_retry_request(response.request, spider=crawler.spider, reason="empty")
+    assert req is not None
+    with caplog.at_level(WARNING):
+        assert process(mw, [req], response=response) == [req]
+    assert not warnings(caplog)
+
+
+def test_no_warning_for_second_retry_request(
+    crawler: Crawler,
+    mw: MetaCopyDetectionMiddleware,
+    caplog: pytest.LogCaptureFixture,
+) -> None:
+    crawler.spider = crawler._create_spider("foo")
+    response = make_downloaded_response()
+    assert response.request is not None
+    response.request.meta["retry_times"] = 1
+    req = get_retry_request(response.request, spider=crawler.spider, reason="empty")
+    assert req is not None
+    assert req.meta["retry_times"] == 2
+    with caplog.at_level(WARNING):
+        process(mw, [req], response=response)
+    assert not warnings(caplog)
+
+
+def test_warns_on_copied_meta_after_retry_request(
+    crawler: Crawler,
+    mw: MetaCopyDetectionMiddleware,
+    caplog: pytest.LogCaptureFixture,
+) -> None:
+    """Skipping a retry does not use up the warning of the crawl."""
+    crawler.spider = crawler._create_spider("foo")
+    response = make_downloaded_response()
+    assert response.request is not None
+    retry = get_retry_request(response.request, spider=crawler.spider, reason="empty")
+    assert retry is not None
+    copy = Request("https://example.com/1", meta=response.meta)
+    with caplog.at_level(WARNING):
+        process(mw, [retry, copy], response=response)
+    assert len(warnings(caplog)) == 1
+    assert "download_latency" in caplog.text
+    assert "https://example.com/1" in caplog.text
+
+
+def test_warns_on_copy_of_retry_request(
+    crawler: Crawler,
+    mw: MetaCopyDetectionMiddleware,
+    caplog: pytest.LogCaptureFixture,
+) -> None:
+    """Only the request that get_retry_request() returns is skipped, not
+    requests built from it."""
+    crawler.spider = crawler._create_spider("foo")
+    response = make_downloaded_response()
+    assert response.request is not None
+    retry = get_retry_request(response.request, spider=crawler.spider, reason="empty")
+    assert retry is not None
+    req = retry.replace(url="https://example.com/1")
+    with caplog.at_level(WARNING):
+        process(mw, [req], response=response)
+    assert len(warnings(caplog)) == 1
+    assert "retry_times" in caplog.text
```

## 4. FAIL_TO_PASS tests

- `tests/test_spidermiddleware_metacopy.py::test_no_warning_for_retry_request`
- `tests/test_spidermiddleware_metacopy.py::test_no_warning_for_second_retry_request`
- `tests/test_spidermiddleware_metacopy.py::test_warns_on_copied_meta_after_retry_request`
