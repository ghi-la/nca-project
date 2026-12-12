Additionally, it would be useful to decouple the task metadata TTL from the result TTL.

I'd like to keep the result around for multiple days, but the task metadata (in particular snapshotted user tokens) should live only the length of the task.
Picking this up. Quick design check before I open a PR:

**Problem as I read it:** `DocketSettings` already exposes `name`, `url`, `concurrency`, `redelivery_timeout`, `reconnection_delay`, and `minimum_check_interval`, but the one knob that actually matters for long tasks — how long completed results stick around in Redis — isn't exposed. So an operator running a 2-hour task literally cannot retrieve the result via the FastMCP-supported config surface; they'd have to subclass or monkey-patch.

**Fix:**
- Add `execution_ttl: timedelta` to `DocketSettings` (`src/fastmcp/settings.py`), defaulting to `timedelta(minutes=15)`. That's the same default `Docket(...)` itself uses, so behavior at default is unchanged.
- Pass `execution_ttl=settings.docket.execution_ttl` into the `Docket(...)` constructor in `_docket_lifespan` (`src/fastmcp/server/mixins/lifespan.py`), next to the existing `name` and `url` kwargs.
- Add a row to the Tasks (Docket) table in `docs/more/settings.mdx` with the `FASTMCP_DOCKET_EXECUTION_TTL` env var (and the `__` nested-delimiter caveat for `.env` files is already covered by the existing warning at the top of that section).

**Tests** (`tests/server/test_server_docket.py`):
1. `test_execution_ttl_default_matches_docket_default` — locks the 15m default in.
2. `test_execution_ttl_reads_from_env` — `FASTMCP_DOCKET_EXECUTION_TTL=PT45M` parses to `timedelta(minutes=45)` via pydantic-settings.
3. `test_execution_ttl_setting_flows_to_docket` — uses `temporary_settings(docket__execution_ttl=timedelta(minutes=42))` and asserts the live `Docket` instance reports `42 * 60` seconds for `execution_ttl.total_seconds()`. End-to-end through the lifespan.

All 12 tests in `test_server_docket.py` pass; ruff check + ruff format clean.

One naming question: I went with `execution_ttl` to match Docket's own kwarg name. Happy to rename to `result_ttl` or similar if you'd prefer the FastMCP-side name to describe the user-facing concept (result retention) rather than mirror the upstream library term. Let me know.
