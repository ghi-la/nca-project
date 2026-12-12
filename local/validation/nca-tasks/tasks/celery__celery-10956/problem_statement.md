Unstable group workflow feature. 
## Checklist
software -> celery:4.2.0 (windowlicker) kombu:4.2.1 py:3.6.3
            billiard:3.5.0.4 py-amqp:2.3.2
platform -> system:Linux arch:64bit imp:CPython
loader   -> celery.loaders.app.AppLoader
settings -> transport:amqp results:redis://127.0.0.1:6379/

BROKER_URL: 'amqp://guest:********@127.0.0.1:5672//'
CELERY_ACCEPT_CONTENT: ['json']
CELERY_RESULT_BACKEND: 'redis://127.0.0.1:6379/'
CELERY_RESULT_SERIALIZER: 'json'
CELERY_TASK_PROTOCOL: 2
CELERY_TASK_SERIALIZER: 'json'
os: <module 'os' from '/home/ehengao/miniconda3/envs/nia-dcs/lib/python3.6/os.py'>
CELERY_INCLUDE: ['nia_dcs.ccwp.tasks']

* [x] I have verified that the issue exists against the `master` branch of Celery.
yes

## Steps to reproduce
Run following test


```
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
```

## Expected behavior
Task would pass every time. (randomly not always happen)

## Actual behavior
Task some time blocked and causing pytest in continues integration never returns. After doing some digging into the celery code. noticed that things randomly happen when the AsyncResult.**del** triggered somehow to delete RedisBacken._pending_result before the result is adding to the ResultConsumer.buckets causing the GroupResult still waiting for one of the task to finish.


