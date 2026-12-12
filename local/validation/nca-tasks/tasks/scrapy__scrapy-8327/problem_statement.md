Handle get_event_loop() deprecation
Fixes #7201.
Get rid of get_event_loop()
`asyncio.get_event_loop()` is deprecated and in most cases we should use `get_running_loop()` instead, taking care not to run that code before the loop starts. 

Current uses:
* `AsyncCrawlerRunner._crawl()` - may need further refactoring, maybe together with `Crawler.crawl()`/`Crawler.crawl_async()`, but may require behavior changes in the latter
* `AsyncCrawlerProcess.start()`
* `AsyncioLoopingCall.start()`
* `call_later()`
* `deferred_to_future()`
* `_schedule_coro()`
