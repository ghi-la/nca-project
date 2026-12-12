Celery Beat: daily relative schedules become immediately due across DST fall-back


<!--
Please fill this template entirely and do not erase parts of it.
We reserve the right to close without a response
bug reports which are incomplete.
-->
# Checklist
<!--
To check an item on the list replace [ ] with [x].
-->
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

Discussion posting and pytest-celery reproduction have not been performed.
The standalone test below exercises the scheduling calculation directly;
no running broker, backend, worker, or Beat process is required.

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
- [x] I have verified that the issue exists against the `main` branch of Celery.
- [x] I have included the contents of ``pip freeze`` in the issue.
- [x] I have included all the versions of all the external dependencies required
  to reproduce this bug.

## Optional Debugging Information
<!--
Try some of the below if you think they are relevant.
It will help us figure out the scope of the bug and how many users it affects.
-->
- [x] I have tried reproducing the issue on more than one Python version
  and/or implementation.
- [ ] I have tried reproducing the issue on more than one message broker and/or
  result backend.
- [ ] I have tried reproducing the issue on more than one version of the message
  broker and/or result backend.
- [ ] I have tried reproducing the issue on more than one operating system.
- [ ] I have tried reproducing the issue on more than one workers pool.
- [ ] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
- [ ] I have tried reproducing the issue after downgrading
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

