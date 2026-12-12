We can't remove the comma; that would be a change in the AST and would break code.

```
>>> [1][0]
1
>>> [1][0,]
<stdin>:1: SyntaxWarning: list indices must be integers or slices, not tuple; perhaps you missed a comma?
Traceback (most recent call last):
  File "<stdin>", line 1, in <module>
TypeError: list indices must be integers or slices, not tuple
```

We could remove the parentheses, though.