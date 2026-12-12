#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff db0da7c5a9343f0b49c72cb90d2cf87e92f07b71
git checkout db0da7c5a9343f0b49c72cb90d2cf87e92f07b71 -- t/unit/app/test_utils.py t/unit/backends/test_database.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/unit/app/test_utils.py b/t/unit/app/test_utils.py
index d5507b440f2..933804a74b6 100644
--- a/t/unit/app/test_utils.py
+++ b/t/unit/app/test_utils.py
@@ -34,6 +34,17 @@ def test_copy_app_settings(self, copy_fun, configured, namespace, config):
             assert copied.task_always_eager is False
             assert app.conf.task_always_eager is True
 
+    @pytest.mark.parametrize('namespace, config', [
+        (None, {'task_always_eager': True}),
+        ('CELERY', {'CELERY_TASK_ALWAYS_EAGER': True}),
+        (None, {'CELERY_ALWAYS_EAGER': True}),
+    ])
+    def test_value_set_for(self, namespace, config):
+        with self.Celery(set_as_current=False) as app:
+            app.config_from_object(config, namespace=namespace)
+            assert app.conf.value_set_for('task_always_eager')
+            assert not app.conf.value_set_for('task_eager_propagates')
+
     @pytest.mark.parametrize('copy_fun', [lambda settings: settings.copy(), copy])
     @pytest.mark.parametrize('cleared', [False, True])
     def test_copy_preserves_deprecated_settings(self, copy_fun, cleared):
diff --git a/t/unit/backends/test_database.py b/t/unit/backends/test_database.py
index 33c52ed707c..639ce575f3a 100644
--- a/t/unit/backends/test_database.py
+++ b/t/unit/backends/test_database.py
@@ -398,6 +398,30 @@ def test_without_fallback_exc_reaching_max_retries(self):
             self.app.conf.result_backend_always_retry = prev
             self.app.conf.result_backend_max_retries = prev_max_retries
 
+    def test_retry_settings_defaults(self):
+        tb = DatabaseBackend(self.uri, app=self.app)
+        assert tb.always_retry is True
+        assert tb.max_retries == 3
+
+    def test_retry_settings_set_to_none_use_the_defaults(self):
+        self.app.conf.result_backend_always_retry = None
+        self.app.conf.result_backend_max_retries = None
+        tb = DatabaseBackend(self.uri, app=self.app)
+        assert tb.always_retry is True
+        assert tb.max_retries == 3
+
+    @pytest.mark.parametrize('config', [
+        {'result_backend_always_retry': False, 'result_backend_max_retries': 0},
+        # The old setting names
+        {'CELERY_RESULT_BACKEND_ALWAYS_RETRY': False, 'CELERY_RESULT_BACKEND_MAX_RETRIES': 0},
+    ])
+    def test_retry_settings_from_config_object(self, config):
+        with self.Celery(set_as_current=False) as app:
+            app.config_from_object(config)
+            tb = DatabaseBackend(self.uri, app=app)
+            assert tb.always_retry is False
+            assert tb.max_retries == 0
+
     def test_missing_dburi_raises_ImproperlyConfigured(self):
         self.app.conf.database_url = None
         with pytest.raises(ImproperlyConfigured):
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/app/test_utils.py t/unit/backends/test_database.py
: '>>>>> End Test Output'
git checkout db0da7c5a9343f0b49c72cb90d2cf87e92f07b71 -- t/unit/app/test_utils.py t/unit/backends/test_database.py
