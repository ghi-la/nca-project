#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 8a2f387233e6e82a3b59d05e929878a302d26df8
git checkout 8a2f387233e6e82a3b59d05e929878a302d26df8 -- t/unit/app/test_utils.py t/unit/backends/test_azureblockblob.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/t/unit/app/test_utils.py b/t/unit/app/test_utils.py
index 72faa58dd64..d5507b440f2 100644
--- a/t/unit/app/test_utils.py
+++ b/t/unit/app/test_utils.py
@@ -127,6 +127,76 @@ def test_censors_multiserver_backend_url(self):
         assert 'user:********@172.19.26.240:11211' in censored['result_backend']
         assert 'user:********@172.19.26.242:11211' in censored['result_backend']
 
+    def test_censors_azure_account_key_in_backend_url(self):
+        conf = {
+            'result_backend': (
+                'azureblockblob://'
+                'DefaultEndpointsProtocol=https;'
+                'AccountName=acct;'
+                'AccountKey=SECRET==;'
+                'EndpointSuffix=core.windows.net'
+            ),
+        }
+        censored = filter_hidden_settings(conf)
+        assert 'SECRET==' not in censored['result_backend']
+        assert 'AccountKey=********' in censored['result_backend']
+
+    def test_censors_azure_shared_access_signature_in_backend_url(self):
+        conf = {
+            'result_backend': (
+                'azureblockblob://'
+                'BlobEndpoint=https://name.blob.core.windows.net/;'
+                'SharedAccessSignature=sv=2022-11-02&sig=signature'
+            ),
+        }
+        censored = filter_hidden_settings(conf)
+        assert 'signature' not in censored['result_backend']
+        assert 'SharedAccessSignature=********' in censored['result_backend']
+
+    def test_censors_azure_sas_token_beginning_with_question_mark(self):
+        """Test that SAS tokens beginning with ? are fully redacted in filter_hidden_settings."""
+        conf = {
+            'result_backend': (
+                'azureblockblob://'
+                'DefaultEndpointsProtocol=https;'
+                'AccountName=acct;'
+                'SharedAccessSignature=?sv=2022-11-02&sig=SECRET'
+            ),
+        }
+        censored = filter_hidden_settings(conf)
+        assert 'SECRET' not in censored['result_backend']
+        assert 'sv=2022-11-02' not in censored['result_backend']
+        assert 'SharedAccessSignature=********' in censored['result_backend']
+
+    def test_censors_azure_sas_signature_in_blob_endpoint(self):
+        """Test that sig parameters in BlobEndpoint are redacted in filter_hidden_settings."""
+        conf = {
+            'result_backend': (
+                'azureblockblob://'
+                'BlobEndpoint=https://acct.blob.core.windows.net/?sv=2022-11-02&sig=SECRET;'
+                'AccountName=acct'
+            ),
+        }
+        censored = filter_hidden_settings(conf)
+        assert 'SECRET' not in censored['result_backend']
+        assert 'sig=********' in censored['result_backend']
+        assert 'sv=2022-11-02' in censored['result_backend']
+
+    def test_censors_azure_account_key_containing_hash(self):
+        """Test that AccountKey values containing # are fully redacted in filter_hidden_settings."""
+        conf = {
+            'result_backend': (
+                'azureblockblob://'
+                'AccountName=acct;'
+                'AccountKey=SEC#RET;'
+                'EndpointSuffix=core.windows.net'
+            ),
+        }
+        censored = filter_hidden_settings(conf)
+        assert 'SEC#RET' not in censored['result_backend']
+        assert 'RET' not in censored['result_backend']
+        assert 'AccountKey=********' in censored['result_backend']
+
 
 class test_bugreport:
 
@@ -169,6 +239,66 @@ def test_bugreport_with_redis_password_containing_both_comma_and_at(self):
         assert 'p,a@ss' not in report_user
         assert 'redis://user:********@localhost:6379/0' in report_user
 
