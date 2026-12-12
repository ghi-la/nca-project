#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff af4c6f4db2cd207f44374cd324a12cfbee8d2da6
git checkout af4c6f4db2cd207f44374cd324a12cfbee8d2da6 -- tests/server/lowlevel/test_server_discover.py tests/server/test_connection.py tests/types/test_methods.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/server/lowlevel/test_server_discover.py b/tests/server/lowlevel/test_server_discover.py
index 98fffabde0..2bc65d7a03 100644
--- a/tests/server/lowlevel/test_server_discover.py
+++ b/tests/server/lowlevel/test_server_discover.py
@@ -215,6 +215,23 @@ async def custom_discover(
     assert result is custom
 
 
+@pytest.mark.anyio
+async def test_a_custom_capability_reaches_the_client() -> None:
+    """Spec-mandated: capabilities are "not a closed set", so a key the SDK doesn't model, like
+    MCP Events' `events`, survives the wire sieve and lands in the client's `model_extra`."""
+    server = Server("events-server")
+    events = {"listChanged": False}
+
+    async def discover(ctx: ServerRequestContext[Any], params: types.RequestParams) -> types.DiscoverResult:
+        capabilities = types.ServerCapabilities.model_validate({"events": events})
+        return types.DiscoverResult(supported_versions=list(MODERN_PROTOCOL_VERSIONS), capabilities=capabilities)
+
+    server.add_request_handler("server/discover", types.RequestParams, discover)
+
+    async with Client(server) as client:
+        assert client.server_capabilities.model_extra == {"events": events}
+
+
 async def _listen_stub(
     ctx: ServerRequestContext[Any], params: types.SubscriptionsListenRequestParams
 ) -> types.SubscriptionsListenResult:
diff --git a/tests/server/test_connection.py b/tests/server/test_connection.py
index 683473d620..2f4841b458 100644
--- a/tests/server/test_connection.py
+++ b/tests/server/test_connection.py
@@ -402,6 +402,8 @@ def test_client_params_assignment_keeps_capabilities_in_lockstep():
         (ClientCapabilities(experimental={"a": {}}), ClientCapabilities(experimental={"b": {}}), False),
         (ClientCapabilities(experimental={"a": {"x": 1}}), ClientCapabilities(experimental={"a": {"x": 2}}), False),
         (ClientCapabilities(experimental={"a": {}}), ClientCapabilities(experimental={"a": {}}), True),
+        (ClientCapabilities(), ClientCapabilities.model_validate({"events": {}}), False),
+        (ClientCapabilities.model_validate({"events": {}}), ClientCapabilities.model_validate({"events": {}}), True),
     ],
 )
 def test_check_capability_per_field_branches(have: ClientCapabilities, want: ClientCapabilities, expected: bool):
diff --git a/tests/types/test_methods.py b/tests/types/test_methods.py
index da67e343b2..27acedf604 100644
--- a/tests/types/test_methods.py
+++ b/tests/types/test_methods.py
@@ -1008,6 +1008,21 @@ def test_serialize_server_result_drops_top_level_server_info_on_discover_but_kee
     assert sieved["_meta"] == {types.SERVER_INFO_META_KEY: stamp}
 
 
+@pytest.mark.parametrize("version", PRE_2026)
+def test_initialize_round_trips_unknown_capabilities_at_pre_2026_versions(version: str):
+    """Spec-mandated: capabilities are "not a closed set", so unknown top-level keys survive the
+    `initialize` sieve on both the server result and the client params."""
+    custom: dict[str, Any] = {"events": {"enabled": True}}
+    capabilities: dict[str, Any] = {"tools": {}, **custom}
+    result = {"protocolVersion": version, "capabilities": capabilities, "serverInfo": {"name": "S", "version": "1"}}
+    sieved = methods.serialize_server_result("initialize", version, result)
+    assert sieved["capabilities"] == capabilities
+    params = {"protocolVersion": version, "capabilities": custom, "clientInfo": {"name": "C", "version": "1"}}
+    request = methods.parse_client_request("initialize", version, params)
+    assert isinstance(request, types.InitializeRequest)
+    assert request.params.capabilities.model_extra == custom
+
+
 def test_serialize_server_result_drops_an_unknown_nested_tool_field():
     tool = {"name": "echo", "inputSchema": {"type": "object"}, "unknownField": 1}
     sieved = methods.serialize_server_result("tools/list", "2025-11-25", {"tools": [tool], "resultType": "complete"})
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors -p no:pretty tests/server/lowlevel/test_server_discover.py tests/server/test_connection.py tests/types/test_methods.py
: '>>>>> End Test Output'
git checkout af4c6f4db2cd207f44374cd324a12cfbee8d2da6 -- tests/server/lowlevel/test_server_discover.py tests/server/test_connection.py tests/types/test_methods.py
