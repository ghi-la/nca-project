#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 5d789b24f994bcdfca97c34d976c73739e064849
git checkout 5d789b24f994bcdfca97c34d976c73739e064849 -- tests/test_http_response_text.py tests/test_selector.py tests/test_spidermiddleware.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/test_http_response_text.py tests/test_selector.py tests/test_spidermiddleware.py
: '>>>>> End Test Output'
git checkout 5d789b24f994bcdfca97c34d976c73739e064849 -- tests/test_http_response_text.py tests/test_selector.py tests/test_spidermiddleware.py
