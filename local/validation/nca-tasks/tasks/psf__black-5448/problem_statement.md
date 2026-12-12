Trailing comma gives newline on wrong expressions
**Describe the bug**

Black in some cases put the wrong parts on separate lines when having a trailing comma.

For example this:

```python
assert foo(1, 2, 3,)[
    0
] == {'bar': 'baz'}
```

Expected result was something like:

```python
assert foo( 
   1,
   2,
   3,
)[0] == {'bar': 'baz'}
```

**To Reproduce**

Minimal example:
```python
a = [1,][2]()
b = [1,][2](3)
```

Expected:
```python
a = [
    1,
][2]()
b = [
    1,
][2](3)
```

Actual result:
```python
a = [
    1,
][2]()
b = [1,][
    2
](3)
```

**Environment**

- Black's version: 22.8.0 (and main)
- OS and Python version: Mac


