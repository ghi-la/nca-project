#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 754254c08fe1c3eda18b69da3d336106fe8d72d6
git checkout 754254c08fe1c3eda18b69da3d336106fe8d72d6 -- tests/client/extensions/test_skills.py tests/server/test_skills.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/client/extensions/test_skills.py b/tests/client/extensions/test_skills.py
index c6d044ea09..08aad0c1d3 100644
--- a/tests/client/extensions/test_skills.py
+++ b/tests/client/extensions/test_skills.py
@@ -188,6 +188,30 @@ async def test_get_skill_returns_the_matching_entry() -> None:
     assert skill.uri == _SKILL_URI
 
 
+async def test_list_and_get_skill_preserve_skill_meta() -> None:
+    """ext-skills#157: a skill's optional `_meta` survives server -> wire -> client on both methods."""
+    meta = {"example.com/owner": "platform"}
+    skill_with_meta = Skill(
+        uri=_SKILL_URI,
+        frontmatter={"name": "git-workflow", "description": "d"},
+        resources=[SkillResource(uri=_SKILL_URI, digest=_SKILL_DIGEST, size=len(_SKILL_CONTENT))],
+        _meta=meta,
+    )
+
+    async def list_skills(ctx: ServerRequestContext[Any, Any], params: ListSkillsParams) -> ListSkillsResult:
+        return ListSkillsResult(skills=[skill_with_meta])
+
+    async def get_skill(ctx: ServerRequestContext[Any, Any], params: GetSkillParams) -> GetSkillResult:
+        return GetSkillResult(skill=skill_with_meta)
+
+    server = MCPServer("catalog", extensions=[Skills(list_skills=list_skills, get_skill=get_skill)])
+    async with _skills(server) as skills:
+        listed = await skills.list_skills()
+        fetched = await skills.get_skill(_SKILL_URI)
+    assert [s.meta for s in listed] == [meta]
+    assert fetched.meta == meta
+
+
 async def test_get_skill_propagates_the_servers_unknown_skill_error() -> None:
     async with _skills(_server()) as skills:
         with pytest.raises(MCPError) as exc_info:
diff --git a/tests/server/test_skills.py b/tests/server/test_skills.py
index 3f430838b4..8c74860333 100644
--- a/tests/server/test_skills.py
+++ b/tests/server/test_skills.py
@@ -179,6 +179,20 @@ async def mutating_list(ctx: ServerRequestContext[Any, Any], params: ListSkillsP
     assert exc_info.value.code == INTERNAL_ERROR
 
 
+async def test_skills_list_sends_skill_meta_as_underscore_meta() -> None:
+    """ext-skills#157: a skill's optional metadata crosses the wire as `_meta`, not `meta`."""
+
+    async def with_meta(ctx: ServerRequestContext[Any, Any], params: ListSkillsParams) -> ListSkillsResult:
+        skill = _git_workflow_skill().model_copy(update={"meta": {"example.com/owner": "platform"}})
+        return ListSkillsResult(skills=[skill])
+
+    server = MCPServer("catalog", extensions=[Skills(list_skills=with_meta, get_skill=_get_skill)])
+    async with Client(server, mode="2026-07-28") as client:
+        raw = await client.session.send_request(ListSkillsRequest(), _RawResult)
+    extra = raw.model_extra or {}
+    assert extra["skills"][0]["_meta"] == {"example.com/owner": "platform"}
+
+
 async def test_skills_get_returns_the_matching_skill() -> None:
     async with Client(_server()) as client:
         result = await client.session.send_request(
@@ -321,6 +335,28 @@ async def test_directory_read_returns_the_handlers_children() -> None:
     assert [r.uri for r in result.resources] == ["skill://git-workflow/references"]
 
 
+async def test_directory_read_defaults_to_private_cache_scope_on_the_2026_07_28_wire() -> None:
+    """ext-skills#157: `resources/directory/read` results carry SEP-2549's cache fields too."""
+    async with Client(_server(with_directory_read=True), mode="2026-07-28") as client:
+        raw = await client.session.send_request(
+            ReadDirectoryRequest(params=ReadDirectoryParams(uri="skill://git-workflow")), _RawResult
+        )
+    extra = raw.model_extra or {}
+    assert (extra["ttlMs"], extra["cacheScope"]) == (0, "private")
+
+
+async def test_directory_read_omits_cache_fields_on_a_legacy_wire() -> None:
+    """SEP-2549 fields are 2026-07-28+ only, and the runner's sieve skips extension methods,
+    so `Skills` strips them itself for an older connection."""
+    async with Client(_server(with_directory_read=True), mode="legacy") as client:
+        raw = await client.session.send_request(
+            ReadDirectoryRequest(params=ReadDirectoryParams(uri="skill://git-workflow")), _RawResult
+        )
+    extra = raw.model_extra or {}
+    assert "cacheScope" not in extra
+    assert "ttlMs" not in extra
+
+
 async def test_directory_read_is_not_registered_without_a_handler() -> None:
     """SDK-defined: omitting `read_directory` doesn't just skip the capability ad - the
     method itself isn't registered, so calling it anyway is Method not found."""
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors -p no:pretty tests/client/extensions/test_skills.py tests/server/test_skills.py
: '>>>>> End Test Output'
git checkout 754254c08fe1c3eda18b69da3d336106fe8d72d6 -- tests/client/extensions/test_skills.py tests/server/test_skills.py
