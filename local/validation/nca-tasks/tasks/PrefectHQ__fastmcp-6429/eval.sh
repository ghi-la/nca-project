#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 3fed0541f1bf0ebf0909a95db1e88a18e57bec00
git checkout 3fed0541f1bf0ebf0909a95db1e88a18e57bec00 -- tests/client/telemetry/test_client_tracing.py tests/server/telemetry/test_server_tracing.py tests/telemetry/test_span_attributes.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/client/telemetry/test_client_tracing.py b/tests/client/telemetry/test_client_tracing.py
index 2e266d9150..4c579e1a87 100644
--- a/tests/client/telemetry/test_client_tracing.py
+++ b/tests/client/telemetry/test_client_tracing.py
@@ -66,6 +66,7 @@ def add(a: int, b: int) -> int:
         assert client_span.attributes["mcp.method.name"] == "tools/call"
         # gen_ai semantic conventions
         assert client_span.attributes["gen_ai.tool.name"] == "add"
+        assert client_span.attributes["gen_ai.operation.name"] == "execute_tool"
         # RPC attributes must NOT be present
         assert "rpc.system" not in client_span.attributes
         assert "rpc.method" not in client_span.attributes
@@ -227,6 +228,7 @@ def welcome(name: str) -> str:
         assert client_span.attributes["mcp.method.name"] == "prompts/get"
         # gen_ai semantic conventions
         assert client_span.attributes["gen_ai.prompt.name"] == "welcome"
+        assert "gen_ai.operation.name" not in client_span.attributes
         # RPC attributes must NOT be present
         assert "rpc.system" not in client_span.attributes
         assert "rpc.method" not in client_span.attributes
diff --git a/tests/server/telemetry/test_server_tracing.py b/tests/server/telemetry/test_server_tracing.py
index 0fceafa414..f3817bfd76 100644
--- a/tests/server/telemetry/test_server_tracing.py
+++ b/tests/server/telemetry/test_server_tracing.py
@@ -38,6 +38,7 @@ def greet(name: str) -> str:
         assert span.attributes["mcp.method.name"] == "tools/call"
         # gen_ai semantic conventions
         assert span.attributes["gen_ai.tool.name"] == "greet"
+        assert span.attributes["gen_ai.operation.name"] == "execute_tool"
         # RPC attributes must NOT be present
         assert "rpc.system" not in span.attributes
         assert "rpc.service" not in span.attributes
@@ -194,6 +195,7 @@ def greeting(name: str) -> str:
         assert span.attributes["mcp.method.name"] == "prompts/get"
         # gen_ai semantic conventions
         assert span.attributes["gen_ai.prompt.name"] == "greeting"
+        assert "gen_ai.operation.name" not in span.attributes
         # RPC attributes must NOT be present
         assert "rpc.system" not in span.attributes
         assert "rpc.service" not in span.attributes
diff --git a/tests/telemetry/test_span_attributes.py b/tests/telemetry/test_span_attributes.py
index 554a288cb8..76ce94d1ce 100644
--- a/tests/telemetry/test_span_attributes.py
+++ b/tests/telemetry/test_span_attributes.py
@@ -176,6 +176,7 @@ def test_known_span_attributes_are_available_on_start(
         "mcp.method.name": "tools/call",
         "fastmcp.component.key": "tool:echo@",
         "gen_ai.tool.name": "echo",
+        "gen_ai.operation.name": "execute_tool",
     }
     assert recorder.attributes["server test"] == {
         "mcp.method.name": "tools/call",
@@ -183,6 +184,7 @@ def test_known_span_attributes_are_available_on_start(
         "fastmcp.component.type": "tool",
         "fastmcp.component.key": "tool:echo@",
         "gen_ai.tool.name": "echo",
+        "gen_ai.operation.name": "execute_tool",
     }
     assert recorder.attributes["initialize test"] == {
         "fastmcp.span.seam": True,
@@ -209,6 +211,7 @@ def test_known_span_attributes_are_available_on_start(
             "mcp.method.name": "tools/call",
             "fastmcp.component.key": "tool:echo@",
             "gen_ai.tool.name": "echo",
+            "gen_ai.operation.name": "execute_tool",
         },
         id="client_span",
     ),
@@ -228,6 +231,7 @@ def test_known_span_attributes_are_available_on_start(
             "fastmcp.component.type": "tool",
             "fastmcp.component.key": "tool:echo@",
             "gen_ai.tool.name": "echo",
+            "gen_ai.operation.name": "execute_tool",
         },
         id="server_span",
     ),
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/client/telemetry/test_client_tracing.py tests/server/telemetry/test_server_tracing.py tests/telemetry/test_span_attributes.py
: '>>>>> End Test Output'
git checkout 3fed0541f1bf0ebf0909a95db1e88a18e57bec00 -- tests/client/telemetry/test_client_tracing.py tests/server/telemetry/test_server_tracing.py tests/telemetry/test_span_attributes.py
