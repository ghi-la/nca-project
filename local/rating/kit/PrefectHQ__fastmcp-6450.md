# PrefectHQ__fastmcp-6450

- repo: `PrefectHQ/fastmcp`, created: 2026-11-11, base_commit: `ef43d5deb824`
- PR: https://github.com/PrefectHQ/fastmcp/pull/6450
- issue: https://github.com/PrefectHQ/fastmcp/issues/5236
- FAIL_TO_PASS: 8 tests, PASS_TO_PASS: 37 tests, collection_error: **no**

## 1. Issue (what the agent sees)

completion/complete returns suggestions for resource templates hidden by AuthMiddleware or disable()
### What happened?

A `completion/complete` request for a resource template that the caller cannot see still runs the completion handler and returns its suggestions. In the example, `AuthMiddleware` denies everything: `list_resource_templates()` returns `[]` and reads are rejected, yet completion for `notes://{path}` returns the handler's values. The same happens when the template is hidden with `mcp.disable(...)`.

I expected completion for a hidden or unauthorized reference to behave like an unknown one (an empty completion). The MCP spec's completion page says implementations MUST "control access to sensitive suggestions" and "prevent completion-based information disclosure" ([2026-07-28, Security](https://modelcontextprotocol.io/specification/2026-07-28/server/utilities/completion)).

### Example Code

```python
import asyncio
from fastmcp import FastMCP, Client
from fastmcp.server.middleware import AuthMiddleware
from mcp_types import ResourceTemplateReference

mcp = FastMCP(middleware=[AuthMiddleware(auth=lambda ctx: False)])  # deny everything

@mcp.resource("notes://{path}")
def note(path: str) -> str:
    return path

@mcp.completion
def complete(ref, argument, context):
    return ["private/salary.md", "private/medical.md"]

async def demo():
    async with Client(mcp) as client:
        print("templates:", await client.list_resource_templates())  # []
        ref = ResourceTemplateReference(uri="notes://{path}")
        result = await client.complete(ref, {"name": "path", "value": ""})
        print("completion:", result.values)  # suggestions still returned

asyncio.run(demo())
```

Output:

```
templates: []
completion: ['private/salary.md', 'private/medical.md']
```

### Version Information

```
FastMCP version: 4.0.5
MCP version:     2.2.0
Python version:  3.13.7
Platform:        Linux x86_64 (glibc 2.39)
```
Also reproduced on 4.0.0; the relevant code is unchanged on main (c6165d9).


