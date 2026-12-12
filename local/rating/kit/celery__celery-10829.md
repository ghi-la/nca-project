# celery__celery-10829

- repo: `celery/celery`, created: 2026-10-09, base_commit: `b69c634f9b3f`
- PR: https://github.com/celery/celery/pull/10829
- issue: https://github.com/celery/celery/issues/8890
- issue: https://github.com/celery/celery/issues/9608
- FAIL_TO_PASS: 334 tests, PASS_TO_PASS: 0 tests, collection_error: **yes**

## 1. Issue (what the agent sees)

Error "Recursive result parents" on some tasks trees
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

## Mandatory Debugging Information

- [x] I have included the output of ``celery -A proj report`` in the issue.
    (if you are not able to do this, then at least specify the Celery
     version affected).
- [x] I have verified that the issue exists against the `main` branch of Celer
y.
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
- [x] I have tried reproducing the issue on more than one operating system.
- [ ] I have tried reproducing the issue on more than one workers pool.
- [ ] I have tried reproducing the issue with autoscaling, retries,
  ETA/Countdown & rate limits disabled.
- [x] I have tried reproducing the issue after downgrading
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

- None

#### Possible Duplicates

- None

## Environment & Settings
<!-- Include the contents of celery --version below -->
**Celery version**: `5.4.0rc1`

<!-- Include the output of celery -A proj report below -->
<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```
software -> celery:5.4.0rc1 (opalescent) kombu:5.3.5 py:3.11.8
            billiard:4.2.0 memory:N/A
platform -> system:Windows arch:64bit, WindowsPE
            kernel version:10 imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:memory results:cache+memory:///

broker_url: 'memory://localhost//'
broker_backend: 'memory:///'
result_backend: 'cache+memory:///'
deprecated_settings: None
```

</p>
</details>

# Steps to Reproduce
```python
import celery

celery_app = celery.Celery()
celery_app.config_from_object({
    'broker_url': 'memory://',
    'broker_backend': 'memory://',
    'result_backend': 'cache+memory://'
})


@celery.shared_task
def test_task(x: int):
    print(x)


def main():
    t1 = celery.chain(test_task.s(0), celery.group(test_task.s(1), test_task.s(2)), test_task.s(3) | test_task.s(4))
    t2 = celery.chord([test_task.s(5), test_task.s(6)], t1)
    t3 = celery.chord([test_task.s(7)], t2)
    t3.apply_async()


if __name__ == '__main__':
    main()
```

## Required Dependencies
<!-- Please fill the required dependencies to reproduce this issue -->
- **Minimal Python Version**: `3.9 / 3.11`
- **Minimal Celery Version**: `5.3.1 / 5.3.4 / 5.3.6 / 5.4.0rc1`
- **Minimal Kombu Version**: N/A or Unknown
- **Minimal Broker Version**: N/A or Unknown
- **Minimal Result Backend Version**: N/A or Unknown
- **Minimal OS and/or Kernel Version**: `Windows 11 / MacOS / Linux`
- **Minimal Broker Client Version**: N/A or Unknown
- **Minimal Result Backend Client Version**: N/A or Unknown

### Python Packages
<!-- Please fill the contents of pip freeze below -->
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
amqp==5.2.0
billiard==4.2.0
-e git+https://github.com/celery/celery.git@9edeab6b4526a59bf699df10f1b48ac65809eaea#egg=celery
click==8.1.7
click-didyoumean==0.3.0
click-plugins==1.1.1
click-repl==0.3.0
colorama==0.4.6
kombu==5.3.5
prompt-toolkit==3.0.43
python-dateutil==2.9.0.post0
six==1.16.0
tzdata==2024.1
vine==5.1.0
wcwidth==0.2.13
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
N/A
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
-->

Same as "Steps to Reproduce"

# Expected Behavior
The code runs successfully

# Actual Behavior
```
Traceback (most recent call last):
  File "scratch.py", line 20, in <module>
    t3.apply_async()
  File "C:\git\celery\celery\canvas.py", line 2152, in apply_async
    return self.run(tasks, body, args, task_id=task_id, kwargs=kwargs, **merged_options)
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "C:\git\celery\celery\canvas.py", line 2233, in run
    bodyres = body.freeze(task_id, root_id=root_id)
              ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "C:\git\celery\celery\canvas.py", line 2093, in freeze
    raise RuntimeError('Recursive result parents')
RuntimeError: Recursive result parents
```
Using a custom task_id on a chain results in an incomplete as_tuple graph.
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
- [ ] I have tried reproducing the issue on more than one Python version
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

- None

#### Possible Duplicates

- None

## Environment & Settings
<!-- Include the contents of celery --version below -->
**Celery version**:
<!-- Include the output of celery -A proj report below -->
<details>
<summary><b><code>celery report</code> Output:</b></summary>
<p>

