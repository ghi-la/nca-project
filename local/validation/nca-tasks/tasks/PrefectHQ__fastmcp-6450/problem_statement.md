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
