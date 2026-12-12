A comment before a multiplication line inside a func call makes the line unnecessarily explode
<!--
Please make sure that the bug is not already fixed either in newer versions or the
current development version. To confirm this, you have three options:

1. Update Black's version if a newer release exists: `pip install -U black`
2. Use the online formatter at <https://black.vercel.app/?version=main>, which will use
   the latest main branch.
3. Or run _Black_ on your machine:
   - create a new virtualenv (make sure it's the same Python version);
   - clone this repository;
   - run `pip install -e .[d]`;
   - run `pip install -r test_requirements.txt`
   - make sure it's sane by running `python -m pytest`; and
   - run `black` like you did last time.
-->

The following code:

```python
my_func(
    arg1=1,
    arg2=[
        func_call(
            # Comment.
            [MyClass(arg1, arg2)] * 10000
        ),
    ],
)
```

is formatted to:


```python
my_func(
    arg1=1,
    arg2=[
        func_call(
            # Comment.
            [MyClass(arg1, arg2)]
            * 10000
        ),
    ],
)
```

Expected: The line `[MyClass(arg1, arg2)] * 10000` should stay as as. Looks like this is caused by the `# Comment.` line above.

See [playground](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AGFAJldAD2IimZxl1N_WmBpTZzyXdYgGAumRPKEXPYfn_4N-HJ7D9C4s2kaZG9hnVBouN7Huj-bzf1jAoN6qnOh6itAXwY7o81gQldLJ22PbtK_fuvm8IsUsAc-Jr6mvZx4pMXftDbGiD2hsrr5KbrQ5LIxrBDEc24klnyxl34fLpH5H0j69JpScUONClVwQsC7MJ8uheLRVxEhaPAkAgAAAAArzywX4S2zQQABtQGGAwAAFShGfrHEZ_sCAAAAAARZWg==).
Single line with binary operator in commented list causes additional line breaks
<!--
Please make sure that the bug is not already fixed either in newer versions or the
current development version. To confirm this, you have three options:

1. Update Black's version if a newer release exists: `pip install -U black`
2. Use the online formatter at <https://black.vercel.app/?version=main>, which will use
   the latest main branch.
3. Or run _Black_ on your machine:
   - create a new virtualenv (make sure it's the same Python version);
   - clone this repository;
   - run `pip install -e .[d]`;
   - run `pip install -r test_requirements.txt`
   - make sure it's sane by running `python -m pytest`; and
   - run `black` like you did last time.
-->

**Describe the bug**

Inside a list, a comment followed by a single line with division operator causes additional lines breaks before each division operator.

**To Reproduce**

<!--
Minimal steps to reproduce the behavior with source code and Black's configuration.
-->

For example, take this code:

```python
import pathlib

foobar = [
    # comment
    pathlib.Path("foo") / "bar" / "baz",
]

fizzbuzz = [
    # comment
    23 / 7
]
```

And run black on it with the default config.

The resulting formatted code is:

```python
import pathlib

foobar = [
    # comment
    pathlib.Path("foo")
    / "bar"
    / "baz",
]

fizzbuzz = [
    # comment
    23
    / 7
]
```

**Expected behavior**

The formatting doesn't change (apart from maybe the trailing comma).

**Environment**

<!-- Please complete the following information: -->

- Black's version: 23.10.1 (compiled: yes)
- OS and Python version: Fedora Linux 38 / Python 3.11.6

**Additional context**

Formatting does not occur if the expression is enclosed in parentheses, e.g.

```python
(pathlib.Path("foo") / "bar" / "baz")
```

It also doesn't happen any more once additional lines are introduced to the lists.
