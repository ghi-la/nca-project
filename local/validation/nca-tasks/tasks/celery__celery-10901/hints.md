so it is also reproduces on celery v5.7.0rc1 too?
Yes, it reproduces on v5.7.0rc1. I re-ran the repro from the issue against the released packages from PyPI, each in a clean virtualenv (Python 3.12.13):

| Celery                    | `hub.timer.clear()` in `asynloop`  | Hard time limit fires after reconnect |
|---------------------------|------------------------------------|---------------------------------------|
| 5.6.2 (kombu 5.6.2)       | no                                 |yes                                |
| 5.6.3                     | yes (backport a989e8cf8 of #10218) |  no                                 |
| 5.7.0rc1 (kombu 5.7.0rc1) | yes (c38600d42)                    |  no                                 |
| `main` @ 0731c053b        | yes                                |  no                                 |

On 5.7.0rc1:

```
timer entries before reconnect: 1
asynloop raised: connection reset by broker -> consumer will reconnect
timer entries after reconnect: 0
hard time limit fired? NO - task can run forever
```

On 5.6.2, before the change:

```
timer entries before reconnect: 1
asynloop raised: connection reset by broker -> consumer will reconnect
timer entries after reconnect: 1
hard time limit fired? ['HARD TIMEOUT -> kill child']
```

One correction to my original report: I said 5.6.x wasn't affected, but #10218 was backported, so **5.6.3 is affected as well**. 5.6.2 is the last good release.

I'd be happy to open a PR before 5.7.0 final. My plan is to cancel only the timer entries the consumer/transport registers (the `maybe_restore_messages` entries #10218 was fixing) instead of clearing the shared worker timer. I'd add a regression test that pool time-limit entries survive an `asynloop` connection error, so the #10205 fix keeps working. Does that approach sound good to you?
PR welcome