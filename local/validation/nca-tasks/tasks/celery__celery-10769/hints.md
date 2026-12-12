I've also pushed a branch with some (failling) unittest showing the issue: https://github.com/PierreF/celery/tree/dst-unittest

I didn't continued on a way to a fix because:
* Since Europe may stop DST change in 2021 and this issue seems to only happen on DST ends (whose next occurrence happen in 1 year), this is a low priority issue for my needs.
* the issue is not simple at all... DST is a pain :( Some example of issue I see
   * When `crontab(hour=2, minute=20)` should run during DST end ? At 2:20 CEST *and* 2:20 CET ? (they are not the same time, there is 1 hour between them)
   * Replacing hour (as in `last_run_at.replace(hour=2)`) could be wrong. 2020-03-29 02:10 is invalid for Europe/Paris time (DST start this day, so the minute after 2020-03-29 01:59 CET is 2020-03-29 03:00 CET).
   * I fear the function `remaining_delta` need rework, as it compare hour/minute without the timezone which seems wrong when DST change.

To workaround DST issues in general it is advised to use UTC if possible in production.

I am not a celery maintainer, but I guess the way forward would be to use `tzinfo.dst()` celery could store the last run information together with a dst-offset to calculate the actual last run even if the dst changes between the runs.
If you can, please provide a fix for this in the form of a PR.
If not, we'll get to it when we will.
I faced with the same issue.
Any update on this?
waiting for your contribution
This issue just bit us this morning with the shift in the US.
@mfonville 
> To workaround DST issues in general it is advised to use UTC if possible in production.

Can you unpack that?

We have some tasks configured as 
```
"schedule": dt.timedelta(minutes=1),
```
that also didn't run.  They don't have a timezone listed.

Given the bug, I suppose it's pretty obvious why these kinds didn't run.
```
minute=0, hour="*", tz=ZoneInfo(tz.US_CENTRAL)
```
Note that we _do_ have Celery set to UTC
```
CELERY_TIMEZONE = values.Value("UTC")
```
can you guys check this PR please? https://github.com/celery/celery/pull/7901 seems somehow related
I still produce the bug when using https://github.com/PierreF/celery-dst-issue on DST end (summer to winter, around October)