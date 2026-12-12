(🎁) Remove redundant parenthesis in `getitem`/indexing operator
Given:
```py
[][(1)]
[][(1,)]
[][(1,),]
[][(1, 2)]
[][(1, 2),]
```

# 😢 Current behavior
No modifications

# 😲 Desired behavior
```py
[][1]
[][1,]
[][(1,),]
[][1, 2]
[][(1, 2),]
```

