Should Black have an opinion about sequence pattern matching syntax?
**Describe the style change**

<!-- A clear and concise description of how the style can be
improved. -->

In structural pattern matching, for sequence patterns, you can use either parenthesis, brackets, or just comma separated items.

**Examples in the current _Black_ style**

<!-- Think of some short code snippets that show
how the current _Black_ style is not great: -->

Currently Black doesn't have an opinion and you can use any of them:

```python
match actions:
    case ["help", "bracket"]:
        print("use brackets")
    case ("help", "paren"):
        print("use parens")
    case "help", "comma":
        print("just use comma")
    # And for single items:
    case ["exit"]:
        print("bracket exit")
    case ("exit",):
        print("paren exit")
    case "exit",:
        print("naked exit")
```

See [playground](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AH4ANVdAD2IimZxl1N_WmBasjhgIo_mk70rY7sgLapDaz64ijLOWEriNNCOaBZKGPhNVuK6gr-eqHR4zXJFlGVcNV0_ipWlEQtpwM6_W647CH_FIe30Z_p1dZ30R_frXRp2Gp1aeJ-jsmOYXYhArNsugJAxO3EYfYjQ0JuVJn6FebhPkNHbrsARY5ExLJ-y6x0IFlKhXw8vE0yTpUWU4DcKU0oYfcmNig4cWej5sUCaanf9cDpGCnRnzzNAC5DmBiIhNB1T1614hmgAea4qEaFFJW9YKZ-y6NOr7gAAAADTmgdTBzjqngAB8QH5AwAApdDT2bHEZ_sCAAAAAARZWg==).

**Desired style**

At minimum, for single item sequences, Black should change `case "exit",:` to `case ("exit",):` (or `case ["exit"]:`), just like single item tuples.

_Maybe_ Black should also add brackets or parenthesis when they aren't used.

Does any team/project/community have their own preferences over parenthesis v.s. brackets?

<!-- Add any other context about the problem here. -->

