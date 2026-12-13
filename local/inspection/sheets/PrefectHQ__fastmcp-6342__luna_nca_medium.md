# PrefectHQ__fastmcp-6342 (luna_nca_medium)

- https://github.com/PrefectHQ/fastmcp/issues/6341
- https://github.com/PrefectHQ/fastmcp/pull/6342 (gold)
- image: `swebench/sweb.eval.x86_64.prefecthq_1776_fastmcp-6342:latest`

## 1. Issue

Sampling handlers drop the stop reason when no tools are offered, so a max_tokens cutoff looks finished
### What happened?

The Anthropic, OpenAI and Google GenAI sampling handlers map the provider's stop reason to MCP's only when the request offers tools. Without tools, the `CreateMessageResult` they return has no `stopReason`, so a reply that was cut off at `max_tokens` looks the same as a finished one. The server that asked for the sample can't tell it got a truncated answer.

With tools, the same provider response comes back with `stopReason: "maxTokens"` (`_message_to_result_with_tools`, `_chat_completion_to_result_with_tools` and `_response_to_result_with_tools` each map it). The no-tools converters (`_message_to_create_message_result`, `_chat_completion_to_create_message_result`, `_response_to_create_message_result`) leave it out.

### Example Code

```python
import asyncio
from unittest.mock import AsyncMock, MagicMock

from mcp_types import CreateMessageRequestParams, SamplingMessage, TextContent
from openai import AsyncOpenAI
from openai.types.chat import ChatCompletion, ChatCompletionMessage
from openai.types.chat.chat_completion import Choice

from fastmcp.client.sampling.handlers.openai import OpenAISamplingHandler

# The model ran out of tokens mid-answer.
truncated = ChatCompletion(
    id="1",
    created=0,
    model="gpt-4o-mini",
    object="chat.completion",
    choices=[
        Choice(
            index=0,
            finish_reason="length",
            message=ChatCompletionMessage(role="assistant", content="The three steps are: first,"),
        )
    ],
)
client = MagicMock(spec=AsyncOpenAI)
client.chat.completions.create = AsyncMock(return_value=truncated)
handler = OpenAISamplingHandler(default_model="gpt-4o-mini", client=client)

messages = [SamplingMessage(role="user", content=TextContent(type="text", text="List three steps."))]


async def demo():
    plain = await handler(messages, CreateMessageRequestParams(messages=messages, max_tokens=8), None)
    print("without tools:", plain.stop_reason)
    # without tools: None
    # (with tools, the same response gives stop_reason "maxTokens")


if __name__ == "__main__":
    asyncio.run(demo())
```

### Version Information

```Text
FastMCP version:                             main at 936a9659
MCP version:                                                   2.3.0
Python version:                                               3.12.5
Platform:                               macOS-26.6.2-arm64-arm-64bit
```

🤖 Generated with Claude Code. I have a fix with tests ready and will open a PR for it.

## 2. Patch of the agent