```
software -> celery:5.4.0 (opalescent) kombu:5.3.5 py:3.11.11
            billiard:4.2.0 py-amqp:5.2.0
platform -> system:Linux arch:64bit, ELF
            kernel version:6.8.0-52-generic imp:CPython
loader   -> celery.loaders.default.Loader
settings -> transport:amqp results:disabled

deprecated_settings: None
```

</p>
</details>

# Steps to Reproduce

## Required Dependencies
<!-- Please fill the required dependencies to reproduce this issue -->
- **Minimal Python Version**: N/A or Unknown
- **Minimal Celery Version**: N/A or Unknown
- **Minimal Kombu Version**: N/A or Unknown
- **Minimal Broker Version**: N/A or Unknown
- **Minimal Result Backend Version**: N/A or Unknown
- **Minimal OS and/or Kernel Version**: N/A or Unknown
- **Minimal Broker Client Version**: N/A or Unknown
- **Minimal Result Backend Client Version**: N/A or Unknown

### Python Packages
<!-- Please fill the contents of pip freeze below -->
<details>
<summary><b><code>pip freeze</code> Output:</b></summary>
<p>

```
amqp==5.2.0
annotated-types==0.7.0
anyio==4.6.0
appdirs==1.4.4
apturl==0.5.2
argon2-cffi==23.1.0
argon2-cffi-bindings==21.2.0
arrow==1.3.0
asgiref==3.8.1
asttokens==3.0.0
async-lru==2.0.4
attrs==23.2.0
Authlib==1.3.2
Automat==24.8.1
av==10.0.0
awscli==1.22.34
babel==2.16.0
backcall==0.2.0
bcrypt==3.2.0
beautifulsoup4==4.12.3
billiard==4.2.0
black==22.10.0
bleach==6.2.0
blinker==1.4
blob-gateway-client==29.2.0rc1.post110
boto-session-manager==1.7.2
boto3==1.34.108
botocore==1.34.143
Brlapi==0.8.3
build==1.2.1
cached-property==1.5.2
celery==5.4.0
certifi==2020.6.20
cffi==1.16.0
cfgv==3.4.0
channels==4.0.0
channels-redis==4.2.0
chardet==4.0.0
charset-normalizer==3.3.2
click==8.1.7
click-didyoumean==0.3.0
click-plugins==1.1.1
click-repl==0.3.0
cloudpickle==3.0.0
colorama==0.4.6
comm==0.2.2
command-not-found==0.3
configobj==5.0.6
constantly==23.10.4
contourpy==1.3.1
coverage==7.3.1
cryptography==43.0.1
cupshelpers==1.0
cupy-cuda11x==11.6.0
cycler==0.12.1
daphne==4.1.0
dask==2021.11.2
datadog==0.49.1
dateparser==1.2.0
DateTime==5.5
dbus-python==1.2.18
dciknn==0.1.1
debugpy==1.8.11
decorator==5.1.1
deepdiff==6.5.0
defer==1.0.6
defusedxml==0.7.1
Deprecated==1.2.14
dirsync==2.2.5
distlib==0.3.8
distro==1.7.0
distro-info==1.1+ubuntu0.2
Django==5.1
django-bulk-update==2.2.0
django-cachalot==2.6.3
django-colorfield==0.9.0
django-cors-headers==4.2.0
django-cte==1.3.3
django-db-constraints==0.3.0
django-debug-toolbar==4.2.0
django-easy-audit @ git+https://github.com/PaarthShah/django-easy-audit.git@0270a0505685143cec01e43406a2dd8d1ef088ed
django-extensions==3.2.3
django-filter==24.3
django-guardian==2.4.0
django-postgres-extra==2.0.9rc11
django-redis==5.4.0
django-sequences==2.8
django-silk==5.0.3
django4-background-tasks==1.2.10
djangochannelsrestframework==1.2.0
djangorestframework==3.15.2
djangorestframework-camel-case==1.4.2
djangorestframework-guardian==0.3.0
djproxy==2.3.6
docker==7.1.0
docopt==0.6.2
docutils==0.16
drf-extensions==0.7.1
drf-extra-fields==3.7.0
drf-jwt==1.19.2
drf-oidc-auth==3.0.0
drf-yasg==1.21.7
duplicity==0.8.21
ecdsa==0.18.0
executing==2.0.1
ExifRead==2.3.2
fasteners==0.14.1
fastjsonschema==2.21.1
fastrlock==0.8.2
ffmpeg-python==0.2.0
filelock==3.15.4
-e git+https://github.com/percipient-ai/filesync.git@23791c6ca0cc22ffb649b79bb6b15bc48abb34fe#egg=filesync
filetype==1.2.0
fonttools==4.55.3
fqdn==1.5.1
freezegun==1.2.2
fsspec==2024.2.0
func-args==0.1.1
future==0.18.2
GDAL==3.8.0
GeoAlchemy2==0.15.2
geocoder==1.38.1
geopandas==1.0.1
gprof2dot==2022.7.29
greenlet==3.0.3
gunicorn==23.0.0
h11==0.14.0
halo==0.0.31
httpcore==1.0.7
httplib2==0.20.2
httptools==0.6.1
httpx==0.28.1
hyperlink==21.0.0
identify==2.6.0
idna==3.3
importlib-metadata==6.11.0
incremental==24.7.2
inflection==0.5.1
influxdb==5.3.2
ingestion-utils==1.4.10
iniconfig==2.0.0
ipykernel==6.29.5
ipython==8.15.0
ipython-genutils==0.2.0
ipython-sql==0.5.0
iso6709==0.1.5
isodate==0.6.1
isoduration==20.11.0
iterproxy==0.3.1
jedi==0.19.1
jeepney==0.7.1
Jinja2==3.1.3
jmespath==0.10.0
json5==0.10.0
jsonpickle==3.0.2
jsonpointer==3.0.0
jsonschema==4.23.0
jsonschema-specifications==2024.10.1
junitparser==3.1.0
jupyter-events==0.11.0
jupyter-lsp==2.2.5
jupyter_client==8.6.3
jupyter_core==5.7.2
jupyter_server==2.15.0
jupyter_server_terminals==0.5.3
jupyterlab==4.3.4
jupyterlab_pygments==0.3.0
jupyterlab_server==2.27.3
keyring==23.5.0
kiwisolver==1.4.8
kombu==5.3.5
language-selector==0.1
launchpadlib==1.10.16
lazr.restfulclient==0.14.4
lazr.uri==1.0.6
locket==1.0.0
lockfile==0.12.2
log-symbols==0.0.14
louis==3.20.0
lru-dict==1.3.0
lxml==4.9.2
macaroonbakery==1.3.1
Mako==1.1.3
MarkupSafe==2.1.5
matplotlib==3.10.0
matplotlib-inline==0.1.6
mgrs==1.4.6
mirage_sqlalchemy @ file:///home/quinn/workspace/mirage-sqlalchemy/dist/dist/mirage_sqlalchemy-0.2.1-py3-none-any.whl#sha256=485359f22f887140d8d22b78782063bfe0b5ea48d387a6175927a3780e0883b5
mistune==3.1.0
modelpak==1.8.1
monotonic==1.6
more-itertools==10.4.0
moto==4.2.3
mpegdash==0.2.0
msgpack==1.0.7
mypy-extensions==1.0.0
nbclient==0.10.2
nbconvert==7.16.5
nbformat==5.10.4
nest-asyncio==1.6.0
netifaces==0.11.0
nodeenv==1.8.0
notebook==7.3.2
notebook_shim==0.2.4
numpy==1.24.2
nvidia-ml-py==12.560.30
oauthlib==3.2.0
olefile==0.46
onvif-zeep==0.2.12
opencv-python-headless==4.10.0.84
opentelemetry-api==1.23.0
opentelemetry-sdk==1.23.0
opentelemetry-semantic-conventions==0.44b0
ordered-set==4.1.0
overrides==7.7.0
packaging==24.1
pandas==2.2.3
pandocfilters==1.5.1
paramiko==2.9.3
parquet_tools==0.2.16
parso==0.8.3
partd==1.4.1
password-strength==0.0.3.post2
pathlib_mate==1.3.2
pathspec==0.12.1
pexpect==4.8.0
pgvector==0.3.2
pickleshare==0.7.5
pika==1.3.2
pillow==10.2.0
Pillow-SIMD==9.5.0.post2
platformdirs==4.2.2
plotly==5.23.0
pluggy==1.4.0
ply==3.11
pre-commit==3.8.0
prettytable==3.9.0
prometheus_client==0.21.1
prompt-toolkit==3.0.43
protobuf==3.12.4
psutil==5.9.8
psycopg2-binary==2.9.9
ptyprocess==0.7.0
pure-eval==0.2.2
pyarrow==14.0.1
pyasn1==0.4.8
pyasn1-modules==0.3.0
pybind11==2.11.1
pybind11-global==2.11.1
pycairo==1.20.1
pycodestyle==2.11.1
pycparser==2.21
pycups==2.0.1
pydantic==2.3.0
pydantic_core==2.6.3
Pygments==2.11.2
PyGObject==3.42.1
PyJWT==2.9.0
pykml==0.2.0
pymacaroons==0.13.0
pymirage==0.3.1
PyNaCl==1.5.0
pyogrio==0.10.0
pyOpenSSL==24.0.0
pyparsing==2.4.7
pyproj==3.7.0
pyproject_hooks==1.1.0
pyRFC3339==1.1
pyshp==2.3.1
pytest==8.0.1
pytest-asyncio==0.23.5
pytest-django==4.8.0
python-apt==2.4.0+ubuntu4
python-dateutil==2.9.0.post0
python-debian==0.1.43+ubuntu1.1
python-dotenv==1.0.1
python-json-logger==3.2.1
python-pptx==0.6.23
pytz==2024.1
pyxdg==0.27
PyYAML==5.4.1
pyzmq==26.2.0
ratelim==0.1.6
redis==4.6.0
referencing==0.35.1
regex==2023.12.25
regex-spm==1.0.0
reportlab==3.6.8
requests==2.32.3
requests-mock==1.11.0
requests-toolbelt==1.0.0
responses==0.25.0
rfc3339-validator==0.1.4
rfc3986-validator==0.1.1
roman==3.3
rpds-py==0.22.3
rsa==4.7.2
s3path==0.5.7
s3pathlib==2.1.2
s3transfer==0.10.0
scapy==2.5.0
schedule==0.6.0
SecretStorage==3.3.1
Send2Trash==1.8.3
sentry-sdk==2.8.0
service-identity==24.1.0
shapely==2.0.6
six==1.16.0
smart-open==6.4.0
sniffio==1.3.0
sortedcontainers==2.4.0
soupsieve==2.5
spinners==0.0.24
SQLAlchemy==2.0.32
sqlparse==0.4.4
stack-data==0.6.3
supervisor==4.2.5
tabulate==0.9.0
tblib==2.0.0
tenacity==8.2.3
termcolor==2.5.0
terminado==0.18.1
terminator==2.1.1
thrift==0.16.0
thrift-json==0.1.0
thriftpy2==0.4.16
tinycss2==1.4.0
toolz==0.12.1
tornado==6.4.2
traitlets==5.14.1
transitions==0.9.1
Twisted==24.7.0
txaio==23.1.1
types-python-dateutil==2.9.0.20241206
typing_extensions==4.12.2
tzdata==2024.1
tzlocal==5.2
ubuntu-drivers-common==0.0.0
ubuntu-pro-client==8001
ufw==0.36.1
unattended-upgrades==0.1
unittest-xml-reporting==3.2.0
uri-template==1.3.0
uritemplate==4.1.1
urllib3==2.0.7
usb-creator==0.3.7
utm==0.7.0
uvicorn==0.30.6
uvloop==0.20.0
vine==5.1.0
virtualenv==20.26.3
wadllib==1.3.6
watchfiles==0.24.0
watchgod==0.8.2
wcwidth==0.2.13
webcolors==24.11.1
webencodings==0.5.1
websocket-client==1.8.0
websockets==12.0
Werkzeug==3.0.3
wrapt==1.16.0
xdg==5
xkit==0.0.0
XlsxWriter==3.2.0
xmltodict==0.13.0
xmlunittest==0.5.0
zeep==3.0.0
zipp==1.0.0
zope.interface==6.2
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
N/A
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
from uuid import uuid4
from celery import Celery
from celery import chain, group

app = Celery("bug-example", backend="redis://localhost:6379/0", broker="amqp://guest:guest@localhost:5672//")

@app.task(name="test1")
def task1():
    return None

tasks_length = 5

worker_tasks = [
    chain(
        app.signature("test1"), app.signature("test1")
    )
    for i in range(tasks_length)
]


post_processing_tasks = []
for i in range(tasks_length):
    t = [
        task1.s(),
        task1.s(),
        task1.s(),
        task1.s(),
    ]
    post_processing_tasks.append(chain(*t))

tasks = [
    task1.s(),
    group(worker_tasks),
    group(post_processing_tasks),
    task1.s(),
    task1.s(),
]

last_task1 = chain(*tasks, task_id=str(uuid4())).apply_async()
last_task2 = chain(*tasks, task_id="hello").apply_async()
last_task3 = chain(*tasks).apply_async()
print(last_task1.as_tuple())
print("------------------------------------------------------------------")
print(last_task2.as_tuple())
print("------------------------------------------------------------------")
print(last_task3.as_tuple())
```

