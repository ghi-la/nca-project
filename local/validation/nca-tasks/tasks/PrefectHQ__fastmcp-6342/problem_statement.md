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

