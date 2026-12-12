#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 57cb15ff99ab47a6e72d5a70c5522b8fabb59a57
git checkout 57cb15ff99ab47a6e72d5a70c5522b8fabb59a57 -- t/unit/backends/test_dynamodb.py t/unit/backends/test_gcs.py t/unit/backends/test_redis.py t/unit/tasks/test_chord.py t/unit/tasks/test_trace.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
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
+
+@pytest.mark.parametrize('default_limit, expected_attempts', [(2, 3), (None, 4)])
+def test_callback_publish_caps_signature_unbounded_retries(app, default_limit, expected_attempts):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': default_limit, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    producer = _producer(OperationalError('refused'))
+    message = _callback_message(app)
+    with pytest.raises(OperationalError):
+        app.amqp._retry_publish(
+            app.amqp.send_task_message, producer, 'foo', message,
+            retry_policy={'max_retries': None},
+        )
+    assert producer.publish.call_count == expected_attempts
+
+
+def test_callback_retries_preserve_message_and_emit_publish_signals_once(app):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 1, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    message = _callback_message(app)
+    producer = _producer([OperationalError('refused'), None])
+    before, after = Mock(), Mock()
+    signals.before_task_publish.connect(before)
+    signals.after_task_publish.connect(after)
+    try:
+        app.amqp._retry_publish(app.amqp.send_task_message, producer, 'foo', message)
+    finally:
+        signals.before_task_publish.disconnect(before)
+        signals.after_task_publish.disconnect(after)
+    before.assert_called_once()
+    after.assert_called_once()
+    assert producer.publish.call_count == 2
+    first, second = producer.publish.call_args_list
+    assert first == second
+    assert first.kwargs['headers']['id'] == message.headers['id']
+
+
+@pytest.mark.parametrize('signature_policy', [False, True])
+@pytest.mark.parametrize('refused', [False, True])
+def test_unbounded_policy_warns_only_on_first_refusal(app, caplog, signature_policy, refused):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 2 if signature_policy else None,
+        'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    producer = _producer([OperationalError('refused')] * 2 + [None] if refused else None)
+    policy = {'max_retries': None} if signature_policy else None
+    app.amqp._retry_publish(
+        app.amqp.send_task_message, producer, 'foo', _callback_message(app), retry_policy=policy,
+    )
+    warnings = [record.getMessage() for record in caplog.records if 'Unbounded max_retries' in record.getMessage()]
+    assert len(warnings) == int(refused)
+    if refused:
+        assert 'task_publish_retry_policy' not in warnings[0]
+    else:
+        assert not caplog.records
+
+
+@pytest.mark.parametrize('signature_policy', [False, True])
+def test_bounded_policy_does_not_warn_about_unbounded_retries(app, caplog, signature_policy):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': None if signature_policy else 2,
+        'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    producer = _producer([OperationalError('refused'), None])
+    policy = {'max_retries': 2} if signature_policy else None
+    app.amqp._retry_publish(
+        app.amqp.send_task_message, producer, 'foo', _callback_message(app), retry_policy=policy,
+    )
+    assert producer.publish.call_count == 2
+    assert 'Unbounded max_retries' not in caplog.text
+
+
+def test_callback_publish_revives_after_transport_connection_error(app):
+    app.conf.task_publish_retry_policy = {
+        'max_retries': 1, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+    }
+    producer = _producer([ConnectionResetError('connection lost'), None])
+    connection = producer.connection
+    connection.recoverable_connection_errors = (ConnectionResetError,)
+    app.amqp._retry_publish(app.amqp.send_task_message, producer, 'foo', _callback_message(app))
+    assert producer.publish.call_count == 2
+    producer.revive.assert_called_once_with(connection)
+    assert _callback_publish_retry.get() is False
diff --git a/t/unit/backends/test_dynamodb.py b/t/unit/backends/test_dynamodb.py
index 12520aeeb9f..32e4d4b5147 100644
--- a/t/unit/backends/test_dynamodb.py
+++ b/t/unit/backends/test_dynamodb.py
@@ -2,8 +2,11 @@
 from unittest.mock import ANY, MagicMock, Mock, call, patch, sentinel
 
 import pytest
+from kombu.exceptions import OperationalError
+from moto import mock_aws
 