</p>
</details>

# Expected Behavior
<!-- Describe in detail what you expect to happen -->
I except the tasks tuple to have the same structure no matter if a custom `task_id` is specified or not. 
# Actual Behavior
<!--
Describe in detail what actually happened.
Please include a backtrace and surround it with triple backticks (```).
In addition, include the Celery daemon logs, the broker logs,
the result backend logs and system logs below if they will help us debug
the issue.
-->
Heres a sample output of my test case above: 

```
(('58ab2d54-850f-4cae-99b8-76f48287de94', (('b1a8d44c-1a13-40a9-b65c-908234f625a1', None), None)), None)
------------------------------------------------------------------
(('hello', (('b60e44f8-0fe8-44db-a244-87e10669dab2', None), None)), None)
------------------------------------------------------------------
(('3b000dc7-0aba-4f40-b5e7-05c6f47c489b', (('98f93a50-bf03-47f1-bb3e-cb2fbf14b667', (('416dfcfe-93f7-4109-88ee-c42645db3092', (('e998f97c-bc5f-478c-8650-6e71869d1c38', (('a2463049-e6dd-4ec9-a5ab-3f182f0c8d02', None), None)), [(('5c760a95-e3a5-4be0-864d-7cbc95b583e0', (('2c07945c-0875-4c55-872c-7db2d1266236', None), None)), None), (('12fa7d1f-9711-4836-92a8-55191ce12002', (('be9fa89c-74d2-4614-ab57-b12534ecc428', None), None)), None), (('0e3341fb-3f45-40a3-a702-8ef8e845ad68', (('8aeab35b-e22f-47c6-b0c5-a6041e2c6233', None), None)), None), (('1779ece4-0bd2-49b3-838a-c2e1b1087c27', (('b5c3f7c7-c7c7-4c1f-8e11-aafd99e8d589', None), None)), None), (('212119fd-8bf9-4818-9ba4-d779e027897c', (('6d5fff40-b555-4ee3-bba7-725950f90711', None), None)), None)])), [(('133b9ce8-2d14-4bc2-84b4-7dbea0724a99', (('26230983-a52b-4c54-8042-0d0af471ba24', (('c7883d1b-f584-4bb5-a528-effaa8fe19ea', (('fc5ae86f-d4f7-45bf-8a4c-e0c9002d5a8c', None), None)), None)), None)), None), (('a2cae871-9e7e-46fd-a93a-469f81e184f6', (('6de6b245-db29-46ee-8275-10c7ffad6571', (('6f2e4c5e-247a-4897-932e-32c62c65f9a5', (('7a6b15b8-1bf9-4660-a7bf-127587b30375', None), None)), None)), None)), None), (('0ef2b576-63f3-41d8-abd4-259e1a0fa4a2', (('9b7c2da7-049f-49cb-a099-b5d89aae9038', (('7e7649bb-7846-409f-a61f-a4dffa243f4c', (('044266f9-d93d-439f-a399-b82ff93370e9', None), None)), None)), None)), None), (('a17715ad-961f-458b-8487-29b6475dcb51', (('9acc6205-cb6c-4c0a-8d05-415092a6a016', (('cf0c7a7b-e386-49e1-9734-61388424b981', (('7c97bac5-ed57-484f-aa83-ecee842da180', None), None)), None)), None)), None), (('c902885f-f736-435b-8bd8-ed6686c98764', (('04791248-92f5-4245-9a57-72dfbe47d206', (('183e1a95-57d5-42e2-827e-daace5051457', (('c2cfe903-0d98-42f3-acb0-b6e152d82379', None), None)), None)), None)), None)])), None)), None)
```
You can see that a lot of tasks are missing from the tuple in the first couple prints where I used a custom `task_id`. Removing `task_id` fixes this.

Also, downgrading to celery version 5.3.6 fixes the issue without removing `task_id` from the chain call.

## 2. Gold patch

```diff
diff --git a/celery/canvas.py b/celery/canvas.py
index 0b62c22954b..420b8ee8765 100644
--- a/celery/canvas.py
+++ b/celery/canvas.py
@@ -1420,7 +1420,7 @@ def prepare_steps(self, args, kwargs, tasks,
                 # for chords we freeze by pretending it's a normal
                 # signature instead of a group.
                 tasks.pop()
-                results.pop()
+                body_res = results.pop()
                 try:
                     task = chord(
                         task, body=prev_task,
@@ -1435,10 +1435,20 @@ def prepare_steps(self, args, kwargs, tasks,
                         task, body=prev_task,
                         root_id=root_id, app=app,
                     )
-                # Do not overwrite prev_res here; it may intentionally be a GroupResult (see #8903).
-                # But we must reset prev_task after the pop so we don't link a chord to its own body
-                # when use_link/task_protocol==1.
+                # Reset prev_task after the pop so we don't link a chord to
+                # its own body when use_link/task_protocol==1.
                 prev_task = tasks[-1] if tasks else None
+                # The rest of the chain is linked to the body's result,
+                # directly or through the GroupResult of a following chord.
+                # Unlink it so it is linked to the chord's result below;
+                # otherwise the body's id is in the result tree twice
+                # (#9608), which chord.freeze() rejects (#8890).
+                node = results[-1] if results else None
+                while node is not None and node.parent is not body_res:
+                    node = node.parent
+                if node is not None:
+                    node.parent = None
+                    prev_res = node
 
             if is_last_task:
                 # chain(task_id=id) means task id is set for the last task
diff --git a/t/canvas_helpers.py b/t/canvas_helpers.py
new file mode 100644
index 00000000000..f18d4f82fa0
--- /dev/null
+++ b/t/canvas_helpers.py
@@ -0,0 +1,16 @@
+def ids_in_as_tuple(tuple_repr):
+    """Return the id of every node in an as_tuple() tree."""
+    ids = []
+
+    def walk(tup):
+        if tup is None:
+            return
+        (res, nodes) = tup
+        (node_id, parent) = res
+        ids.append(node_id)
+        for child in nodes or ():
+            walk(child)
+        walk(parent)
+
+    walk(tuple_repr)
+    return ids
```

## 3. Test patch

```diff
diff --git a/t/integration/test_canvas.py b/t/integration/test_canvas.py
index e58674271a5..e97c03683fb 100644
--- a/t/integration/test_canvas.py
+++ b/t/integration/test_canvas.py
@@ -14,6 +14,7 @@
 from celery.exceptions import ChordError, ImproperlyConfigured, TimeoutError
 from celery.result import AsyncResult, GroupResult, ResultSet
 from celery.signals import before_task_publish, task_received
+from t.canvas_helpers import ids_in_as_tuple
 
 from . import tasks
 from .conftest import TEST_BACKEND, check_for_logs, flaky, get_active_redis_channels, get_redis_connection
@@ -1304,6 +1305,63 @@ def test_chain_forwards_args_past_leading_empty_steps(self, manager):
         c = _chain(_chain(group(), add.s(10)), add.s(20), app=manager.app)
         assert c.apply_async((5,)).get(timeout=TIMEOUT) == 35
 
+    @flaky
+    @pytest.mark.parametrize('with_task_id', [False, True])
+    def test_chain_of_two_groups_as_tuple_holds_each_task_once(self, manager, with_task_id):
+        """Regression test for https://github.com/celery/celery/issues/9608.
+
+        The task after a group becomes the body of a chord, and the rest of
+        the chain must be linked to the chord's result only. as_tuple() must
+        list every node once, with or without a task_id.
+        """
+        try:
+            manager.app.backend.ensure_chords_allowed()
+        except NotImplementedError as e:
+            raise pytest.skip(e.args[0])
+
+        options = {'task_id': str(uuid.uuid4())} if with_task_id else {}
+        c = chain(
+            add.si(1, 0),
+            group(add.s(1), add.s(2)),
+            group(tsum.s(), tsum.s()),
+            tsum.s(),
+            add.s(1),
+            **options,
+        )
+        res = c.apply_async()
+        ids = ids_in_as_tuple(res.as_tuple())
+
+        # The first task, two tasks and a GroupResult per group, two last tasks.
+        assert len(ids) == len(set(ids)) == 9, ids
+        assert res.get(timeout=TIMEOUT) == 11
+
+    @flaky
+    def test_chord_with_chain_body_with_task_id(self, manager):
+        """Regression test for https://github.com/celery/celery/issues/8890.
+
+        A chain with a task_id and a group inside used to make the chord
+        raise RuntimeError('Recursive result parents') when it was frozen
+        before it was sent.
+        """
+        try:
+            manager.app.backend.ensure_chords_allowed()
+        except NotImplementedError as e:
+            raise pytest.skip(e.args[0])
+
+        body = chain(
+            add.si(1, 0),
+            group(add.si(1, 1), add.si(1, 2)),
+            add.si(2, 2) | add.si(3, 3),
+            task_id=str(uuid.uuid4()),
+        )
+        c = chord([add.si(1, 1), add.si(1, 2)], body)
+        c.freeze()
+        res = c.apply_async()
+        ids = ids_in_as_tuple(res.as_tuple())
+
+        assert len(ids) == len(set(ids)), ids
+        assert res.get(timeout=TIMEOUT) == 6
+
 
 class test_result_set:
 
diff --git a/t/smoke/tests/test_canvas.py b/t/smoke/tests/test_canvas.py
index 447c0b088cb..c9c77030f06 100644
--- a/t/smoke/tests/test_canvas.py
+++ b/t/smoke/tests/test_canvas.py
@@ -4,8 +4,9 @@
 from pytest_celery import RESULT_TIMEOUT, CeleryTestSetup
 
 from celery.canvas import chain, chord, group, signature
+from t.canvas_helpers import ids_in_as_tuple
 from t.integration.conftest import get_redis_connection
-from t.integration.tasks import ExpectedException, add, fail, identity, redis_echo
+from t.integration.tasks import ExpectedException, add, fail, identity, redis_echo, tsum
 
 
 class test_signature:
@@ -102,6 +103,28 @@ def test_chain_skips_empty_group_on_worker(self, celery_setup: CeleryTestSetup):
         res = sig.apply_async()
         assert res.get(timeout=RESULT_TIMEOUT) == 6
 
+    @pytest.mark.parametrize("with_task_id", [False, True])
+    def test_chain_of_two_groups_as_tuple_holds_each_task_once(
+        self, celery_setup: CeleryTestSetup, with_task_id: bool
+    ):
+        """https://github.com/celery/celery/issues/9608"""
+        queue = celery_setup.worker.worker_queue
+        options = {"task_id": str(uuid.uuid4())} if with_task_id else {}
+        sig = chain(
+            add.si(1, 0).set(queue=queue),
+            group(add.s(1).set(queue=queue), add.s(2).set(queue=queue)),
+            group(tsum.s().set(queue=queue), tsum.s().set(queue=queue)),
+            tsum.s().set(queue=queue),
+            add.s(1).set(queue=queue),
+            **options,
+        )
+        res = sig.apply_async(queue=queue)
+        ids = ids_in_as_tuple(res.as_tuple())
+
+        # The first task, two tasks and a GroupResult per group, two last tasks.
+        assert len(ids) == len(set(ids)) == 9, ids
+        assert res.get(timeout=RESULT_TIMEOUT) == 11
+
 
 class test_chord:
     def test_sanity(self, celery_setup: CeleryTestSetup):
diff --git a/t/unit/tasks/test_canvas.py b/t/unit/tasks/test_canvas.py
index 9ecdb43c839..c645fc09dc1 100644
--- a/t/unit/tasks/test_canvas.py
+++ b/t/unit/tasks/test_canvas.py
@@ -16,6 +16,7 @@
                            xstarmap)
 from celery.exceptions import Ignore, Reject
 from celery.result import AsyncResult, EagerResult, GroupResult, result_from_tuple
+from t.canvas_helpers import ids_in_as_tuple
 
 SIG = Signature({
     'task': 'TASK',
@@ -1427,9 +1428,12 @@ def link_chain(sig):
         assert signature(flat_chain.tasks[1].options['link'][0]) == signature('link_b')
         assert signature(flat_chain.tasks[1].options['link_error'][0]) == signature('link_ab')
 
-    def test_group_in_center_of_chain(self):
+    @pytest.mark.parametrize('options', [{}, {'task_id': 'last-task-id'}])
+    def test_group_in_center_of_chain(self, options):
+        # With an option, chain() keeps its steps and the group is upgraded
+        # in prepare_steps, which must not link the body's result twice.
         t1 = chain(self.add.si(1, 1), group(self.add.si(1, 1), self.add.si(1, 1)),
-                   self.add.si(1, 1) | self.add.si(1, 1))
+                   self.add.si(1, 1) | self.add.si(1, 1), **options)
         t2 = chord([self.add.si(1, 1), self.add.si(1, 1)], t1)
         t2.freeze()  # should not raise
 
@@ -1466,6 +1470,48 @@ def test_consecutive_groups_in_chain_preserve_group_results_in_as_tuple(self, ta
         ):
             assert sizes.count(n) >= 2, sizes
 
+    @pytest.mark.parametrize('task_protocol', [2, 1])
+    @pytest.mark.parametrize('method', ['apply_async', 'freeze'])
+    @pytest.mark.parametrize('task_id', [None, 'last-task-id'])
+    def test_groups_in_chain_as_tuple_holds_each_task_once(self, task_id, method, task_protocol):
+        # Regression for #9608: as_tuple() must hold every task of the chain
+        # once, with or without a task_id. The task after a group becomes the
+        # body of a chord, and the rest of the chain must be linked to the
+        # chord's result only, not to the body's result as well.
+        self.app.conf.task_protocol = task_protocol
+        n = 3
+        options = {'task_id': task_id} if task_id else {}
+        canvas = chain(
+            self.add.si(0, 0),
+            group([chain(self.add.si(i, 0), self.add.si(0, i)) for i in range(n)]),
+            group([chain(self.add.si(i, 1), self.add.si(1, i)) for i in range(n)]),
+            self.add.si(2, 0),
+            self.add.s(3),
+            **options,
+        )
+        ids = ids_in_as_tuple(getattr(canvas, method)().as_tuple())
+
+        # The first task, 2 * n tasks and a GroupResult per group, two last tasks.
+        assert len(ids) == len(set(ids)) == 1 + 2 * (2 * n + 1) + 2, ids
+
+    @pytest.mark.parametrize('task_protocol', [2, 1])
+    def test_group_before_chord_in_chain_as_tuple_holds_each_task_once(self, task_protocol):
+        # Regression for #9608: here the rest of the chain is linked to the
+        # task after the group through the GroupResult of the next chord.
+        self.app.conf.task_protocol = task_protocol
+        canvas = chain(
+            self.add.si(0, 0),
+            group(self.add.si(1, 1), self.add.si(1, 2)),
+            self.add.si(2, 2),
+            chord([self.add.si(3, 3), self.add.si(3, 4)], self.add.si(4, 4)),
+            self.add.si(5, 5),
+            task_id='last-task-id',
+        )
+        ids = ids_in_as_tuple(canvas.apply_async().as_tuple())
+
+        # Eight tasks and two GroupResults.
+        assert len(ids) == len(set(ids)) == 10, ids
+
     def test_upgrade_to_chord_on_chain(self):
         group1 = group(self.add.si(10, 10), self.add.si(10, 10))
         group2 = group(self.xsum.s(), self.xsum.s())
```

## 4. FAIL_TO_PASS tests (first 40)

- `t/unit/tasks/test_canvas.py::test_Signature::test_AsyncResult_when_not_registered`
- `t/unit/tasks/test_canvas.py::test_Signature::test_INVERT`
- `t/unit/tasks/test_canvas.py::test_Signature::test_OR`
- `t/unit/tasks/test_canvas.py::test_Signature::test_apply_async_when_not_registered`
- `t/unit/tasks/test_canvas.py::test_Signature::test_call`
- `t/unit/tasks/test_canvas.py::test_Signature::test_clone_does_not_alias_kwargs`
- `t/unit/tasks/test_canvas.py::test_Signature::test_clone_does_not_alias_kwargs_when_immutable`
- `t/unit/tasks/test_canvas.py::test_Signature::test_clone_does_not_alias_kwargs_with_non_kwargs_overrides`
- `t/unit/tasks/test_canvas.py::test_Signature::test_clone_kwargs_copy_is_shallow`
- `t/unit/tasks/test_canvas.py::test_Signature::test_election`
- `t/unit/tasks/test_canvas.py::test_Signature::test_flatten_links`
- `t/unit/tasks/test_canvas.py::test_Signature::test_freezing_args_set_in_options[_id-group_id-chord-root_id-parent_id-1]`
- `t/unit/tasks/test_canvas.py::test_Signature::test_getitem_property`
- `t/unit/tasks/test_canvas.py::test_Signature::test_getitem_property_class`
- `t/unit/tasks/test_canvas.py::test_Signature::test_json`
- `t/unit/tasks/test_canvas.py::test_Signature::test_keeping_link_error_on_chaining`
- `t/unit/tasks/test_canvas.py::test_Signature::test_link`
- `t/unit/tasks/test_canvas.py::test_Signature::test_link_error`
- `t/unit/tasks/test_canvas.py::test_Signature::test_link_on_scalar`
- `t/unit/tasks/test_canvas.py::test_Signature::test_merge_immutable`
- `t/unit/tasks/test_canvas.py::test_Signature::test_merge_options__group_id[False]`
- `t/unit/tasks/test_canvas.py::test_Signature::test_merge_options__group_id[True]`
- `t/unit/tasks/test_canvas.py::test_Signature::test_merge_options__none`
- `t/unit/tasks/test_canvas.py::test_Signature::test_reduce`
- `t/unit/tasks/test_canvas.py::test_Signature::test_replace`
- `t/unit/tasks/test_canvas.py::test_Signature::test_set`
- `t/unit/tasks/test_canvas.py::test_Signature::test_set_immutable`
- `t/unit/tasks/test_canvas.py::test_Signature::test_signature_on_error_adds_error_callback`
- `t/unit/tasks/test_canvas.py::test_chain::test_accepts_generator_argument`
- `t/unit/tasks/test_canvas.py::test_chain::test_always_eager`
- `t/unit/tasks/test_canvas.py::test_chain::test_app_falls_back_to_default`
- `t/unit/tasks/test_canvas.py::test_chain::test_app_when_first_task_canvas_has_dict[chain]`
- `t/unit/tasks/test_canvas.py::test_chain::test_app_when_first_task_canvas_has_dict[group]`
- `t/unit/tasks/test_canvas.py::test_chain::test_app_when_first_task_is_chord`
- `t/unit/tasks/test_canvas.py::test_chain::test_append_to_empty_chain`
- `t/unit/tasks/test_canvas.py::test_chain::test_apply`
- `t/unit/tasks/test_canvas.py::test_chain::test_apply_async`
- `t/unit/tasks/test_canvas.py::test_chain::test_apply_async_empty_group_followed_by_empty_chain`
- `t/unit/tasks/test_canvas.py::test_chain::test_apply_async_in_another_thread_when_first_task_is_chord`
- `t/unit/tasks/test_canvas.py::test_chain::test_apply_async_when_first_task_canvas_has_dict[chain]`
