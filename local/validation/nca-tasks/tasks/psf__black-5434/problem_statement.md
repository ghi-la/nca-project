string_processing: Error when re-flowing implicitly concatenated r-strings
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

Trying to format the following input ([playground](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4ABzAE9dAD2IimZxl1N_WlbxpEdAHHbQQCA9z0MPJOXv5O1g1hm2lu7BSR0wvSGjWfn_HWJRU8n9ho5YATiAq6l7AZf1O9lD9ZR2CC2eJ0uoT5MmCgAAANCQ26cKfyqAAAFrdGKy5_EftvN9AQAAAAAEWVo=)) with `black -l 1 --preview` leads to an error:

```python
dict(a=r' ' r'')
```

```
$ black -l 1 --preview foo.py 
error: cannot format foo.py: Cannot parse: 5:4:     r""

Oh no! 💥 💔 💥
1 file failed to reformat.
```

Some additional variants that lead to the same error:

```python
dict(a=r' ' '')
dict(a=r' ' " ")
```

The error does not appear if `--preview` is not used. The file is formatted correctly in that case.

**Environment**

<!-- Please complete the following information: -->

- Black's version: 23.7.0 (compiled: yes)
- OS and Python version: Python 3.8.18 on macOS 12.6.8 (Apple Silicon)

Also fails in the playground using the current `main` version (see above).

