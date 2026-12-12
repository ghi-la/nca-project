Same for strings: `(",").join(some_names)` does not get formatted to `",".join(some_names)`.
Another example:

```
foo(arg1=1, arg2=(
    "hello\n"
    "world"
))

bar(arg1=1, arg2=(
    "spam"
))
```

reformats with some strange choices

```
foo(arg1=1, arg2=("hello\n" "world"))

bar(arg1=1, arg2=("spam"))
```
The suggestions in the original post and also the second post are IMO reasonable to implement. So unless they are technical reasons, I doubt a PR implementing this would be rejected.

wimglenn's case is covered by https://github.com/psf/black/issues/1123.  
the OP issue seems to be resolved.
At least not in main: [playground](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4ABTADhdAD2IimZxl1N_WhQwmFWvHu-CW4bj3VyTMchYmPZ7avKwLVQHsSEPba4QKfNNBMYB7Rhwl1Lxt2YkAAf5Yso7uH1_AAFUVJa4V5IftvN9AQAAAAAEWVo=)
> At least not in main: [playground](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4ABTADhdAD2IimZxl1N_WhQwmFWvHu-CW4bj3VyTMchYmPZ7avKwLVQHsSEPba4QKfNNBMYB7Rhwl1Lxt2YkAAf5Yso7uH1_AAFUVJa4V5IftvN9AQAAAAAEWVo=)

They are on [v22.1.0](https://github.com/jpadilla/black-playground/blob/2cee98c38ba80dae4f082bd6905c13688fc3adfb/api/Pipfile.lock#L46)
I meant that the original issue isn't fixed in main, nor in 22.1.0.