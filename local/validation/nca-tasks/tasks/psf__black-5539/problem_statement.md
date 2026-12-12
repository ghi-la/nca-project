Removal of redundant parenthesis causes surprising formatting
Using Black 21.9b0

**Describe the style change**

This code is successfully formatted and accepted by Black:
```python
assert name.rfc4514_string(
    {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
) == ("CommonName=Santa Claus,E=santa@northpole.fi")
#    ^                                             ^
```

The parenthesis on the last line are redundant and can be removed. I wouldn't expect the formatting to be changed by Black.

**However, with this input:**

```python
assert name.rfc4514_string(
    {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
) == "CommonName=Santa Claus,E=santa@northpole.fi"
```

**The result is**
```python
assert (
    name.rfc4514_string(
        {NameOID.COMMON_NAME: "CommonName", NameOID.EMAIL_ADDRESS: "E"}
    )
    == "CommonName=Santa Claus,E=santa@northpole.fi"
)
```

