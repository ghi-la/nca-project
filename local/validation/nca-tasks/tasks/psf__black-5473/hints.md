Heya, author of #3899 here.

The behaviour makes sense to me, since the type could also be long.
```python
class A:
    attr1: my_long_very_custom_type_bla_bla_bla = "111111111111111111111111111111111111111111111111111111"
```
makes sense to me to break, even if the string can't be fit inside the line length.

Can confirm I didn't explicitly think about this case - but am not surprised that this behavior got changed since it did mess around with line-wrapping and type hints. But I'm not really against this behavior getting reverted.
This is in the stable style now