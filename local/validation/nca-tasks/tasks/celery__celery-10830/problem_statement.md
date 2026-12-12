Chord body will not be called if result_expires is too low
## Checklist
* [x] I have included the output of ``celery -A proj report`` in the issue.
      (if you are not able to do this, then at least specify the Celery
       version affected).

software -> celery:4.0.2 (latentcall) kombu:4.0.2 py:2.7.12
            billiard:3.5.0.2 redis:2.10.5
platform -> system:Linux arch:64bit, ELF imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:redis results:redis://localhost:6379/

BROKER_TRANSPORT_OPTIONS: {
    'fanout_patterns': True, 'fanout_prefix': True}
CELERY_TASK_COMPRESSION: 'gzip'
CELERY_RESULT_SERIALIZER: 'json'
CELERY_BROKER_URL: u'redis://localhost:6379//'
DEBUG_PROPAGATE_EXCEPTIONS: False
CELERY_ACCEPT_CONTENT: ['application/json']
CELERY_TIMEZONE: 'UTC'
CELERY_MESSAGE_COMPRESSION: 'gzip'
USE_TZ: True
CELERY_RESULT_BACKEND: u'redis://localhost:6379/'
CELERY_FLOWER_URL: 'http://localhost:5556'


* [x] I have verified that the issue exists against the `master` branch of Celery.
I do not have the time resource to test different versions of celery while at work. This project is at work and I have other things to do while worrying about callbacks not being queued/called. If I do get time to test on master, I will.

## Steps to reproduce
Run about 100 task header of a chord, with a callback. The chord is started through `.delay()`.
Usage is similar to what the docs have:
`chord((import_contact.s(c) for c in contacts), notify_complete.si(import_id)).apply_async()`. In my case, I do not use an immutable signature, and i pass many `kwargs` into the callback/body.


## Expected behavior
I expect that once my header has completed, that the callback will run.


## Actual behavior
Depending on how long the header tasks run for, the callback is not called. I'm still trying to figure out if it is a time or memory or other sort of issue. But, I wanted to get the issue created while I'm looking through it further.

It's also possible that it doesn't have to do with how long it takes at all. I'll try updating further.


