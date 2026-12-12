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

