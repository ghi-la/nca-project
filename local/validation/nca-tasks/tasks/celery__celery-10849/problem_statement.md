signal "worker_process_init" not providing sender-name 
Hi,

referring to  issue #1972 --> i am facing a usecase where knowing the sender (or worker_pool_name) from which a process is started is needed to decide how the worker_process is initialized. Some workers are responsible for database I/O and need to know a global db_connection variable while others are only working with local information. Right now it is only possible to setup one prozess-initialization for all worker pools...

or am I missing a feature/function?

best regards

Fabian