```diff
diff --git a/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py b/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py
index 847f343..7c72bf8 100644
--- a/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py
+++ b/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py
@@ -344,10 +344,22 @@ class AnthropicSamplingHandler:
             block.text for block in message.content if isinstance(block, TextBlock)
         )
         if text:
+            if message.stop_reason == "tool_use":
+                stop_reason: StopReason = "toolUse"
+            elif message.stop_reason == "end_turn":
+                stop_reason = "endTurn"
+            elif message.stop_reason == "max_tokens":
+                stop_reason = "maxTokens"
+            elif message.stop_reason == "stop_sequence":
+                stop_reason = "stopSequence"
+            else:
+                stop_reason = "endTurn"
+
             return CreateMessageResult(
                 content=TextContent(type="text", text=text),
                 role="assistant",
                 model=message.model,
+                stop_reason=stop_reason,
             )
 
         raise ValueError(
diff --git a/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py b/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py
index d586a16..cfae9e4 100644
--- a/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py
+++ b/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py
@@ -335,8 +335,10 @@ def _response_to_create_message_result(
     model: str,
 ) -> CreateMessageResult:
     """Convert Google GenAI response to CreateMessageResult (no tools)."""
+    candidates = getattr(response, "candidates", None)
+    candidate = candidates[0] if candidates and candidates[0] else None
     if not (text := response.text):
-        candidate = _get_candidate_from_response(response)
+        candidate = candidate or _get_candidate_from_response(response)
         # Check if the response only contained thinking
         has_thoughts = (
             candidate.content
@@ -351,10 +353,27 @@ def _response_to_create_message_result(
             msg = f"No content in response (finish_reason={candidate.finish_reason})"
         raise ValueError(msg)
 
+    finish_reason = candidate.finish_reason if candidate else None
+    has_function_calls = bool(
+        candidate
+        and candidate.content
+        and candidate.content.parts
+        and any(part.function_call is not None for part in candidate.content.parts)
+    )
+    if has_function_calls:
+        stop_reason: StopReason = "toolUse"
+    elif finish_reason == "MAX_TOKENS":
+        stop_reason = "maxTokens"
+    elif finish_reason == "STOP":
+        stop_reason = "endTurn"
+    else:
+        stop_reason = "endTurn"
+
     return CreateMessageResult(
         content=TextContent(type="text", text=text),
         role="assistant",
         model=model,
+        stop_reason=stop_reason,
     )
 
 
diff --git a/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py b/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py
index fb8828e..f807852 100644
--- a/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py
+++ b/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py
@@ -394,10 +394,20 @@ class OpenAISamplingHandler:
         first_choice = chat_completion.choices[0]
 
         if content := first_choice.message.content:
+            if first_choice.finish_reason == "tool_calls":
+                stop_reason: StopReason = "toolUse"
+            elif first_choice.finish_reason == "length":
+                stop_reason = "maxTokens"
+            elif first_choice.finish_reason == "stop":
+                stop_reason = "endTurn"
+            else:
+                stop_reason = "endTurn"
+
             return CreateMessageResult(
                 content=TextContent(type="text", text=content),
                 role="assistant",
                 model=chat_completion.model,
+                stop_reason=stop_reason,
             )
 
         raise ValueError("No content in response from completion")
```

## 3. Full test suite (L1)

No test broken, out of 10685 that pass with the gold patch.

## 4. Gold patch

