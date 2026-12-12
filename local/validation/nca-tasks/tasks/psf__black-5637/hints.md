Can I work on this? I think that one way to check if one of the sources (paths) passed to Black is root is checking the absolute path and compare it with its parent (aiming for a portable solution):

```python
if src.resolve() == src.resolve().parent:
    ...  # src is root
```

Then, adding a message and a proper flag (`--format-root`? `--accept-root`?) could complete this feature. Not sure if its necessary to compare `src` to home and display a similar warning:

```python
if src.resolve() == Path.home():
    ...  # src is home
```

Also, I'm guessing that this should return an exit code 1.

I'd prefer warning on root than erroring out so we wouldn't have to add yet another flag to disable the safeguard. I'm not against erroring out though. Checking if home was passed wouldn't hurt assuming it isn't complicated. 

I'd just be careful that the `resolve()` calls don't accidentally crash Black. We're careful to make sure a `resolve()` call erroring only causing the offending source entry to be skipped. https://github.com/psf/black/blob/d97b7898b34b67eb3c6839998920e17ac8c77908/src/black/files.py#L156-L182
I'd like to take this on. Current `main` still has no safeguard, and I couldn't find an open PR covering #2424. Before coding, I'd like to confirm this narrow behavior against the current source-discovery path:

- warn only when an explicitly supplied directory source safely resolves to a filesystem root;
- emit the warning on stderr, continue formatting, add no new flag, and leave the exit code unchanged;
- don't key the warning off `find_project_root()`, because an ordinary path outside a repository can make the discovered project root the filesystem root;
- catch `OSError` around the new resolution check so the warning cannot introduce a new crash;
- exclude stdin/`--stdin-filename` and leave home-directory handling out of this change.

Should the safety warning remain visible under `--quiet`? My inclination is yes, since otherwise the safeguard disappears exactly when it matters.