🤖 Generated with [Claude Code](https://claude.com/claude-code)

## 2. Gold patch

```diff
diff --git a/fastmcp_slim/fastmcp/server/middleware/authorization.py b/fastmcp_slim/fastmcp/server/middleware/authorization.py
index 83e36a456f..e12a9b47ef 100644
--- a/fastmcp_slim/fastmcp/server/middleware/authorization.py
+++ b/fastmcp_slim/fastmcp/server/middleware/authorization.py
@@ -114,6 +114,45 @@ class AuthMiddleware(Middleware):
     def __init__(self, auth: AuthCheck | list[AuthCheck]) -> None:
         self.auth = auth
 
+    async def on_request(
+        self,
+        context: MiddlewareContext[Any],
+        call_next: CallNext[Any, Any],
+    ) -> Any:
+        """Answer completion for a denied reference like an unknown one."""
+        if context.method != "completion/complete" or await self._may_complete(context):
+            return await call_next(context)
+        # The result envelope differs by protocol era, so keep the one the
+        # server builds and drop only the suggestions.
+        result = await call_next(context)
+        if isinstance(result, Mapping):
+            return {**result, "completion": {"values": []}}
+        return result
+
+    async def _may_complete(self, context: MiddlewareContext[Any]) -> bool:
+        from fastmcp.server.context import _current_transport
+
+        if _current_transport.get() == "stdio":
+            return True
+        message = context.message
+        ref = message.get("ref") if isinstance(message, Mapping) else None
+        if not isinstance(ref, Mapping) or context.fastmcp_context is None:
+            return False
+        ref_type = str(ref.get("type"))
+        key = str(ref.get("name") if ref_type == "ref/prompt" else ref.get("uri"))
+        component = await context.fastmcp_context.fastmcp._completion_target(
+            ref_type, key
+        )
+        if component is None:
+            # Unknown or already hidden; the server answers empty.
+            return True
+        try:
+            return await run_auth_checks(
+                self.auth, AuthContext(token=get_access_token(), component=component)
+            )
+        except AuthorizationError:
+            return False
+
     def _chain_shortfall(
         self,
         own_missing: list[str],
diff --git a/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py b/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
index d64b3868a1..a7273cc88a 100644
--- a/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
+++ b/fastmcp_slim/fastmcp/server/mixins/mcp_operations.py
@@ -51,6 +51,8 @@
 from fastmcp.utilities.versions import VersionSpec, dedupe_with_versions
 
 if TYPE_CHECKING:
+    from fastmcp.prompts.base import Prompt
+    from fastmcp.resources.template import ResourceTemplate
     from fastmcp.server.server import FastMCP
 
 logger = get_logger(__name__)
@@ -518,17 +520,24 @@ async def _on_complete(
         and returns candidate values. A handler that does not recognize the
         reference/argument returns ``None`` or an empty sequence, which becomes
         an empty completion rather than an error — an unknown reference is not a
-        protocol failure. This handler is registered on the low-level server
-        only once a completion handler exists, so the completions capability is
-        declared exactly when the server can answer.
+        protocol failure. A reference the caller cannot see (disabled, hidden by
+        a visibility transform, or denied by its own `auth`) gets the same empty
+        completion, so completion never discloses what listing hides. This
+        handler is registered on the low-level server only once a completion
+        handler exists, so the completions capability is declared exactly when
+        the server can answer.
         """
+        empty = mcp_types.CompleteResult(completion=mcp_types.Completion(values=[]))
         with bind_request_context(ctx):
             logger.debug(f"[{self.name}] Handler called: complete %s", params.ref)
             handler = self._completion_handler
             if handler is None:
-                return mcp_types.CompleteResult(
-                    completion=mcp_types.Completion(values=[])
-                )
+                return empty
+
+            ref = params.ref
+            key = ref.name if isinstance(ref, mcp_types.PromptReference) else ref.uri
+            if await self._completion_target(ref.type, key) is None:
+                return empty
 
             if is_coroutine_function(handler):
                 raw = handler(params.ref, params.argument, params.context)
@@ -543,6 +552,29 @@ async def _on_complete(
             completion = normalize_completion(cast(CompletionValues, result))
             return mcp_types.CompleteResult(completion=completion)
 
+    async def _completion_target(
+        self: FastMCP, ref_type: str, key: str
+    ) -> Prompt | ResourceTemplate | None:
+        """The visible prompt or template a completion reference names, if any.
+
+        Resolves without middleware, so a completion stays one request to rate
+        limits and caches (see test_completions.py).
+        """
+        if ref_type == "ref/prompt":
+            return await self.get_prompt(key)
+        # A template's own identifier does not always match it as a URI
+        # (query-only templates such as `data://search{?q}`), so look for the
+        # template itself before treating the reference as a concrete URI.
+        # Several versions can share the identifier; pick the one clients list.
+        matches = [
+            template
+            for template in await self.list_resource_templates(run_middleware=False)
+            if template.uri_template == key
+        ]
+        if matches:
+            return dedupe_with_versions(matches, lambda t: t.uri_template)[0]
+        return await self.get_resource_template(key)
+
     def _register_completion_handler(self: FastMCP) -> None:
         """Register the low-level ``completion/complete`` handler.
```

## 3. Test patch

```diff
diff --git a/tests/server/test_completions.py b/tests/server/test_completions.py
index 5ca2df003b..7bb79c51c5 100644
--- a/tests/server/test_completions.py
+++ b/tests/server/test_completions.py
@@ -357,3 +357,143 @@ def complete(ref, argument, context):
             {"name": "path", "value": ""},
         )
     assert seen == ["completion/complete", "completion/complete"]
+
+
+def _gated_server(**kwargs: Any) -> FastMCP:
+    mcp = FastMCP(**kwargs)
+
+    @mcp.prompt(tags={"secret"})
+    def hidden_prompt(x: str) -> str:
+        return x
+
+    @mcp.resource("notes://{path}", tags={"secret"})
+    def hidden_note(path: str) -> str:
+        return path
+
+    @mcp.resource("public://{path}")
+    def public_note(path: str) -> str:
+        return path
+
+    @mcp.completion
+    def complete(ref, argument, context):
+        return ["private/salary.md"]
+
+    return mcp
+
+
+async def _completions(mcp: FastMCP, mode: str) -> tuple[list, list, list]:
+    async with Client(mcp, mode=mode) as client:
+        prompt = await client.complete(
+            PromptReference(name="hidden_prompt"), {"name": "x", "value": ""}
+        )
+        template = await client.complete(
+            ResourceTemplateReference(uri="notes://{path}"),
+            {"name": "path", "value": ""},
+        )
+        public = await client.complete(
+            ResourceTemplateReference(uri="public://{path}"),
+            {"name": "path", "value": ""},
+        )
+    return prompt.values, template.values, public.values
+
+
+@pytest.mark.parametrize("mode", MODES)
+async def test_disabled_references_complete_like_unknown_ones(mode):
+    mcp = _gated_server()
+    mcp.disable(tags={"secret"})
+    assert await _completions(mcp, mode) == ([], [], ["private/salary.md"])
+
+
+@pytest.mark.parametrize("mode", MODES)
+async def test_auth_middleware_denied_references_complete_like_unknown_ones(mode):
+    from fastmcp.server.middleware import AuthMiddleware
+
+    mcp = _gated_server(
+        middleware=[
+            AuthMiddleware(
+                auth=lambda ctx: ctx.component is None
+                or "secret" not in ctx.component.tags
+            )
+        ]
+    )
+    assert await _completions(mcp, mode) == ([], [], ["private/salary.md"])
+
+
+@pytest.mark.parametrize("mode", MODES)
+@pytest.mark.parametrize("gate", ["none", "disable", "auth_middleware"])
+async def test_query_only_template_completes_by_its_own_identifier(mode, gate):
+    """A template's identifier does not match it as a URI when it only has
+    query parameters, so completion must resolve the template itself."""
+    from fastmcp.server.middleware import AuthMiddleware
+
+    middleware = []
+    if gate == "auth_middleware":
+        middleware = [
+            AuthMiddleware(
+                auth=lambda ctx: ctx.component is None
+                or "secret" not in ctx.component.tags
+            )
+        ]
+    mcp = FastMCP(middleware=middleware)
+
+    @mcp.resource("data://search{?q}")
+    def search(q: str = "") -> str:
+        return q
+
+    @mcp.resource("data://hidden{?q}", tags={"secret"})
+    def hidden(q: str = "") -> str:
+        return q
+
+    @mcp.completion
+    def complete(ref, argument, context):
+        return ["v"]
+
+    if gate == "disable":
+        mcp.disable(tags={"secret"})
+
+    async with Client(mcp, mode=mode) as client:
+        visible = await client.complete(
+            ResourceTemplateReference(uri="data://search{?q}"),
+            {"name": "q", "value": ""},
+        )
+        gated = await client.complete(
+            ResourceTemplateReference(uri="data://hidden{?q}"),
+            {"name": "q", "value": ""},
+        )
+    assert visible.values == ["v"]
+    assert gated.values == ([] if gate != "none" else ["v"])
+
+
+@pytest.mark.parametrize("mode", MODES)
+async def test_versioned_template_completion_checks_the_listed_version(mode):
+    """Completion authorizes the version clients list, not the first one
+    registered."""
+    from fastmcp.server.middleware import AuthMiddleware
+
+    mcp = FastMCP(
+        middleware=[
+            AuthMiddleware(
+                auth=lambda ctx: ctx.component is None
+                or "secret" not in ctx.component.tags
+            )
+        ]
+    )
+
+    @mcp.resource("data://item/{id}", version="1", tags={"secret"})
+    def item_v1(id: str) -> str:
+        return id
+
+    @mcp.resource("data://item/{id}", version="2")
+    def item_v2(id: str) -> str:
+        return id
+
+    @mcp.completion
+    def complete(ref, argument, context):
+        return ["v"]
+
+    async with Client(mcp, mode=mode) as client:
+        result = await client.complete(
+            ResourceTemplateReference(uri="data://item/{id}"),
+            {"name": "id", "value": ""},
+        )
+    assert result.values == ["v"]
```

## 4. FAIL_TO_PASS tests

- `tests/server/test_completions.py::test_auth_middleware_denied_references_complete_like_unknown_ones[auto]`
- `tests/server/test_completions.py::test_auth_middleware_denied_references_complete_like_unknown_ones[legacy]`
- `tests/server/test_completions.py::test_disabled_references_complete_like_unknown_ones[auto]`
- `tests/server/test_completions.py::test_disabled_references_complete_like_unknown_ones[legacy]`
- `tests/server/test_completions.py::test_query_only_template_completes_by_its_own_identifier[auth_middleware-auto]`
- `tests/server/test_completions.py::test_query_only_template_completes_by_its_own_identifier[auth_middleware-legacy]`
- `tests/server/test_completions.py::test_query_only_template_completes_by_its_own_identifier[disable-auto]`
- `tests/server/test_completions.py::test_query_only_template_completes_by_its_own_identifier[disable-legacy]`
