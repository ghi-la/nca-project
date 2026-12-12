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