```diff
diff --git a/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py b/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py
index 847f343728..460d8dd559 100644
--- a/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py
+++ b/fastmcp_slim/fastmcp/client/sampling/handlers/anthropic.py
@@ -52,6 +52,18 @@
 )
 
 
+def _stop_reason(message: Message) -> StopReason:
+    """Map Anthropic's stop reason to MCP's, so a caller can tell a reply cut off
+    at max_tokens from a finished one."""
+    if message.stop_reason == "tool_use":
+        return "toolUse"
+    if message.stop_reason == "max_tokens":
+        return "maxTokens"
+    if message.stop_reason == "stop_sequence":
+        return "stopSequence"
+    return "endTurn"
+
+
 def _image_content_to_anthropic_block(content: ImageContent) -> ImageBlockParam:
     """Convert MCP ImageContent to Anthropic ImageBlockParam."""
     if content.mime_type not in _ANTHROPIC_IMAGE_MEDIA_TYPES:
@@ -348,6 +360,7 @@ def _message_to_create_message_result(
                 content=TextContent(type="text", text=text),
                 role="assistant",
                 model=message.model,
+                stop_reason=_stop_reason(message),
             )
 
         raise ValueError(
@@ -411,19 +424,6 @@ def _message_to_result_with_tools(
         if len(message.content) == 0:
             raise ValueError("No content in response from Anthropic")
 
-        # Determine stop reason
-        stop_reason: StopReason
-        if message.stop_reason == "tool_use":
-            stop_reason = "toolUse"
-        elif message.stop_reason == "end_turn":
-            stop_reason = "endTurn"
-        elif message.stop_reason == "max_tokens":
-            stop_reason = "maxTokens"
-        elif message.stop_reason == "stop_sequence":
-            stop_reason = "stopSequence"
-        else:
-            stop_reason = "endTurn"
-
         # Build content list
         content: list[SamplingMessageContentBlock] = []
 
@@ -451,5 +451,5 @@ def _message_to_result_with_tools(
             content=content,
             role="assistant",
             model=message.model,
-            stop_reason=stop_reason,
+            stop_reason=_stop_reason(message),
         )
diff --git a/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py b/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py
index d586a16483..8634cc5428 100644
--- a/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py
+++ b/fastmcp_slim/fastmcp/client/sampling/handlers/google_genai.py
@@ -11,6 +11,7 @@
         Blob,
         Candidate,
         Content,
+        FinishReason,
         FunctionCall,
         FunctionCallingConfig,
         FunctionCallingConfigMode,
@@ -322,6 +323,14 @@ def _convert_messages_to_google_genai_content(
     return google_messages
 
 
+def _stop_reason(finish_reason: FinishReason | None) -> StopReason:
+    """Map Gemini's finish reason to MCP's stop reason, so a caller can tell a
+    reply cut off at max_tokens from a finished one."""
+    if finish_reason == "MAX_TOKENS":
+        return "maxTokens"
+    return "endTurn"
+
+
 def _get_candidate_from_response(response: GenerateContentResponse) -> Candidate:
     """Extract the first candidate from a response."""
     if response.candidates and response.candidates[0]:
@@ -351,10 +360,12 @@ def _response_to_create_message_result(
             msg = f"No content in response (finish_reason={candidate.finish_reason})"
         raise ValueError(msg)
 
+    candidates = response.candidates
     return CreateMessageResult(
         content=TextContent(type="text", text=text),
         role="assistant",
         model=model,
+        stop_reason=_stop_reason(candidates[0].finish_reason if candidates else None),
     )
 
 
@@ -376,14 +387,7 @@ def _response_to_result_with_tools(
                 has_function_calls = True
                 break
 
-    if has_function_calls:
-        stop_reason = "toolUse"
-    elif finish_reason == "STOP":
-        stop_reason = "endTurn"
-    elif finish_reason == "MAX_TOKENS":
-        stop_reason = "maxTokens"
-    else:
-        stop_reason = "endTurn"
+    stop_reason = "toolUse" if has_function_calls else _stop_reason(finish_reason)
 
     # Build content list
     content: list[SamplingMessageContentBlock] = []
diff --git a/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py b/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py
index fb8828e7df..d3d8f112ad 100644
--- a/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py
+++ b/fastmcp_slim/fastmcp/client/sampling/handlers/openai.py
@@ -61,6 +61,16 @@
 )
 
 
+def _stop_reason(finish_reason: str | None) -> StopReason:
+    """Map OpenAI's finish reason to MCP's stop reason, so a caller can tell a
+    reply cut off at max_tokens from a finished one."""
+    if finish_reason == "tool_calls":
+        return "toolUse"
+    if finish_reason == "length":
+        return "maxTokens"
+    return "endTurn"
+
+
 def _image_content_to_openai_part(
     content: ImageContent,
 ) -> ChatCompletionContentPartImageParam:
@@ -398,6 +408,7 @@ def _chat_completion_to_create_message_result(
                 content=TextContent(type="text", text=content),
                 role="assistant",
                 model=chat_completion.model,
+                stop_reason=_stop_reason(first_choice.finish_reason),
             )
 
         raise ValueError("No content in response from completion")
@@ -459,17 +470,6 @@ def _chat_completion_to_result_with_tools(
         first_choice = chat_completion.choices[0]
         message = first_choice.message
 
-        # Determine stop reason
-        stop_reason: StopReason
-        if first_choice.finish_reason == "tool_calls":
-            stop_reason = "toolUse"
-        elif first_choice.finish_reason == "stop":
-            stop_reason = "endTurn"
-        elif first_choice.finish_reason == "length":
-            stop_reason = "maxTokens"
-        else:
-            stop_reason = "endTurn"
-
         # Build content list
         content: list[TextContent | ToolUseContent] = []
 
@@ -510,5 +510,5 @@ def _chat_completion_to_result_with_tools(
             content=cast(Any, content),
             role="assistant",
             model=chat_completion.model,
-            stop_reason=stop_reason,
+            stop_reason=_stop_reason(first_choice.finish_reason),
         )
```

## 5. Test patch (9 fail-to-pass, 79 pass-to-pass tests)

```diff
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
```
