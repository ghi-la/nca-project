This is a naive fix:
```diff
diff --git a/celery/backends/base.py b/celery/backends/base.py
index 74fce23c3..d4afe9320 100644
--- a/celery/backends/base.py
+++ b/celery/backends/base.py
@@ -188,7 +188,9 @@ class Backend:
                         # workaround to support tasks with bind=True executed as
                         # link errors. Otherwise retries can't be used
                         not isinstance(errback.type.__header__, partial) and
-                        arity_greater(errback.type.__header__, 1)
+                        arity_greater(
+                            errback.type.__header__, len(errback.args) + 1
+                        )
                 ):
                     errback(request, exc, traceback)
                 else:
 ```

but I suspect the logic may need to be a bit more complicated to catch edge cases. The arity check already handles situations where the errback takes varargs, so I think it's fine to assume new-style calling in that case.
Also worth noting that the new-style errback calling convention doesn't appear to be stated in the doco (AFAICT). Documenting it and removing the problematic synchronous get() in an old-style errback which is currently shown as an example should allow us to close #4099