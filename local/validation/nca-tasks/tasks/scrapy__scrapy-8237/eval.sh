#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 0778a7411daccef99485d10791da2db9e99dccc9
git checkout 0778a7411daccef99485d10791da2db9e99dccc9 -- tests/test_pqueues.py tests/test_scheduler.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/test_pqueues.py tests/test_scheduler.py
: '>>>>> End Test Output'
git checkout 0778a7411daccef99485d10791da2db9e99dccc9 -- tests/test_pqueues.py tests/test_scheduler.py
