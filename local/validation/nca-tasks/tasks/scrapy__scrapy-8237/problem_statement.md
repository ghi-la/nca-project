Request priority not guaranteed with the default scheduler configurations due to different queues (memory/disk) used.
**Description**

Request priority not guaranteed with the default scheduler configurations due to different queues (memory/disk) used.

**Reproduction of the issue**

```
$ scrapy shell -s JOBDIR=/tmp/scrapytmp -s LOG_UNSERIALIZABLE_REQUESTS=0
(MULTIPLE LINES OMITTED HERE)
In [1]: schdlr = scrapy.core.scheduler.Scheduler.from_crawler(crawler)                                                                                                                        

In [2]: schdlr.open(spider)                                                                                                                                                                   

In [3]: schdlr.enqueue_request(scrapy.Request('http://a.com/mqs-0-unserializable', meta={'foo': lambda: 'bar'}, priority=0))                                                                  
Out[3]: True

In [4]: schdlr.enqueue_request(scrapy.Request('http://a.com/dqs-100', priority=100))                                                                                                          
Out[4]: True

In [5]: schdlr.next_request()                                                                                                                                                                 
Out[5]: <GET http://a.com/mqs-0-unserializable>

In [6]: schdlr.next_request()                                                                                                                                                                 
Out[6]: <GET http://a.com/dqs-100>
```

Scrapy version involved: c72ab1d (the current HEAD).

**Expected behavior**

The request with higher priority shall have come out first.

**Cause of the issue**

The scheduler maintains two queues (memory / disk) and the memory queue always have a higher priority when generating the next request.
Related code: https://github.com/scrapy/scrapy/blob/c72ab1d/scrapy/core/scheduler.py#L66
