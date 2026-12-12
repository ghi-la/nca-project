Python works fine with cyclic references, as it uses GC, not only reference counting. The memory is eventually released. But that's a good catch; I wonder what's the performance overhead of using a weak ref here.
@kmike It's strange i tried python GC manually like "gc.collect()", but it still failed to collect response data. Anyway, if the performance is OK, weak ref is a good choice.

Thanks!
@netcaf, @kmike I got the same issue, I have 150K requests, and the spider is killed after running 4 mins. I finally find it is because the response data not released. So how to solve this problem?
And the super weird thing is, if I store the url links into a dict, it can run over 1hour, but still not finished with no reason??? But if I put them in a list like you, it just be killed by the system after 4 mins because of memory leak....?
I cannot think of a proper fix here. In #6430 I went with forcing collection for that reason. Shall we just close this?