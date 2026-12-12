from_openapi: a $ref into a component's property resolves to the wrong schema
### What happened?

When an OpenAPI spec references a property inside a component schema, such as `#/components/schemas/Pet/properties/status`, `FastMCP.from_openapi` gives the tool the wrong schema for that field. If a component happens to share the last segment's name (`status` here), the field takes that component's schema; otherwise it becomes a dangling `{"$ref": "#/$defs/status"}`. This affects both the input and the output schema.

In the example below, `status` should be the string enum from `Pet`, but the tool advertises `{"type": "integer"}`.

### Example Code

```python
import asyncio

import httpx2

from fastmcp import Client, FastMCP

body = {
    "type": "object",
    "properties": {"status": {"$ref": "#/components/schemas/Pet/properties/status"}},
    "required": ["status"],
}
spec = {
    "openapi": "3.1.0",
    "info": {"title": "API", "version": "1"},
    "paths": {
        "/pets": {
            "post": {
                "operationId": "create_pet",
                "requestBody": {
                    "required": True,
                    "content": {"application/json": {"schema": body}},
                },
                "responses": {"200": {"description": "OK"}},
            }
        }
    },
    "components": {
        "schemas": {
            "Pet": {
                "type": "object",
                "properties": {
                    "status": {"type": "string", "enum": ["available", "sold"]}
                },
            },
            "status": {"type": "integer"},
        }
    },
}


async def demo():
    async with httpx2.AsyncClient(base_url="https://api.example.com") as http:
        server = FastMCP.from_openapi(openapi_spec=spec, client=http)
        async with Client(server) as client:
            (tool,) = await client.list_tools()
            print(tool.input_schema["properties"]["status"])
            # {'type': 'integer'}
            # expected {'type': 'string', 'enum': ['available', 'sold']}
            # Without the "status" component: {'$ref': '#/$defs/status'}


if __name__ == "__main__":
    asyncio.run(demo())
```

### Version Information

```Text
FastMCP version:                                 4.1.1.dev2+e2fcc412
MCP version:                                                   2.0.0
Python version:                                               3.12.5
Platform:                               macOS-26.6.2-arm64-arm-64bit
FastMCP root path: /Users/aarnavnoble/Documents/fastmcp/fastmcp_slim
```

🤖 Generated with Claude Code. I have a fix with tests ready and will open a PR for it.

