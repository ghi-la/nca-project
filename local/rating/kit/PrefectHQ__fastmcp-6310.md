# PrefectHQ__fastmcp-6310

- repo: `PrefectHQ/fastmcp`, created: 2026-11-04, base_commit: `f5607e812a85`
- PR: https://github.com/PrefectHQ/fastmcp/pull/6310
- issue: https://github.com/PrefectHQ/fastmcp/issues/6302
- FAIL_TO_PASS: 10 tests, PASS_TO_PASS: 3 tests, collection_error: **no**

## 1. Issue (what the agent sees)

A supporting file named `SKILL.md` in a subfolder is listed as a separate skill and makes `sync_skills()` fail
### What happened?

Skill `a` ships a supporting file at `sub/SKILL.md` (for example a template in a skill-authoring skill). `Skill(...)` accepts it. Served with `SkillCatalogProvider`, or as a folder with `SkillsDirectoryProvider(root, experimental_skills=True)`, `list_skill_summaries()` reports a second skill `a/sub`, and `sync_skills()` raises and installs nothing, not even `a`. The catalog server fails with `Resource not found: 'skill://a/sub/_manifest'`, the folder server with `SKILL.md must begin with YAML frontmatter`.

I expected one skill, `a`, listed and installed with `sub/SKILL.md` as one of its files. The docs say "`sync_skills()` reads every skill a server lists and writes each one into a local folder". On 4.1.6 the folder variant also lists `a/sub`, but `sync_skills()` still installs `a` without an error; the `Skill` class is not in 4.1.6.

Found with an automated property-based tester. This report was written with AI assistance.

### Example Code

```Python
import asyncio
import tempfile
from pathlib import Path

from fastmcp import Client, FastMCP, Skill
from fastmcp.server.providers.skills import SkillsDirectoryProvider
from fastmcp.skills.provider import SkillCatalogProvider
from fastmcp.utilities.skills import list_skill_summaries, sync_skills

# Skill "a" ships a template file at sub/SKILL.md
skill = Skill(name="a", description="d", instructions="Hi", files={"sub/SKILL.md": "x"})
catalog = FastMCP("catalog", providers=[SkillCatalogProvider([skill])])

# The same skill as a folder
root = Path(tempfile.mkdtemp())
(root / "a" / "sub").mkdir(parents=True)
(root / "a" / "SKILL.md").write_text("---\nname: a\ndescription: d\n---\nHi\n")
(root / "a" / "sub" / "SKILL.md").write_text("x")
folder = FastMCP("folder", providers=[SkillsDirectoryProvider(root, experimental_skills=True)])


async def main():
    for server in (catalog, folder):
        async with Client(server) as client:
            names = [s.name for s in await list_skill_summaries(client)]
            try:
                await sync_skills(client, Path(tempfile.mkdtemp()))
                result = "ok"
            except Exception as e:
                result = f"{type(e).__name__}: {e}"
            print(f"{server.name}: listed {names}, sync_skills -> {result}")


asyncio.run(main())
```

Output:

```
catalog: listed ['a', 'a/sub'], sync_skills -> MCPError: Resource not found: 'skill://a/sub/_manifest'
folder: listed ['a', 'a/sub'], sync_skills -> ValueError: SKILL.md must begin with YAML frontmatter
```

### Version Information

```Text
FastMCP version:   main at f32d524c (4.2.0.dev0); 4.1.6 has no fastmcp.Skill
MCP version:       2.3.0
Python version:    3.12.15
Platform:          macOS-26.7-arm64-arm-64bit
```

## 2. Gold patch

