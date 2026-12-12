Hi, I'd like to work on this it's the same problem as discussion #8969 where @auvipy said 

> a draft PR would be welcome

#9720 fixed the missing request context in `task_failure` but tasks that hit a lost worker still get requeued with no limit.

My plan is option A from that discussion made opt-in: add a new setting (something like `task_retry_on_worker_lost` off by default). When it's on a lost worker goes through `retry()` instead of `reject(requeue=True)`, so `max_retries` applies. When it's off, nothing changes.

I'll open a draft PR for this.
