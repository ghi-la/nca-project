# scrapy__scrapy-8237

- repo: `scrapy/scrapy`, created: 2026-09-27, base_commit: `0778a7411dac`
- PR: https://github.com/scrapy/scrapy/pull/8237
- issue: https://github.com/scrapy/scrapy/issues/3666
- FAIL_TO_PASS: 4 tests, PASS_TO_PASS: 41 tests, collection_error: **no**

## 1. Issue (what the agent sees)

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

## 2. Gold patch

```diff
diff --git a/docs/topics/scheduler.rst b/docs/topics/scheduler.rst
index 0181f6f1188..75efed53813 100644
--- a/docs/topics/scheduler.rst
+++ b/docs/topics/scheduler.rst
@@ -37,8 +37,10 @@ Default scheduler
 Priority queues
 ===============
 
+.. autoclass:: scrapy.pqueues.PriorityQueueProtocol
+    :members: from_crawler, push, pop, close, changed, next_priority, state
+    :special-members: __len__
+
 .. autoclass:: scrapy.pqueues.DownloaderAwarePriorityQueue
-    :members: changed, state
 
 .. autoclass:: scrapy.pqueues.ScrapyPriorityQueue
-    :members: changed, state
diff --git a/scrapy/core/scheduler.py b/scrapy/core/scheduler.py
index 80e33894b0c..9ed5631eaf4 100644
--- a/scrapy/core/scheduler.py
+++ b/scrapy/core/scheduler.py
@@ -19,7 +19,7 @@
     from scrapy.crawler import Crawler
     from scrapy.dupefilters import BaseDupeFilter
     from scrapy.http.request import Request
-    from scrapy.pqueues import ScrapyPriorityQueue
+    from scrapy.pqueues import PriorityQueueProtocol
     from scrapy.statscollectors import StatsCollector
 
 
@@ -252,8 +252,8 @@ class Scheduler(BaseScheduler):
         The file is generated whenever the job stops (cleanly) and is loaded
         when resuming the job. If :setting:`JOBDIR_SYNC_EVERY` is set and the
         priority queue implements
-        :attr:`~scrapy.pqueues.ScrapyPriorityQueue.changed` and
-        :meth:`~scrapy.pqueues.ScrapyPriorityQueue.state`, the file is also
+        :attr:`~scrapy.pqueues.PriorityQueueProtocol.changed` and
+        :meth:`~scrapy.pqueues.PriorityQueueProtocol.state`, the file is also
         generated while the job runs.
 
     -   Instantiates the configured :setting:`SCHEDULER_PRIORITY_QUEUE` with
@@ -291,7 +291,7 @@ def __init__(
         mqclass: type[BaseQueue] | None = None,
         logunser: bool = False,
         stats: StatsCollector | None = None,
-        pqclass: type[ScrapyPriorityQueue] | None = None,
+        pqclass: type[PriorityQueueProtocol] | None = None,
         crawler: Crawler | None = None,
     ):
         """Initialize the scheduler.
@@ -332,7 +332,7 @@ def __init__(
         """
         self.df: BaseDupeFilter = dupefilter
         self.dqdir: str | None = self._dqdir(jobdir)
-        self.pqclass: type[ScrapyPriorityQueue] | None = pqclass
+        self.pqclass: type[PriorityQueueProtocol] | None = pqclass
         self.dqclass: type[BaseQueue] | None = dqclass
         self.mqclass: type[BaseQueue] | None = mqclass
         self.logunser: bool = logunser
@@ -368,8 +368,8 @@ def open(self, spider: Spider) -> Deferred[None] | None:
         (3) return the result of the dupefilter's ``open`` method
         """
         self.spider: Spider = spider
-        self.mqs: ScrapyPriorityQueue = self._mq()
-        self.dqs: ScrapyPriorityQueue | None = self._dq() if self.dqdir else None
+        self.mqs: PriorityQueueProtocol = self._mq()
+        self.dqs: PriorityQueueProtocol | None = self._dq() if self.dqdir else None
         self._dqs_changes = 0
         self._sync_dqs_state()
         return self.df.open()
@@ -415,18 +415,21 @@ def enqueue_request(self, request: Request) -> bool:
 
     def next_request(self) -> Request | None:
         """
-        Return a :class:`~scrapy.Request` object from the memory queue,
-        falling back to the disk queue if the memory queue is empty.
-        Return ``None`` if there are no more enqueued requests.
+        Return the :class:`~scrapy.Request` object with the highest
+        :attr:`~scrapy.Request.priority` from the memory and disk queues,
+        preferring the memory queue on a tie. Return ``None`` if there are no
+        more enqueued requests.
 
         Increment the appropriate stats, such as: :stat:`scheduler/dequeued`,
         :stat:`scheduler/dequeued/disk`, :stat:`scheduler/dequeued/memory`.
         """
-        request: Request | None = self.mqs.pop()
+        request: Request | None = None
         assert self.stats is not None
-        if request is not None:
-            self.stats.inc_value("scheduler/dequeued/memory")
-        else:
+        if not self._dqs_first():
+            request = self.mqs.pop()
+            if request is not None:
+                self.stats.inc_value("scheduler/dequeued/memory")
+        if request is None:
             request = self._dqpop()
             if request is not None:
                 self.stats.inc_value("scheduler/dequeued/disk")
@@ -469,6 +472,16 @@ def _dqpush(self, request: Request) -> bool:
     def _mqpush(self, request: Request) -> None:
         self.mqs.push(request)
 
+    def _dqs_first(self) -> bool:
+        # Priority queues without next_priority() pop memory requests first.
+        if self.dqs is None or not hasattr(self.mqs, "next_priority"):
+            return False
+        mqs_priority = self.mqs.next_priority()
+        if mqs_priority is None:
+            return False
+        dqs_priority = self.dqs.next_priority()
+        return dqs_priority is not None and dqs_priority < mqs_priority
+
     def _dqpop(self) -> Request | None:
         if self.dqs is None:
             return None
@@ -489,7 +502,7 @@ def _sync_dqs_state(self) -> None:
             assert isinstance(self.dqdir, str)
             self._write_dqs_state(self.dqdir, self.dqs.state())
 
-    def _mq(self) -> ScrapyPriorityQueue:
+    def _mq(self) -> PriorityQueueProtocol:
         """Create a new priority queue instance, with in-memory storage"""
         assert self.crawler
         assert self.pqclass
@@ -501,7 +514,7 @@ def _mq(self) -> ScrapyPriorityQueue:
             start_queue_cls=self._smqclass,
         )
 
-    def _dq(self) -> ScrapyPriorityQueue:
+    def _dq(self) -> PriorityQueueProtocol:
         """Create a new priority queue instance, with disk storage"""
         assert self.crawler
         assert self.dqdir
diff --git a/scrapy/pqueues.py b/scrapy/pqueues.py
index 5771d9ce1e4..7e7ceac899f 100644
--- a/scrapy/pqueues.py
+++ b/scrapy/pqueues.py
@@ -4,7 +4,7 @@
 import logging
 from contextlib import suppress
 from pathlib import Path
-from typing import TYPE_CHECKING, Protocol, Self, cast
+from typing import TYPE_CHECKING, Any, Protocol, Self, cast
 
 from scrapy.utils.misc import build_from_crawler
 
@@ -48,30 +48,73 @@ def close(self) -> None: ...
     def __len__(self) -> int: ...
 
 
-class ScrapyPriorityQueue:
-    """A priority queue implemented using multiple internal queues (typically,
-    FIFO queues). It uses one internal queue for each priority value. The
-    internal queue must implement the following methods:
+class PriorityQueueProtocol(Protocol):
+    """Interface of :setting:`SCHEDULER_PRIORITY_QUEUE` classes.
+
+    :attr:`changed`, :meth:`next_priority` and :meth:`state` are optional.
+    """
+
+    @classmethod
+    def from_crawler(
+        cls,
+        crawler: Crawler,
+        downstream_queue_cls: type[QueueProtocol],
+        key: str,
+        startprios: Any = (),
+        *,
+        start_queue_cls: type[QueueProtocol] | None = None,
+    ) -> Self:
+        """Return a priority queue that stores requests in instances of
+        *downstream_queue_cls*, or of *start_queue_cls* for :ref:`start
+        requests <start-requests>` if it is not ``None``.
+
+        *key* is the directory where the queue persists its requests, or an
+        empty string for an in-memory queue. *startprios* is what
+        :meth:`close` returned the last time the job stopped.
+        """
+
+    def push(self, request: Request) -> None:
+        """Store *request*."""
+
+    def pop(self) -> Request | None:
+        """Remove and return the next request, or return ``None`` if the queue
+        is empty.
+        """
+
+    def close(self) -> Any:
+        """Close the queue and return a JSON-serializable state to pass as
+        *startprios* to :meth:`from_crawler` when resuming the job.
+        """
+
+    def __len__(self) -> int:
+        """Return the number of stored requests."""
 
-        * push(obj)
-        * pop()
-        * close()
-        * __len__()
+    changed: bool
+    """Whether the return value of :meth:`state` changed since this
+    attribute was last set to ``False``.
 
-    Optionally, the queue could provide a ``peek`` method, that should return
-    the next object to be returned by ``pop``, but without removing it from the
-    queue.
+    With :setting:`JOBDIR_SYNC_EVERY`, the scheduler persists the state while
+    the job runs, and resets this attribute after persisting it.
+    """
+
+    def next_priority(self) -> int | None:
+        """Return the priority of the request that :meth:`pop` would return
+        next, or ``None`` if the queue is empty.
 
-    ``__init__`` method of ScrapyPriorityQueue receives a downstream_queue_cls
-    argument, which is a class used to instantiate a new (internal) queue when
-    a new priority is allocated.
+        The scheduler pops requests from whichever of its memory and disk
+        queues returns the lowest value, or from its memory queue on a tie, so
+        any scale works as long as lower values pop first. Without this
+        method, the scheduler pops memory requests first.
+        """
 
-    Only integer priorities should be used. Lower numbers are higher
-    priorities.
+    def state(self) -> Any:
+        """Return the same as :meth:`close`, without closing the queue."""
 
-    startprios is a sequence of priorities to start with. If the queue was
-    previously closed leaving some priority buckets non-empty, those priorities
-    should be passed in startprios.
+
+class ScrapyPriorityQueue:
+    """Priority queue that pops requests from highest to lowest
+    :attr:`~scrapy.Request.priority`, in :ref:`request order <request-order>`
+    within a priority.
 
     Disk persistence
     ================
@@ -132,10 +175,6 @@ def __init__(
         self._start_queues: dict[int, QueueProtocol] = {}
         self.curprio: int | None = None
         self.changed: bool = False
-        """Whether the return value of :meth:`state` changed since this
-        attribute was last set to ``False``.
-
-        The scheduler resets it after persisting that state."""
         self.init_prios(startprios)
 
     def init_prios(self, startprios: Iterable[int]) -> None:
@@ -157,7 +196,7 @@ def init_prios(self, startprios: Iterable[int]) -> None:
                     q.close()
                     self.changed = True
 
-        self.curprio = min(startprios)
+        self._update_curprio()
 
     def qfactory(self, key: int) -> QueueProtocol:
         return build_from_crawler(
@@ -206,8 +245,7 @@ def pop(self) -> Request | None:
                     del self.queues[self.curprio]
                     q.close()
                     self.changed = True
-                    if not self._start_queues:
-                        self._update_curprio()
+                    self._update_curprio()
                 return m
             if self._start_queues:
                 try:
@@ -251,10 +289,10 @@ def peek(self) -> Request | None:
         # Protocols can't declare optional members
         return cast("Request", queue.peek())  # type: ignore[attr-defined]
 
-    def state(self) -> list[int]:
-        """Return what to pass as *startprios* to resume this queue later.
+    def next_priority(self) -> int | None:
+        return self.curprio
 
-        Same as the return value of :meth:`close`, without closing."""
+    def state(self) -> list[int]:
         return sorted(self.queues.keys() | self._start_queues.keys())
 
     def close(self) -> list[int]:
@@ -371,7 +409,6 @@ def __init__(
         self.pqueues: dict[str, ScrapyPriorityQueue] = {}  # slot -> priority queue
         self._last_selected_slot: str | None = None
         self.changed: bool = False
-        """See :attr:`ScrapyPriorityQueue.changed`."""
         if slot_startprios:
             for slot, startprios in slot_startprios.items():
                 self.pqueues[slot] = self.pqfactory(slot, startprios)
@@ -464,8 +501,14 @@ def peek(self) -> Request | None:
         queue = self.pqueues[slot]
         return queue.peek()
 
+    def next_priority(self) -> int | None:
+        if not self.pqueues:
+            return None
+        stats = self._downloader_interface.stats(self.pqueues)
+        slot = self._next_slot(stats, update_state=False)
+        return self.pqueues[slot].next_priority()
+
     def state(self) -> dict[str, list[int]]:
-        """See :meth:`ScrapyPriorityQueue.state`."""
         return {slot: queue.state() for slot, queue in self.pqueues.items()}
 
     def close(self) -> dict[str, list[int]]:
```

