## [Codecov](https://app.codecov.io/gh/scrapy/scrapy/pull/7681?dropdown=coverage&src=pr&el=h1&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy) Report
:white_check_mark: All modified and coverable lines are covered by tests.
:white_check_mark: Project coverage is 94.68%. Comparing base ([`1b940a7`](https://app.codecov.io/gh/scrapy/scrapy/commit/1b940a75ac20401b1e944a65c8901569c06e091b?dropdown=coverage&el=desc&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy)) to head ([`42a17b6`](https://app.codecov.io/gh/scrapy/scrapy/commit/42a17b65ee1992c4c482b5983cdeab19d30d95ac?dropdown=coverage&el=desc&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy)).
:warning: Report is 432 commits behind head on master.

<details><summary>Additional details and impacted files</summary>



```diff
@@           Coverage Diff           @@
##           master    #7681   +/-   ##
=======================================
  Coverage   94.68%   94.68%           
=======================================
  Files         164      164           
  Lines       12990    13003   +13     
  Branches     1684     1685    +1     
=======================================
+ Hits        12299    12312   +13     
  Misses        477      477           
  Partials      214      214           
```

| [Files with missing lines](https://app.codecov.io/gh/scrapy/scrapy/pull/7681?dropdown=coverage&src=pr&el=tree&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy) | Coverage Δ | |
|---|---|---|
| [scrapy/crawler.py](https://app.codecov.io/gh/scrapy/scrapy/pull/7681?src=pr&el=tree&filepath=scrapy%2Fcrawler.py&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy#diff-c2NyYXB5L2NyYXdsZXIucHk=) | `93.56% <100.00%> (+0.10%)` | :arrow_up: |
| [scrapy/utils/asyncio.py](https://app.codecov.io/gh/scrapy/scrapy/pull/7681?src=pr&el=tree&filepath=scrapy%2Futils%2Fasyncio.py&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy#diff-c2NyYXB5L3V0aWxzL2FzeW5jaW8ucHk=) | `100.00% <100.00%> (ø)` | |
| [scrapy/utils/defer.py](https://app.codecov.io/gh/scrapy/scrapy/pull/7681?src=pr&el=tree&filepath=scrapy%2Futils%2Fdefer.py&utm_medium=referral&utm_source=github&utm_content=comment&utm_campaign=pr+comments&utm_term=scrapy#diff-c2NyYXB5L3V0aWxzL2RlZmVyLnB5) | `97.81% <100.00%> (ø)` | |
</details>
I haven't looked at the code yet, but I started working on this some time ago and replaced some of the calls with simple `get_running_loop()` where it should always be called late enough (it's not the complete fix though, something like what you did is still needed).
I haven’t put too much thought into this one. So let’s keep this open for now, and when you get around it, create your PR, pick whatever you want from here, and make your PR as closing this one.
@wRAR can you please assign me this issue? I would like to take this up
@developer-rpai you should have read https://docs.scrapy.org/en/latest/contributing.html before starting to contribute.
loop policies are deprecated too
Yeah, and we only used them on Windows due to Twisted, https://github.com/twisted/twisted/issues/12527