-from celery import states, uuid
+from celery import Celery, states, uuid
+from celery.app.task import Context
 from celery.backends import dynamodb as module
 from celery.backends.dynamodb import DynamoDBBackend
 from celery.exceptions import ImproperlyConfigured
@@ -11,6 +14,50 @@
 pytest.importorskip('boto3')
 
 
+def test_chord_publish_retry_does_not_increment_dynamodb_again():
+    with mock_aws(), Celery('chord-retry', backend='dynamodb://@us-east-1',
+                            set_as_current=False) as app:
+        app.conf.task_publish_retry_policy = {
+            'max_retries': 2, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+        }
+
+        @app.task(name='chord_retry.body', shared=False)
+        def body(value):
+            return value
+
+        app.finalize()
+        backend = app.backend
+        group_id = uuid()
+        header = app.AsyncResult(uuid())
+        backend.store_result(header.id, 4, states.SUCCESS)
+        app.GroupResult(group_id, [header]).save(backend=backend)
+        key = backend.get_key_for_chord(group_id)
+        backend.client.put_item(**backend._prepare_init_count_request(str(key)))
+        producer = Mock(name='producer')
+        producer.connection.recoverable_connection_errors = ()
+        producer.publish.side_effect = [OperationalError('refused'), None]
+        callback = body.s()
+        request = Context(group=group_id, chord={'chord_size': 1})
+        from contextlib import contextmanager
+
+        @contextmanager
+        def reraise_as_library_errors():
+            yield
+
+        acquire = Mock(name='producer_or_acquire')
+        acquire.return_value.__enter__ = Mock(return_value=producer)
+        acquire.return_value.__exit__ = Mock(return_value=False)
+        producer.connection._reraise_as_library_errors = reraise_as_library_errors
+        with patch('celery.backends.base.maybe_signature', return_value=callback), \
+                patch.object(app, 'producer_or_acquire', acquire), \
+                patch.object(backend, 'incr', wraps=backend.incr) as incr:
+            backend.on_chord_part_return(request, states.SUCCESS, 4)
+        assert incr.call_count == 1
+        assert producer.publish.call_count == 2
+        assert 'Item' not in backend.client.get_item(**backend._prepare_get_request(str(key)))
+        assert header.state == states.SUCCESS
+
+
 class test_DynamoDBBackend:
     def setup_method(self):
         self._static_timestamp = Decimal(1483425566.52)
diff --git a/t/unit/backends/test_gcs.py b/t/unit/backends/test_gcs.py
index baf7e18511b..b542d790ba5 100644
--- a/t/unit/backends/test_gcs.py
+++ b/t/unit/backends/test_gcs.py
@@ -3,7 +3,10 @@
 
 import pytest
 from google.cloud.exceptions import NotFound
+from kombu.exceptions import OperationalError
 
+from celery import uuid
+from celery.app.amqp import _callback_publish_retry
 from celery.backends.gcs import GCSBackend
 from celery.exceptions import ImproperlyConfigured
 
@@ -371,6 +374,7 @@ def test_incr(self, mock_firestore_ttl, mock_firestore_document):
     @patch.object(GCSBackend, '_delete_chord_key')
     @patch('celery.backends.gcs.allow_join_result')
     @patch.object(GCSBackend, '_is_firestore_ttl_policy_enabled')
