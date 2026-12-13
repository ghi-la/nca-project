# PrefectHQ__fastmcp-6473 (luna_nca_medium)

- https://github.com/PrefectHQ/fastmcp/issues/6472
- https://github.com/PrefectHQ/fastmcp/pull/6473 (gold)
- image: `swebench/sweb.eval.x86_64.prefecthq_1776_fastmcp-6473:latest`

## 1. Issue

list_skills() and the skills proxy stop paginating at an empty-string cursor
### What happened?

`Client.list_skills()` stops paginating when a server returns `""` as its continuation cursor, so it silently returns only the first page. A `ProxyProvider(..., skills=True)` gateway truncates the backend catalog the same way.

#5026 (for #5025) fixed this for `list_tools`, `list_resources`, `list_resource_templates` and `list_prompts`: cursors are opaque, so pagination ends only when `next_cursor` is absent. The skills loops are newer and still use a truthiness check:

- `fastmcp_slim/fastmcp/client/mixins/skills.py`: `if not result.next_cursor: break`
- `fastmcp_slim/fastmcp/skills/_proxy.py` (`_ProxiedSkills._list_backend`): `if not page.next_cursor or page.next_cursor in seen: return entries`

### Example Code

```python
import asyncio

from fastmcp import Client, FastMCP
from fastmcp.server.providers.proxy import ProxyClient, ProxyProvider
from fastmcp.skills import Skill, SkillsClientExtension
from fastmcp.skills.extension import SkillsExtension
from fastmcp.skills.provider import SkillCatalogProvider


class EmptyCursorSkills(SkillsExtension):
    """Real paginated listing, but page 1's continuation cursor is spelled ""."""

    first_cursor: str | None = None

    async def _handle_list(self, context, params):
        if params.cursor == "":
            params = params.model_copy(update={"cursor": self.first_cursor})
        result = await super()._handle_list(context, params)
        if params.cursor is None and result.next_cursor is not None:
            self.first_cursor = result.next_cursor
            result = result.model_copy(update={"next_cursor": ""})
        return result


async def main() -> None:
    provider = SkillCatalogProvider(
        [
            Skill(name="deploy", description="Deploy", instructions="# Deploy\n"),
            Skill(name="review", description="Review", instructions="# Review\n"),
        ]
    )
    backend = FastMCP("backend", providers=[provider], list_page_size=1)
    backend.add_extension(EmptyCursorSkills(providers=[provider]))

    async with Client(backend, mode="auto", extensions=[SkillsClientExtension()]) as c:
        page1 = await c.list_skills_mcp()
        page2 = await c.list_skills_mcp(cursor=page1.next_cursor)
        print("manual pages:", [s.frontmatter.name for s in page1.skills + page2.skills])
        print("list_skills():", [s.frontmatter.name for s in await c.list_skills()])

    gateway = FastMCP("gateway")
    gateway.add_provider(
        ProxyProvider(lambda: ProxyClient(backend, mode="auto"), skills=True)
    )
    async with Client(gateway, mode="auto", extensions=[SkillsClientExtension()]) as c:
        print("gateway list_skills():", [s.frontmatter.name for s in await c.list_skills()])


asyncio.run(main())
```

```
manual pages: ['deploy', 'review']
list_skills(): ['deploy']
gateway list_skills(): ['deploy']
```

Expected `['deploy', 'review']` from all three, as `list_tools()` and the other list helpers already do.

### Version Information

```Text
main at 55780f73, Python 3.12.14, Windows 11
```

## 2. Patch of the agent

```diff
diff --git a/fastmcp_slim/fastmcp/client/mixins/skills.py b/fastmcp_slim/fastmcp/client/mixins/skills.py
index f351290..d41f6d0 100644
--- a/fastmcp_slim/fastmcp/client/mixins/skills.py
+++ b/fastmcp_slim/fastmcp/client/mixins/skills.py
@@ -143,7 +143,7 @@ class ClientSkillsMixin:
         for _ in range(max_pages):
             result = await self.list_skills_mcp(cursor=cursor, cache_mode=cache_mode)
             skills.extend(result.skills)
-            if not result.next_cursor:
+            if result.next_cursor is None:
                 break
             if result.next_cursor in seen_cursors:
                 logger.warning(
diff --git a/fastmcp_slim/fastmcp/skills/_proxy.py b/fastmcp_slim/fastmcp/skills/_proxy.py
index 6dc96d2..476daa5 100644
--- a/fastmcp_slim/fastmcp/skills/_proxy.py
+++ b/fastmcp_slim/fastmcp/skills/_proxy.py
@@ -113,7 +113,7 @@ class _ProxiedSkills:
                         return []
                     raise
                 entries.extend(page.skills)
-                if not page.next_cursor or page.next_cursor in seen:
+                if page.next_cursor is None or page.next_cursor in seen:
                     return entries
                 seen.add(page.next_cursor)
                 cursor = page.next_cursor
```

