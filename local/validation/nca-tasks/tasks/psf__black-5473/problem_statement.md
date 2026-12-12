Wraps long unbreakable strings differently based on whether the LHS has an annotation
**Black v23.10.0**

[Playground link](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AGlAHRdAD2IimZxl1N_WlXnON2nzNApqtITJJdiOCTp9_ohCQ4BOF2vUYgGCjaY6Nw-FJV40LzIZD6pNV_FERMdkFd5CpUqPIKFNJJJhqesoDrzUO5pTAVmFTkq_Ig7jBm1dpA50gBHa2_JfPyEAlB4ELVtjUSqb3kAAFc1rrzBK5UQAAGQAaYDAACuExWJscRn-wIAAAAABFla)

## Options

`--line-length=88`
`--safe`
`--preview`

## Input

```python
class A:
    attr1: str = 'this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long'
    attr2 = 'this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long'

```

## Output

```python
class A:
    attr1: str = (
        "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
    )
    attr2 = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"

```

## Expected

```python
class A:
    attr1: str = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
    attr2 = "this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long_this_is_very_very_long"
```

Since the string wrapped in parens still can't fit in the line-length, Black won't wrap.

Did a git-bisect and this behavior was introduced in #3899, and it doesn't seem to be an intentional change from that PR.
