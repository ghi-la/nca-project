Deferred consumer operations execute in reverse order in hub-less workers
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
  in this issue.
- [ ] I have tried to reproduce the issue with [pytest-celery](https://docs.celeryq.dev/projects/pytest-celery/en/latest/userguide/celery-bug-report.html) and added the reproduction script below.

## Mandatory Debugging Information

- [x] I have included the output of `celery -A proj report` in the issue,
  or specified the affected Celery version.
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of `pip freeze` in the issue.
- [x] I have included all versions of the external dependencies required
  to reproduce this bug.

## Optional Debugging Information

- [ ] I have tried reproducing the issue on more than one Python version
  and/or implementation.
- [ ] I have tried reproducing the issue on more than one message broker and/or
  result backend.
- [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
- [ ] I have tried reproducing the issue on more than one operating system.
- [ ] I have tried reproducing the issue on more than one worker pool.
- [x] I have reproduced the issue without autoscaling, retries,
  ETA/countdown, or rate limits.
- [ ] I have tried reproducing the issue after downgrading
  and/or upgrading Celery and its dependencies.

## Related Issues and Possible Duplicates

#### Related Issues

- #2755 introduced the deferred-operation mechanism to prevent concurrent
  socket access in eventlet/gevent workers.
- #5663 and #9348 concern when pending operations are drained during shutdown,
  rather than their ordering.
- #10263 preserves deferred execution for `gPidbox` remote-control commands
  while changing acknowledgement handling.
- #1741 concerns add/cancel commands received during worker initialization and
  is a separate race.
- [Discussion #9095](https://github.com/celery/celery/discussions/9095#discussioncomment-18462595)
  discusses exception handling in the same method, but not reversed ordering.

#### Possible Duplicates

- None found.

## Environment & Settings

**Celery version**: `5.6.3`

Verified against `main` commit
[`a84fd3ed2fc2f4594d6f5206dcbd88068f973517`](https://github.com/celery/celery/commit/a84fd3ed2fc2f4594d6f5206dcbd88068f973517).

<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```text
software -> celery:5.7.0a1 (recovery) kombu:5.7.0a1 py:3.12.3
            billiard:4.3.0 py-amqp:5.4.0
platform -> system:Linux arch:64bit, ELF
            kernel version:6.6.87.2-microsoft-standard-WSL2 imp:CPython
loader   -> celery.loaders.default.Loader
settings -> transport:amqp results:disabled

deprecated_settings: None
```

</p>
</details>

# Steps to Reproduce

## Required Dependencies

- **Minimal Python Version**: Unknown; reproduced with Python 3.12.3
- **Minimal Celery Version**: Unknown; confirmed on `main` at `a84fd3ed`
- **Minimal Kombu Version**: N/A; no broker connection is required for the unit reproducer
- **Minimal Broker Version**: N/A
- **Minimal Result Backend Version**: N/A
- **Minimal OS and/or Kernel Version**: Unknown; reproduced on Linux 6.6.87.2 under WSL2
- **Minimal Broker Client Version**: N/A
- **Minimal Result Backend Client Version**: N/A

### Python Packages

The checkout was placed first on `PYTHONPATH`, so the `celery==5.6.3` entry
below is the unused site-packages installation. The executed Celery source was
`main` version `5.7.0a1` at commit `a84fd3ed`.

<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```text
alabaster==1.0.0
amqp==5.4.0
annotated-types==0.8.0
ast_serialize==0.11.2
attrs==26.1.0
azure-core==1.41.0
azure-identity==1.25.3
azure-storage-blob==12.30.1
babel==2.18.0
bandit==1.9.4
billiard==4.3.0
boto3==1.43.104
botocore==1.43.104
bump2version==1.0.1
bumpversion==0.6.0
cachetools==7.2.0
celery==5.6.3
certifi==2026.7.22
cffi==2.1.1
cfgv==3.5.0
charset-normalizer==3.5.1
click==8.5.0
click-didyoumean==0.3.1
click-plugins==1.1.1.2
click-repl==0.4.0
colorama==0.4.6
coverage==7.16.2
cryptography==50.0.1
debugpy==1.8.22
distlib==0.4.3
dnspython==2.8.0
docker==7.2.0
docutils==0.22.4
filelock==4.0.6
flake8==7.3.0
flake8-docstrings==1.7.0
gevent==26.8.0
google-api-core==2.39.0
google-auth==2.59.0
google-cloud-core==2.7.0
google-cloud-firestore==2.30.0
google-cloud-storage==3.15.0
google-crc32c==1.9.0
google-resumable-media==2.10.2
googleapis-common-protos==1.75.4
greenlet==3.5.6
grpcio==1.84.0
grpcio-status==1.84.0
identify==2.6.20
idna==3.20
imagesize==2.0.1
iniconfig==2.3.0
isodate==0.7.2
Jinja2==3.1.6
jmespath==1.1.0
kombu==5.7.0a1
librt==0.16.0
markdown-it-py==4.2.0
MarkupSafe==3.0.3
mccabe==0.7.0
mdurl==0.1.2
mock==5.2.0
moto==5.2.3
msal==1.39.0
msal-extensions==1.3.1
msgpack==1.2.2
mypy==2.3.1
mypy_extensions==1.1.0
nodeenv==1.11.0
opentelemetry-api==1.45.0
packaging==26.3
pathspec==1.1.1
platformdirs==4.12.1
pluggy==1.6.0
pre_commit==4.6.2
prompt_toolkit==3.0.53
proto-plus==1.28.4
protobuf==7.36.2
psutil==7.2.2
pyasn1==0.6.4
pyasn1_modules==0.4.2
pycodestyle==2.14.0
pycparser==3.0
pycurl==7.48.0
pydantic==2.13.5
pydantic_core==2.46.5
pydocstyle==6.3.0
pyflakes==3.4.0
Pygments==2.21.0
PyJWT==2.15.1
pymongo==4.18.0
pyperclip==1.11.0
pyproject-api==1.11.2
pytest==9.1.1
pytest-celery==1.3.0
pytest-click==1.1.0
pytest-cov==7.1.0
pytest-order==1.5.0
pytest-rerunfailures==16.6.1
pytest-subtests==0.15.0
pytest-timeout==2.4.0
pytest_docker_tools==3.1.10
python-dateutil==2.9.0.post0
python-discovery==1.6.1
python-memcached==1.62
PyYAML==6.0.3
redis==8.1.0
requests==2.34.2
responses==0.26.3
rich==15.0.0
roman-numerals==4.1.0
s3transfer==0.19.2
setuptools==84.0.0
six==1.17.0
snowballstemmer==3.1.1
Sphinx==9.1.0
sphinx-celery==2.1.3
sphinx-click==6.2.0
sphinx-testing==1.0.1
sphinx2rst==1.1.0
sphinxcontrib-applehelp==2.0.0
sphinxcontrib-devhelp==2.0.0
sphinxcontrib-htmlhelp==2.1.0
sphinxcontrib-jsmath==1.0.1
sphinxcontrib-qthelp==2.0.0
sphinxcontrib-serializinghtml==2.0.0
SQLAlchemy==2.0.54
stevedore==5.9.1
tenacity==9.1.4
tomli_w==1.2.0
tox==4.64.3
typing-inspection==0.4.4
typing_extensions==4.16.0
tzdata==2026.4
tzlocal==5.4.4
urllib3==1.26.20
vine==5.1.0
virtualenv==21.13.0
wcwidth==0.9.1
Werkzeug==3.1.9
wheel==0.48.0
xmltodict==1.0.4
zope.event==6.2
zope.interface==8.6
```

</p>
</details>

### Other Dependencies

<details>
<p>

No running broker, result backend, or worker is required for the deterministic
unit reproduction. The production-reachable path is most relevant to
eventlet/gevent workers, where `gPidbox` receives remote-control commands in a
separate greenlet while the hub-less synchronous loop drains deferred
operations.

</p>
</details>

## Minimally Reproducible Test Case

Run this test against the `main` checkout:

```console
PYTHONPATH=. pytest -q test_pending_operation_order.py
```

<details>
<p>

```python
from collections import deque
from types import SimpleNamespace

from celery.worker.consumer.consumer import Consumer
from celery.worker.control import add_consumer, cancel_consumer


def test_pending_consumer_operations_preserve_command_order():
    consumer = SimpleNamespace(
        hub=None,
        _pending_operations=deque(),
    )
    consumer.call_soon = Consumer.call_soon.__get__(consumer)
    consumer.perform_pending_operations = (
        Consumer.perform_pending_operations.__get__(consumer)
    )

    queue_state = {
        "enabled": False,
        "operations": [],
    }

    def add_task_queue(*args, **kwargs):
        queue_state["operations"].append("add")
        queue_state["enabled"] = True

    def cancel_task_queue(*args, **kwargs):
        queue_state["operations"].append("cancel")
        queue_state["enabled"] = False

    consumer.add_task_queue = add_task_queue
    consumer.cancel_task_queue = cancel_task_queue
    state = SimpleNamespace(consumer=consumer)

    add_consumer(state, "example")
    cancel_consumer(state, "example")

    assert len(consumer._pending_operations) == 2

    consumer.perform_pending_operations()

    assert queue_state["operations"] == ["add", "cancel"]
    assert queue_state["enabled"] is False
```

</p>
</details>

# Expected Behavior

Deferred operations should execute in the same order in which `call_soon()`
scheduled them.

If `add_consumer("example")` is followed by
`cancel_consumer("example")` before the synchronous loop's next drain, the
worker should execute `add` and then `cancel`. The queue should therefore end
disabled, matching the final remote-control command.

# Actual Behavior

In hub-less mode, `Consumer.call_soon()` appends callbacks to
`_pending_operations`, but `Consumer.perform_pending_operations()` removes
callbacks with zero-argument `pop()`:

```python
self._pending_operations.append(p)
...
self._pending_operations.pop()()
```

This makes the buffer LIFO. The reproduction fails with:

```text
E       AssertionError: assert ['cancel', 'add'] == ['add', 'cancel']
```

The final queue state is enabled:

```text
operations = ['cancel', 'add']
enabled = True
```

This is reachable in eventlet/gevent workers because remote-control commands
are received by `gPidbox` in a separate greenlet and can accumulate before the
main synchronous loop calls `perform_pending_operations()`.

Consequently, multiple deferred queue-control commands may take effect in the
opposite order from their accepted command order. In particular, an accepted
`add_consumer` followed by `cancel_consumer` can leave the queue enabled,
contrary to the caller's final command.

Suggessted fix in PR #10734
