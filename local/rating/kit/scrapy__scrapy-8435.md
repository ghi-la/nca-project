# scrapy__scrapy-8435

- repo: `scrapy/scrapy`, created: 2026-10-29, base_commit: `71e4b2b074b3`
- PR: https://github.com/scrapy/scrapy/pull/8435
- issue: https://github.com/scrapy/scrapy/issues/8419
- FAIL_TO_PASS: 11 tests, PASS_TO_PASS: 79 tests, collection_error: **no**

## 1. Issue (what the agent sees)

RobotsTxtMiddleware shares rules between HTTP and HTTPS with the same authority
### Description

`RobotsTxtMiddleware` caches the parsed robots rules by `netloc` only. Requests to `http://host:port` and `https://host:port` consequently share one parser, even though their robots files belong to different scheme/authority combinations. If the HTTP version allows a URL but the HTTPS version disallows it, the HTTPS URL may be fetched after the HTTP robots file was cached.

[RFC 9309 section 2.3](https://www.rfc-editor.org/rfc/rfc9309#section-2.3) identifies the robots file using the URI's scheme and authority. This is about respecting crawler directives, not treating `robots.txt` as access control.

### Steps to Reproduce

Save the following as `repro.py` and run each command in a fresh process:

```sh
python repro.py httpsonly
python repro.py mixed
```

The local server supports HTTP and HTTPS on the same port so the two URLs have exactly the same `netloc`. A temporary self-signed certificate is generated using the `openssl` CLI. All traffic stays on localhost.

```python
import os
import socket
import ssl
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from scrapy import Request, Spider
from scrapy.crawler import CrawlerProcess

seen = []

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        scheme = 'https' if isinstance(self.connection, ssl.SSLSocket) else 'http'
        seen.append(f'{scheme}:{self.path}')
        if self.path == '/robots.txt':
            data = (b'User-agent: *\nDisallow: /blocked\n' if scheme == 'https'
                    else b'User-agent: *\nDisallow:\n')
        else:
            data = b'OK'
        self.send_response(200)
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

class Server(ThreadingHTTPServer):
    def get_request(self):
        conn, addr = super().get_request()
        if conn.recv(1, socket.MSG_PEEK) == b'\x16':
            conn = self.context.wrap_socket(conn, server_side=True)
        return conn, addr

with tempfile.TemporaryDirectory() as td:
    cert, key = Path(td) / 'cert.pem', Path(td) / 'key.pem'
    subprocess.run(
        ['openssl', 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
         '-subj', '/CN=localhost', '-keyout', str(key), '-out', str(cert)],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    server = Server(('127.0.0.1', 0), Handler)
    server.context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.context.load_cert_chain(cert, key)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f'127.0.0.1:{server.server_port}'
    os.environ['no_proxy'] = '127.0.0.1'

    class Demo(Spider):
        name = 'demo'
        start_urls = ([f'https://{base}/blocked'] if sys.argv[1] == 'httpsonly'
                      else [f'http://{base}/start'])

        def parse(self, response):
            yield Request(f'https://{base}/blocked', callback=self.parse_blocked)

        def parse_blocked(self, response):
            yield {'url': response.url}

    process = CrawlerProcess(settings={
        'LOG_ENABLED': False,
        'ROBOTSTXT_OBEY': True,
        'CONCURRENT_REQUESTS': 1,
    })
    process.crawl(Demo)
    process.start()
    server.shutdown()
    server.server_close()
    print(seen)
```

Actual:

```text
$ python repro.py httpsonly
['https:/robots.txt']
$ python repro.py mixed
['http:/robots.txt', 'http:/start', 'https:/blocked']
```

**Expected behavior:** In the mixed case, fetch the HTTPS robots file and do not fetch `/blocked`, just as in the HTTPS-only control case.

**Actual behavior:** The second case never requests HTTPS robots and fetches the disallowed URL. Each run reproduces reliably in the local test. `robot_parser()` keys `self._parsers` with `url.netloc`, so the HTTP parser is reused for HTTPS. The `SitemapSpider` robots bookkeeping also keys on `netloc` and may need the same origin distinction.

### Versions

```text
Scrapy       : 2.19.0
lxml         : 6.1.3
libxml2      : 2.14.6
cssselect    : 1.6.0
parsel       : 1.12.1
w3lib        : 2.5.0
Twisted      : 26.4.0
Python       : 3.11.0
pyOpenSSL    : 26.4.0
cryptography : 50.0.2
Platform     : macOS-15.0-arm64-arm-64bit
```

Also reproduced from `master` commit `5c7886a3f27dbf8b66f557cc9945dbc4a6aceaac`. Searched open/closed issues and PRs for robots, scheme, netloc and HTTP/HTTPS. Codex assisted with investigation and drafting; both cases were executed locally.

## 2. Gold patch

```diff
diff --git a/docs/topics/stats.rst b/docs/topics/stats.rst
index 1dd64297b52..4b6c0096971 100644
--- a/docs/topics/stats.rst
+++ b/docs/topics/stats.rst
@@ -721,8 +721,8 @@ one per actual value of the placeholder.
 .. stat:: robotstxt/request_count
 
 ``robotstxt/request_count``
-    Number of ``robots.txt`` files requested, i.e. 1 per network location for
-    which at least 1 request was sent.
+    Number of :file:`robots.txt` files requested, i.e. 1 per scheme and
+    network location for which at least 1 request was sent.
 
     Set by
     :class:`~scrapy.downloadermiddlewares.robotstxt.RobotsTxtMiddleware`.
diff --git a/scrapy/downloadermiddlewares/robotstxt.py b/scrapy/downloadermiddlewares/robotstxt.py
index 2ec98df3512..5260adf23bf 100644
--- a/scrapy/downloadermiddlewares/robotstxt.py
+++ b/scrapy/downloadermiddlewares/robotstxt.py
@@ -19,6 +19,7 @@
 from scrapy.utils.defer import maybe_deferred_to_future
 from scrapy.utils.httpobj import urlparse_cached
 from scrapy.utils.misc import build_from_crawler, load_object
+from scrapy.utils.url import _origin
 
 if TYPE_CHECKING:
     from scrapy import Spider
@@ -72,7 +73,11 @@ def __init__(self, crawler: Crawler):
         self._robotstxt_useragent: str | None = crawler.settings["ROBOTSTXT_USER_AGENT"]
         self.crawler: Crawler = crawler
         self._stats: StatsCollector = crawler.stats
-        self._parsers: dict[str, RobotParser | Deferred[RobotParser | None] | None] = {}
+        # Keyed by scheme and network location, which identify the robots.txt
+        # file that applies to a URL (RFC 9309).
+        self._parsers: dict[
+            tuple[str, str], RobotParser | Deferred[RobotParser | None] | None
+        ] = {}
         self._parserimpl: type[RobotParser] = load_object(
             crawler.settings.get("ROBOTSTXT_PARSER")
         )
@@ -111,12 +116,18 @@ async def process_request(
             return
         if request.url.startswith("data:") or request.url.startswith("file:"):
             return
-        netloc = urlparse_cached(request).netloc
-        if netloc not in self._parsers and self._is_robotstxt_request(request):
+        if "_robotstxt_origin" in request.meta:
+            # A redirect or retry of a robots.txt request let through below.
+            return
+        origin = _origin(request)
+        if origin not in self._parsers and self._is_robotstxt_request(request):
             # Let this request download normally and use its own response as
             # this host's robots.txt, instead of triggering a second,
-            # separate download of the same URL.
-            self._parsers[netloc] = Deferred()
+            # separate download of the same URL. The meta key survives
+            # redirects and retries, whose final response or exception is the
+            # one this middleware gets.
+            self._parsers[origin] = Deferred()
+            request.meta["_robotstxt_origin"] = origin
             self._stats.inc_value("robotstxt/request_count")
             return
         rp = await self.robot_parser(request)
@@ -126,35 +137,21 @@ async def process_request(
     async def process_response(
         self, request: Request, response: Response, spider: Spider | None = None
     ) -> Response:
-        netloc = urlparse_cached(request).netloc
-        parser = self._parsers.get(netloc)
-        if (
-            isinstance(parser, Deferred)
-            and not parser.called
-            and self._is_robotstxt_request(request)
-        ):
-            await self._parse_robots(response, netloc, request)
+        origin = request.meta.get("_robotstxt_origin")
+        if origin is not None and isinstance(self._parsers.get(origin), Deferred):
+            await self._parse_robots(response, origin, request)
         return response
 
     @_warn_spider_arg
     async def process_exception(
         self, request: Request, exception: Exception, spider: Spider | None = None
     ) -> None:
-        netloc = urlparse_cached(request).netloc
-        parser = self._parsers.get(netloc)
-        if (
-            isinstance(parser, Deferred)
-            and not parser.called
-            and self._is_robotstxt_request(request)
-        ):
-            self._robots_error(exception, netloc, request)
+        origin = request.meta.get("_robotstxt_origin")
+        if origin is not None and isinstance(self._parsers.get(origin), Deferred):
+            self._robots_error(exception, origin, request)
 
     @staticmethod
     def _is_robotstxt_request(request: Request) -> bool:
-        # robot_parser() handles its own internal robots.txt request directly,
-        # without going through process_response()/process_exception().
-        if request.meta.get("dont_obey_robotstxt"):
-            return False
         url = urlparse_cached(request)
         return request.url == f"{url.scheme}://{url.netloc}/robots.txt"
 
@@ -179,10 +176,10 @@ def process_request_2(self, rp: RobotParser | None, request: Request) -> None:
 
     async def robot_parser(self, request: Request) -> RobotParser | None:
         url = urlparse_cached(request)
-        netloc = url.netloc
+        origin = _origin(request)
 
-        if netloc not in self._parsers:
-            self._parsers[netloc] = Deferred()
+        if origin not in self._parsers:
+            self._parsers[origin] = Deferred()
             robotsurl = f"{url.scheme}://{url.netloc}/robots.txt"
             meta: dict[str, Any] = {
                 "dont_obey_robotstxt": True,
@@ -198,12 +195,12 @@ async def robot_parser(self, request: Request) -> RobotParser | None:
             )
             try:
                 resp = await self.crawler.engine.download_async(robotsreq)
-                await self._parse_robots(resp, netloc, request)
+                await self._parse_robots(resp, origin, request)
             except Exception as e:
-                self._robots_error(e, netloc, request)
+                self._robots_error(e, origin, request)
             self._stats.inc_value("robotstxt/request_count")
 
-        parser = self._parsers[netloc]
+        parser = self._parsers[origin]
         if isinstance(parser, Deferred):
             # Every caller needs to get its own Deferred, so that awaiting or
             # cancelling one doesn't affect others.
@@ -218,7 +215,7 @@ def cb(result: RobotParser | None) -> RobotParser | None:
         return parser
 
     async def _parse_robots(
-        self, response: Response, netloc: str, request: Request
+        self, response: Response, origin: tuple[str, str], request: Request
     ) -> None:
         self._stats.inc_value("robotstxt/response_count")
         self._stats.inc_value(f"robotstxt/response_status_count/{response.status}")
@@ -229,12 +226,14 @@ async def _parse_robots(
             request=request,
             response=response,
         )
-        rp_dfd = self._parsers[netloc]
+        rp_dfd = self._parsers[origin]
         assert isinstance(rp_dfd, Deferred)
-        self._parsers[netloc] = rp
+        self._parsers[origin] = rp
         rp_dfd.callback(rp)
 
-    def _robots_error(self, exc: Exception, netloc: str, request: Request) -> None:
+    def _robots_error(
+        self, exc: Exception, origin: tuple[str, str], request: Request
+    ) -> None:
         if not isinstance(exc, IgnoreRequest):
             logger.error(
                 f"Error downloading {request}",
@@ -243,7 +242,7 @@ def _robots_error(self, exc: Exception, netloc: str, request: Request) -> None:
             )
             key = f"robotstxt/exception_count/{type(exc)}"
             self._stats.inc_value(key)
-        rp_dfd = self._parsers[netloc]
+        rp_dfd = self._parsers[origin]
         assert isinstance(rp_dfd, Deferred)
-        self._parsers[netloc] = None
+        self._parsers[origin] = None
         rp_dfd.callback(None)
diff --git a/scrapy/spiders/sitemap.py b/scrapy/spiders/sitemap.py
index a54324b00ce..de0b0d0c71b 100644
--- a/scrapy/spiders/sitemap.py
+++ b/scrapy/spiders/sitemap.py
@@ -20,7 +20,7 @@
     gzip_magic_number,
 )
 from scrapy.utils._sitemap import Sitemap, sitemap_urls_from_robots
-from scrapy.utils.httpobj import urlparse_cached
+from scrapy.utils.url import _origin
 
 if TYPE_CHECKING:
     from scrapy.crawler import Crawler
@@ -123,19 +123,19 @@ def __init__(self, *a: Any, **kw: Any):
                 c = cast("CallbackT", getattr(self, c))  # noqa: PLW2901
             self._cbs.append((regex(r), c))
         self._follow: list[re.Pattern[str]] = [regex(x) for x in self.sitemap_follow]
-        self._robots_sitemaps: dict[str, list[str]] = {}
-        self._signal_only_netlocs: set[str] = set()
+        self._robots_sitemaps: dict[tuple[str, str], list[str]] = {}
+        self._signal_only_origins: set[tuple[str, str]] = set()
 
     def _robots_parsed(
         self, robotparser: RobotParser, request: Request, response: Response
     ) -> None:
-        netloc = urlparse_cached(request).netloc
+        origin = _origin(request)
         urls = [urljoin(request.url, url) for url in robotparser.sitemaps()]
-        if netloc in self._signal_only_netlocs:
+        if origin in self._signal_only_origins:
             # No request for this host's robots.txt was sent from start(), so
             # _parse_sitemap() will never run for it; schedule its sitemaps
             # directly instead of stashing them for a response that never arrives.
-            self._signal_only_netlocs.discard(netloc)
+            self._signal_only_origins.discard(origin)
             for url in urls:
                 if any(x.search(url) for x in self._follow):
                     self.crawler.engine.crawl(
@@ -148,26 +148,24 @@ def _robots_parsed(
                         )
                     )
         else:
-            self._robots_sitemaps[netloc] = urls
+            self._robots_sitemaps[origin] = urls
 
     async def start(self) -> AsyncIterator[Any]:
-        sitemap_netlocs = {
-            urlparse_cached(url).netloc
-            for url in self.sitemap_urls
-            if not url.endswith("/robots.txt")
+        sitemap_origins = {
+            _origin(url) for url in self.sitemap_urls if not url.endswith("/robots.txt")
         }
         for url in self.sitemap_urls:
-            netloc = urlparse_cached(url).netloc
+            origin = _origin(url)
             if (
                 self._obey_robotstxt
                 and url.endswith("/robots.txt")
-                and netloc in sitemap_netlocs
+                and origin in sitemap_origins
             ):
                 # RobotsTxtMiddleware will fetch and parse this robots.txt
                 # anyway, to check the other sitemap_urls requests to the same
                 # host, so rely on the robots_parsed signal for it instead of
                 # requesting it a second time here.
-                self._signal_only_netlocs.add(netloc)
+                self._signal_only_origins.add(origin)
                 continue
             yield Request(url, self._parse_sitemap)
 
@@ -267,8 +265,7 @@ def sitemap_request(self, loc, callback, entry, *, source, response):
     def _parse_sitemap(self, response: Response) -> Iterable[Request]:
         if response.url.endswith("/robots.txt"):
             urls = list(sitemap_urls_from_robots(response.body, base_url=response.url))
-            netloc = urlparse_cached(response).netloc
-            for url in self._robots_sitemaps.pop(netloc, ()):
+            for url in self._robots_sitemaps.pop(_origin(response), ()):
                 if url not in urls:
                     urls.append(url)
             return (
diff --git a/scrapy/utils/url.py b/scrapy/utils/url.py
index 1292edde40b..b118d89cf9e 100644
--- a/scrapy/utils/url.py
+++ b/scrapy/utils/url.py
@@ -190,6 +190,12 @@ def strip_url(
     )
 
 
+def _origin(url: str | Request | Response) -> tuple[str, str]:
+    """Return the scheme and network location of *url*."""
+    parsed_url = urlparse_cached(url)
+    return parsed_url.scheme, parsed_url.netloc
+
+
 def _redirect_url(url: str, location: bytes) -> str:
     """Return the absolute URL that the *location* value of the ``Location``
     header of a response to a request to *url* points to."""
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `tests/test_downloadermiddleware_robotstxt.py::TestRobotsTxtMiddleware::test_robotstxt_per_scheme[False]`
- `tests/test_downloadermiddleware_robotstxt.py::TestRobotsTxtMiddleware::test_robotstxt_per_scheme[True]`
- `tests/test_downloadermiddleware_robotstxt.py::TestRobotsTxtMiddleware::test_robotstxt_request_retried_or_redirected[False-http://site.local/robots.txt]`
- `tests/test_downloadermiddleware_robotstxt.py::TestRobotsTxtMiddleware::test_robotstxt_request_retried_or_redirected[False-https://site.local/robots.txt]`
- `tests/test_downloadermiddleware_robotstxt.py::TestRobotsTxtMiddleware::test_robotstxt_request_retried_or_redirected[True-http://site.local/robots.txt]`
- `tests/test_downloadermiddleware_robotstxt.py::TestRobotsTxtMiddleware::test_robotstxt_request_retried_or_redirected[True-https://site.local/robots.txt]`
- `tests/test_spider_sitemap.py::TestSitemapSpider::test_get_sitemap_urls_from_robots_parsed_signal_other_scheme`
- `tests/test_spider_sitemap.py::TestSitemapSpider::test_robots_parsed_signal_schedules_sitemaps_for_skipped_netloc`
- `tests/test_spider_sitemap.py::TestSitemapSpider::test_sitemap_follow_robots_parsed_signal`
- `tests/test_spider_sitemap.py::TestSitemapSpider::test_start_keeps_robots_url_of_other_scheme`
- `tests/test_spider_sitemap.py::TestSitemapSpider::test_start_skips_robots_url_covered_by_another_sitemap_url`
