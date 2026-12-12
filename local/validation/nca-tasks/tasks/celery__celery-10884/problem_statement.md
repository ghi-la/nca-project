Request.revoked() ignores later stamped headers: revoke_by_stamped_headers fails to revoke a task when an earlier flagged header doesn't match
# Checklist
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [ ] This has already been asked to the [discussions forum](https://github.com/celery/celery/discussions) first.
- [x] I have read the relevant section in the
  [contribution guide](https://docs.celeryq.dev/en/main/contributing.html#other-bugs)
  on reporting bugs.
- [x] I have checked the [issues list](https://github.com/celery/celery/issues?q=is%3Aissue+label%3A%22Issue+Type%3A+Bug+Report%22+-label%3A%22Category%3A+Documentation%22) for similar or identical bug reports.
- [x] I have checked the [pull requests list](https://github.com/celery/celery/pulls?q=is%3Apr+label%3A%22PR+Type%3A+Bugfix%22+-label%3A%22Category%3A+Documentation%22) for existing proposed fixes.
- [x] I have checked the [commit log](https://github.com/celery/celery/commits/main) to find out if the bug was already fixed in the main branch.
- [x] I have included all related issues and possible duplicate issues
  in this issue (If there are none, check this box anyway).
- [x] I have tried to reproduce the issue with a minimal standalone script (below).

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue.
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Related Issues and Possible Duplicates

#### Related Issues

- None

#### Possible Duplicates

- None

## Environment & Settings
**Celery version**: 5.7.0b1 (main)

# Steps to Reproduce

## Required Dependencies
- **Minimal Python Version**: N/A or Unknown (tested on 3.12.3)
- **Minimal Celery Version**: N/A or Unknown (reproduced on 5.7.0b1 / main)
- **Minimal Kombu Version**: N/A or Unknown (tested with 5.7.0rc1)
- **Minimal Broker Version**: N/A (not broker dependent)
- **Minimal Result Backend Version**: N/A (not backend dependent)
- **Minimal OS and/or Kernel Version**: N/A or Unknown
- **Minimal Broker Client Version**: N/A
- **Minimal Result Backend Client Version**: N/A

### Python Packages
<details>
<summary><b><code>pip freeze</code> Output (relevant packages):</b></summary>
<p>

```
amqp==5.4.1
billiard==4.3.1
click==8.3.1
kombu==5.7.0rc1
python-dateutil==2.9.0.post0
tzlocal==5.4.4
vine==5.1.0
```

</p>
</details>

## Minimally Reproducible Test Case

<details>
<p>

```python
from unittest.mock import Mock

from celery import Celery
from celery.worker import state
from celery.worker.control import revoke_by_stamped_headers
from celery.worker.request import Request
from kombu.utils.uuid import uuid

app = Celery('repro', set_as_current=False, broker='memory://',
             backend='cache+memory://')


@app.task(shared=False)
def add(x, y):
    return x + y


def make_request(stamps):
    tid = uuid()
    msg = Mock()
    msg.headers = {
        'id': tid, 'task': add.name, 'stamped_headers': list(stamps),
        'stamps': stamps, 'argsrepr': '', 'kwargsrepr': '', 'origin': 'x',
        'retries': 0, 'timelimit': [None, None],
    }
    msg.payload = ([1, 2], {}, {})
    msg.delivery_info = {'exchange': '', 'routing_key': 'celery'}
    msg.properties = {'correlation_id': tid, 'reply_to': 'x'}
    msg.content_type, msg.content_encoding, msg.body = 'application/json', 'utf-8', b''
    return Request(msg, app=app, task=add, on_ack=Mock(), body=([1, 2], {}, {}))


# Flag two headers; only "b" matches the task below.
revoke_by_stamped_headers(Mock(), {'a': ['other'], 'b': ['y']})
print('revoked_stamps:', state.revoked_stamps)

print('task stamped {a: x, b: y} revoked? ->',
      make_request({'a': 'x', 'b': 'y'}).revoked())
```

</p>
</details>

# Expected Behavior
The task is stamped with `{'a': 'x', 'b': 'y'}`, and header `b` with value `y` has been flagged via
`revoke_by_stamped_headers`. The task should be revoked, as a match on any one of its
stamped headers should revoke it. This is also how the `terminate=True` path of
`revoke_by_stamped_headers` behaves: it checks every header.

`revoked()` should return `True`.

# Actual Behavior
`revoked()` returns `False`:

```
revoked_stamps: {'a': ['other'], 'b': ['y']}
task stamped {a: x, b: y} revoked? -> False
```

The task is not revoked and is executed by the worker.

## Root cause
In `Request.revoked()` (`celery/worker/request.py`), the loop over the task's stamped
headers ends with an unconditional `break` after the first header that is present in
`revoked_stamps`, whether or not that header matched:

```python
for stamp in self.stamped_headers:
    if stamp in revoked_stamps:
        ...
        if isinstance(stamped_header, (list, tuple)):
            ...
        else:
            revoked_by_header = any([...])
            revoking_header = {stamp: stamped_header}
        break          # <-- stops even when revoked_by_header is False
```

So only the first flagged header is ever compared, and later headers that would match are
never checked. The result then depends on the order of the headers in the message.

## Proposed fix
Only stop once a stamp has actually matched:

```python
        if revoked_by_header:
            break
```

I have a patch plus a regression test (`test_revoked_by_second_stamped_header` in
`t/unit/worker/test_request.py`) that fails before the change and passes after it, and I'm
happy to open a PR.
