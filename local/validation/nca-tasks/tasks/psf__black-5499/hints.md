Can I help out with the issue ?
Sure, PRs are welcome.
Ignoring the cache leads to problems with unstable output, #1629 :
```
$ cat pppp.py 
class Pppp(object):
    def __str__(self):
        return '%s; xxxxxx=%s, xxxxxxxx=%s, xxxxxxx=%s, xxxxxxxxxx=%s, xxxxxxxxxx=%s, xxxxxxxxxxxx=%s' % (
            "yyyyyyyyyyyyyyyyyyyyy", "yyyyyyyyy", "yyyyyyyyyyyy", "yyyyyyyyyy", "y", "y", "yyyyyyyyyyyyyyy")

$ black --version
black, version 20.8b1

$ black pppp.py 
error: cannot format pppp.py: INTERNAL ERROR: Black produced different code on the second pass of the formatter. [..]
Oh no! 💥 💔 💥
1 file failed to reformat.

$ black --fast pppp.py 
reformatted pppp.py
All done! ✨ 🍰 ✨

$ black --fast pppp.py 
All done! ✨ 🍰 ✨
1 file left unchanged.

$ black pppp.py 
All done! ✨ 🍰 ✨
1 file left unchanged.

$ black --check pppp.py 
All done! ✨ 🍰 ✨
1 file would be left unchanged.

$ black --diff pppp.py 
--- pppp.py     2020-10-22 10:19:28.762803 +0000
+++ pppp.py     2020-10-22 10:19:44.637320 +0000
@@ -1,14 +1,11 @@
 class Pppp(object):
     def __str__(self):
-        return (
-            "%s; xxxxxx=%s, xxxxxxxx=%s, xxxxxxx=%s, xxxxxxxxxx=%s, xxxxxxxxxx=%s, xxxxxxxxxxxx=%s"
-            % (
-                "yyyyyyyyyyyyyyyyyyyyy",
-                "yyyyyyyyy",
-                "yyyyyyyyyyyy",
-                "yyyyyyyyyy",
-                "y",
-                "y",
-                "yyyyyyyyyyyyyyy",
-            )
+        return "%s; xxxxxx=%s, xxxxxxxx=%s, xxxxxxx=%s, xxxxxxxxxx=%s, xxxxxxxxxx=%s, xxxxxxxxxxxx=%s" % (
+            "yyyyyyyyyyyyyyyyyyyyy",
+            "yyyyyyyyy",
+            "yyyyyyyyyyyy",
+            "yyyyyyyyyy",
+            "y",
+            "y",
+            "yyyyyyyyyyyyyyy",
         )
would reformat pppp.py
All done! ✨ 🍰 ✨
1 file would be reformatted.

$ rm ~/.cache/black/20.8b1/cache.-.88.1.0.pickle 

$ black pppp.py 
reformatted pppp.py
All done! ✨ 🍰 ✨
1 file reformatted.

$ black --diff pppp.py 
All done! ✨ 🍰 ✨
1 file would be left unchanged.
```

`black --diff` should not do anything if `black --check` passes.
