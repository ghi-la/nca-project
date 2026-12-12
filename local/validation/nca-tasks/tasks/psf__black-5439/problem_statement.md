Newlines between classes do not get added when the last method of one ends with ellipses
**Describe the style change**

<!-- A clear and concise description of how the style can be
improved. -->
Add two newlines between classes

**Examples in the current _Black_ style**

<!-- Think of some short code snippets that show
how the current _Black_ style is not great: -->

```python
class Foo:
    def test(): ...
class Bar:
    pass
```

**Desired style**

<!-- How do you think _Black_ should format the above snippets: -->

```python
class Foo:
    def test(): ...


class Bar:
    pass
```

**Additional context**

<!-- Add any other context about the problem here. -->
`black` version
```
black, 24.4.2 (compiled: yes)
Python (CPython) 3.12.4
```
