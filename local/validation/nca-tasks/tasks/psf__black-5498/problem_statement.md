Addition of type ignore causes undesirable splitting on another line
This is the original version of the code:

[Playground](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AFlAI1dAD2IimZxl1N_WlbvK5V-4TOOTEdOqAzokKcIiCYE4SkA8_BWwcuAEjZSCkicnQDow8pXx7hp-LE-DxjWNNechA1T_CODnwNkpQimr37VUPG6qmhTn-3CvimV1uyH3mVBjMo-f6FgiL3D1IoqQBNizFKgjNcMr0ZH5A_d6K7QZ5AuqsB7cVXzIS3rupF_AwAAAACwUmG9N3_IcAABqQHmAgAAwXe2MLHEZ_sCAAAAAARZWg==)
```
def one():
    def two():
        def three():
            _zzzzzzz_zzzz_zzzz_zzzz(
                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(
                    "zzzzzzz_zzzz_zzz"
                )[0]
            )
```
Black is quite content with this.

However, if you add a `# type: ignore` on line 5:

[Playground](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4AF1AJpdAD2IimZxl1N_WlbvK5V-4TOOTEdOqAzokKcIiCYE4SkA8_BWwcuAEjZSCkicnQDo9Dh3IGeGxoicckyOJzGKmdFYtXPQnfK6biGjP71vfCrzpduGMpSfk_6Pllfg6_Y9nU6ZN-MYPAxncmnJY-BqGEWvvL80hXLMWR9hj3jTnv_gIVmJlU7XGNtZdMG5WK6mDctoN1ofKObg-KAAAADBjLlfLX5xZwABtgH2AgAAEJAvkrHEZ_sCAAAAAARZWg==)
```
def one():
    def two():
        def three():
            _zzzzzzz_zzzz_zzzz_zzzz(
                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
                    "zzzzzzz_zzzz_zzz"
                )[0]
            )
```
Black suddenly wants to split line 7:
```
def one():
    def two():
        def three():
            _zzzzzzz_zzzz_zzzz_zzzz(
                zzz.getZZZZZZZZZZZZZZZZZ("zzz_zzz_zzzz_zzzz")[0].getZZZZZZZZZZZZZZZZZ(  # type: ignore
                    "zzzzzzz_zzzz_zzz"
                )[
                    0
                ]
            )
```
