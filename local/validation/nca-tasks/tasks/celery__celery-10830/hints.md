If you could verify this again on top of latest master plz ping me to reopen
My new leading hypothesis is that this is related to my project's use of `result_expires`. We used to have this set at 60 seconds, and now we have it at 10 seconds.

Tonight I decided to revisit this (we're using celery `4.2.0`). There are a few workflows that would benefit us from having this work _all_ of the time; we've been hesitant to utilize the `chord` because we were having issues with it running the body all the time.

Now, if we have, say, 1 task, and we have a header of 2 of them being called (say `add` each), and then let the body also be an `add`, if we lower the result expire to 1 second, and also include a `time.sleep(2)` in the `add` implementation, I've never seen the `body` task run.

Playing with the result expires and the "task time" (fake long task with a time.sleep) seems like the culprit.

There is documentation around result expires, however, if this is the issue for the `redis` backend, then the docs should warn against setting a low task expire results time, in the case of a `chord`.

At this point, I'm fairly confident that this is the bug.
Below is the section of code which introduces the notion of the adjusted completed task count.
When I add more logs around the readycount vs total (chord_size), and when I see the issue rear its head, its because it never reaches the `total`. You'll note the `self.expires`
```        with client.pipeline() as pipe:
            _, readycount, totaldiff, _, _ = pipe \
                .rpush(jkey, self.encode([1, tid, state, result])) \
                .llen(jkey) \
                .get(tkey) \
                .expire(jkey, self.expires) \
                .expire(tkey, self.expires) \
                .execute()
```

And `self.expires` gets its value from:
```    def prepare_expires(self, value, type=None):
        if value is None:
            value = self.app.conf.result_expires
        if isinstance(value, timedelta):
            value = value.total_seconds()
        if value is not None and type:
            return type(value)
        return value
```


So, I wonder, should the tkey and jkey be honoring the result expires (or at least, the one set in the config, as opposed to the `day` default)? Is there any harm in having it be no less than 1 day, or perhaps, making it its own setting?

Or, is this really just a documentation update to help users?
@auvipy please see above.
Would it be possible to have a per-task (possibly even on `chord`, too) result expires setting? My team would be very interested in that usage.

We don't care about most of the results of our task runs (in practice), but we don't necessarily wish to always use `ignore_result`, especially if we need the task result around at least briefly but we forget about the global setting.
> Would it be possible to have a per-task (possibly even on `chord`, too) result expires setting? My team would be very interested in that usage.
> 
> We don't care about most of the results of our task runs (in practice), but we don't necessarily wish to always use `ignore_result`, especially if we need the task result around at least briefly but we forget about the global setting.

when you have time can you revisit the current codes & share your current consensus on that? we can dig further based on your finding. I know it so old & sorry for taking so long to reply.
This still reproduces on 5.6.3 with the Redis backend. A chord of three tasks that each sleep 3 seconds, on a single worker with `result_expires=1`, never runs its body. With `result_expires=60` it runs.

The cause looks like `on_chord_part_return`: each finished header task resets the chord's `.j`, `.t` and `.s` keys to expire after `result_expires`. If the gap between two header tasks finishing is longer than that, the keys are gone and the body never fires. `main` has the same code.

One narrow fix would be to keep those keys until the body is sent. They're already deleted at that point, so no expiry is needed while the chord is open. Another option is a separate expiry for chord keys. Would either be welcome? Happy to send a PR with tests.
can you reproduce with v5.7.0b1?
Yes, it still reproduces on 5.7.0b1 with the same chord setup. I can send a PR.