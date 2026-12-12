`hex_codes_in_unicode_sequences`: restrictions around f-strings are too strict
I had this idea while reading #4522. This probably shouldn't block `hex_codes_in_unicode_sequences` from being stabilized since it is an edge case, but would be nice to have.

[playground link](https://black.vercel.app/?version=stable&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4ACPAFZdAD2IimZxl1N_WlkB95OWvLdov0ZQYddzZLl6BtM2FbT4yN6RC3ls7pwPvQE1kuvZpv0aqwohuOMNyZKCm9NwCs--GhrYoc8MgloQwt1yWnV9rQIIJONAAAAAvoW4Do9Q870AAXKQAQAAAGI4BeyxxGf7AgAAAAAEWVo=) Currently, `f"{'\xFF'}"` does not get formatted. It should be formattable to `f"{'\xff'}"`.

Note that any changes here have to be careful of f-string debug statements. This formatting would not have any effect since `\xXX` is resolved in the string literal before the formatting output happens 
```pycon
>>> f"{'\xFF'=}"
"'ÿ'='ÿ'"
>>> f"{'\xff'=}"
"'ÿ'='ÿ'"
```
but if there is ever a situation where the formatting is applied when the escape isn't resolved, then the behavior would change observably.
