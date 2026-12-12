FileSystemProvider: component construction failures hide healthy tools
A discovered file can import successfully but fail when its standalone decorators are converted into components. That exception escapes the per-file failure handling in `discover_and_import()`.

If the file exists at startup, constructing `FileSystemProvider` raises. If it is introduced with `reload=True`, a real client sees previously healthy tools disappear, and `provider.failed_files` does not record the invalid file.

Reproduction on main `53630d673815aa4048577a8abf3aafcd27d50ee0`, Python 3.12.13 on Windows:

```python
import asyncio
from pathlib import Path
from tempfile import TemporaryDirectory

from fastmcp import Client, FastMCP
from fastmcp.server.providers import FileSystemProvider

async def main():
    with TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "healthy.py").write_text(
            "from fastmcp.tools import tool\n"
            "@tool\ndef healthy() -> str:\n    return 'ok'\n"
        )
        provider = FileSystemProvider(root, reload=True)
        async with Client(FastMCP(providers=[provider])) as client:
            print("before:", [t.name for t in await client.list_tools()])
            (root / "broken.py").write_text(
                "from fastmcp.tools import tool\n"
                "@tool\ndef broken(*args: str) -> str:\n    return 'broken'\n"
            )
            print("after:", [t.name for t in await client.list_tools()])
            print("failed files:", [p.name for p in provider.failed_files])

asyncio.run(main())
```

Actual output:

```text
before: ['healthy']
after: []
failed files: []
```

Expected: the invalid file is skipped and recorded in `failed_files`, while `healthy` remains available and callable. The unsupported `*args` signature should still be rejected; it should not take unrelated files out of service. This is consistent with the provider's existing per-file import failure handling.

The same escape occurs for an unsupported standalone prompt signature or a resource-template/function parameter mismatch. The failure happens during component construction, after import succeeds.

AI-assisted investigation and reproduction with OpenAI Codex.
