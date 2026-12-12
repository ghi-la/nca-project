MetaCopyDetectionMiddleware warns on requests created by get_retry_request()
`get_retry_request()` is meant to be called from spider callbacks, but `MetaCopyDetectionMiddleware` warns that the spider “copied” response.meta: ['cache_timestamp', 'download_latency', 'retry_times'].
