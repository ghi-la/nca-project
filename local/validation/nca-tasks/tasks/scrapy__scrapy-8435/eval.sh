#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 71e4b2b074b38913dbbab671f36a8624954415ac
git checkout 71e4b2b074b38913dbbab671f36a8624954415ac -- tests/test_downloadermiddleware_robotstxt.py tests/test_spider_sitemap.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/test_downloadermiddleware_robotstxt.py b/tests/test_downloadermiddleware_robotstxt.py
index 821bdccccf8..8c1916f1b4b 100644
--- a/tests/test_downloadermiddleware_robotstxt.py
+++ b/tests/test_downloadermiddleware_robotstxt.py
@@ -271,6 +271,33 @@ async def test_robotstxt_request_download_error(
         assert "Robotstxt address not found" in caplog.text
         await self.assertNotIgnored(Request("http://site.local/allowed"), middleware)
 
+    @pytest.mark.parametrize(
+        "follow_up_url",
+        ["http://site.local/robots.txt", "https://site.local/robots.txt"],
+    )
+    @pytest.mark.parametrize("fails", [False, True])
+    @coroutine_test
+    async def test_robotstxt_request_retried_or_redirected(
+        self, follow_up_url: str, fails: bool
+    ) -> None:
+        self.crawler.settings.set("ROBOTSTXT_OBEY", True)
+        middleware = build_from_crawler(RobotsTxtMiddleware, self.crawler)
+        request = Request("http://site.local/robots.txt")
+        await middleware.process_request(request)
+        follow_up = request.replace(url=follow_up_url)
+        await self.assertNotIgnored(follow_up, middleware)
+        blocked = Request("http://site.local/blocked")
+        if fails:
+            err = CannotResolveHostError("Robotstxt address not found")
+            await middleware.process_exception(follow_up, err)
+            await self.assertNotIgnored(blocked, middleware)
+        else:
+            body = b"User-agent: *\nDisallow: /blocked\n"
+            response = TextResponse(follow_up_url, body=body)
+            await middleware.process_response(follow_up, response)
+            await self.assertIgnored(blocked, middleware)
+        assert not self.crawler.engine.download_async.called
+
     @coroutine_test
     async def test_robotstxt_process_exception_ignores_unrelated_request(
         self,
@@ -359,6 +386,31 @@ async def test_robotstxt_download_handler(self) -> None:
         assert robotsreq.meta["download_handler"] == "named"
         assert robotsreq.meta["is_robotstxt_request"] is True
 
+    @pytest.mark.parametrize("ignored_first", [False, True])
+    @coroutine_test
+    async def test_robotstxt_per_scheme(self, ignored_first: bool) -> None:
+        allowed_url = "http://site.local/blocked"
+        ignored_url = "https://site.local/blocked"
+        self.crawler.settings.set("ROBOTSTXT_OBEY", True)
+        robots = {
+            "http://site.local/robots.txt": b"User-agent: *\nDisallow:\n",
+            "https://site.local/robots.txt": b"User-agent: *\nDisallow: /blocked\n",
+        }
+
+        async def return_response(request: Request) -> Response:
+            return TextResponse(request.url, body=robots[request.url])
+
+        self.crawler.engine.download_async.side_effect = return_response
+        middleware = build_from_crawler(RobotsTxtMiddleware, self.crawler)
+        if ignored_first:
+            await self.assertIgnored(Request(ignored_url), middleware)
+            await self.assertNotIgnored(Request(allowed_url), middleware)
+        else:
+            await self.assertNotIgnored(Request(allowed_url), middleware)
+            await self.assertIgnored(Request(ignored_url), middleware)
+        calls = self.crawler.engine.download_async.call_args_list
+        assert sorted(call[0][0].url for call in calls) == sorted(robots)
+
     async def assertNotIgnored(
         self, request: Request, middleware: RobotsTxtMiddleware
     ) -> None:
diff --git a/tests/test_spider_sitemap.py b/tests/test_spider_sitemap.py
index 96554349051..644359d1380 100644
--- a/tests/test_spider_sitemap.py
+++ b/tests/test_spider_sitemap.py
@@ -176,6 +176,27 @@ def sitemaps(self):
             "http://www.example.com/sitemap-from-parser.xml",
         ]
 
+    def test_get_sitemap_urls_from_robots_parsed_signal_other_scheme(self):
+        crawler = get_crawler(self.spider_class, settings_dict={"ROBOTSTXT_OBEY": True})
+        spider = self.spider_class.from_crawler(crawler, "example.com")
+
+        class FakeRobotParser:
+            def sitemaps(self):
+                return ["/sitemap-http.xml"]
+
+        crawler.signals.send_catch_log(
+            signal=signals.robots_parsed,
+            robotparser=FakeRobotParser(),
+            request=Request("http://www.example.com/robots.txt"),
+            response=TextResponse("http://www.example.com/robots.txt"),
+        )
+
+        robots = b"Sitemap: https://www.example.com/sitemap-https.xml\n"
+        r = TextResponse(url="https://www.example.com/robots.txt", body=robots)
+        assert [req.url for req in spider._parse_sitemap(r)] == [
+            "https://www.example.com/sitemap-https.xml",
+        ]
+
     def test_robots_parsed_signal_not_connected_without_robotstxt_obey(self):
         crawler = get_crawler(self.spider_class)
         spider = self.spider_class.from_crawler(crawler, "example.com")
@@ -202,7 +223,7 @@ def sitemap_request(self, loc, callback, entry, *, source, response):
         crawler = get_crawler(_Spider, settings_dict={"ROBOTSTXT_OBEY": True})
         spider = _Spider.from_crawler(crawler, "example.com")
         crawler.engine = mock.MagicMock()
-        spider._signal_only_netlocs.add("www.example.com")
+        spider._signal_only_origins.add(("http", "www.example.com"))
 
         class FakeRobotParser:
             def sitemaps(self):
@@ -224,7 +245,7 @@ def sitemaps(self):
         assert scheduled.callback == spider._parse_sitemap  # pylint: disable=comparison-with-callable
         url = "http://www.example.com/sitemap.xml"
         assert calls == [(url, {"loc": url}, "robotstxt", robots_response)]
-        assert spider._signal_only_netlocs == set()
+        assert spider._signal_only_origins == set()
         assert spider._robots_sitemaps == {}
 
     def test_sitemap_follow_robots_parsed_signal(self):
@@ -234,7 +255,7 @@ class _FollowSpider(self.spider_class):  # type: ignore[name-defined,misc]
         crawler = get_crawler(_FollowSpider, settings_dict={"ROBOTSTXT_OBEY": True})
         spider = _FollowSpider.from_crawler(crawler, "example.com")
         crawler.engine = mock.MagicMock()
-        spider._signal_only_netlocs.add("www.example.com")
+        spider._signal_only_origins.add(("http", "www.example.com"))
 
         class FakeRobotParser:
             def sitemaps(self):
@@ -513,7 +534,27 @@ async def test_start_skips_robots_url_covered_by_another_sitemap_url(self):
             "http://www.example.com/sitemap.xml",
             "http://other.example.com/robots.txt",
         ]
-        assert spider._signal_only_netlocs == {"www.example.com"}
+        assert spider._signal_only_origins == {("http", "www.example.com")}
+
+    @coroutine_test
+    async def test_start_keeps_robots_url_of_other_scheme(self):
+        crawler = get_crawler(self.spider_class, settings_dict={"ROBOTSTXT_OBEY": True})
+        spider = self.spider_class.from_crawler(
+            crawler,
+            "example.com",
+            sitemap_urls=[
+                "http://www.example.com/sitemap.xml",
+                "https://www.example.com/robots.txt",
+            ],
+        )
+
+        urls = [request.url async for request in spider.start()]
+
+        assert urls == [
+            "http://www.example.com/sitemap.xml",
+            "https://www.example.com/robots.txt",
+        ]
+        assert spider._signal_only_origins == set()
 
     @coroutine_test
     async def test_robots_txt_requested_once_when_other_sitemap_url_goes_first(
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors -n 1 --timeout=60 --timeout-method=thread tests/test_downloadermiddleware_robotstxt.py tests/test_spider_sitemap.py
: '>>>>> End Test Output'
git checkout 71e4b2b074b38913dbbab671f36a8624954415ac -- tests/test_downloadermiddleware_robotstxt.py tests/test_spider_sitemap.py
