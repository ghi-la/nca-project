# scrapy__scrapy-8245

- repo: `scrapy/scrapy`, created: 2026-09-29, base_commit: `5d789b24f994`
- PR: https://github.com/scrapy/scrapy/pull/8245
- issue: https://github.com/scrapy/scrapy/issues/2977
- FAIL_TO_PASS: 5 tests, PASS_TO_PASS: 302 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Response data is not released after processing?
Hello,

code sample:
```
def start_requests(self):
    for url in url_list:
            yield scrapy.Request(url=url, headers = xxx, callback=self.parse, errback=None,dont_filter=False)

def parse(self, response):
    ...
    response.xpath('//*[@id="feed-main-list"]/li')
    ...
```
If we call selector related function like xpath(...), the response data will not be released after parsing of each url.

In scrapy/http/response/text.py, 
```
class TextResponse(Response):
...
    def selector(self):
        from scrapy.selector import Selector
        if self._cached_selector is None:
            self._cached_selector = Selector(self)
        return self._cached_selector

    def xpath(self, query, **kwargs):
        return self.selector.xpath(query, **kwargs)
```
It has the cyclic reference like response -> Selector -> response.
In my rough test, if i don't use self._cached_selector to keep Selector object, the memory usage will reduce from 6x% -> 4x%. 

So, am i right? or how to understand it?

## 2. Gold patch

```diff
diff --git a/scrapy/core/spidermw.py b/scrapy/core/spidermw.py
index 4d82c9265ee..d910ec59826 100644
--- a/scrapy/core/spidermw.py
+++ b/scrapy/core/spidermw.py
@@ -155,7 +155,13 @@ def _process_spider_exception(
         # offering it to those middlewares again.
         with suppress(AttributeError):
             exception._spidermw_unhandled = True  # type: ignore[attr-defined]
-        raise exception
+        # The traceback of the exception includes this frame, so this local
+        # variable would keep them in a reference cycle, and with them the
+        # response.
+        try:
+            raise exception
+        finally:
+            del exception
 
     def _process_spider_output(
         self,
diff --git a/scrapy/http/response/text.py b/scrapy/http/response/text.py
index 41123980061..1a0b5c31775 100644
--- a/scrapy/http/response/text.py
+++ b/scrapy/http/response/text.py
@@ -8,6 +8,7 @@
 from __future__ import annotations
 
 import json
+import weakref
 from contextlib import suppress
 from typing import TYPE_CHECKING, Any, cast
 from urllib.parse import urljoin
@@ -170,7 +171,11 @@ def selector(self) -> Selector:
             # circular import
             from scrapy.selector import Selector  # noqa: PLC0415
 
-            self._cached_selector = Selector(self)
+            selector = Selector(self)
+            # The weak reference lets the response be freed as soon as nothing
+            # else refers to it.
+            selector._response = weakref.ref(self)
+            self._cached_selector = selector
         return self._cached_selector
 
     def jmespath(self, query: str, **kwargs: Any) -> SelectorList:
diff --git a/scrapy/selector/unified.py b/scrapy/selector/unified.py
index 69344814b20..d351ca84ee6 100644
--- a/scrapy/selector/unified.py
+++ b/scrapy/selector/unified.py
@@ -1,5 +1,6 @@
 from __future__ import annotations
 
+import weakref
 from typing import Any, Literal
 
 from parsel import Selector as _ParselSelector
@@ -71,7 +72,7 @@ class Selector(_ParselSelector, object_ref):
        supported.
     """
 
-    __slots__ = ["response"]
+    __slots__ = ["_response"]
     selectorlist_cls = SelectorList
 
     def __init__(
@@ -117,9 +118,15 @@ def __init__(
                 text = response.text
             kwargs.setdefault("base_url", get_base_url(response))
 
-        self.response = response
+        self._response: TextResponse | weakref.ref[TextResponse] | None = response
 
         if root is not _NOT_SET:
             kwargs["root"] = root
 
         super().__init__(text=text, type=type, **kwargs)
+
+    @property
+    def response(self) -> TextResponse | None:
+        if isinstance(self._response, weakref.ref):
+            return self._response()
+        return self._response
```

