The `scrapy.shell` code that deals with this is also dirty, calling private methods directly and otherwise doing things not expected by `ExecutionEngine` code itself, it would be nice if it didn't do that, even if it needs some additional public methods in `ExecutionEngine` only used by it.
Currently, lifecycle is managed procedurally with async calls → leads to inconsistent states if interrupted.

IDLE → STARTING → RUNNING → STOPPING → STOPPED
Each top-level method (start, stop, close_spider, etc.):

Checks & updates state atomically.

Queues or ignores invalid operations.

Ensure all async callbacks respect state transitions:

e.g., if in STOPPING, skip any new spider-opening logic.

Wrap all lifecycle async code in try/except + logging to prevent swallowed exceptions.
This approach:

Prevents start/stop overlapping chaos.

Makes behavior predictable.

Simplifies debugging.
Audit current engine lifecycle code:

scrapy/core/engine.py

Related: crawler.py, extensions/closespider.py.

Define state transitions & implement a state manager (possibly a small helper class).

Refactor start(), stop(), open_spider(), close_spider() to use the state machine.

Harden exception handling:

Log + fail gracefully instead of hanging.

Write robust tests:

Early shutdown during start().

Exceptions in startup/shutdown.

CloseSpider extension closing before startup finishes.

Tests shouldn’t depend on sleep/timing → use Deferred callbacks.


https://github.com/scrapy/scrapy/issues/5817 may relate to this as well.