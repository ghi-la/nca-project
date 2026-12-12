Black doesn't wrap functions with parameter comments
**Describe the bug**

If a line that exceeds the character limit has parameter comments, the function won't be moved to a new line inside parentheses.
Without parameter comments, Black will move the function inside parentheses.
Black should be consistent with these cases.

**To Reproduce**

For example, take this code:

```python
long_variable_name = long_function_name(
    arg1,
    # comment
    arg2,
)

long_variable_name = (
    long_function_name(
        arg1,
        arg2,
    )
)
```

And run it with these arguments:

```sh
$ black file.py --line-length 30
```

Nothing is changed.

**Expected behavior**

The first function should be placed within parentheses.

```python
long_variable_name = (
    long_function_name(
        arg1,
        # comment
        arg2,
    )
)
```

**Environment**

- Black's version: 22.3.0
- OS and Python version: Windows / Python3.10.4

Also tested on https://black.vercel.app/ on main[@f51e53](https://github.com/psf/black/commit/f51e53)

**Additional context**

[Code snippet on https://black.vercel.app/](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AFUAIVdAD2IimZxl1N_Wl9XM4HukrP-g39s-ct7gm44X4TEKzFl_PrcMuiee_QxALAkx24DaBXFFIE2-IfNKAuQ1DRCCI4lMXtHpFL_ZUzHhCUK9evZAimCnwsljqsr86vzvHc4OWdrqXf8iqetmzMf4IccOz9W979VNSz1vmYZsGWDm728nylV5GAAAAAA3iALWnDefzgAAaEB1QIAAOOiez6xxGf7AgAAAAAEWVo=)

