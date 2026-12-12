> losing possible performance benefits? 

I don't believe in using synthetic benchmarks to, at least, compare architectural decisions for such software as Scrapy, so this slop is as good as any: https://github.com/wRAR/scrapy-reactor-benchmarks

```
== crawl wall time (wall); median of the runs ±relative stdev; Nx = ratio to 2.18.0/asyncio; * = the scenario's primary metric; ! = a run had problems
scenario            2.18.0/asyncio     2.18.0/default     2.18.0/uvloop  2.18.0/reactorless
*items_sync_c1          1.236s ±2%   2.057s ±1% 1.66x  1.165s ±1% 0.94x    1.252s ±2% 1.01x
*items_sync_c100        1.303s ±6%   1.999s ±1% 1.53x  1.252s ±3% 0.96x    1.339s ±8% 1.03x
*items_sync_c1000      1.604s ±33%  2.579s ±12% 1.61x  1.548s ±3% 0.97x    1.614s ±1% 1.01x
*items_async_c1         1.251s ±1%   2.062s ±1% 1.65x  1.179s ±4% 0.94x    1.259s ±2% 1.01x
*items_async_c100       1.287s ±2%   1.984s ±1% 1.54x  1.267s ±2% 0.98x    1.292s ±0% 1.00x
*items_async_c1000      1.570s ±1%   2.502s ±1% 1.59x  1.489s ±1% 0.95x    1.569s ±0% 1.00x
*http_small             2.490s ±2%   2.762s ±0% 1.11x  2.297s ±1% 0.92x    2.965s ±0% 1.19x
*http_large             0.718s ±2%   0.778s ±3% 1.08x  0.677s ±8% 0.94x    1.000s ±5% 1.39x
*https_small            2.684s ±1%   2.992s ±1% 1.11x  2.540s ±1% 0.95x    3.135s ±0% 1.17x
*https_large            0.958s ±4%   0.989s ±2% 1.03x  0.922s ±3% 0.96x    1.416s ±2% 1.48x
*http_small_parse       2.316s ±1%   3.042s ±0% 1.31x  2.245s ±0% 0.97x    2.527s ±1% 1.09x

== CPU time, user+sys (cpu); median of the runs ±relative stdev; Nx = ratio to 2.18.0/asyncio; * = the scenario's primary metric; ! = a run had problems
scenario            2.18.0/asyncio     2.18.0/default     2.18.0/uvloop  2.18.0/reactorless
 items_sync_c1          1.373s ±2%   2.191s ±1% 1.60x  1.310s ±1% 0.95x    1.403s ±2% 1.02x
 items_sync_c100        1.443s ±5%   2.142s ±1% 1.48x  1.395s ±3% 0.97x    1.476s ±7% 1.02x
 items_sync_c1000      1.742s ±32%  2.715s ±13% 1.56x  1.685s ±3% 0.97x    1.752s ±2% 1.01x
 items_async_c1         1.402s ±1%   2.198s ±1% 1.57x  1.315s ±4% 0.94x    1.393s ±1% 0.99x
 items_async_c100       1.421s ±1%   2.127s ±1% 1.50x  1.402s ±2% 0.99x    1.433s ±0% 1.01x
 items_async_c1000      1.707s ±1%   2.637s ±1% 1.54x  1.627s ±1% 0.95x    1.706s ±0% 1.00x
 http_small             2.621s ±2%   2.898s ±0% 1.11x  2.432s ±1% 0.93x    3.090s ±0% 1.18x
 http_large             0.851s ±3%   0.915s ±3% 1.07x  0.811s ±6% 0.95x    1.138s ±5% 1.34x
 https_small            2.819s ±1%   3.119s ±1% 1.11x  2.679s ±1% 0.95x    3.263s ±0% 1.16x
 https_large            1.088s ±3%   1.125s ±2% 1.03x  1.061s ±2% 0.98x    1.553s ±2% 1.43x
 http_small_parse       2.450s ±1%   3.173s ±0% 1.29x  2.381s ±0% 0.97x    2.656s ±1% 1.08x
```

(http/reactorless is httpx, the drops are worth investigating at some point)

> Losing some platform-specific reactors that are based on different polling mechanisms than AsyncioSelectorReactor?

As for this, it seems that both Twisted (see [this](https://docs.twisted.org/en/stable/core/howto/choosing-reactor.html) and [this](https://github.com/twisted/twisted/blob/9e9922df02ab8a57d4efb3af6756c7bc3353cd8c/src/twisted/internet/default.py#L28)) and asyncio (see [this](https://docs.python.org/3/library/asyncio-eventloop.html#event-loop-implementations) and [this](https://github.com/python/cpython/blob/c8ea8676d931a3b42a428123070628f9ba8390db/Lib/selectors.py#L592)) already use the best available polling API by default, with the exception of Windows IOCP (which is not used by default in Twisted because it's not ready and explicitly switched off by Scrapy in asyncio when using a reactor because Twisted can't use it), and in a vacuum I find it unlikely that someone would want e.g. `select` over `poll`.
Sounds good to me. And if we give it the regular deprecation treatment, that will give users a while to argue against the removal if they have a good reason.