# celery__celery-10822

- repo: `celery/celery`, created: 2026-10-08, base_commit: `8a2f387233e6`
- PR: https://github.com/celery/celery/pull/10822
- issue: https://github.com/celery/celery/issues/10821
- FAIL_TO_PASS: 22 tests, PASS_TO_PASS: 80 tests, collection_error: **no**

## 1. Issue (what the agent sees)

Azure Block Blob credentials are exposed by celery report and configuration sanitization
<!--
Please fill this template entirely and do not erase parts of it.
We reserve the right to close without a response
bug reports which are incomplete.
-->

# Checklist

<!--
To check an item on the list replace [ ] with [x].
-->

* [x] I have verified that the issue exists against the `main` branch of Celery.
* [ ] This has already been asked to the [[discussions forum](https://github.com/celery/celery/discussions)](https://github.com/celery/celery/discussions) first.
* [x] I have read the relevant section in the
  [[contribution guide](https://docs.celeryq.dev/en/main/contributing.html#other-bugs)](https://docs.celeryq.dev/en/main/contributing.html#other-bugs)
  on reporting bugs.
* [x] I have checked the [[issues list](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22)](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22)
  for similar or identical bug reports.
* [x] I have checked the [[pull requests list](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22)](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22)
  for existing proposed fixes.
* [x] I have checked the [[commit log](https://github.com/celery/celery/commits/main)](https://github.com/celery/celery/commits/main)
  to find out if the bug was already fixed in the main branch.
* [x] I have included all related issues and possible duplicate issues
  in this issue (If there are none, check this box anyway).
* [ ] I have tried to reproduce the issue with [[pytest-celery](https://docs.celeryq.dev/projects/pytest-celery/en/latest/userguide/celery-bug-report.html)](https://docs.celeryq.dev/projects/pytest-celery/en/latest/userguide/celery-bug-report.html) and added the reproduction script below.

## Mandatory Debugging Information

* [x] I have included the output of `celery -A proj report` in the issue.
  (if you are not able to do this, then at least specify the Celery
  version affected).
* [x] I have verified that the issue exists against the `main` branch of Celery.
* [ ] I have included the contents of `pip freeze` in the issue.
* [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information

<!--
Try some of the below if you think they are relevant.
It will help us figure out the scope of the bug and how many users it affects.
-->

* [ ] I have tried reproducing the issue on more than one Python version
  and/or implementation.
* [ ] I have tried reproducing the issue on more than one message broker and/or
  result backend.
* [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
* [x] I have tried reproducing the issue on more than one operating system.
* [ ] I have tried reproducing the issue on more than one workers pool.
* [ ] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
* [ ] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates

<!--
Please make sure to search and mention any related issues
or possible duplicates to this issue as requested by the checklist above.

This may or may not include issues in other repositories that the Celery project
maintains or other repositories that are dependencies of Celery.

If you don't know how to mention issues, please refer to Github's documentation
on the subject: https://help.github.com/en/articles/autolinked-references-and-urls#issues-and-pull-requests
-->

#### Related Issues

* #10620 — related Azure Block Blob credential redaction fix in `AzureBlockBlobBackend.as_uri()`.

#### Possible Duplicates

* None found.

## Environment & Settings

<!-- Include the contents of celery --version below -->

**Celery version**: `main` (current upstream source)

<!-- Include the output of celery -A proj report below -->

<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```
software -> celery:main kombu:... py:3.13.15
            billiard:... py-amqp:... 
platform -> system:... arch:...
            kernel version:...
            python:3.13.15
            implementation:CPython
loader   -> celery.loaders.app.AppLoader
settings -> broker_url:...
            result_backend:azureblockblob://DefaultEndpointsProtocol=https;AccountName=acct;AccountKey=SECRET==;EndpointSuffix=core.windows.net
            ...
```

</p>
</details>

# Steps to Reproduce

## Required Dependencies

<!-- Please fill the required dependencies to reproduce this issue -->

* **Minimal Python Version**: Python 3.13
* **Minimal Celery Version**: Current `main`
* **Minimal Kombu Version**: Current version from `main` environment
* **Minimal Broker Version**: Not relevant; reproduction uses the in-memory broker
* **Minimal Result Backend Version**: Azure Blob Storage backend
* **Minimal OS and/or Kernel Version**: Reproduced on Windows
* **Minimal Broker Client Version**: Not relevant
* **Minimal Result Backend Client Version**: Azure Storage Blob client

### Python Packages

<!-- Please fill the contents of pip freeze below -->

<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
Please replace this with the output of `pip freeze` from the reproduction environment.
```

</p>
</details>

### Other Dependencies

<!--
Please provide system dependencies, configuration files
and other dependency information if applicable
-->

<details>
<p>

Azure Blob Storage backend configuration is required. A live Azure account is not required to reproduce the redaction issue because the problem occurs while sanitizing the connection-string value.

</p>
</details>

## Minimally Reproducible Test Case

<!--
Please provide a reproducible test case.
Refer to the Reporting Bugs section in our contribution guide.

We prefer submitting test cases in the form of a PR to our integration test suite.
If you can provide one, please mention the PR number below.
If not, please attach the most minimal code example required to reproduce the issue below.
If the test case is too large, please include a link to a gist or a repository below.

Alternatively, the pytest-celery plugin can be used to create standalone reproduction scripts
that can be added to this report. See the pytest-celery documentation for more information at
pytest-celery.readthedocs.io
-->

<details>
<p>

```python
from celery import Celery
from celery.app.utils import sanitize_url

backend = (
    "azureblockblob://"
    "DefaultEndpointsProtocol=https;"
    "AccountName=acct;"
    "AccountKey=SECRET==;"
    "EndpointSuffix=core.windows.net"
)

print(sanitize_url(backend))
```

The current implementation returns the connection string with `AccountKey=SECRET==` unchanged.

The same value can reach Celery's diagnostic/configuration output through the bug-report path:

```text
celery -A proj report
```

When an Azure Block Blob result backend is configured, the generated report can contain the storage account key in plaintext.

A representative connection string is:

```text
azureblockblob://DefaultEndpointsProtocol=https;AccountName=acct;AccountKey=SECRET==;EndpointSuffix=core.windows.net
```

No real credential should be used when reproducing or reporting this issue.

</p>
</details>

# Expected Behavior

<!-- Describe in detail what you expect to happen -->

Sensitive credentials contained in Azure Block Blob connection strings should be redacted anywhere Celery sanitizes configuration values or generates diagnostic output.

In particular, `celery report` should not expose values such as:

```text
AccountKey=SECRET==
```

or:

```text
SharedAccessSignature=...
```

The redaction behavior should be consistent with the existing redaction performed by `AzureBlockBlobBackend.as_uri()`.

# Actual Behavior

<!--
Describe in detail what actually happened.
Please include a backtrace and surround it with triple backticks (```).
In addition, include the Celery daemon logs, the broker logs,
the result backend logs and system logs below if they will help us debug
the issue.
-->

`sanitize_url()` does not redact credentials contained in Azure Blob Storage connection strings.

The current sanitization logic handles credentials represented in the URL authority portion, such as:

```text
redis://:password@host
```

However, Azure Block Blob credentials are embedded directly in the connection string:

```text
azureblockblob://DefaultEndpointsProtocol=https;AccountName=acct;AccountKey=SECRET==;EndpointSuffix=core.windows.net
```

Because there is no `user:password@host` component, the Azure connection string passes through `sanitize_url()` without the `AccountKey` being redacted.

This affects the configuration/diagnostic path used by `bugreport()` and therefore `celery report`.

For example, the resulting report can contain:

```text
result_backend: azureblockblob://DefaultEndpointsProtocol=https;AccountName=acct;AccountKey=SECRET==;EndpointSuffix=core.windows.net
```

The credential can therefore be exposed if a user copies the output of `celery report` into a public bug report.

There is a related existing fix in #10620 where `AzureBlockBlobBackend.as_uri()` redacts Azure credentials. However, the configuration-level sanitization path does not use the same redaction logic, so the credentials can still be exposed through `celery report` and other paths based on `sanitize_url()`.

The issue also applies to Azure connection strings containing `SharedAccessSignature`.

A possible fix would be to share the Azure connection-string redaction logic between `sanitize_url()` and `AzureBlockBlobBackend.as_uri()` so that both paths consistently protect the same sensitive fields.

## 2. Gold patch

```diff
diff --git a/celery/app/utils.py b/celery/app/utils.py
index ddbebd1472a..6039873ff74 100644
--- a/celery/app/utils.py
+++ b/celery/app/utils.py
@@ -335,6 +335,40 @@ def _unpickle_app_v2(cls, kwargs):
     return cls(**kwargs)
 
 
+def _redact_azure_connection_string(connection_string, mask='**'):
+    """Redact sensitive credentials in Azure Storage connection strings.
+
+    Azure connection strings use semicolon-separated key=value pairs.
+    This function redacts known secret keys while preserving other fields.
+
+    Args:
+        connection_string: The Azure connection string to redact.
+        mask: The mask string to replace secrets with (default: '**').
+
+    Returns:
+        The redacted connection string with AccountKey and SharedAccessSignature
+        values replaced by the mask.
+    """
+    # Azure matches connection string keys case-insensitively
+    secret_keys = {'accountkey', 'sharedaccesssignature'}
+    redacted_parts = []
+    for part in connection_string.split(';'):
+        key, sep, value = part.partition('=')
+        if sep and key.strip().lower() in secret_keys:
+            # Redact the entire value of secret keys
+            part = f'{key}={mask}'
+        else:
+            # Redact sig parameters in endpoint URLs (case-insensitive)
+            # Pattern: (?|&)sig=VALUE, preserving the parameter name and separator
+            if value:
+                # Use case-insensitive regex to find and redact sig parameters
+                value = re.sub(r'([?&]sig=)[^&;#]*', r'\1' + mask, value, flags=re.IGNORECASE)
+                part = f'{key}={value}'
+        redacted_parts.append(part)
+
+    return ';'.join(redacted_parts)
+
+
 def sanitize_url(url, mask='*' * 8):
     """Sanitize URL, masking passwords.
 
@@ -345,6 +379,7 @@ def sanitize_url(url, mask='*' * 8):
     - Redis Sentinel multi-node URLs (e.g. ``sentinel://:secret@h1:26379;sentinel://:secret@h2:26379/0``
       or ``sentinel://:secret@h1:26379;h2:26379/0``)
     - URLs with query strings containing semicolons (e.g. ``redis://user:secret@localhost:6379?a=1;b=2``)
+    - Azure Storage connection strings (e.g. ``azureblockblob://AccountKey=SECRET;...``)
 
     Fails closed on malformed URLs to prevent credential leakage.
     """
@@ -368,6 +403,15 @@ def _mask_uinfo(uinfo):
 
         scheme, _, rest = url.partition('://')
 
+        # Azure connection strings use semicolon-separated key=value pairs
+        # Handle them specially before generic URL parsing
+        if scheme == 'azureblockblob':
+            # For Azure, treat the entire remainder as the connection string
+            # Azure connection strings can contain ? and # within SAS tokens or endpoint URLs
+            # so we must not split at these characters
+            redacted_connection_string = _redact_azure_connection_string(rest, mask=mask)
+            return f'{scheme}://{redacted_connection_string}'
+
         # Separate authority from path/query/fragment
         idx = len(rest)
         for sep in ('/', '?', '#'):
diff --git a/celery/backends/azureblockblob.py b/celery/backends/azureblockblob.py
index 3ab0a9fc8e6..9560a5d564c 100644
--- a/celery/backends/azureblockblob.py
+++ b/celery/backends/azureblockblob.py
@@ -3,6 +3,7 @@
 from kombu.utils import cached_property
 from kombu.utils.encoding import bytes_to_str
 
+from celery.app.utils import _redact_azure_connection_string
 from celery.exceptions import ImproperlyConfigured
 from celery.utils.log import get_logger
 
@@ -188,17 +189,12 @@ def as_uri(self, include_password=False):
                 f'{self._connection_string}'
             )
 
-        # Azure matches connection string keys case-insensitively, and a
-        # SharedAccessSignature is as much a secret as an AccountKey.
-        secret_keys = {'accountkey', 'sharedaccesssignature'}
-        redacted_connection_string_parts = []
-        for part in self._connection_string.split(';'):
-            key, sep, _ = part.partition('=')
-            if sep and key.strip().lower() in secret_keys:
-                part = f'{key}=**'
-            redacted_connection_string_parts.append(part)
+        # Use shared helper to redact Azure connection string secrets
+        redacted_connection_string = _redact_azure_connection_string(
+            self._connection_string, mask='**'
+        )
 
         return (
             f'{AZURE_BLOCK_BLOB_CONNECTION_PREFIX}'
-            f'{";".join(redacted_connection_string_parts)}'
+            f'{redacted_connection_string}'
         )
```

## 3. Test patch

```diff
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
```

## 4. FAIL_TO_PASS tests

- `t/unit/app/test_utils.py::test_bugreport::test_bugreport_with_azure_account_key`
- `t/unit/app/test_utils.py::test_bugreport::test_bugreport_with_azure_account_key_containing_hash`
- `t/unit/app/test_utils.py::test_bugreport::test_bugreport_with_azure_sas_signature_in_blob_endpoint`
- `t/unit/app/test_utils.py::test_bugreport::test_bugreport_with_azure_sas_token_beginning_with_question_mark`
- `t/unit/app/test_utils.py::test_bugreport::test_bugreport_with_azure_shared_access_signature`
- `t/unit/app/test_utils.py::test_filter_hidden_settings::test_censors_azure_account_key_containing_hash`
- `t/unit/app/test_utils.py::test_filter_hidden_settings::test_censors_azure_account_key_in_backend_url`
- `t/unit/app/test_utils.py::test_filter_hidden_settings::test_censors_azure_sas_signature_in_blob_endpoint`
- `t/unit/app/test_utils.py::test_filter_hidden_settings::test_censors_azure_sas_token_beginning_with_question_mark`
- `t/unit/app/test_utils.py::test_filter_hidden_settings::test_censors_azure_shared_access_signature_in_backend_url`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_account_key_containing_hash`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_case_insensitive_signature_parameter`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_connection_string_account_key_redaction`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_connection_string_case_insensitive_key`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_connection_string_shared_access_signature_redaction`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_connection_string_uppercase_key`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_multiple_query_parameters_in_endpoint`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_sas_signature_in_blob_endpoint`
- `t/unit/app/test_utils.py::test_sanitize_url::test_azure_sas_token_beginning_with_question_mark`
- `t/unit/backends/test_azureblockblob.py::test_as_uri::test_as_uri_case_insensitive_signature_parameter`
- `t/unit/backends/test_azureblockblob.py::test_as_uri::test_as_uri_exclude_sas_signature_in_blob_endpoint`
- `t/unit/backends/test_azureblockblob.py::test_as_uri::test_as_uri_multiple_query_parameters_in_endpoint`