+    def test_bugreport_with_azure_account_key(self):
+        self.app.conf.result_backend = (
+            'azureblockblob://'
+            'DefaultEndpointsProtocol=https;'
+            'AccountName=acct;'
+            'AccountKey=SECRET==;'
+            'EndpointSuffix=core.windows.net'
+        )
+        report = bugreport(self.app)
+        assert 'SECRET==' not in report
+        assert 'AccountKey=********' in report
+
+    def test_bugreport_with_azure_shared_access_signature(self):
+        self.app.conf.result_backend = (
+            'azureblockblob://'
+            'BlobEndpoint=https://name.blob.core.windows.net/;'
+            'SharedAccessSignature=sv=2022-11-02&sig=signature'
+        )
+        report = bugreport(self.app)
+        assert 'signature' not in report
+        assert 'SharedAccessSignature=********' in report
+
+    def test_bugreport_with_azure_sas_token_beginning_with_question_mark(self):
+        """Test that SAS tokens beginning with ? are fully redacted in bugreport."""
+        self.app.conf.result_backend = (
+            'azureblockblob://'
+            'DefaultEndpointsProtocol=https;'
+            'AccountName=acct;'
+            'SharedAccessSignature=?sv=2022-11-02&sig=SECRET'
+        )
+        report = bugreport(self.app)
+        assert 'SECRET' not in report
+        assert 'sv=2022-11-02' not in report
+        assert 'SharedAccessSignature=********' in report
+
+    def test_bugreport_with_azure_sas_signature_in_blob_endpoint(self):
+        """Test that sig parameters in BlobEndpoint are redacted in bugreport."""
+        self.app.conf.result_backend = (
+            'azureblockblob://'
+            'BlobEndpoint=https://acct.blob.core.windows.net/?sv=2022-11-02&sig=SECRET;'
+            'AccountName=acct'
+        )
+        report = bugreport(self.app)
+        assert 'SECRET' not in report
+        assert 'sig=********' in report
+        assert 'sv=2022-11-02' in report
+
+    def test_bugreport_with_azure_account_key_containing_hash(self):
+        """Test that AccountKey values containing # are fully redacted in bugreport."""
+        self.app.conf.result_backend = (
+            'azureblockblob://'
+            'AccountName=acct;'
+            'AccountKey=SEC#RET;'
+            'EndpointSuffix=core.windows.net'
+        )
+        report = bugreport(self.app)
+        assert 'SEC#RET' not in report
+        assert 'RET' not in report
+        assert 'AccountKey=********' in report
+
 
 class test_sanitize_url:
 
@@ -296,3 +426,119 @@ def test_sentinel_mixed_auth_with_empty_chunk(self):
         url = 'sentinel://u1:p1@h1:26379;;h2:26379;u3:p3@h3:26379/0'
         expected = 'sentinel://u1:********@h1:26379;h2:26379;u3:********@h3:26379/0'
         assert sanitize_url(url) == expected
