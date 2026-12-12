Reproduced on master. `get_retry_request(response.request, ...)` returns `request.copy()`, and `response.request.meta` *is* `response.meta`. So the retry carries `download_latency`, `cache_timestamp` and its new `retry_times`, which is exactly what the middleware looks for, even though carrying them is the whole point of a retry.

I fixed it in the middleware instead of in `get_retry_request`: skip the check when the yielded request looks like a retry of the response's own request, meaning same url/method/body and `retry_times` one higher than the source. A plain `meta=response.meta` copy keeps the same `retry_times`, so that still warns, and so does `retry_times` set on some unrelated request.

```diff
diff --git a/scrapy/spidermiddlewares/metacopy.py b/scrapy/spidermiddlewares/metacopy.py
index a46e820..a7e8fdf 100644
--- a/scrapy/spidermiddlewares/metacopy.py
+++ b/scrapy/spidermiddlewares/metacopy.py
@@ -47,7 +47,7 @@ class MetaCopyDetectionMiddleware(BaseSpiderMiddleware):
         if response is None:
             return request
 
-        if not self._warned:
+        if not self._warned and not self._is_retry(request, response):
             found = self._keys & request.meta.keys()
             if found:
                 spider_name = type(self.crawler.spider).__name__
@@ -63,3 +63,22 @@ class MetaCopyDetectionMiddleware(BaseSpiderMiddleware):
                 self._warned = True
 
         return request
+
+    @staticmethod
+    def _is_retry(request: Request, response: Response) -> bool:
+        """Return ``True`` if *request* looks like a retry of the request of
+        *response*, e.g. one built with
+        :func:`~scrapy.downloadermiddlewares.retry.get_retry_request`.
+
+        A retry is a copy of the source request, so it carries its meta keys
+        on purpose.
+        """
+        source = response.request
+        if source is None:
+            return False
+        return (
+            request.meta.get("retry_times") == source.meta.get("retry_times", 0) + 1
+            and request.url == source.url
+            and request.method == source.method
+            and request.body == source.body
+        )
```

Tests added to `tests/test_spidermiddleware_metacopy.py`:
- `get_retry_request()` on a response with `download_latency`/`cache_timestamp`: no warning, request passes through
- a second retry (`retry_times` 1 → 2): no warning
- same-URL request with copied meta (same `retry_times`): still warns
- `retry_times` on a different request (POST): still warns

The first two fail on master and pass with the patch. `tests/test_spidermiddleware*.py` (175) and `test_downloadermiddleware_retry.py` pass, and ruff check/format are clean.

Another way to do it would be a private marker that `get_retry_request` sets, but that ends up in user-visible meta, so I went with the heuristic. Happy to open a PR either way.