## 3. Full test suite (L1)

No test broken, out of 11406 that pass with the gold patch.

## 4. Gold patch

```diff
diff --git a/fastmcp_slim/fastmcp/client/mixins/skills.py b/fastmcp_slim/fastmcp/client/mixins/skills.py
index f351290425..d41f6d03c3 100644
--- a/fastmcp_slim/fastmcp/client/mixins/skills.py
+++ b/fastmcp_slim/fastmcp/client/mixins/skills.py
@@ -143,7 +143,7 @@ async def list_skills(
         for _ in range(max_pages):
             result = await self.list_skills_mcp(cursor=cursor, cache_mode=cache_mode)
             skills.extend(result.skills)
-            if not result.next_cursor:
+            if result.next_cursor is None:
                 break
             if result.next_cursor in seen_cursors:
                 logger.warning(
diff --git a/fastmcp_slim/fastmcp/skills/_proxy.py b/fastmcp_slim/fastmcp/skills/_proxy.py
index 6dc96d2a31..476daa56e9 100644
--- a/fastmcp_slim/fastmcp/skills/_proxy.py
+++ b/fastmcp_slim/fastmcp/skills/_proxy.py
@@ -113,7 +113,7 @@ async def _list_backend(self) -> list[MCPSkill]:
                         return []
                     raise
                 entries.extend(page.skills)
-                if not page.next_cursor or page.next_cursor in seen:
+                if page.next_cursor is None or page.next_cursor in seen:
                     return entries
                 seen.add(page.next_cursor)
                 cursor = page.next_cursor
```

## 5. Test patch (2 fail-to-pass, 52 pass-to-pass tests)

```diff
diff --git a/tests/server/providers/proxy/test_skills.py b/tests/server/providers/proxy/test_skills.py
index 87a760845b..59b9214b1d 100644
--- a/tests/server/providers/proxy/test_skills.py
+++ b/tests/server/providers/proxy/test_skills.py
@@ -142,6 +142,35 @@ async def test_follows_backend_pagination() -> None:
     ]
 
 
+class EmptyCursorSkillsExtension(SkillsExtension):
+    """Spells the first page's continuation cursor as the empty string."""
+
+    def __init__(self) -> None:
+        super().__init__()
+        self._first_cursor: str | None = None
+
+    async def _handle_list(self, context, params):
+        if params.cursor == "":
+            params = params.model_copy(update={"cursor": self._first_cursor})
+        result = await super()._handle_list(context, params)
+        if params.cursor is None and result.next_cursor is not None:
+            self._first_cursor = result.next_cursor
+            result = result.model_copy(update={"next_cursor": ""})
+        return result
+
+
+async def test_follows_empty_backend_cursor() -> None:
+    upstream = backend(REVIEW, DEPLOY, page_size=1)
+    upstream.add_extension(EmptyCursorSkillsExtension())
+
+    async with skills_client(gateway(upstream)) as client:
+        listed = await client.list_skills()
+    assert [skill.uri for skill in listed] == [
+        "skill://deploy/SKILL.md",
+        "skill://review/SKILL.md",
+    ]
+
+
 class ListSkillsRequests(Middleware):
     def __init__(self) -> None:
         self.count = 0
diff --git a/tests/skills/test_extension.py b/tests/skills/test_extension.py
index bb85ae3275..4452f26323 100644
--- a/tests/skills/test_extension.py
+++ b/tests/skills/test_extension.py
@@ -173,6 +173,29 @@ async def test_list_skills_enforces_page_limit() -> None:
             await client.list_skills(max_pages=1)
 
 
+class EmptyCursorSkillsExtension(SkillsExtension):
+    """Serves two pages whose continuation cursor is the empty string."""
+
+    async def _handle_list(
+        self,
+        context: ServerRequestContext[Any, Any],
+        params: ListSkillsParams,
+    ) -> ListSkillsResult:
+        if params.cursor is None:
+            return ListSkillsResult(skills=[make_skill("alpha")], next_cursor="")
+        return ListSkillsResult(skills=[make_skill("beta")])
+
+
+async def test_list_skills_follows_empty_cursor() -> None:
+    server = FastMCP("skills")
+    server.add_extension(EmptyCursorSkillsExtension())
+
+    async with skills_client(server) as client:
+        all_skills = await client.list_skills()
+
+    assert [skill.frontmatter.name for skill in all_skills] == ["alpha", "beta"]
+
+
 async def test_get_skill_is_authoritative_for_unlisted_skill() -> None:
     hidden_from_list = make_skill("direct-only")
     provider = MemorySkillProvider(listed=[], addressable=[hidden_from_list])
```