## 3. Test patch

```diff
diff --git a/tests/test_http_response_text.py b/tests/test_http_response_text.py
index eb9283fe18a..d3bf4d7c0ee 100644
--- a/tests/test_http_response_text.py
+++ b/tests/test_http_response_text.py
@@ -1,6 +1,9 @@
 from __future__ import annotations
 
 import codecs
+import gc
+import platform
+import weakref
 from typing import cast
 from unittest import mock
 
@@ -277,6 +280,22 @@ def test_selector(self):
         assert response.selector.css("title::text").getall() == ["Some page"]
         assert response.selector.re("Some (.*)</title>") == ["page"]
 
+    @pytest.mark.skipif(
+        platform.python_implementation() != "CPython",
+        reason="Relies on reference counting",
+    )
+    def test_selector_response_refcounting(self):
+        response = self.response_class("http://www.example.com", body=b"<a>b</a>")
+        selector = response.selector
+        ref = weakref.ref(response)
+        gc.disable()
+        try:
+            del response
+            assert ref() is None
+        finally:
+            gc.enable()
+        assert selector.response is None
+
     def test_selector_shortcuts(self):
         body = b"<html><head><title>Some page</title><body></body></html>"
         response = self.response_class("http://www.example.com", body=body)
diff --git a/tests/test_selector.py b/tests/test_selector.py
index 482ca84077c..802edfd675f 100644
--- a/tests/test_selector.py
+++ b/tests/test_selector.py
@@ -130,6 +130,10 @@ def test_weakref_slots(self):
             f"{x.__class__.__name__} does not use __slots__"
         )
 
+    def test_response(self):
+        response = TextResponse(url="http://example.com", body=b"")
+        assert Selector(response).response is response
+
     def test_selector_bad_args(self):
         with pytest.raises(ValueError, match="received both response and text"):
             Selector(TextResponse(url="http://example.com", body=b""), text="")
diff --git a/tests/test_spidermiddleware.py b/tests/test_spidermiddleware.py
index 62037234caa..a2906613f16 100644
--- a/tests/test_spidermiddleware.py
+++ b/tests/test_spidermiddleware.py
@@ -1,5 +1,8 @@
 from __future__ import annotations
 
+import gc
+import platform
+import weakref
 from collections.abc import AsyncIterator, Iterable
 from inspect import isasyncgen
 from typing import TYPE_CHECKING, Any, cast
@@ -104,6 +107,30 @@ async def process_spider_output(self, response, result):
         with pytest.raises(ZeroDivisionError):
             await collect_asyncgen(it)
 
+    @pytest.mark.skipif(
+        platform.python_implementation() != "CPython",
+        reason="Relies on reference counting",
+    )
+    @coroutine_test
+    async def test_response_refcounting(self):
+        class RaiseExceptionProcessSpiderOutputMiddleware:
+            async def process_spider_output(self, response, result):
+                1 / 0
+                yield
+
+        self.mwman._add_middleware(RaiseExceptionProcessSpiderOutputMiddleware())
+        it = await self._scrape_response()
+        ref = weakref.ref(self.response)
+        del self.response
+        gc.disable()
+        try:
+            with pytest.raises(ZeroDivisionError):
+                await collect_asyncgen(it)
+            del it
+            assert ref() is None
+        finally:
+            gc.enable()
+
 
 class TestBaseAsyncSpiderMiddleware(TestSpiderMiddleware):
     """Helpers for testing sync, async and mixed middlewares.
```

## 4. FAIL_TO_PASS tests

- `tests/test_http_response_text.py::TestCustomResponse::test_selector_response_refcounting`
- `tests/test_http_response_text.py::TestHtmlResponse::test_selector_response_refcounting`
- `tests/test_http_response_text.py::TestTextResponse::test_selector_response_refcounting`
- `tests/test_http_response_text.py::TestXmlResponse::test_selector_response_refcounting`
- `tests/test_spidermiddleware.py::TestProcessSpiderExceptionReRaise::test_response_refcounting`
