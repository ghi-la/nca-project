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

