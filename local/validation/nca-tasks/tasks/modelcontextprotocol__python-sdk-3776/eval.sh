#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff a525a3d9bece967d91534b746a6c842931b7b4ec
git checkout a525a3d9bece967d91534b746a6c842931b7b4ec -- tests/server/mcpserver/test_extension.py tests/server/test_apps.py tests/server/test_extensions_capability.py tests/types/test_methods.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/server/mcpserver/test_extension.py b/tests/server/mcpserver/test_extension.py
index 5aa05b1e3d..0d665a3d6e 100644
--- a/tests/server/mcpserver/test_extension.py
+++ b/tests/server/mcpserver/test_extension.py
@@ -176,14 +176,15 @@ async def test_extension_settings_advertised_under_server_capabilities() -> None
     assert extensions == snapshot({"com.example/settings": {"feature": {"enabled": True}}})
 
 
-async def test_extension_settings_dropped_on_legacy_handshake() -> None:
-    """Pinned gap: the 2025 `ServerCapabilities` wire schema has no `extensions`
-    field, so a legacy `initialize` handshake drops the advertised extension even
-    though the modern `auto` path carries it."""
+async def test_extension_settings_advertised_on_legacy_handshake() -> None:
+    """SDK-defined: a legacy `initialize` handshake carries the advertised extension
+    settings, as the modern `auto` path does."""
     server = MCPServer("test", extensions=[_SettingsExt()])
 
     async with Client(server, mode="legacy") as client:
-        assert client.server_capabilities.extensions is None
+        extensions = client.server_capabilities.extensions
+
+    assert extensions == snapshot({"com.example/settings": {"feature": {"enabled": True}}})
 
 
 def test_duplicate_extension_identifier_raises() -> None:
diff --git a/tests/server/test_apps.py b/tests/server/test_apps.py
index 8d8bf74b74..2ad5410f8b 100644
--- a/tests/server/test_apps.py
+++ b/tests/server/test_apps.py
@@ -83,12 +83,11 @@ async def test_auto_mode_carries_apps_extension_under_server_capabilities() -> N
         assert client.server_capabilities.extensions == snapshot({"io.modelcontextprotocol/ui": {}})
 
 
-async def test_legacy_handshake_drops_apps_extension_from_capabilities() -> None:
-    """Pinned gap: the 2025 `ServerCapabilities` wire schema has no `extensions` field,
-    so a `mode='legacy'` handshake cannot carry the Apps capability -- only `mode='auto'`
-    (server/discover) does. This pins the divergence rather than fixing it."""
+async def test_legacy_handshake_carries_apps_extension_under_server_capabilities() -> None:
+    """MCP Apps is negotiated through `initialize` on handshake-era versions, so a
+    `mode='legacy'` client also sees `EXTENSION_ID` under `server_capabilities.extensions`."""
     async with Client(_clock_server(), mode="legacy") as client:
-        assert client.server_capabilities.extensions is None
+        assert client.server_capabilities.extensions == snapshot({"io.modelcontextprotocol/ui": {}})
 
 
 async def test_apps_tool_returns_rich_output_when_client_negotiated_apps() -> None:
diff --git a/tests/server/test_extensions_capability.py b/tests/server/test_extensions_capability.py
index 49c81f58f4..017ac517e6 100644
--- a/tests/server/test_extensions_capability.py
+++ b/tests/server/test_extensions_capability.py
@@ -56,13 +56,12 @@ async def test_modern_connection_carries_the_advertised_extensions_map() -> None
         assert client.server_capabilities.extensions == snapshot({"com.example/x": {"k": 1}})
 
 
-async def test_legacy_handshake_drops_the_extensions_map() -> None:
-    """Pinned gap: the handshake-era `initialize` result is serialized against the
-    2025 wire schema, which has no `extensions` field, so a legacy handshake cannot
-    carry it; the client sees `None` even though the server advertised one."""
+async def test_legacy_handshake_carries_the_advertised_extensions_map() -> None:
+    """SDK-defined: over a legacy (`initialize`) connection the client also reads
+    the server's advertised extension map from `server_capabilities`."""
     server = MCPServer("host", extensions=[_Extension()])
     async with Client(server, mode="legacy") as client:
-        assert client.server_capabilities.extensions is None
+        assert client.server_capabilities.extensions == snapshot({"com.example/x": {"k": 1}})
 
 
 async def test_server_accepts_capability_for_client_advertised_extension() -> None:
diff --git a/tests/types/test_methods.py b/tests/types/test_methods.py
index e93346b134..da67e343b2 100644
--- a/tests/types/test_methods.py
+++ b/tests/types/test_methods.py
@@ -934,6 +934,23 @@ def test_serialize_server_result_drops_2026_only_keys_at_pre_2026_versions(metho
     assert "cacheScope" not in sieved
 
 
+@pytest.mark.parametrize("version", PRE_2026)
+def test_initialize_round_trips_capability_extensions_at_pre_2026_versions(version: str):
+    extensions = {"io.modelcontextprotocol/ui": {"mimeTypes": ["text/html;profile=mcp-app"]}}
+    capabilities = {"tools": {}, "extensions": extensions}
+    result = {"protocolVersion": version, "capabilities": capabilities, "serverInfo": {"name": "S", "version": "1"}}
+    sieved = methods.serialize_server_result("initialize", version, result)
+    assert sieved["capabilities"] == capabilities
+    parsed = methods.parse_server_result("initialize", version, sieved)
+    assert isinstance(parsed, types.InitializeResult)
+    assert parsed.capabilities.extensions == extensions
+    client_info = {"name": "C", "version": "1"}
+    params = {"protocolVersion": version, "capabilities": {"extensions": extensions}, "clientInfo": client_info}
+    request = methods.parse_client_request("initialize", version, params)
+    assert isinstance(request, types.InitializeRequest)
+    assert request.params.capabilities.extensions == extensions
+
+
 def test_serialize_server_result_keeps_2026_only_keys_at_2026_07_28():
     dumped = MONOLITH_RESULT_FIXTURES["tools/list"].model_dump(by_alias=True, mode="json", exclude_none=True)
     sieved = methods.serialize_server_result("tools/list", "2026-07-28", dumped)
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors -p no:pretty tests/server/mcpserver/test_extension.py tests/server/test_apps.py tests/server/test_extensions_capability.py tests/types/test_methods.py
: '>>>>> End Test Output'
git checkout a525a3d9bece967d91534b746a6c842931b7b4ec -- tests/server/mcpserver/test_extension.py tests/server/test_apps.py tests/server/test_extensions_capability.py tests/types/test_methods.py
