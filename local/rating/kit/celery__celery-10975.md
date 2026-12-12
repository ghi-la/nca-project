# celery__celery-10975

- repo: `celery/celery`, created: 2026-10-27, base_commit: `57cb15ff99ab`
- PR: https://github.com/celery/celery/pull/10975
- issue: https://github.com/celery/celery/issues/10725
- FAIL_TO_PASS: 346 tests, PASS_TO_PASS: 59 tests, collection_error: **yes**

## 1. Issue (what the agent sees)

A link the broker refuses after the task body ran records FAILURE and acks the message, so the link is never sent
# Checklist

- [x] I have verified that the issue exists against the `main` branch of Celery.
- [ ] This has already been asked to the [discussions forum](https://github.com/celery/celery/discussions) first.
- [x] I have read the relevant section in the
  [contribution guide](https://docs.celeryq.dev/en/main/contributing.html#other-bugs)
  on reporting bugs.
- [x] I have checked the [issues list](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22)
  for similar or identical bug reports.
- [x] I have checked the [pull requests list](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22)
  for existing proposed fixes.
- [x] I have checked the [commit log](https://github.com/celery/celery/commits/main)
  to find out if the bug was already fixed in the main branch.
- [x] I have included all related issues and possible duplicate issues
  in this issue (If there are none, check this box anyway).
- [ ] I have tried to reproduce the issue with [pytest-celery](https://docs.celeryq.dev/projects/pytest-celery/en/latest/userguide/celery-bug-report.html) and added the reproduction script below.

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue (the packages that matter; the environment also has `requirements/test.txt`).
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information

- [ ] I have tried reproducing the issue on more than one Python version
  and/or implementation.
- [ ] I have tried reproducing the issue on more than one message broker and/or
  result backend.
- [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
- [ ] I have tried reproducing the issue on more than one operating system.
- [ ] I have tried reproducing the issue on more than one workers pool.
- [x] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
- [ ] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates

#### Related Issues

- #6631: the rest of a chain is lost after a retried task. A different trigger, the same outcome for the chain.
- #3456: task cleanup on worker failures.

#### Possible Duplicates

- None

## Environment & Settings

**Celery version**: 5.7.0a1 (recovery), `main` at f0b132007

<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```
software -> celery:5.7.0a1 (recovery) kombu:5.7.0a1 py:3.12.12
            billiard:4.3.0 redis:8.1.0
platform -> system:Linux arch:64bit, ELF
            kernel version:6.18.33.2-microsoft-standard-WSL2 imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:redis results:redis://localhost:6379/11

broker_url: 'redis://:********@localhost:6379/10'
result_backend: 'redis://localhost:6379/11'
deprecated_settings: None
task_acks_late: True
worker_prefetch_multiplier: 1
```

</p>
</details>

# Steps to Reproduce

## Required Dependencies

- **Minimal Python Version**: N/A or Unknown (reproduced on 3.12.12)
- **Minimal Celery Version**: N/A or Unknown (reproduced on `main`, f0b132007)
- **Minimal Kombu Version**: N/A or Unknown (5.7.0a1)
- **Minimal Broker Version**: N/A or Unknown (Redis 7.4.11)
- **Minimal Result Backend Version**: N/A or Unknown (Redis 7.4.11)
- **Minimal OS and/or Kernel Version**: N/A or Unknown (Linux, Docker)
- **Minimal Broker Client Version**: N/A or Unknown (redis-py 8.1.0)
- **Minimal Result Backend Client Version**: N/A or Unknown (redis-py 8.1.0)

### Python Packages

<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
amqp==5.4.0
billiard==4.3.0
celery @ file:///src (main, f0b132007)
click==8.5.0
kombu==5.7.0a1
redis==8.1.0
vine==5.1.0
```

</p>
</details>

### Other Dependencies

<details>
<p>
Redis 7.4.11 as broker and result backend.
</p>
</details>

## Minimally Reproducible Test Case

With a real worker: one task (`send_message`) with a link (`announce`) and an error callback (`report_failure`), `task_acks_late=True`, `celery worker --pool=prefork --concurrency=1`, Redis as broker and backend. In the worker, the first `Signature.apply_async` the task's execution makes (the link) raises kombu's `OperationalError("[Errno 111] Connection refused")`, as a broker that is down, or at `maxmemory` with noeviction, would. Then the worker is started again:

<details>
<p>

```
                                      state     message sent   what the callbacks announced   broker
normal operation                      SUCCESS   1              sent                           queue 0, unacked 0
the broker refused the task's link    FAILURE   1              failed: OperationalError       queue 0, unacked 0
```

</p>
</details>

The contract that produces this, `t/due_work/test_worker_contract.py`, is in the PR that follows.

# Expected Behavior

The task's body ran and its effect happened. Either the link is published later, or the message stays unacknowledged so the task is delivered again. In both cases the chain continues, and the task isn't recorded as a failure it didn't have.

# Actual Behavior

The side effect happened, the result says FAILURE, the error callback fires, and the message is acknowledged even with `acks_late`. So the link is never sent, and a chain stops there for good.

[`_dispatch_callbacks_and_chain`](https://github.com/celery/celery/blob/f0b132007/celery/app/trace.py#L619) runs before `mark_as_done`, and only `EncodeError` is handled around it ([L628](https://github.com/celery/celery/blob/f0b132007/celery/app/trace.py#L628)). A broker error reaches the outer handler, which records FAILURE and fires the errbacks. `Request.on_failure` then acknowledges, because `task_acks_on_failure_or_timeout` defaults to True. Dispatch isn't atomic either: with several links, the ones before the refused one are already sent.

It also happens with a broker that really refuses the write, not only an injected error: with the Redis broker full (`maxmemory 1`, `maxmemory-policy noeviction`) when the link is published, Redis rejects the publish with `OutOfMemoryError`, kombu raises `OperationalError`, and the task ends FAILURE with its error callback fired, the message acknowledged (queue 0, unacked 0) and the link never sent, even after the worker restarts. A broker that only pauses writes (`CLIENT PAUSE ... WRITE`) does not trigger it: the publish waits and succeeds. The script is in [this comment on #10726](https://github.com/celery/celery/pull/10726#issuecomment-6395714642).

> **Aside: how this was found.** This came from [pytest-obligation](https://github.com/gigaverse-app/pytest-obligation), an open-source pytest plugin for background work that must not be lost, run twice or recorded wrongly. Given one task and how to see what it did, it generates the failure cases on a real `celery worker`: it kills the pool child at each of Celery's stages, makes a hook raise, refuses a publish, restarts the worker, and compares every outcome with a normal run. In Celery it produced #10724 (fixed by #10752 and #10759), #10725 and #10954. Each stays pinned as a strict xfail, so a fix shows up as a change, and so does a regression; when the two #10724 fixes landed, the unchanged contract flagged exactly those two cases. It runs nightly against Celery's `main` on [gigaverse-app/celery](https://github.com/gigaverse-app/celery), and #10726 shows what adopting it in Celery's own CI would look like.

*Written with Claude Code at Aviad Rozenhek's direction; every result above was produced by running the code shown.*

## 2. Gold patch

```diff
diff --git a/celery/app/amqp.py b/celery/app/amqp.py
index 9630271ec80..a2c9764183a 100644
--- a/celery/app/amqp.py
+++ b/celery/app/amqp.py
@@ -2,14 +2,17 @@
 import numbers
 from collections import namedtuple
 from collections.abc import Mapping
+from contextvars import ContextVar
 from weakref import WeakValueDictionary
 
 from kombu import Connection, Consumer, Exchange, Producer, Queue, pools
 from kombu.common import Broadcast
-from kombu.utils.functional import maybe_list
+from kombu.exceptions import OperationalError
+from kombu.utils.functional import maybe_list, retry_over_time
 from kombu.utils.objects import cached_property
 
 from celery import signals
+from celery.utils.log import get_logger
 from celery.utils.nodenames import anon_nodename
 from celery.utils.saferepr import saferepr
 from celery.utils.text import indent as textindent
@@ -17,6 +20,12 @@
 
 from . import routes as _routes
 
+logger = get_logger(__name__)
+
+# Default cap for worker callback publishes when the policy leaves max_retries
+# unset (None would retry forever in apply_async() on the client).
+_CALLBACK_PUBLISH_MAX_RETRIES = 3
+
 __all__ = ('AMQP', 'Queues', 'task_message')
 
 #: earliest date supported by time.mktime.
@@ -31,6 +40,31 @@
 task_message = namedtuple('task_message',
                           ('headers', 'properties', 'body', 'sent_event'))
 
+# Set while AMQP._retry_publish sends a callback, so that each of its
+# messages is retried on its own, waiting as its retry policy says.
+_callback_publish_retry = ContextVar('_callback_publish_retry', default=False)
+
+
+def _publish_retry_errors(retry_policy, connection):
+    retry_errors = retry_policy.get('retry_errors') or ()
+    if retry_errors and not isinstance(retry_errors, tuple):
+        retry_errors = tuple(retry_errors)
+    return (
+        OperationalError,
+        *connection.recoverable_connection_errors,
+        *retry_errors,
+    )
+
+
+def _callback_publish_max_retries(retry_policy, default_policy):
+    max_retries = retry_policy.get('max_retries', _CALLBACK_PUBLISH_MAX_RETRIES)
+    if max_retries is not None:
+        return max_retries
+    capped = default_policy.get('max_retries', _CALLBACK_PUBLISH_MAX_RETRIES)
+    if capped is None:
+        capped = _CALLBACK_PUBLISH_MAX_RETRIES
+    return capped
+
 
 def utf8dict(d, encoding='utf-8'):
     return {k.decode(encoding) if isinstance(k, bytes) else k: v
@@ -262,6 +296,16 @@ def __init__(self, app):
         }
         self.app._conf.bind_to(self._handle_conf_update)
 
+    def _retry_publish(self, publish, *args, **kwargs):
+        """Publish a callback, waiting between its publish retries."""
+        if self.app.conf.task_always_eager:
+            return publish(*args, **kwargs)
+        token = _callback_publish_retry.set(True)
+        try:
+            return publish(*args, **kwargs)
+        finally:
+            _callback_publish_retry.reset(token)
+
     @cached_property
     def create_task_message(self):
         return self.task_protocols[self.app.conf.task_protocol]
@@ -563,8 +607,7 @@ def send_task_message(producer, name, message,
                 declare=declare, headers=headers2,
                 properties=properties, retry_policy=_rp,
             )
-            ret = producer.publish(
-                body,
+            publish_kwargs = dict(
                 exchange=exchange,
                 routing_key=routing_key,
                 serializer=serializer or default_serializer,
@@ -575,6 +618,47 @@ def send_task_message(producer, name, message,
                 timeout=timeout, confirm_timeout=confirm_timeout,
                 **properties
             )
+            if retry and _callback_publish_retry.get():
+                # The parent task already ran, so retry only this message,
+                # waiting as the policy says and reconnecting when needed.
+                max_retries = _callback_publish_max_retries(_rp, default_policy)
+                conn = producer.connection
+
+                def on_publish_retry(exc, intervals, retries):
+                    if retries == 0 and _rp.get('max_retries') is None:
+                        logger.warning(
+                            'Unbounded max_retries for worker callback %r; '
+                            'using %s retries instead.', name, max_retries,
+                        )
+                    producer.revive(conn)
+                    wait = next(intervals)
+                    logger.warning(
+                        'Retrying refused callback publish for %r '
+                        '(%s/%s, waiting %ss): %r',
+                        name, retries + 1, max_retries, wait, exc,
+                    )
+                    return wait
+
+                try:
+                    ret = retry_over_time(
+                        producer.publish,
+                        _publish_retry_errors(_rp, conn),
+                        args=(body,),
+                        kwargs=dict(publish_kwargs, retry=False),
+                        errback=on_publish_retry,
+                        max_retries=max_retries,
+                        interval_start=_rp.get('interval_start', 0),
+                        interval_step=_rp.get('interval_step', 0.2),
+                        interval_max=_rp.get('interval_max', 1),
+                    )
+                except Exception as exc:
+                    logger.warning(
+                        'Giving up refused callback publish for %r: %r',
+                        name, exc,
+                    )
+                    raise
+            else:
+                ret = producer.publish(body, **publish_kwargs)
             send_after_publish(
                 sender=name, body=body, headers=headers2,
                 exchange=exchange, routing_key=routing_key,
diff --git a/celery/app/builtins.py b/celery/app/builtins.py
index 1c836c6bc59..144df0b8740 100644
--- a/celery/app/builtins.py
+++ b/celery/app/builtins.py
@@ -98,7 +98,7 @@ def unlock_chord(self, group_id, callback, interval=None,
             app.backend.chord_error_from_stack(callback=callback, exc=chord_error)
         else:
             try:
-                callback.delay(ret)
+                app.amqp._retry_publish(callback.delay, ret)
             except Exception as exc:  # pylint: disable=broad-except
                 logger.exception('Chord %r raised: %r', group_id, exc)
                 chord_error = _create_chord_error_with_cause(message=f'Callback error: {exc!r}', original_exc=exc)
diff --git a/celery/app/trace.py b/celery/app/trace.py
index 3a0f07afb37..7d58a202abe 100644
--- a/celery/app/trace.py
+++ b/celery/app/trace.py
@@ -11,7 +11,7 @@
 from warnings import warn
 
 from billiard.einfo import ExceptionInfo, ExceptionWithTraceback
-from kombu.exceptions import EncodeError
+from kombu.exceptions import EncodeError, OperationalError
 from kombu.serialization import loads as loads_message
 from kombu.serialization import prepare_accept_content
 from kombu.utils.encoding import safe_repr, safe_str
@@ -447,27 +447,27 @@ def _dispatch_callbacks_and_chain(
                     else:
                         sigs.append(sig)
                 for group_ in groups:
-                    group_.apply_async(
-                        (retval,),
+                    app.amqp._retry_publish(
+                        group_.apply_async, (retval,),
                         parent_id=parent_id, root_id=root_id,
                         priority=priority,
                     )
                 if sigs:
-                    group(sigs, app=app).apply_async(
-                        (retval,),
+                    app.amqp._retry_publish(
+                        group(sigs, app=app).apply_async, (retval,),
                         parent_id=parent_id, root_id=root_id,
                         priority=priority,
                     )
             else:
-                signature(callbacks[0], app=app).apply_async(
-                    (retval,),
+                app.amqp._retry_publish(
+                    signature(callbacks[0], app=app).apply_async, (retval,),
                     parent_id=parent_id, root_id=root_id,
                     priority=priority,
                 )
         if chain:
             _chsig = signature(chain[-1], app=app)
-            _chsig.apply_async(
-                (retval,), chain=chain[:-1],
+            app.amqp._retry_publish(
+                _chsig.apply_async, (retval,), chain=chain[:-1],
                 parent_id=parent_id, root_id=root_id,
                 priority=priority,
             )
@@ -608,6 +608,7 @@ def trace_task(uuid, args, kwargs, request=None):
                 except BaseException:
                     raise
                 else:
+                    callbacks_sent = False
                     try:
                         # callback tasks must be applied before the result is
                         # stored, so that result.children is populated.
@@ -622,10 +623,13 @@ def trace_task(uuid, args, kwargs, request=None):
                             parent_id=uuid, root_id=root_id,
                             priority=task_priority,
                         )
+                        callbacks_sent = True
                         task.backend.mark_as_done(
                             uuid, retval, task_request, publish_result,
                         )
-                    except EncodeError as exc:
+                    except (EncodeError, OperationalError) as exc:
+                        if callbacks_sent and isinstance(exc, OperationalError):
+                            raise
                         I, R, state, retval = on_error(task_request, exc)
                         # MEMORY LEAK FIX: Clear traceback frames to prevent memory retention (Issue #8882)
                         traceback_clear(exc)
diff --git a/celery/backends/base.py b/celery/backends/base.py
index b1b98a8ea54..4466bc81ed1 100644
--- a/celery/backends/base.py
+++ b/celery/backends/base.py
@@ -1483,7 +1483,7 @@ def on_chord_part_return(self, request, state, result, **kwargs):
                 self.chord_error_from_stack(callback=callback, exc=chord_error)
             else:
                 try:
-                    callback.delay(ret)
+                    app.amqp._retry_publish(callback.delay, ret)
                 except Exception as exc:  # pylint: disable=broad-except
                     logger.exception('Chord %r raised: %r', gid, exc)
                     chord_error = _create_chord_error_with_cause(
diff --git a/celery/backends/gcs.py b/celery/backends/gcs.py
index 2a6eb4f9552..9074ceaef68 100644
--- a/celery/backends/gcs.py
+++ b/celery/backends/gcs.py
@@ -302,7 +302,7 @@ def on_chord_part_return(self, request, state, result, **kwargs):
                 self.chord_error_from_stack(callback, chord_error)
             else:
                 try:
-                    callback.delay(ret)
+                    app.amqp._retry_publish(callback.delay, ret)
                 except Exception as exc:  # pylint: disable=broad-except
                     logger.exception('Chord %r raised: %r', gid, exc)
                     self.chord_error_from_stack(
diff --git a/celery/backends/redis.py b/celery/backends/redis.py
index d9904ba3648..d5011fe75f4 100644
--- a/celery/backends/redis.py
+++ b/celery/backends/redis.py
@@ -889,7 +889,7 @@ def on_chord_part_return(self, request, state, result,
                             resl, = pipeline.execute()
                         resl = [unpack(tup, decode) for tup in resl]
                     try:
-                        callback.delay(resl)
+                        app.amqp._retry_publish(callback.delay, resl)
                     except Exception as exc:  # pylint: disable=broad-except
                         logger.exception(
                             'Chord callback for %r raised: %r', request.group, exc)
diff --git a/docs/userguide/calling.rst b/docs/userguide/calling.rst
index 03f6e702ed3..12fe7fd7609 100644
--- a/docs/userguide/calling.rst
+++ b/docs/userguide/calling.rst
@@ -372,6 +372,25 @@ Celery will automatically retry sending messages in the event of connection
 failure, and retry behavior can be configured -- like how often to retry, or a maximum
 number of retries -- or disabled all together.
 
+Workers also wait between retries when a broker refuses a link, chain step,
+or chord-body publish. Each refused message is retried on its own using
+:setting:`task_publish_retry` and :setting:`task_publish_retry_policy`, or the
+``retry`` / ``retry_policy`` options on that callback signature. The worker
+repeats the publication rather than the parent task's body, and the pool slot
+(or the whole solo worker) stays busy until the policy gives up or the broker
+accepts the message. With the default policy, retries stop after about 0.6 s.
+Once the policy is exhausted, the task fails through the normal failure and
+errback handling (including for :meth:`~celery.app.task.Task.apply`).
+
+.. versionchanged:: 5.7
+
+    Refused callback publishes are retried per message with the callback's own
+    ``retry`` / ``retry_policy`` options. An unbounded ``max_retries`` policy
+    uses the application's finite retry limit, or three retries if that limit
+    is also unbounded. Exhaustion uses the normal failure path instead of
+    emitting :signal:`task_internal_error`; :meth:`~celery.app.task.Task.apply`
+    returns a :state:`FAILURE` result instead of raising the publish error.
+
 To disable retry you can set the ``retry`` execution option to :const:`False`:
 
 .. code-block:: python
```

## 3. Test patch

```diff
diff --git a/t/smoke/tests/test_callback_publish_retry.py b/t/smoke/tests/test_callback_publish_retry.py
new file mode 100644
index 00000000000..da5cc0a3b55
--- /dev/null
+++ b/t/smoke/tests/test_callback_publish_retry.py
@@ -0,0 +1,207 @@
+from __future__ import annotations
+
+from contextlib import contextmanager
+from time import monotonic, sleep
+
+import pytest
+from amqp import Channel
+from amqp.exceptions import MessageNacked
+from kombu import Producer, Queue
+from pytest_celery import CeleryBackendCluster, CeleryBrokerCluster, RabbitMQTestBroker, RedisTestBackend
+
+from celery import Celery, chain, chord, states, uuid
+from celery.contrib.testing.worker import start_worker
+from celery.result import allow_join_result
+
+pytestmark = pytest.mark.timeout(180)
+
+
+@pytest.fixture
+def celery_broker_cluster(celery_rabbitmq_broker: RabbitMQTestBroker) -> CeleryBrokerCluster:
+    cluster = CeleryBrokerCluster(celery_rabbitmq_broker)
+    yield cluster
+    cluster.teardown()
+
+
+@pytest.fixture
+def celery_backend_cluster(celery_redis_backend: RedisTestBackend) -> CeleryBackendCluster:
+    cluster = CeleryBackendCluster(celery_redis_backend)
+    yield cluster
+    cluster.teardown()
+
+
+@pytest.fixture
+def callback_app(celery_setup_app, tmp_path, acks_late, queue_type, monkeypatch):
+    name = f'callback-retry-{uuid()}'
+    parent_queue = Queue(name, exchange='', routing_key=name,
+                         queue_arguments={'x-queue-type': queue_type})
+    blocked = Queue(f'{name}-full', exchange='', routing_key=f'{name}-full',
+                    queue_arguments={'x-max-length': 1, 'x-overflow': 'reject-publish'})
+    app = Celery(name, broker=celery_setup_app.conf.broker_url,
+                 backend=celery_setup_app.conf.result_backend, set_as_current=False)
+    app.conf.update(
+        broker_transport_options={'confirm_publish': True},
+        task_queues=(parent_queue, blocked),
+        task_default_queue=name,
+        task_default_exchange='',
+        task_default_routing_key=name,
+        task_routes={'callback_retry.body': {'queue': blocked.name}},
+        task_publish_retry_policy={
+            'max_retries': 2, 'interval_start': 0.2,
+            'interval_step': 0, 'interval_max': 0.2,
+        },
+        worker_prefetch_multiplier=1,
+        worker_deduplicate_successful_tasks=True,
+    )
+
+    @app.task(name='callback_retry.parent', shared=False, acks_late=acks_late)
+    def parent():
+        with (tmp_path / 'parent').open('a') as stream:
+            stream.write('run\n')
+        return 4
+
+    @app.task(name='callback_retry.body', shared=False)
+    def body(value):
+        with (tmp_path / 'body').open('a') as stream:
+            stream.write(f'{value}\n')
+        return value
+
+    @app.task(name='callback_retry.errback', shared=False)
+    def errback(task_id):
+        with (tmp_path / 'errback').open('a') as stream:
+            stream.write(f'{task_id}\n')
+
+    publish = Channel.basic_publish_confirm
+
+    def record_refusal(channel, *args, **kwargs):
+        try:
+            return publish(channel, *args, **kwargs)
+        except MessageNacked:
+            if kwargs.get('routing_key') == blocked.name:
+                with (tmp_path / 'refusals').open('a') as stream:
+                    stream.write('refused\n')
+            raise
+
+    # Observe real publisher confirms, including in prefork children. The
+    # publish signals describe a logical message, not each transport attempt.
+    monkeypatch.setattr(Channel, 'basic_publish_confirm', record_refusal)
+    try:
+        with app.connection_for_write() as connection:
+            blocked(connection).declare()
+            Producer(connection).publish('filler', exchange='', routing_key=blocked.name, serializer='json')
+        yield app
+    finally:
+        with app.connection_for_write() as connection:
+            for queue in (parent_queue, blocked):
+                queue(connection).delete()
+        app.close()
+
+
+def _submit(app, kind):
+    parent = app.tasks['callback_retry.parent']
+    body = app.tasks['callback_retry.body'].s()
+    errback = app.tasks['callback_retry.errback'].s()
+    if kind == 'chord':
+        result = chord([parent.s()], body.on_error(errback)).apply_async()
+        return result.parent.results[0], result
+    if kind == 'chain':
+        result = chain(parent.s(), body).on_error(errback).apply_async()
+        return result.parent, result
+    body_result = body.freeze()
+    return parent.apply_async(link=body, link_error=errback), body_result
+
+
+def _wait_for_lines(path, count, timeout=10):
+    deadline = monotonic() + timeout
+    while monotonic() < deadline:
+        if path.exists() and len(path.read_text().splitlines()) >= count:
+            return
+        sleep(0.01)
+    pytest.fail(f'{path.name} did not reach {count} entries')
+
+
+@contextmanager
+def _worker(app, pool, queue):
+    with start_worker(app, pool=pool, concurrency=1, queues=[queue],
+                      hostname=f'callback-{uuid()}@test',
+                      perform_ping_check=False, shutdown_timeout=30):
+        yield
+
+
+@pytest.mark.parametrize('queue_type', ['classic'])
+@pytest.mark.parametrize('acks_late', [False, True])
+@pytest.mark.parametrize('pool', ['solo', 'threads', 'prefork'])
+@pytest.mark.parametrize('kind', ['link', 'chain', 'chord'])
+def test_transient_callback_refusal(callback_app, tmp_path, pool, kind):
+    app = callback_app
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 2, 'interval_start': 1, 'interval_step': 0, 'interval_max': 1,
+    }
+    parent_queue = app.conf.task_default_queue
+    blocked = app.amqp.queues[app.conf.task_routes['callback_retry.body']['queue']]
+    with _worker(app, pool, parent_queue):
+        parent, result = _submit(app, kind)
+        _wait_for_lines(tmp_path / 'refusals', 1)
+        # Keep the queue full briefly: immediate retries would all fail.
+        sleep(0.5)
+        with app.connection_for_write() as connection:
+            filler = blocked(connection).get(no_ack=False)
+            assert filler.payload == 'filler'
+            filler.ack()
+        with allow_join_result():
+            assert parent.get(timeout=10) == 4
+
+    with _worker(app, pool, blocked.name):
+        with allow_join_result():
+            assert result.get(timeout=10) == ([4] if kind == 'chord' else 4)
+    assert (tmp_path / 'parent').read_text().splitlines() == ['run']
+    assert (tmp_path / 'body').read_text().splitlines() == [str([4] if kind == 'chord' else 4)]
+    assert not (tmp_path / 'errback').exists()
+
+
+@pytest.mark.parametrize('queue_type', ['quorum'])
+@pytest.mark.parametrize('acks_late', [False, True])
+@pytest.mark.parametrize('pool', ['solo', 'threads', 'prefork'])
+@pytest.mark.parametrize('kind', ['link', 'chain', 'chord'])
+def test_permanent_callback_refusal(callback_app, tmp_path, pool, kind):
+    app = callback_app
+    with _worker(app, pool, app.conf.task_default_queue):
+        parent, body = _submit(app, kind)
+        result = body if kind == 'chord' else parent
+        with allow_join_result():
+            result.get(timeout=10, propagate=False)
+            if kind == 'chain':
+                body.get(timeout=10, propagate=False)
+        assert result.state == states.FAILURE
+        if kind == 'chain':
+            assert body.state == states.FAILURE
+        _wait_for_lines(tmp_path / 'errback', 1, timeout=30)
+    assert (tmp_path / 'parent').read_text().splitlines() == ['run']
+    assert (tmp_path / 'refusals').read_text().splitlines() == ['refused'] * 3
+    assert len((tmp_path / 'errback').read_text().splitlines()) == 1
+    assert not (tmp_path / 'body').exists()
+
+
+@pytest.mark.parametrize('queue_type', ['classic'])
+@pytest.mark.parametrize('acks_late', [False, True])
+@pytest.mark.parametrize('pool', ['solo', 'threads', 'prefork'])
+def test_refused_link_does_not_republish_accepted_link(callback_app, tmp_path, pool):
+    app = callback_app
+    parent = app.tasks['callback_retry.parent']
+    body = app.tasks['callback_retry.body']
+    accepted = body.s().set(queue=app.conf.task_default_queue)
+    refused = body.s()
+    errback = app.tasks['callback_retry.errback'].s()
+    with _worker(app, pool, app.conf.task_default_queue):
+        result = parent.apply_async(link=[accepted, refused], link_error=errback)
+        with allow_join_result():
+            result.get(timeout=10, propagate=False)
+        assert result.state == states.FAILURE
+        _wait_for_lines(tmp_path / 'errback', 1, timeout=30)
+        # A final task on the same FIFO queue ensures all accepted links ran.
+        with allow_join_result():
+            assert body.apply_async(('drained',), queue=app.conf.task_default_queue).get(timeout=10) == 'drained'
+    assert (tmp_path / 'body').read_text().splitlines() == ['4', 'drained']
+    assert (tmp_path / 'parent').read_text().splitlines() == ['run']
+    assert (tmp_path / 'refusals').read_text().splitlines() == ['refused'] * 3
+    assert len((tmp_path / 'errback').read_text().splitlines()) == 1
diff --git a/t/unit/app/test_amqp_callback_publish.py b/t/unit/app/test_amqp_callback_publish.py
new file mode 100644
index 00000000000..ffea6bf0953
--- /dev/null
+++ b/t/unit/app/test_amqp_callback_publish.py
@@ -0,0 +1,265 @@
+from unittest.mock import Mock, patch
+
+import pytest
+from kombu.exceptions import EncodeError, OperationalError, TimeoutError
+
+from celery import signals, uuid
+from celery.app.amqp import _callback_publish_retry
+
+
+def _callback_message(app):
+    return app.amqp.as_task_v2(uuid(), 'foo', create_sent_event=False)
+
+
+def _producer(side_effect=None):
+    producer = Mock(name='producer')
+    producer.connection.recoverable_connection_errors = ()
+    if side_effect is not None:
+        producer.publish.side_effect = side_effect
+    return producer
+
+
+def _publish_in_callback_context(app, publish):
+    return app.amqp._retry_publish(publish)
+
+
+@pytest.mark.parametrize('error', [OperationalError('refused'), TimeoutError('slow')])
+@pytest.mark.parametrize('retry_errors', [(TimeoutError,), [TimeoutError]])
+def test_callback_publish_honours_retry_errors(app, error, retry_errors):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 1, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+        'retry_errors': retry_errors,
+    }
+    message = _callback_message(app)
+    producer = _producer([error, None])
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message)
+
+    _publish_in_callback_context(app, publish)
+    assert producer.publish.call_count == 2
+
+
+@pytest.mark.parametrize('error', [EncodeError('bad payload'), ValueError('bad callback')])
+def test_callback_publish_does_not_retry_permanent_errors(app, error):
+    message = _callback_message(app)
+    producer = _producer(error)
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message)
+
+    with pytest.raises(type(error)):
+        _publish_in_callback_context(app, publish)
+    producer.publish.assert_called_once()
+
+
+def test_callback_publish_can_bypass_retry(app):
+    app.conf.task_publish_retry = False
+    message = _callback_message(app)
+    producer = _producer(OperationalError('refused'))
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message)
+
+    with pytest.raises(OperationalError):
+        _publish_in_callback_context(app, publish)
+    producer.publish.assert_called_once()
+
+
+def test_callback_publish_skipped_when_always_eager(app):
+    app.conf.task_always_eager = True
+    publish = Mock(side_effect=_callback_publish_retry.get)
+    assert app.amqp._retry_publish(publish) is False
+    publish.assert_called_once_with()
+    assert _callback_publish_retry.get() is False
+
+
+def test_callback_publish_retries_each_message(app):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 2, 'interval_start': 1, 'interval_step': 1, 'interval_max': 2,
+    }
+    messages = [_callback_message(app) for _ in range(2)]
+    producers = [
+        _producer(None),
+        _producer([OperationalError('refused'), OperationalError('refused'), None]),
+    ]
+
+    def publish():
+        app.amqp.send_task_message(producers[0], 'foo', messages[0], priority=3)
+        app.amqp.send_task_message(producers[1], 'foo', messages[1], priority=3)
+
+    with patch('kombu.utils.functional.sleep') as sleep:
+        _publish_in_callback_context(app, publish)
+    assert producers[0].publish.call_count == 1
+    assert producers[1].publish.call_count == 3
+    assert sum(call.args[0] for call in sleep.call_args_list) == 3
+
+
+def test_callback_publish_does_not_stack_with_connection_retry(app):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 1, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    message = _callback_message(app)
+    seen = []
+
+    def publish_side_effect(*args, **kwargs):
+        seen.append(kwargs.get('retry'))
+        if len(seen) < 2:
+            raise OperationalError('refused')
+
+    producer = _producer(publish_side_effect)
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message)
+
+    _publish_in_callback_context(app, publish)
+    assert seen == [False, False]
+
+    producer = _producer(None)
+    app.amqp.send_task_message(producer, 'foo', message)
+    assert producer.publish.call_args[1]['retry'] is True
+
+
+def test_callback_publish_stops_at_the_retry_limit(app):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 2, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    message = _callback_message(app)
+    error = OperationalError('refused')
+    producer = _producer(error)
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message)
+
+    with pytest.raises(OperationalError) as raised:
+        _publish_in_callback_context(app, publish)
+    assert raised.value is error
+    assert producer.publish.call_count == 3
+
+
+def test_callback_publish_honours_signature_retry_false(app):
+    message = _callback_message(app)
+    producer = _producer(OperationalError('refused'))
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message, retry=False)
+
+    with pytest.raises(OperationalError):
+        _publish_in_callback_context(app, publish)
+    producer.publish.assert_called_once()
+
+
+def test_callback_publish_honours_signature_retry_policy(app):
+    message = _callback_message(app)
+    producer = _producer([OperationalError('refused')] * 6 + [None])
+
+    def publish():
+        app.amqp.send_task_message(
+            producer, 'foo', message,
+            retry_policy={'max_retries': 6, 'interval_start': 0,
+                          'interval_step': 0, 'interval_max': 0},
+        )
+
+    _publish_in_callback_context(app, publish)
+    assert producer.publish.call_count == 7
+
+
+def test_callback_publish_caps_unbounded_max_retries(app, caplog):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': None, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    message = _callback_message(app)
+    producer = _producer([OperationalError('refused')] * 4)
+
+    def publish():
+        app.amqp.send_task_message(producer, 'foo', message)
+
+    with pytest.raises(OperationalError):
+        _publish_in_callback_context(app, publish)
+    assert producer.publish.call_count == 4
+    assert 'Unbounded max_retries for worker callback' in caplog.text
+
... (482 more lines, see the PR)
```

## 4. FAIL_TO_PASS tests (first 40)

- `t/unit/app/test_amqp_callback_publish.py::test_bounded_policy_does_not_warn_about_unbounded_retries[False]`
- `t/unit/app/test_amqp_callback_publish.py::test_bounded_policy_does_not_warn_about_unbounded_retries[True]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_can_bypass_retry`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_caps_signature_unbounded_retries[2-3]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_caps_signature_unbounded_retries[None-4]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_caps_unbounded_max_retries`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_does_not_retry_permanent_errors[error0]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_does_not_retry_permanent_errors[error1]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_does_not_stack_with_connection_retry`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_honours_retry_errors[retry_errors0-error0]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_honours_retry_errors[retry_errors0-error1]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_honours_retry_errors[retry_errors1-error0]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_honours_retry_errors[retry_errors1-error1]`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_honours_signature_retry_false`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_honours_signature_retry_policy`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_retries_each_message`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_revives_after_transport_connection_error`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_skipped_when_always_eager`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_publish_stops_at_the_retry_limit`
- `t/unit/app/test_amqp_callback_publish.py::test_callback_retries_preserve_message_and_emit_publish_signals_once`
- `t/unit/app/test_amqp_callback_publish.py::test_unbounded_policy_warns_only_on_first_refusal[False-False]`
- `t/unit/app/test_amqp_callback_publish.py::test_unbounded_policy_warns_only_on_first_refusal[False-True]`
- `t/unit/app/test_amqp_callback_publish.py::test_unbounded_policy_warns_only_on_first_refusal[True-False]`
- `t/unit/app/test_amqp_callback_publish.py::test_unbounded_policy_warns_only_on_first_refusal[True-True]`
- `t/unit/backends/test_dynamodb.py::test_chord_publish_retry_does_not_increment_dynamodb_again`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_apply_chord_incr`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_bucket`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_bucket_ttl_missing_lifecycle_rule`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_delete_chord_key`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_delete_existing_key[]`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_delete_existing_key[test_folder/]`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_delete_missing_key[]`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_delete_missing_key[test_folder/]`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_expire_chord_key`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_firestore_document`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_firestore_project`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_firestore_ttl_policy_disabled`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_get_blob`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_get_key[]`
- `t/unit/backends/test_gcs.py::test_GCSBackend::test_get_key[test_folder/]`
