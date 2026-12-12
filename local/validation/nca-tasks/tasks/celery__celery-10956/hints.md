Hello,
we witnessed the same issue on our side. We had to re-implement polling in order to have a consistent behavior.

```
while not async_res.ready():
            sleep(interval)
            if timeout and time() - start > timeout:
                raise TimeoutError
return async_res.get(propagate=propagate)
```

Any news on this issue ? On version 3.X we never had any issue of this kind.
I'm experiencing the same issue. https://github.com/celery/celery/issues/5040

Saw this as well, although it's certainly more like a race condition where we couldn't reliably reproduce it locally. We did have see it sometimes using a docker-compose file (slightly modified since we have separate worker and requestor nodes) that looks something like:

```yaml
version: '3'
services:
    rabbitmq:
        image: rabbitmq:3.6-alpine
        ports:
            - "5672"
        networks:
            - messaging

    redis:
        image: redis:3-alpine
        ports:
            - "6379"
        networks:
            - messaging

    uut:
        image: <your testing image>
        depends_on:
            - rabbitmq
            - redis
        networks:
            - messaging
        environment:
            - CELERY_BROKER=amqp://guest:guest@rabbitmq:5672
            - CELERY_RESULT_BACKEND=redis://redis:6379/0

networks:
    messaging:
```

(Fill in the unit under test (uut) image above, or change it to build a Docker image). Larger executions, e.g. with 10 tasks taking ~5-10s each, was pretty reliably reproducing the problem, so hopefully that can be helpful for reproducing the bug. The comment above (https://github.com/celery/celery/issues/4925#issuecomment-410233096) did help us work around the issue for now.
Maybe #5040 is a duplicate, but I commented there and found this issue there. Maybe the Redis backend is the culprit.
anyone with a proper test case?
The problem is with Redis as a results backend, and the use of pub-sub to track successful completion of tasks. The first task in the `group` often doesn't get fully subscribed to. So when the task complete's it's not counted.

The `barrier` datastructure counts promises to know when everything is completed, at least for async based backends, and with the first task being missed. 

Each tasks goes two rounds of subscribing then unsubscribing. A regular task does sub-unsub-sub-WAIT-unsub-unsub. However, when the issue occurs, the first task goes through sub-unsub
@auvipy will try to create one. It's a troublesome bug -- I suspect that there is a timing/synchronisation aspect to it as well.
Sorry, if anyone can step up and create a proper test case, that would be appreciated.
I guess the test case is already attached?
def test_add_with_group():
    """test add task from the tutorial as a group
    """
    for i in range(100):
        print(f'Runnint test {i}')
        add1 = add.s(1, 2)
        add2 = add.s(3, 4)
        g = group(add1, add2)()
        print(f'GroupTasks:{g} sent!')
        r = g.get()
        print(r)
@auvipy you asked for a test case, no?
yes but later check there is already one :dagger: 
Neither `asynresult.ready()` nor `asynresult.successful()` ever returns True for me. I just get stuck in the loop until timeout. I have verified that the tasks do indeed succeed.
Using `apply` instead of `apply_async` obviously works fine.

Any ideas? Using Celery 4.3.0
@fdemmer  the only current work around is to wait on each task iteratively till they are all done -- ie. pretend the 'group' construct is just a collection of tasks.
Hi guys, it's been a month now... any updates? This really breaks the workflows as of now.
Hi guys has this been resolved? Can we confirm that this issue only presents when using redis for the backend?
@kirkjules I chased this issue for several hours.. I'm pretty confident it's a Redis only problem... and it's only because the code switched to using PUB/SUB on Redis. As far as I can tell, this is still an issue.

Anyone looking to take a bounty on this bug?
We have a more pressing issue with Redis at the moment.
Please stand by or attempt to resolve this issue and provide us with a PR.
+1 on this issue, causing gridlocks on our backend
Please avoid +1s.
The issue reactions like :+1: are there for a reason.
Any updates on this? We are using a Redis backend and I am seeing this issue. Please suggest workarounds/fixes
Unfortunately, none of the maintainers had the time or need to fix this issue.
If you can, please help us debug the problem.