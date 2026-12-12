Redundant parentheses around lists
Operating system: MacOS Mojave
Python version: 3.6.6
*Black* version: 18.9b0
Does also happen on master: did not test

Black normally removes redundant parentheses (e.g. `((1))` -> `1`) but this feature does not work for lists.

`([])` -> `([])` (instead of `[]`)
the same for using function notation
`(list())` -> `list()`