+
+    def test_azure_connection_string_account_key_redaction(self):
+        url = (
+            'azureblockblob://'
+            'DefaultEndpointsProtocol=https;'
+            'AccountName=acct;'
+            'AccountKey=SECRET==;'
+            'EndpointSuffix=core.windows.net'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET==' not in sanitized
+        assert 'AccountName=acct' in sanitized
+        assert 'EndpointSuffix=core.windows.net' in sanitized
+        assert 'AccountKey=********' in sanitized
+
+    def test_azure_connection_string_shared_access_signature_redaction(self):
+        url = (
+            'azureblockblob://'
+            'BlobEndpoint=https://name.blob.core.windows.net/;'
+            'SharedAccessSignature=sv=2022-11-02&sig=signature'
+        )
+        sanitized = sanitize_url(url)
+        assert 'signature' not in sanitized
+        assert 'SharedAccessSignature=********' in sanitized
+        assert 'BlobEndpoint=https://name.blob.core.windows.net/' in sanitized
+
+    def test_azure_connection_string_case_insensitive_key(self):
+        url = (
+            'azureblockblob://'
+            'AccountName=name;'
+            'accountkey=SECRET'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET' not in sanitized
+        assert 'accountkey=********' in sanitized
+
+    def test_azure_connection_string_uppercase_key(self):
+        url = (
+            'azureblockblob://'
+            'AccountName=name;'
+            'ACCOUNTKEY=SECRET'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET' not in sanitized
+        assert 'ACCOUNTKEY=********' in sanitized
+
+    def test_azure_sas_token_beginning_with_question_mark(self):
+        """Test that SAS tokens beginning with ? are fully redacted."""
+        url = (
+            'azureblockblob://'
+            'DefaultEndpointsProtocol=https;'
+            'AccountName=acct;'
+            'SharedAccessSignature=?sv=2022-11-02&sig=SECRET'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET' not in sanitized
+        assert 'sv=2022-11-02' not in sanitized
+        assert 'sig=SECRET' not in sanitized
+        assert 'SharedAccessSignature=********' in sanitized
+        assert 'AccountName=acct' in sanitized
+
+    def test_azure_sas_signature_in_blob_endpoint(self):
+        """Test that sig parameters in BlobEndpoint URLs are redacted."""
+        url = (
+            'azureblockblob://'
+            'BlobEndpoint=https://acct.blob.core.windows.net/?sv=2022-11-02&sig=SECRET;'
+            'AccountName=acct'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET' not in sanitized
+        assert 'sig=********' in sanitized
+        assert 'sv=2022-11-02' in sanitized
+        assert 'BlobEndpoint=https://acct.blob.core.windows.net/' in sanitized
+        assert 'AccountName=acct' in sanitized
+
+    def test_azure_account_key_containing_hash(self):
+        """Test that AccountKey values containing # are fully redacted."""
+        url = (
+            'azureblockblob://'
+            'AccountName=acct;'
+            'AccountKey=SEC#RET;'
+            'EndpointSuffix=core.windows.net'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SEC#RET' not in sanitized
+        assert 'RET' not in sanitized
+        assert 'AccountKey=********' in sanitized
+        assert 'AccountName=acct' in sanitized
+        assert 'EndpointSuffix=core.windows.net' in sanitized
+
+    def test_azure_case_insensitive_signature_parameter(self):
+        """Test that sig parameter is redacted case-insensitively."""
+        url = (
+            'azureblockblob://'
+            'BlobEndpoint=https://acct.blob.core.windows.net/?SIG=SECRET;'
+            'AccountName=acct'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET' not in sanitized
+        assert 'SIG=********' in sanitized
+        assert 'BlobEndpoint=https://acct.blob.core.windows.net/' in sanitized
+
+    def test_azure_multiple_query_parameters_in_endpoint(self):
+        """Test that unrelated query parameters are preserved while sig is redacted."""
+        url = (
+            'azureblockblob://'
+            'BlobEndpoint=https://acct.blob.core.windows.net/?sv=version&sig=SECRET&comp=list;'
+            'AccountName=acct'
+        )
+        sanitized = sanitize_url(url)
+        assert 'SECRET' not in sanitized
+        assert 'sig=********' in sanitized
+        assert 'sv=version' in sanitized
+        assert 'comp=list' in sanitized
+        assert 'BlobEndpoint=https://acct.blob.core.windows.net/' in sanitized
+        assert 'AccountName=acct' in sanitized
diff --git a/t/unit/backends/test_azureblockblob.py b/t/unit/backends/test_azureblockblob.py
index a5b1ecbae80..8eba4ee678b 100644
--- a/t/unit/backends/test_azureblockblob.py
+++ b/t/unit/backends/test_azureblockblob.py
@@ -305,3 +305,83 @@ def test_as_uri_exclude_password_case_insensitive_key(self):
             "AccountName=name;"
             "accountkey=**"
         )
+
+    def test_as_uri_exclude_sas_token_beginning_with_question_mark(self):
+        """Test that SAS tokens beginning with ? are fully redacted."""
+        backend = AzureBlockBlobBackend(
+            app=self.app,
+            url=(
+                "azureblockblob://"
+                "DefaultEndpointsProtocol=https;"
+                "AccountName=acct;"
+                "SharedAccessSignature=?sv=2022-11-02&sig=SECRET"
+            )
+        )
+        result = backend.as_uri(include_password=False)
+        assert "SECRET" not in result
+        assert "sv=2022-11-02" not in result
+        assert "SharedAccessSignature=**" in result
+        assert "AccountName=acct" in result
+
+    def test_as_uri_exclude_sas_signature_in_blob_endpoint(self):
+        """Test that sig parameters in BlobEndpoint URLs are redacted."""
+        backend = AzureBlockBlobBackend(
+            app=self.app,
+            url=(
+                "azureblockblob://"
+                "BlobEndpoint=https://acct.blob.core.windows.net/?sv=2022-11-02&sig=SECRET;"
+                "AccountName=acct"
+            )
+        )
+        result = backend.as_uri(include_password=False)
+        assert "SECRET" not in result
+        assert "sig=**" in result
+        assert "sv=2022-11-02" in result
+        assert "BlobEndpoint=https://acct.blob.core.windows.net/" in result
+
+    def test_as_uri_exclude_account_key_containing_hash(self):
+        """Test that AccountKey values containing # are fully redacted."""
+        backend = AzureBlockBlobBackend(
+            app=self.app,
+            url=(
+                "azureblockblob://"
+                "AccountName=acct;"
+                "AccountKey=SEC#RET;"
+                "EndpointSuffix=core.windows.net"
+            )
+        )
+        result = backend.as_uri(include_password=False)
+        assert "SEC#RET" not in result
+        assert "RET" not in result
+        assert "AccountKey=**" in result
+        assert "AccountName=acct" in result
+
+    def test_as_uri_case_insensitive_signature_parameter(self):
+        """Test that sig parameter is redacted case-insensitively."""
+        backend = AzureBlockBlobBackend(
+            app=self.app,
+            url=(
+                "azureblockblob://"
+                "BlobEndpoint=https://acct.blob.core.windows.net/?SIG=SECRET;"
+                "AccountName=acct"
+            )
+        )
+        result = backend.as_uri(include_password=False)
+        assert "SECRET" not in result
+        assert "SIG=**" in result
+
+    def test_as_uri_multiple_query_parameters_in_endpoint(self):
+        """Test that unrelated query parameters are preserved while sig is redacted."""
+        backend = AzureBlockBlobBackend(
+            app=self.app,
+            url=(
+                "azureblockblob://"
+                "BlobEndpoint=https://acct.blob.core.windows.net/?sv=version&sig=SECRET&comp=list;"
+                "AccountName=acct"
+            )
+        )
+        result = backend.as_uri(include_password=False)
+        assert "SECRET" not in result
+        assert "sig=**" in result
+        assert "sv=version" in result
+        assert "comp=list" in result
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors t/unit/app/test_utils.py t/unit/backends/test_azureblockblob.py
: '>>>>> End Test Output'
git checkout 8a2f387233e6e82a3b59d05e929878a302d26df8 -- t/unit/app/test_utils.py t/unit/backends/test_azureblockblob.py
