Enable cache for --diff
**Is your feature request related to a problem? Please describe.**

Running black with `--diff` takes longer on big projects because this disables the cache. It is not clear why `--diff` disables the cache because the cache seems to remember which files do not need to be formatted (and therefore also would not need to show a diff).

**Describe the solution you'd like**

Use the cache also when `--diff` is used.

**Describe alternatives you've considered**

If just using the current cache is not feasible for `--diff`, the cache could be adjusted accordingly. However, it does not seem to be necessary.

**Additional context**

The cache seems to be disabled here:
https://github.com/psf/black/blob/master/black.py#L513
https://github.com/psf/black/blob/master/black.py#L579

Also the README mentions that diff disables the cache and would need to be adjusted if you agree to this change.
