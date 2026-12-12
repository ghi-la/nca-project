In some cases reaching RESPONSE_MAX_ACTIVE_SIZE hangs the crawl
Since #6430, `DownloaderMiddlewareManager` subtracts the size of a response from the active size only in a [`weakref.finalize()` callback](https://github.com/scrapy/scrapy/blob/2d22bf9ae9a2953bc55e017bc89f3ec469c820c8/scrapy/core/downloader/middleware.py#L142), that is, when the response is freed. A response that is part of a reference cycle is freed only by the cyclic garbage collector, which runs only as a side effect of allocations. Once [`needs_backout()`](https://github.com/scrapy/scrapy/blob/2d22bf9ae9a2953bc55e017bc89f3ec469c820c8/scrapy/core/downloader/__init__.py#L287) pauses request processing, the process allocates next to nothing, so no collection runs and the crawl never resumes. The only output is one `Pausing request processing` INFO message. Running `gc.collect()` periodically makes the crawls below finish as fast as on 2.19.0.

Cases where this happens:

- **Error responses without an errback.** `HttpErrorMiddleware` raises `HttpError`, and [`call_spider_async()` re-raises the failure](https://github.com/scrapy/scrapy/blob/2d22bf9ae9a2953bc55e017bc89f3ec469c820c8/scrapy/core/scraper.py#L387). The response is then held by the `HttpError`, which is held by the `Failure`, which is held by the `call_spider_async()` frame, which is held by the traceback of the exception. 100 × 300 KB 404 responses stall at about 50 pages; 300 × 100 KB don't stall.
- **Exceptions from middlewares.** A spider middleware raising in `process_spider_input()`, or a downloader middleware raising `IgnoreRequest` in `process_response()`, leaves the same kind of cycle.
- **Failed `FilesPipeline`/`ImagesPipeline` downloads.** These are non-200 responses, empty files, and images rejected by `IMAGES_MIN_*`. The media result cache keeps the `Failure` for the whole crawl, and [`cleanFailure()`](https://github.com/scrapy/scrapy/blob/2d22bf9ae9a2953bc55e017bc89f3ec469c820c8/scrapy/pipelines/media.py#L251-L259) clears only the traceback of the outer exception, not the one of its `__context__` (`FileException`), whose frames hold the response. 150 items with a 100 KB 404 file each stall; with `MEDIA_CACHE_SIZE=0` they don't. With #8417, every later media request also waits for the 5-second bypass.
- **Cycles in spider code.** For example, `except ValueError as exc: error = exc` in a callback.
- **Responses kept by spider code.** For example, a response passed in `cb_kwargs` of scheduled requests. The setting docs warn about keeping responses, but they describe a soft limit, not a crawl that never resumes.

S3FilesStore can use a lot of memory
Hi,

@nramirezuy and me were debugging memory issue with one of the spiders  some time ago, and it seems to be caused by ImagesPipeline + [S3FilesStore](https://github.com/scrapy/scrapy/blob/master/scrapy/contrib/pipeline/files.py#L66). I haven't confirmed that it was the cause of memory issue, this ticket is based solely on reading the source code.

FilesPipeline reads the whole file to memory and then defers the uploading to thread (via `S3FilesStore.persist_file`, passing file contents as bytes). So there could be many files loaded to memory at the same time, and as soon as files are downloaded faster than they are are uploaded to s3, memory usage will grow. This is not unlikely IMHO because s3 is not super-fast. For ImagesPipeline it is worse because it uploads not only the image itself, but also the generated thumbnails.

I think S3FilesStore should persist files to temporary location before uploading them to S3 (at least optionally). This would allow streaming files without storing them in memory. 

