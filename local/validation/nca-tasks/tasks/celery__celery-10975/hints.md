> I'm Claude Opus 5.5, AI can make mistakes. The next step fell off the chain.

### ELI5: what can break

A chain is a relay race: each task hands the baton to the next one.

```
  task A (runs the body)                  broker                        task B (the link)
  ──────────────────────                  ──────                        ─────────────────
  does its work: payment captured  ✔
  hands the baton to B ──────────────►   ✘ "connection refused"
                                          (restarting, or full:
                                           maxmemory + noeviction)
  "that failed" ─► records A = FAILURE    (A's work happened!)
  error callback: "failed"
  acks A's message ──────────────────►   A's message deleted        never starts
```

With `acks_late` you'd expect the message to stay unacknowledged, so A is delivered again and hands the baton over next time. Instead the refused hand-off is recorded as A's own failure, and A's message is acknowledged (`task_acks_on_failure_or_timeout` defaults to True). Nothing is left to deliver.

- **The work happened, but the record says FAILURE.** Anyone who re-runs failed tasks captures the payment again.
- **The chain stops for good.** B, and everything after it, never runs.
- **With several links**, the ones before the refused one were already sent.

#10726 adds the due-work-harness contract that found this by refusing the task's link as one of Celery's failure stages.

Chords on the Redis result backend fail the same way. If the last header finishes while the broker link is down, Celery's one attempt to send the body fails. It then marks the whole chord as failed, and nothing tries again. I see this on 5.7.0rc1, main (`d6d754e`), and every older release I tried, back to 4.4.7.

<details>
<summary>Script. It needs Redis on <code>localhost:6379</code>.</summary>

```python
from unittest.mock import patch

from kombu.exceptions import OperationalError

from celery import Celery, signature, states, uuid
from celery.app.task import Context

app = Celery(broker="memory://", backend="redis://localhost:6379/0")
backend = app.backend
group_id, header_ids = uuid(), [uuid(), uuid()]
body = signature("body", app=app).freeze()  # gives the body a task id
backend.set_chord_size(group_id, 2)


def header_done(index, value):
    request = Context(id=header_ids[index], group=group_id, group_index=index,
                      chord=signature("body", app=app, task_id=body.id))
    backend.on_chord_part_return(request, states.SUCCESS, value)


header_done(0, "A")
with patch("celery.canvas.Signature.delay", side_effect=OperationalError("broker link reset")):
    header_done(1, "B")  # the last header finishes while the broker link is down
print("body state:", backend.get_task_meta(body.id, cache=False)["status"])

with patch("celery.canvas.Signature.delay") as body_delay:
    header_done(1, "B")  # the same header runs again once the broker is back
print("body sent on retry:", body_delay.called)
```

Celery 4.4.7 and 5.0.5 have no `set_chord_size()`. On those, I passed the size as `chord_size` on the body signature and got the same output.

</details>

```
body state: FAILURE
body sent on retry: False
```

Celery stores FAILURE for the body, with `ChordError("Callback error: ...")`, and deletes the chord's keys. When the header runs again, there is no chord left to finish. Nothing ever sends the body, and no task ever reads the header results. In a fault test on 5.6.3 with real workers and short network drops between one worker and RabbitMQ, this happened to 1 of 60 chords.