+    @pytest.mark.parametrize('refused', [False, True])
     def test_on_chord_part_return(
         self,
         mock_firestore_ttl,
@@ -379,6 +383,7 @@ def test_on_chord_part_return(
         mock_restore_deps,
         mock_incr,
         mock_maybe_signature,
+        refused,
     ):
         request = MagicMock()
         request.group = 'group_id'
@@ -393,6 +398,18 @@ def test_on_chord_part_return(
             'result2',
         ]
         mock_maybe_signature.return_value = MagicMock()
+        mock_maybe_signature.return_value.id = 'callback-id'
+        if refused:
+            message = self.app.amqp.as_task_v2(uuid(), 'callback', create_sent_event=False)
+            producer = Mock(name='producer')
+            producer.connection.recoverable_connection_errors = ()
+            producer.publish.side_effect = [OperationalError('refused'), None]
+
+            def delay(ret):
+                assert _callback_publish_retry.get() is True
+                self.app.amqp.send_task_message(producer, 'callback', message)
+
+            mock_maybe_signature.return_value.delay.side_effect = delay
 
         b = GCSBackend(app=self.app)
         b.on_chord_part_return(request, state, result)
@@ -407,7 +424,8 @@ def test_on_chord_part_return(
             timeout=self.app.conf.result_chord_join_timeout,
             propagate=True,
         )
-        mock_maybe_signature.return_value.delay.assert_called_once_with(
+        assert mock_maybe_signature.return_value.delay.call_count == 1
+        assert mock_maybe_signature.return_value.delay.call_args == call(
             ['result1', 'result2']
         )
         mock_delete_chord_key.assert_called_once_with(group_key)
diff --git a/t/unit/backends/test_redis.py b/t/unit/backends/test_redis.py
index c7648b458e6..54a43204d47 100644
--- a/t/unit/backends/test_redis.py
+++ b/t/unit/backends/test_redis.py
@@ -18,9 +18,11 @@
     exceptions = None
     CredentialProvider = None
 
+from kombu.exceptions import OperationalError
 from kombu.utils.encoding import ensure_bytes
 
 from celery import signature, states, uuid
+from celery.app.amqp import _callback_publish_retry
 from celery.backends.base import COMPRESSED_PAYLOAD_MAGIC
 from celery.canvas import Signature
 from celery.contrib.testing.mocks import ContextMock
@@ -2383,6 +2385,28 @@ def test_on_chord_part_return__success__ordered(self):
             self.b.on_chord_part_return(tasks[1].request, states.SUCCESS, 20)
             callback.delay.assert_called_with([10, 20])
 
+    @pytest.mark.parametrize('ordered', [False, True])
+    def test_on_chord_part_return_retries_only_the_body_publish(self, ordered):
+        self.app.conf.result_backend_transport_options = {'result_chord_ordered': ordered}
+        self.app.conf.task_publish_retry_policy = {
+            'max_retries': 2, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+        }
+        with self.chord_context(1) as (_, request, callback):
+            callback.task = 'foobarbaz'
+            message = self.app.amqp.as_task_v2(uuid(), 'foobarbaz', create_sent_event=False)
+            producer = Mock(name='producer')
+            producer.connection.recoverable_connection_errors = ()
+            producer.publish.side_effect = [OperationalError('refused'), None]
+
+            def delay(ret):
+                assert _callback_publish_retry.get() is True
+                self.app.amqp.send_task_message(producer, 'foobarbaz', message)
+
+            callback.delay = Mock(side_effect=delay)
+            self.b.on_chord_part_return(request, states.SUCCESS, 10)
+            assert producer.publish.call_count == 2
+            assert self.b.get_key_for_group(request.group, '.s') not in self.b.client.keyspace
+
     def test_on_chord_part_return__callback_raises(self):
         with self.chord_context(1) as (_, request, callback):
             callback.delay.side_effect = KeyError(10)
diff --git a/t/unit/tasks/test_chord.py b/t/unit/tasks/test_chord.py
index ec511723a8c..eb3ab4b003a 100644
--- a/t/unit/tasks/test_chord.py
+++ b/t/unit/tasks/test_chord.py
@@ -2,6 +2,7 @@
 from unittest.mock import Mock, PropertyMock, patch, sentinel
 
 import pytest
+from kombu.exceptions import OperationalError
 
 from celery import canvas, group, result, uuid
 from celery.canvas import Signature
@@ -117,20 +118,55 @@ def test_deps_ready_fails(self):
             unlock_chord('groupid', Mock(), result=[Mock()],
                          GroupResult=GroupResult, result_from_tuple=Mock())
 
-    def test_callback_fails(self):
+    @pytest.mark.parametrize('error', [IOError, OperationalError])
+    def test_callback_fails(self, error):
+        self.app.conf.task_publish_retry_policy = {
+            'max_retries': 2, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+        }
 
         class AlwaysReady(TSR):
             is_ready = True
             value = [2, 4, 8, 6]
 
         def setup(callback):
-            callback.apply_async.side_effect = IOError()
+            callback.apply_async.side_effect = error()
 
         with self._chord_context(AlwaysReady, setup) as (cb, retry, fail):
             fail.assert_called()
             assert fail.call_args[0][0] == cb.id
             assert isinstance(fail.call_args[1]['exc'], ChordError)
 
+    def test_callback_publish_retry_keeps_the_ready_header(self):
+        from contextlib import contextmanager
+
+        @contextmanager
+        def reraise_as_library_errors():
+            yield
+
+        class AlwaysReady(TSR):
+            value = [2, 4]
+
+        from celery.app.task import Task
+
+        producer = Mock(name='producer')
+        producer.connection.recoverable_connection_errors = ()
+        producer.publish.side_effect = [OperationalError('refused'), None]
+        producer.connection._reraise_as_library_errors = reraise_as_library_errors
+
+        def setup(callback):
+            callback.apply_async = Task.apply_async.__get__(
+                callback, callback.__class__,
+            )
+
+        acquire = Mock(name='producer_or_acquire')
+        acquire.return_value.__enter__ = Mock(return_value=producer)
+        acquire.return_value.__exit__ = Mock(return_value=False)
+        with patch.object(self.app, 'producer_or_acquire', acquire):
+            with self._chord_context(AlwaysReady, setup) as (cb, retry, fail):
+                assert producer.publish.call_count == 2
+                retry.assert_not_called()
+                fail.assert_not_called()
+
     def test_unlock_ready_failed(self):
 
         class Failed(TSR):
diff --git a/t/unit/tasks/test_trace.py b/t/unit/tasks/test_trace.py
index cac5cb96013..efa1d227e93 100644
--- a/t/unit/tasks/test_trace.py
+++ b/t/unit/tasks/test_trace.py
@@ -3,9 +3,10 @@
 
 import pytest
 from billiard.einfo import ExceptionInfo
-from kombu.exceptions import EncodeError
+from kombu.exceptions import EncodeError, OperationalError
 
 from celery import group, signals, states, uuid
+from celery.app.amqp import _callback_publish_retry
 from celery.app.task import Context
 from celery.app.trace import (TraceInfo, build_tracer, fast_trace_task, get_log_policy, get_task_name,
                               log_policy_expected, log_policy_ignore, log_policy_internal, log_policy_reject,
@@ -54,6 +55,138 @@ def trace(self, *args, **kwargs):
 
 
 class test_trace(TraceCase):
+    @pytest.mark.parametrize('group_as_link', [False, True])
+    def test_grouped_callbacks_publish_in_retry_context(self, group_as_link):
+        @self.app.task(shared=False)
+        def link(value, extra):
+            return value + extra
+
+        callbacks = [link.s(1), link.s(2)]
+        if group_as_link:
+            callbacks = [group(callbacks, app=self.app), link.s(3)]
+        contexts = []
+
+        def publish(*args, **kwargs):
+            contexts.append(_callback_publish_retry.get())
+
+        producer, acquire = self._producer_for_publish(publish)
+        with acquire:
+            result, info, _ = self.trace(
+                self.add, (2, 2), {}, request={'callbacks': callbacks}, eager=False,
+            )
+        assert result == 4
+        assert info is None
+        assert producer.publish.call_count == len(contexts)
+        assert contexts == [True] * (3 if group_as_link else 2)
+        assert _callback_publish_retry.get() is False
+
+    def _producer_for_publish(self, side_effect):
+        from contextlib import contextmanager
+
+        @contextmanager
+        def reraise_as_library_errors():
+            yield
+
+        producer = Mock(name='producer')
+        producer.connection.recoverable_connection_errors = ()
+        producer.publish.side_effect = side_effect
+        producer.connection._reraise_as_library_errors = reraise_as_library_errors
+        acquire = Mock(name='producer_or_acquire')
+        acquire.return_value.__enter__ = Mock(return_value=producer)
+        acquire.return_value.__exit__ = Mock(return_value=False)
+        return producer, patch.object(self.app, 'producer_or_acquire', acquire)
+
+    @pytest.mark.parametrize('acks_late', [False, True])
+    @pytest.mark.parametrize('dispatch', ['callbacks', 'chain'])
+    @patch('celery.canvas.maybe_signature')
+    def test_refused_publish_retries_without_rerunning_body(
+        self, maybe_signature, dispatch, acks_late,
+    ):
+        self.app.conf.task_publish_retry_policy = {
+            'max_retries': 2, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+        }
+        self.add.acks_late = acks_late
+
+        @self.app.task(shared=False)
+        def link(x, y):
+            return x + y
+
+        sig = link.s(2)
+        maybe_signature.return_value = sig
+        request = {dispatch: [sig], 'root_id': 'root'}
+        producer, acquire = self._producer_for_publish(
+            [OperationalError('refused'), None],
+        )
+        with acquire, patch.object(self.add, 'run', wraps=self.add.run) as run:
+            result, info, _ = self.trace(
+                self.add, (2, 2), {}, request=request, eager=False,
+            )
+        assert result == 4
+        assert info is None
+        assert producer.publish.call_count == 2
+        run.assert_called_once_with(2, 2)
+        assert self.add.backend.get_state('id-1') == states.SUCCESS
+
+    @pytest.mark.parametrize('acks_late', [False, True])
+    @pytest.mark.parametrize('dispatch', ['callbacks', 'chain'])
+    def test_refused_publish_exhaustion_is_a_task_failure(self, dispatch, acks_late):
+        self.app.conf.task_publish_retry_policy = {
+            'max_retries': 2, 'interval_start': 0, 'interval_step': 0, 'interval_max': 0,
+        }
+        self.add.acks_late = acks_late
+        task_id = uuid()
+
+        @self.app.task(shared=False)
+        def link(x, y):
+            return x + y
+
+        sig = link.s(2).set(task_id=uuid())
+        producer, acquire = self._producer_for_publish(OperationalError('refused'))
+        with acquire, patch.object(self.add, 'run', wraps=self.add.run) as run, \
+                patch('celery.app.trace.signals.task_internal_error.send') as internal_error:
+            _, info, _ = self.trace(
+                self.add, (2, 2), {}, request={'id': task_id, dispatch: [sig]},
+                task_id=task_id, eager=False,
+            )
+        assert info.state == states.FAILURE
+        assert producer.publish.call_count == 3
+        run.assert_called_once_with(2, 2)
+        internal_error.assert_not_called()
+        assert self.add.backend.get_state(task_id) == states.FAILURE
+        if dispatch == 'chain':
+            assert self.add.backend.get_state(sig.id) == states.FAILURE
+
+    @pytest.mark.parametrize('dispatch', ['callbacks', 'chain'])
+    @pytest.mark.parametrize('error', [EncodeError, OperationalError])
+    def test_result_write_error_after_callbacks_preserves_error_handling(self, dispatch, error):
+        @self.app.task(shared=False, after_return=Mock())
+        def add(x, y):
+            return x + y
+
+        @self.app.task(shared=False)
+        def link(value):
+            return value
+
+        task_id, sig = uuid(), link.s()
+        with patch.object(sig, 'apply_async') as apply_async, \
+                patch.object(add.backend, 'mark_as_done', side_effect=error('store failed')), \
+                patch.object(add, 'run', wraps=add.run) as run, \
+                patch('celery.app.trace.signals.task_internal_error.send') as internal_error:
+            _, info, _ = self.trace(
+                add, (2, 2), {}, request={'id': task_id, dispatch: [sig]},
+                task_id=task_id, eager=False,
+            )
+        apply_async.assert_called_once()
+        run.assert_called_once_with(2, 2)
+        assert info.state == states.FAILURE
+        assert add.backend.get_state(task_id) == states.FAILURE
+        if error is OperationalError:
+            internal_error.assert_called_once()
+            add.after_return.assert_not_called()
+        else:
+            internal_error.assert_not_called()
+            add.after_return.assert_called_once_with(states.FAILURE, ANY, task_id, (2, 2), {}, None)
+
     def test_trace_successful(self):
         retval, info, _ = self.trace(self.add, (2, 2), {})
         assert info is None
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/app/test_amqp_callback_publish.py t/unit/backends/test_dynamodb.py t/unit/backends/test_gcs.py t/unit/backends/test_redis.py t/unit/tasks/test_chord.py t/unit/tasks/test_trace.py
: '>>>>> End Test Output'
git checkout 57cb15ff99ab47a6e72d5a70c5522b8fabb59a57 -- t/unit/backends/test_dynamodb.py t/unit/backends/test_gcs.py t/unit/backends/test_redis.py t/unit/tasks/test_chord.py t/unit/tasks/test_trace.py