```diff
diff --git a/fastmcp_slim/fastmcp/client/mixins/skills.py b/fastmcp_slim/fastmcp/client/mixins/skills.py
index 6a5c76c3a1..f351290425 100644
--- a/fastmcp_slim/fastmcp/client/mixins/skills.py
+++ b/fastmcp_slim/fastmcp/client/mixins/skills.py
@@ -3,6 +3,7 @@
 from __future__ import annotations
 
 import base64
+import bisect
 import hashlib
 import json
 from typing import TYPE_CHECKING, cast
@@ -214,16 +215,56 @@ async def list_skill_resources(self: Client) -> list[mcp_types.Resource]:
         Skills extension, such as FastMCP 4.1 and earlier. Pass a returned
         resource's `uri` to `read_skill()` to fetch the whole skill.
 
+        When skill paths overlap, advertised manifests distinguish supporting
+        `SKILL.md` files from independent skills. Entries are kept if their
+        containing skill's manifest is unavailable or invalid.
+
         Returns:
             The `SKILL.md` resource of each skill, in the server's order.
         """
         resources = await self.list_resources()
-        return [
+        skills = [
             resource
             for resource in resources
             if str(resource.uri).startswith("skill://")
             and str(resource.uri).endswith("/SKILL.md")
         ]
+        resource_uris = {str(resource.uri) for resource in resources}
+        skill_uris = {str(resource.uri) for resource in skills}
+        # URIs sharing a prefix sort next to each other, so a skill has a
+        # nested candidate exactly when the URI after its prefix's insertion
+        # point also starts with that prefix.
+        ordered_uris = sorted(skill_uris)
+
+        def has_nested_candidate(prefix: str) -> bool:
+            start = bisect.bisect_left(ordered_uris, prefix)
+            matches = ordered_uris[start : start + 2]
+            return sum(uri.startswith(prefix) for uri in matches) > 1
+
+        supporting_uris: set[str] = set()
+        # Process parents first, so a supporting file's own name or contents
+        # cannot make it an authority over another skill's discovery.
+        for uri in sorted(skill_uris, key=lambda uri: (len(uri), uri)):
+            if uri in supporting_uris:
+                continue
+            prefix = uri.removesuffix("SKILL.md")
+            if f"{prefix}_manifest" not in resource_uris or not has_nested_candidate(
+                prefix
+            ):
+                continue
+            try:
+                manifest = await self._resource_mode_manifest(uri)
+            except (MCPError, ValueError):
+                # Manually registered resources need not have readable manifests.
+                continue
+            supporting_uris.update(
+                record.uri
+                for path, record in manifest.items()
+                if path != "SKILL.md" and record.uri.startswith(prefix)
+            )
+        return [
+            resource for resource in skills if str(resource.uri) not in supporting_uris
+        ]
 
     async def get_skill(
         self: Client,
diff --git a/fastmcp_slim/fastmcp/utilities/skills.py b/fastmcp_slim/fastmcp/utilities/skills.py
index ab630905f0..9161f34143 100644
--- a/fastmcp_slim/fastmcp/utilities/skills.py
+++ b/fastmcp_slim/fastmcp/utilities/skills.py
@@ -88,23 +88,20 @@ async def list_skills(client: Client) -> list[SkillSummary]:
 
 
 async def _list_skills(client: Client) -> list[SkillSummary]:
-    resources = await client.list_resources()
+    resources = await client.list_skill_resources()
     skills = []
 
     for resource in resources:
         uri = str(resource.uri)
-        # Match skill://{name}/SKILL.md pattern
-        if uri.startswith("skill://") and uri.endswith("/SKILL.md"):
-            # Extract skill name from URI
-            path_part = uri[len("skill://") :]
-            name = path_part.rsplit("/", 1)[0]
-            skills.append(
-                SkillSummary(
-                    name=name,
-                    description=resource.description or "",
-                    uri=uri,
-                )
+        path_part = uri[len("skill://") :]
+        name = path_part.rsplit("/", 1)[0]
+        skills.append(
+            SkillSummary(
+                name=name,
+                description=resource.description or "",
+                uri=uri,
             )
+        )
 
     return skills
```

## 3. Test patch

