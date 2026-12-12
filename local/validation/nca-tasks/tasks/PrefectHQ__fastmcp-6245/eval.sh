#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff ea8bb322b08ce606338ffe10f5e630c3b95ae6c3
git checkout ea8bb322b08ce606338ffe10f5e630c3b95ae6c3 -- tests/utilities/openapi/test_schemas.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/server/providers/openapi/test_component_property_refs.py b/tests/server/providers/openapi/test_component_property_refs.py
new file mode 100644
index 0000000000..dbabd063d3
--- /dev/null
+++ b/tests/server/providers/openapi/test_component_property_refs.py
@@ -0,0 +1,130 @@
+"""References that point into a component schema rather than at a whole one."""
+
+from typing import Any
+
+import httpx2
+import pytest
+
+from fastmcp import Client, FastMCP
+from fastmcp.utilities.openapi.schemas import _replace_ref_with_defs
+
+STATUS_REF = {"$ref": "#/components/schemas/Pet/properties/status"}
+STATUS: dict[str, Any] = {"type": "string", "enum": ["available", "sold"]}
+PET = {"type": "object", "properties": {"status": STATUS}}
+
+
+def build_spec(
+    components: dict[str, Any],
+    body: dict[str, Any] | None = None,
+    response: dict[str, Any] | None = None,
+) -> dict[str, Any]:
+    if body is None:
+        body = {
+            "type": "object",
+            "properties": {"status": STATUS_REF},
+            "required": ["status"],
+        }
+    if response is None:
+        response = body
+    return {
+        "openapi": "3.1.0",
+        "info": {"title": "API", "version": "1"},
+        "paths": {
+            "/pets": {
+                "post": {
+                    "operationId": "create_pet",
+                    "requestBody": {
+                        "required": True,
+                        "content": {"application/json": {"schema": body}},
+                    },
+                    "responses": {
+                        "200": {
+                            "description": "OK",
+                            "content": {"application/json": {"schema": response}},
+                        }
+                    },
+                }
+            }
+        },
+        "components": {"schemas": components},
+    }
+
+
+def test_replace_ref_with_defs_keeps_the_pointer_into_the_component():
+    assert _replace_ref_with_defs(STATUS_REF) == {
+        "$ref": "#/$defs/Pet/properties/status"
+    }
+
+
+async def list_only_tool(spec: dict[str, Any]) -> Any:
+    async with httpx2.AsyncClient(base_url="https://api.example.com") as http:
+        server = FastMCP.from_openapi(openapi_spec=spec, client=http)
+        async with Client(server) as client:
+            (tool,) = await client.list_tools()
+    return tool
+
+
+@pytest.mark.parametrize(
+    "components",
+    [
+        pytest.param({"Pet": PET}, id="no other component"),
+        pytest.param(
+            {"Pet": PET, "status": {"type": "integer"}},
+            id="component named like the last segment",
+        ),
+    ],
+)
+async def test_tool_schemas_use_the_referenced_property(components: dict[str, Any]):
+    """The pointer used to be cut to its last segment, so it named a `status`
+    definition: missing, or an unrelated component of that name."""
+    tool = await list_only_tool(build_spec(components))
+
+    assert tool.input_schema["properties"]["status"] == STATUS
+    assert tool.output_schema is not None
+    assert tool.output_schema["properties"]["status"] == STATUS
+
+
+async def test_response_drops_a_referenced_write_only_property():
+    """Responses never contain writeOnly properties, including one reached
+    through a pointer into a component."""
+    components = {
+        "Pet": {
+            "type": "object",
+            "properties": {"secret": {"type": "string", "writeOnly": True}},
+        }
+    }
+    response = {
+        "type": "object",
+        "properties": {
+            "secret": {"$ref": "#/components/schemas/Pet/properties/secret"},
+            "id": {"type": "integer"},
+        },
+        "required": ["secret", "id"],
+    }
+
+    tool = await list_only_tool(build_spec(components, response=response))
+
+    assert tool.output_schema is not None
+    assert tool.output_schema["properties"] == {"id": {"type": "integer"}}
+    assert tool.output_schema["required"] == ["id"]
+
+
+async def test_allof_body_member_pointing_into_a_component_keeps_its_fields():
+    components = {
+        "Pet": {
+            "type": "object",
+            "properties": {
+                "details": {
+                    "type": "object",
+                    "properties": {"color": {"type": "string"}},
+                    "required": ["color"],
+                }
+            },
+        }
+    }
+    body = {"allOf": [{"$ref": "#/components/schemas/Pet/properties/details"}]}
+
+    tool = await list_only_tool(build_spec(components, body=body))
+
+    assert tool.input_schema["properties"] == {"color": {"type": "string"}}
+    assert tool.input_schema["required"] == ["color"]
diff --git a/tests/utilities/openapi/test_schemas.py b/tests/utilities/openapi/test_schemas.py
index 9217279c95..a08a693911 100644
--- a/tests/utilities/openapi/test_schemas.py
+++ b/tests/utilities/openapi/test_schemas.py
@@ -762,3 +762,50 @@ def test_json_success_responses(self, invitation: ResponseInfo):
         responses = {"200": invitation, "201": invitation}
 
         assert extract_output_schema_from_responses(responses) == self.invitation_schema
+
+
+# A pointer into a component, next to a component named like its last segment.
+PET_STATUS_DEFS: dict[str, Any] = {
+    "Pet": {
+        "type": "object",
+        "properties": {"status": {"type": "string", "enum": ["a", "b"]}},
+    },
+    "status": {"type": "integer"},
+}
+
+
+def test_request_defs_keep_the_component_a_pointer_reaches_into():
+    route = HTTPRoute(
+        path="/pets",
+        method="POST",
+        request_body=RequestBodyInfo(
+            required=True,
+            content_schema={
+                "application/json": {
+                    "type": "object",
+                    "properties": {"status": {"$ref": "#/$defs/Pet/properties/status"}},
+                }
+            },
+        ),
+        request_schemas=PET_STATUS_DEFS,
+    )
+
+    schema, _ = _combine_schemas_and_map_params(route)
+
+    assert set(schema["$defs"]) == {"Pet"}
+
+
+def test_output_schema_does_not_inline_a_component_named_like_the_pointer_tail():
+    responses = {
+        "200": ResponseInfo(
+            description="ok",
+            content_schema={
+                "application/json": {"$ref": "#/$defs/Pet/properties/status"}
+            },
+        )
+    }
+
+    schema = extract_output_schema_from_responses(responses, PET_STATUS_DEFS, "3.1.0")
+
+    assert schema is not None
+    assert schema["properties"]["result"] == {"$ref": "#/$defs/Pet/properties/status"}
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/server/providers/openapi/test_component_property_refs.py tests/utilities/openapi/test_schemas.py
: '>>>>> End Test Output'
git checkout ea8bb322b08ce606338ffe10f5e630c3b95ae6c3 -- tests/utilities/openapi/test_schemas.py
