#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 30535856f08bf7d3a0b67404bf97c6fbfbb052da
git checkout 30535856f08bf7d3a0b67404bf97c6fbfbb052da -- t/unit/concurrency/test_prefork.py t/unit/concurrency/test_solo.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/unit/concurrency/test_prefork.py b/t/unit/concurrency/test_prefork.py
index d8924ec8396..dc758f094c9 100644
--- a/t/unit/concurrency/test_prefork.py
+++ b/t/unit/concurrency/test_prefork.py
@@ -162,6 +162,7 @@ def test_process_initializer(self, _get_start_method, _signals, set_mp_process_t
             _signals.reset.assert_any_call(*WORKER_SIGRESET)
             assert app.loader.init_worker.call_count
             on_worker_process_init.assert_called()
+            assert on_worker_process_init.call_args.kwargs['sender'] == 'awesome.worker.com'
             assert _tls.current_app is app
             set_mp_process_title.assert_called_with(
                 'celeryd', hostname='awesome.worker.com',
@@ -230,9 +231,29 @@ def test_pdeath_sig(self, _get_start_method, _set_pdeathsig, set_mp_process_titl
             process_initializer(app, 'awesome.worker.com')
         _set_pdeathsig.assert_called_once_with('SIGKILL')
 
+    @patch('celery.platforms.set_pdeathsig')
+    @patch('celery.concurrency.prefork.get_start_method', return_value='fork')
+    def test_worker_process_init_sender_is_hostname(self, _get_start_method, _set_pdeathsig,
+                                                    set_mp_process_title, restore_logging):
+        from celery import signals
+        from celery.concurrency.prefork import process_initializer
+        on_db_worker = Mock()
+        signals.worker_process_init.connect(on_db_worker, sender='db@example.com')
+        try:
+            with self.Celery(loader=self.Loader) as app:
+                app.conf = AttributeDict(DEFAULTS)
+                process_initializer(app, 'web@example.com')
+                on_db_worker.assert_not_called()
+                process_initializer(app, 'db@example.com')
+                on_db_worker.assert_called_once()
+                assert mp._process_hostname == 'db@example.com'
+        finally:
+            signals.worker_process_init.disconnect(on_db_worker, sender='db@example.com')
+
 
 class test_process_destructor:
 
+    @patch('celery.concurrency.prefork._process_hostname', None)
     @patch('celery.concurrency.prefork.signals')
     def test_process_destructor(self, signals):
         mp.process_destructor(13, -3)
@@ -240,6 +261,14 @@ def test_process_destructor(self, signals):
             sender=None, pid=13, exitcode=-3,
         )
 
+    @patch('celery.concurrency.prefork._process_hostname', 'db@example.com')
+    @patch('celery.concurrency.prefork.signals')
+    def test_process_destructor_sender_is_hostname(self, signals):
+        mp.process_destructor(13, 0)
+        signals.worker_process_shutdown.send.assert_called_with(
+            sender='db@example.com', pid=13, exitcode=0,
+        )
+
 
 class MockPool:
     started = False
diff --git a/t/unit/concurrency/test_solo.py b/t/unit/concurrency/test_solo.py
index c26f839a5e5..6fe593e84c0 100644
--- a/t/unit/concurrency/test_solo.py
+++ b/t/unit/concurrency/test_solo.py
@@ -29,3 +29,21 @@ def test_on_worker_process_init_called(self):
         signals.worker_process_init.connect(on_worker_process_init)
         solo.TaskPool()
         assert on_worker_process_init.call_count == 1
+
+    def test_on_worker_process_init_sender_is_hostname(self):
+        on_worker_process_init = Mock()
+        signals.worker_process_init.connect(on_worker_process_init)
+        try:
+            solo.TaskPool(initargs=(Mock(), 'solo@example.com'))
+            assert on_worker_process_init.call_args.kwargs['sender'] == 'solo@example.com'
+        finally:
+            signals.worker_process_init.disconnect(on_worker_process_init)
+
+    def test_on_worker_process_init_sender_without_initargs(self):
+        on_worker_process_init = Mock()
+        signals.worker_process_init.connect(on_worker_process_init)
+        try:
+            solo.TaskPool()
+            assert on_worker_process_init.call_args.kwargs['sender'] is None
+        finally:
+            signals.worker_process_init.disconnect(on_worker_process_init)
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/concurrency/test_prefork.py t/unit/concurrency/test_solo.py
: '>>>>> End Test Output'
git checkout 30535856f08bf7d3a0b67404bf97c6fbfbb052da -- t/unit/concurrency/test_prefork.py t/unit/concurrency/test_solo.py