## 3. Test patch

```diff
diff --git a/tests/test_pqueues.py b/tests/test_pqueues.py
index 51a143b7df9..eef4374ce0b 100644
--- a/tests/test_pqueues.py
+++ b/tests/test_pqueues.py
@@ -121,6 +121,28 @@ def test_queue_push_pop_priorities(self, crawler: Crawler, tmp_path: Path) -> No
         assert dequeued.priority == req3.priority
         assert set(queue.close()) == {-1, -2}
 
+    def test_next_priority_empty_startprios(self, crawler: Crawler) -> None:
+        queue = build_from_crawler(
+            ScrapyPriorityQueue, crawler, FifoMemoryQueue, "", [-1]
+        )
+        assert queue.next_priority() is None
+
+    def test_next_priority_with_start_queue(self, crawler: Crawler) -> None:
+        queue = build_from_crawler(
+            ScrapyPriorityQueue,
+            crawler,
+            FifoMemoryQueue,
+            "",
+            start_queue_cls=FifoMemoryQueue,
+        )
+        queue.push(Request("https://example.org/1", meta={"is_start_request": True}))
+        queue.push(Request("https://example.org/2", priority=1))
+        assert queue.next_priority() == -1
+        queue.pop()
+        assert queue.next_priority() == 0
+        queue.pop()
+        assert queue.next_priority() is None
+
 
 class TestDownloaderAwarePriorityQueue:
     @pytest.fixture
diff --git a/tests/test_scheduler.py b/tests/test_scheduler.py
index 768785ab27d..e293e12ce36 100644
--- a/tests/test_scheduler.py
+++ b/tests/test_scheduler.py
@@ -4,7 +4,7 @@
 import warnings
 from abc import ABC, abstractmethod
 from contextlib import AbstractAsyncContextManager, asynccontextmanager
-from typing import TYPE_CHECKING, Any
+from typing import TYPE_CHECKING, Any, Self
 from unittest.mock import Mock
 
 import pytest
@@ -15,6 +15,7 @@
 from scrapy.dupefilters import BaseDupeFilter
 from scrapy.exceptions import ScrapyDeprecationWarning
 from scrapy.http import Request
+from scrapy.pqueues import ScrapyPriorityQueue
 from scrapy.spiders import Spider
 from scrapy.utils.defer import ensure_awaitable
 from scrapy.utils.misc import build_from_crawler, load_object
@@ -77,6 +78,21 @@ def _active_json(jobdir: Path) -> Any:
     return json.loads(path.read_text(encoding="utf-8"))
 
 
+def _enqueue_across_queues(scheduler: Scheduler) -> None:
+    for name, priority in (("memory", 0), ("disk", 1), ("disk", 0), ("memory", -1)):
+        request = Request(f"https://example.com/{name}{priority}", priority=priority)
+        if name == "memory":
+            request.meta["unserializable"] = lambda: None
+        scheduler.enqueue_request(request)
+
+
+def _dequeue_urls(scheduler: Scheduler) -> list[str]:
+    urls = []
+    while request := scheduler.next_request():
+        urls.append(request.url)
+    return urls
+
+
 class TestSchedulerBase(ABC):
     reopen = False
 
@@ -165,6 +181,17 @@ class TestSchedulerOnDiskBase(SchedulerTestMixin):
     def jobdir(self, tmp_path: Path) -> Path | None:
         return tmp_path
 
+    @coroutine_test
+    async def test_dequeue_priorities_across_queues(self, jobdir: Path | None) -> None:
+        async with self.create_scheduler(jobdir) as scheduler:
+            _enqueue_across_queues(scheduler)
+            assert _dequeue_urls(scheduler) == [
+                "https://example.com/disk1",
+                "https://example.com/memory0",
+                "https://example.com/disk0",
+                "https://example.com/memory-1",
+            ]
+
 
 class TestSchedulerInMemory(TestSchedulerInMemoryBase):
     priority_queue_cls = "scrapy.pqueues.ScrapyPriorityQueue"
@@ -393,6 +420,41 @@ def test_incompatibility(self):
                 self._incompatible()
 
 
+class _PriorityQueueWithoutNextPriority:
+    @classmethod
+    def from_crawler(cls, crawler: Crawler, *args: Any, **kwargs: Any) -> Self:
+        return cls(ScrapyPriorityQueue.from_crawler(crawler, *args, **kwargs))
+
+    def __init__(self, queue: ScrapyPriorityQueue):
+        self._queue = queue
+
+    def push(self, request: Request) -> None:
+        self._queue.push(request)
+
+    def pop(self) -> Request | None:
+        return self._queue.pop()
+
+    def close(self) -> list[int]:
+        return self._queue.close()
+
+    def __len__(self) -> int:
+        return len(self._queue)
+
+
+@coroutine_test
+async def test_priority_queue_without_next_priority(tmp_path: Path) -> None:
+    async with create_scheduler(
+        f"{__name__}._PriorityQueueWithoutNextPriority", tmp_path
+    ) as scheduler:
+        _enqueue_across_queues(scheduler)
+        assert _dequeue_urls(scheduler) == [
+            "https://example.com/memory0",
+            "https://example.com/memory-1",
+            "https://example.com/disk1",
+            "https://example.com/disk0",
+        ]
+
+
 def test_scheduler_without_crawler() -> None:
     """The crawler argument of Scheduler is optional."""
     scheduler = Scheduler(BaseDupeFilter())
```

## 4. FAIL_TO_PASS tests

- `tests/test_pqueues.py::TestPriorityQueue::test_next_priority_empty_startprios`
- `tests/test_pqueues.py::TestPriorityQueue::test_next_priority_with_start_queue`
- `tests/test_scheduler.py::TestSchedulerOnDisk::test_dequeue_priorities_across_queues`
- `tests/test_scheduler.py::TestSchedulerWithDownloaderAwareOnDisk::test_dequeue_priorities_across_queues`
