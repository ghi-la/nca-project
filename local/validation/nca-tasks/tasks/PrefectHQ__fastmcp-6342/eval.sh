#!/bin/bash
set -uxo pipefail
cd /testbed
git config --global --add safe.directory /testbed
git status
git -c core.fileMode=false diff 936a9659d871318fc314e7210a191884eeeb8d80
git checkout 936a9659d871318fc314e7210a191884eeeb8d80 -- tests/client/sampling/handlers/test_anthropic_handler.py tests/client/sampling/handlers/test_google_genai_handler.py tests/client/sampling/handlers/test_openai_handler.py
git apply -v - <<'EOF_NCA_TEST_PATCH_7f3a'
diff --git a/tests/client/sampling/handlers/test_anthropic_handler.py b/tests/client/sampling/handlers/test_anthropic_handler.py
index 4235818afb..76d56da7d2 100644
--- a/tests/client/sampling/handlers/test_anthropic_handler.py
+++ b/tests/client/sampling/handlers/test_anthropic_handler.py
@@ -226,9 +226,38 @@ def test_message_to_create_message_result():
         content=TextContent(type="text", text="HELPFUL CONTENT FROM A VERY SMART LLM"),
         role="assistant",
         model="claude-3-5-sonnet-20241022",
+        stop_reason="endTurn",
     )
 
 
+@pytest.mark.parametrize(
+    ("anthropic_stop_reason", "expected"),
+    [
+        ("end_turn", "endTurn"),
+        ("stop_sequence", "stopSequence"),
+        ("max_tokens", "maxTokens"),
+    ],
+)
+def test_message_to_create_message_result_maps_stop_reason(
+    anthropic_stop_reason: Any, expected: str
+):
+    """Without tools, a reply cut off at max_tokens must say so too."""
+    message = Message(
+        id="msg_123",
+        type="message",
+        role="assistant",
+        content=[TextBlock(type="text", text="partial")],
+        model="claude-3-5-sonnet-20241022",
+        stop_reason=anthropic_stop_reason,
+        stop_sequence="END" if anthropic_stop_reason == "stop_sequence" else None,
+        usage=Usage(input_tokens=10, output_tokens=20),
+    )
+
+    result = AnthropicSamplingHandler._message_to_create_message_result(message)
+
+    assert result.stop_reason == expected
+
+
 def test_message_to_result_with_tools():
     message = Message(
         id="msg_123",
diff --git a/tests/client/sampling/handlers/test_google_genai_handler.py b/tests/client/sampling/handlers/test_google_genai_handler.py
index 03f32cbb83..2b4417212e 100644
--- a/tests/client/sampling/handlers/test_google_genai_handler.py
+++ b/tests/client/sampling/handlers/test_google_genai_handler.py
@@ -7,6 +7,7 @@
     from google.genai import Client as GoogleGenaiClient
     from google.genai.types import (
         Candidate,
+        FinishReason,
         FunctionCall,
         FunctionCallingConfigMode,
         GenerateContentResponse,
@@ -190,6 +191,7 @@ async def test_response_to_create_message_result():
     # Create a mock response
     mock_response = MagicMock(spec=GenerateContentResponse)
     mock_response.text = "HELPFUL CONTENT FROM GEMINI"
+    mock_response.candidates = [Candidate(finish_reason=FinishReason.STOP)]
 
     result: CreateMessageResult = _response_to_create_message_result(
         response=mock_response, model="gemini-2.0-flash-exp"
@@ -198,9 +200,23 @@ async def test_response_to_create_message_result():
         content=TextContent(type="text", text="HELPFUL CONTENT FROM GEMINI"),
         role="assistant",
         model="gemini-2.0-flash-exp",
+        stop_reason="endTurn",
     )
 
 
+async def test_response_to_create_message_result_reports_max_tokens():
+    """Without tools, a reply cut off at max_tokens must say so too."""
+    mock_response = MagicMock(spec=GenerateContentResponse)
+    mock_response.text = "partial"
+    mock_response.candidates = [Candidate(finish_reason=FinishReason.MAX_TOKENS)]
+
+    result = _response_to_create_message_result(
+        response=mock_response, model="gemini-2.0-flash-exp"
+    )
+
+    assert result.stop_reason == "maxTokens"
+
+
 def test_convert_tool_choice_to_google_genai():
     # Test auto mode
     result = _convert_tool_choice_to_google_genai(ToolChoice(mode="auto"))
diff --git a/tests/client/sampling/handlers/test_openai_handler.py b/tests/client/sampling/handlers/test_openai_handler.py
index 7370b6885f..1f1380140e 100644
--- a/tests/client/sampling/handlers/test_openai_handler.py
+++ b/tests/client/sampling/handlers/test_openai_handler.py
@@ -317,9 +317,39 @@ async def test_chat_completion_to_create_message_result():
         content=TextContent(type="text", text="HELPFUL CONTENT FROM A VERY SMART LLM"),
         role="assistant",
         model="gpt-4o-mini",
+        stop_reason="endTurn",
     )
 
 
+@pytest.mark.parametrize(
+    ("finish_reason", "expected"),
+    [("stop", "endTurn"), ("length", "maxTokens")],
+)
+def test_chat_completion_to_create_message_result_maps_stop_reason(
+    finish_reason: Any, expected: str
+):
+    """Without tools, a reply cut off at max_tokens must say so too."""
+    chat_completion = ChatCompletion(
+        id="123",
+        created=123,
+        model="gpt-4o-mini",
+        object="chat.completion",
+        choices=[
+            Choice(
+                message=ChatCompletionMessage(content="partial", role="assistant"),
+                finish_reason=finish_reason,
+                index=0,
+            )
+        ],
+    )
+
+    result = OpenAISamplingHandler._chat_completion_to_create_message_result(
+        chat_completion
+    )
+
+    assert result.stop_reason == expected
+
+
 def test_convert_messages_raises_on_unsupported_content_type():
     """Unsupported content types should raise ValueError.
 
EOF_NCA_TEST_PATCH_7f3a
: '>>>>> Start Test Output'
pytest -rA --color=no -p no:cacheprovider --continue-on-collection-errors tests/client/sampling/handlers/test_anthropic_handler.py tests/client/sampling/handlers/test_google_genai_handler.py tests/client/sampling/handlers/test_openai_handler.py
: '>>>>> End Test Output'
git checkout 936a9659d871318fc314e7210a191884eeeb8d80 -- tests/client/sampling/handlers/test_anthropic_handler.py tests/client/sampling/handlers/test_google_genai_handler.py tests/client/sampling/handlers/test_openai_handler.py
