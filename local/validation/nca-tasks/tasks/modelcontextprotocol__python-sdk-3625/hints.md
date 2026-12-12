Hi @morluto  I reproduced this on current main. The cancellation event already exists on DispatchContext, but _make_context() doesn't pass it to ServerRequestContext, so tools can't access it.

I put together #3390 to pass through the same event and expose ctx.cancel_requested. All 168 tests in test_server.py pass. Would this approach work for the public Context API?

AI-assisted. I reviewed the changes and ran the tests myself.  :))