- [PR #10769](https://github.com/celery/celery/pull/10769) introduced elapsed-time
  interval addition. Combining that addition with daily relative rounding
  causes this regression. The [review](https://github.com/celery/celery/pull/10769#pullrequestreview-5406888408)
  also raised concerns about `relative=True` and `delta_resolution()`.
- [PR #10813](https://github.com/celery/celery/pull/10813) addresses elapsed-time
  subtraction for ETA/countdown and expiry; it does not fix this Beat deadline
  calculation.
- [Issue #6438](https://github.com/celery/celery/issues/6438) concerns interval
  scheduling at DST fall-back and was addressed by #10769.
- [PR #4403](https://github.com/celery/celery/pull/4403) and
  [issue #1604](https://github.com/celery/celery/issues/1604) concern DST/crontab
  behavior rather than this daily interval regression.
- [PR #7901](https://github.com/celery/celery/pull/7901) is an earlier DST-related
  scheduling proposal; [#7125](https://github.com/celery/celery/pull/7125)
  discusses a broader next-scheduled-time API.

#### Possible Duplicates

- No exact issue, PR, or discussion was found for this regression in the
  repository searches. Related DST reports are listed above.

## Environment & Settings
<!-- Include the contents of celery --version below -->
**Celery version**: `5.7.0b1`, imported from the unchanged `main` source at
[`71d1b8f89d50694ad2774ee2dcf3204dd2ae5272`](https://github.com/celery/celery/commit/71d1b8f89d50694ad2774ee2dcf3204dd2ae5272).

Reproduced on CPython 3.12.3 and 3.11.16, on Linux/WSL2.
The affected `celery/utils/time.py` blob is
`e54b29b5d6b7dfff6f75f41473d9f460ed8ffd66`.

The environment's installed distribution metadata reports `celery==5.6.3`
in `pip freeze`. The reproduction explicitly imports the unchanged main
checkout through `PYTHONPATH`; `celery.__version__` and the report below
therefore show the source version, `5.7.0b1`.

The configuration used by `celery -A proj report` is:

```python
from celery import Celery

app = Celery('dst_repro', broker='memory://', backend='cache+memory://')
app.conf.timezone = 'America/New_York'
```
<!-- Include the output of celery -A proj report below -->
<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```text
software -> celery:5.7.0b1 (collider) kombu:5.7.0a1 py:3.12.3
            billiard:4.3.0 memory:N/A
platform -> system:Linux arch:64bit, ELF
            kernel version:6.18.40.1-microsoft-standard-WSL2 imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:memory results:cache+memory://

broker_url: 'memory://:********@localhost//'
result_backend: 'cache+memory://'
deprecated_settings: None
timezone: 'America/New_York'
```

</p>
</details>

# Steps to Reproduce

1. Use the unchanged Celery main revision linked above. The local fix is not
   required for reproduction.
2. Save the minimally reproducible test below as `repro.py` outside the checkout.
3. Run `PYTHONPATH=/path/to/unchanged-celery-checkout python repro.py` with
   Celery's dependencies installed.
4. Observe a negative remaining duration and `is_due=True`, despite the
   previous run occurring at the current time.

The example fixes the clock explicitly; do not change the system clock.

## Required Dependencies
<!-- Please fill the required dependencies to reproduce this issue -->
- **Minimal Python Version**: Unknown; reproduced on CPython 3.11.16 and 3.12.3
- **Minimal Celery Version**: Unknown release; regression introduced by #10769, reproduced on main (`5.7.0b1`)
- **Minimal Kombu Version**: Unknown; environment uses `5.7.0a1`
- **Minimal Broker Version**: N/A; no running broker is needed
- **Minimal Result Backend Version**: N/A; no running result backend is needed
- **Minimal OS and/or Kernel Version**: Unknown; reproduced on Linux/WSL2, kernel `6.18.40.1-microsoft-standard-WSL2`
- **Minimal Broker Client Version**: N/A; no broker operations are involved
- **Minimal Result Backend Client Version**: N/A; no backend operations are involved

### Python Packages
<!-- Please fill the contents of pip freeze below -->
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
<!--
Please provide system dependencies, configuration files
and other dependency information if applicable
-->
<details>
<p>

- IANA timezone data must contain `America/New_York`. The environment uses
  system zoneinfo data and has `tzdata==2026.4` installed.
- `tzlocal==5.4.4`, `billiard==4.3.0`, `vine==5.1.0`,
  `python-dateutil==2.9.0.post0`, and other installed versions are listed above.
- The configured in-memory broker/backend are only used to construct the app
  and produce diagnostics. No external services or daemon logs are needed.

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
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

from celery import Celery
from celery.schedules import schedule

app = Celery('dst_repro', broker='memory://', backend='cache+memory://')
app.conf.timezone = 'America/New_York'
last_run_at = datetime(2026, 11, 1, 0, 30, tzinfo=ZoneInfo('America/New_York'))
s = schedule(
    timedelta(days=1), relative=True, nowfun=lambda: last_run_at, app=app,
)

print('remaining:', s.remaining_estimate(last_run_at))
print('is_due:', s.is_due(last_run_at))
assert s.remaining_estimate(last_run_at) == timedelta(seconds=88200)
assert s.is_due(last_run_at) == (False, 88200)
```

</p>
</details>

# Expected Behavior
<!-- Describe in detail what you expect to happen -->

For `relative=True` and `timedelta(days=1)`, advance by one local calendar
day and then round to midnight. A previous run at
`2026-11-01 00:30 EDT` should have its next deadline at
`2026-11-02 00:00 EST`.

At `now == last_run_at`, the expected result is:

```text
remaining: 1 day, 0:30:00
is_due: schedstate(is_due=False, next=88200.0)
```

The 88,200 seconds include the extra hour introduced by the DST rollback.

# Actual Behavior
<!--
Describe in detail what actually happened.
Please include a backtrace and surround it with triple backticks (```).
In addition, include the Celery daemon logs, the broker logs,
the result backend logs and system logs below if they will help us debug
the issue.
-->


On unchanged main, the test produces:

```text
remaining: -1 day, 23:30:00
is_due: schedstate(is_due=True, next=86400.0)
```

The included assertion fails:

```text
Traceback (most recent call last):
  File "repro.py", line 16, in <module>
    assert s.remaining_estimate(last_run_at) == timedelta(seconds=88200)
AssertionError
```

The calculation adds 86,400 elapsed seconds, reaching
`2026-11-01 23:30 EST`, then `delta_resolution()` rounds that down to
`2026-11-01 00:00 EDT`. This deadline is 1,800 seconds before `last_run_at`,
so `schedule.is_due()` considers the task immediately due. Beat can dispatch
additional runs on consecutive ticks before the deadline advances.

Related cases also fail: two-day relative intervals across DST, daily
relative intervals around spring-forward that round to the following date
instead of the intended date, and hourly relative schedules during Lord
Howe's half-hour rollback. Hourly schedules during a full repeated hour
must retain elapsed-time arithmetic so both occurrences can execute.

Suggested fix in PR #10818 