```diff
diff --git a/tests/skills/test_list_skill_resources.py b/tests/skills/test_list_skill_resources.py
new file mode 100644
index 0000000000..de50303c51
--- /dev/null
+++ b/tests/skills/test_list_skill_resources.py
@@ -0,0 +1,181 @@
+"""Resource-based skill discovery distinguishes skills from supporting files."""
+
+from pathlib import Path
+from typing import Literal
+
+import pytest
+
+from fastmcp import Client, FastMCP
+from fastmcp.server.providers.skills import (
+    SkillsDirectoryProvider as LegacyDirectoryProvider,
+)
+from fastmcp.skills import Skill
+from fastmcp.skills.provider import SkillCatalogProvider, SkillsDirectoryProvider
+from fastmcp.utilities.skills import list_skills, sync_skills
+
+pytestmark = pytest.mark.filterwarnings(
+    "ignore::fastmcp._warnings.FastMCPDeprecationWarning"
+)
+
+REVIEW = Skill(
+    name="review",
+    description="Review changes",
+    instructions="Read the examples first.",
+    files={"examples/SKILL.md": "sample", "examples/_manifest": "example"},
+)
+
+
+@pytest.mark.parametrize("provider", ["catalog", "directory"])
+@pytest.mark.parametrize("prefix", ["", "team/"])
+async def test_supporting_skill_files_are_not_discovered(
+    tmp_path: Path, provider: str, prefix: str
+) -> None:
+    path = f"{prefix}review"
+    if provider == "catalog":
+        server = FastMCP("Skills", providers=[SkillCatalogProvider({path: REVIEW})])
+    else:
+        REVIEW.to_directory(tmp_path / path)
+        server = FastMCP("Skills", providers=[SkillsDirectoryProvider(tmp_path)])
+
+    async with Client(server) as client:
+        resources = await client.list_skill_resources()
+        assert [str(resource.uri) for resource in resources] == [
+            f"skill://{path}/SKILL.md"
+        ]
+        assert await client.read_skill(str(resources[0].uri)) == REVIEW
+        assert [summary.uri for summary in await list_skills(client)] == [
+            f"skill://{path}/SKILL.md"
+        ]
+
+
+@pytest.mark.parametrize("supporting_files", ["template", "resources"])
+async def test_discovery_on_a_legacy_provider(
+    tmp_path: Path, supporting_files: Literal["template", "resources"]
+) -> None:
+    REVIEW.to_directory(tmp_path / "review")
+    server = FastMCP(
+        "Legacy",
+        providers=[
+            LegacyDirectoryProvider(tmp_path, supporting_files=supporting_files)
+        ],
+    )
+    async with Client(server) as client:
+        resources = await client.list_skill_resources()
+        assert [str(resource.uri) for resource in resources] == [
+            "skill://review/SKILL.md"
+        ]
+        assert await client.read_skill(str(resources[0].uri)) == REVIEW
+
+
+async def test_sync_installs_supporting_skill_files(tmp_path: Path) -> None:
+    server = FastMCP("Skills", providers=[SkillCatalogProvider([REVIEW])])
+    async with Client(server) as client:
+        assert [summary.name for summary in await list_skills(client)] == ["review"]
+        assert await sync_skills(client, tmp_path) == [tmp_path / "review"]
+    assert Skill.from_directory(tmp_path / "review") == REVIEW
+
+
+@pytest.mark.parametrize("mounted", [False, True])
+async def test_independent_skills_can_share_a_path_prefix(mounted: bool) -> None:
+    deploy = Skill(name="deploy", description="Deploy", instructions="Deploy the app.")
+    server = FastMCP("Parent", providers=[SkillCatalogProvider([REVIEW])])
+    if mounted:
+        server.mount(
+            FastMCP("Child", providers=[SkillCatalogProvider([deploy])]),
+            namespace="review",
+        )
+    else:
+        server.add_provider(SkillCatalogProvider({"review/deploy": deploy}))
+
+    async with Client(server) as client:
+        resources = await client.list_skill_resources()
+        assert {str(resource.uri) for resource in resources} == {
+            "skill://review/SKILL.md",
+            "skill://review/deploy/SKILL.md",
+        }
+        assert await client.read_skill("skill://review/SKILL.md") == REVIEW
+        assert await client.read_skill("skill://review/deploy/SKILL.md") == deploy
+
+
+async def test_manifest_free_resources_keep_their_order_and_metadata() -> None:
+    server = FastMCP("Manual")
+    reads = 0
+
+    @server.resource("skill://team/review/nested/SKILL.md", description="Nested")
+    def nested() -> str:
+        nonlocal reads
+        reads += 1
+        raise AssertionError("Discovery should not read skill documents")
+
+    @server.resource("skill://team/review/SKILL.md", description="Review")
+    def review() -> str:
+        nonlocal reads
+        reads += 1
+        raise AssertionError("Discovery should not read skill documents")
+
+    @server.resource("file:///tmp/SKILL.md")
+    def other_scheme() -> str:
+        return "# Not a skill resource"
+
+    @server.resource("skill://team/review/notes.md")
+    def notes() -> str:
+        return "# Notes"
+
+    async with Client(server) as client:
+        all_resources = await client.list_resources()
+        assert await client.list_skill_resources() == all_resources[:2]
+        assert [summary.description for summary in await list_skills(client)] == [
+            "Nested",
+            "Review",
+        ]
+    assert reads == 0
+
+
+@pytest.mark.parametrize("unreadable", [False, True])
+async def test_unusable_manifest_keeps_candidates(unreadable: bool) -> None:
+    server = FastMCP("Manual")
+    reads = 0
+
+    @server.resource("skill://review/SKILL.md")
+    def review() -> str:
+        return "# Review"
+
+    @server.resource("skill://review/nested/SKILL.md")
+    def nested() -> str:
+        return "# Nested"
+
+    @server.resource("skill://review/_manifest")
+    def manifest() -> str:
+        nonlocal reads
+        reads += 1
+        if unreadable:
+            raise ValueError("Manifest is unavailable")
+        return "not JSON"
+
+    async with Client(server) as client:
+        resources = await client.list_skill_resources()
+    assert [str(resource.uri) for resource in resources] == [
+        "skill://review/SKILL.md",
+        "skill://review/nested/SKILL.md",
+    ]
+    assert reads == 1
+
+
+async def test_unambiguous_skills_do_not_need_manifest_reads() -> None:
+    server = FastMCP("Manual")
+    reads = 0
+
+    @server.resource("skill://review/SKILL.md")
+    def review() -> str:
+        return "# Review"
+
+    @server.resource("skill://review/_manifest")
+    def manifest() -> str:
+        nonlocal reads
+        reads += 1
+        raise AssertionError("Unambiguous discovery should not read manifests")
+
+    async with Client(server) as client:
+        (resource,) = await client.list_skill_resources()
+    assert str(resource.uri) == "skill://review/SKILL.md"
+    assert reads == 0
```

## 4. FAIL_TO_PASS tests

- `tests/skills/test_list_skill_resources.py::test_discovery_on_a_legacy_provider[resources]`
- `tests/skills/test_list_skill_resources.py::test_independent_skills_can_share_a_path_prefix[False]`
- `tests/skills/test_list_skill_resources.py::test_independent_skills_can_share_a_path_prefix[True]`
- `tests/skills/test_list_skill_resources.py::test_supporting_skill_files_are_not_discovered[-catalog]`
- `tests/skills/test_list_skill_resources.py::test_supporting_skill_files_are_not_discovered[-directory]`
- `tests/skills/test_list_skill_resources.py::test_supporting_skill_files_are_not_discovered[team/-catalog]`
- `tests/skills/test_list_skill_resources.py::test_supporting_skill_files_are_not_discovered[team/-directory]`
- `tests/skills/test_list_skill_resources.py::test_sync_installs_supporting_skill_files`
- `tests/skills/test_list_skill_resources.py::test_unusable_manifest_keeps_candidates[False]`
- `tests/skills/test_list_skill_resources.py::test_unusable_manifest_keeps_candidates[True]`
