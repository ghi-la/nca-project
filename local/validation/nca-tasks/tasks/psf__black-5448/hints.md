I'll take a look at the issue. It also comes up for me in Python 3.8 (Windows) on Black 22.10.0
Draft Pull request at #3377 
Is this related to #4254?
Note that Black now correctly splits after the trailing comma, but still splits inside the indexer - [playground link](https://black.vercel.app/?version=main&state=_Td6WFoAAATm1rRGAgAhARYAAAB0L-Wj4ADRAIddAD2IimZxl1N_WlOfrjruZ98Lq_v-kiGKfmyZm9pOPq2v7PM5Wc2RHJHMxe9n_hSYbhxoxKCYZM33C0edxFdyDYKE6SKWUwYduhpCV-MOM065BcAy6FTLjBjnMozYuhLIhJKbaz7xi3MJDXwUeeT3FdDjSdGCbUP87bb3fhVHOxRIAOqzPAdshAAAEIYfCZmgYssAAaMB0gEAAAiFIuyxxGf7AgAAAAAEWVo=)