---
title: How OrionX AI Assistant Turns a Message into an Edit
series: orionx-ai
chapter: 2
updated: 2026-12-17
permalink: orionx_ai_assistant.html
translation: /orionx_ai_assistant_kr.html
summary: Follow a request from WPF and WebView2 to the AI gateway and a local MCP server. Replay a tool call in C# and recover an interrupted answer in TypeScript.
---

> Move the invoice title 3 mm to the right. Leave the file unsaved.

In [the first article]({{ '/orionx_mcp.html' | relative_url }}), we added 3 to the title's X coordinate of 18 and sent 21 to `orionx_update_items`. This time we'll type just the sentence above. Three things happen at different times. The model says it will move the title, a tool request arrives, and the title actually moves.

Here's one possible exchange for a fictional invoice that's already open. The model can choose a different sequence of tools for the same question.

## Which process does the work?

OrionX AI Assistant is a .NET 10 WPF application. Its React and TypeScript chat UI runs inside WebView2. When the user presses Send, the page passes a message to the host through WebView2. The C# host manages the conversation and sends text fragments and confirmation requests back to the page.

<figure class="orion-flow desktop-flow">
  <div><strong>React chat</strong><span>WebView2 messages · questions, answers and approvals</span></div>
  <div class="broker"><strong>WPF host</strong><span>Coordinates both connections and decides when to run a tool</span></div>
  <div class="orion-hosts">
    <div><strong>AI gateway</strong><span>Remote · model requests and conversation state</span></div>
    <div><strong>OrionX MCP</strong><span>Local · read items and edit designs</span></div>
  </div>
  <figcaption>The desktop host manages both connections. Tool results pass through the host into the next model request.</figcaption>
</figure>

The host talks HTTP to the gateway and uses standard input and output with the local MCP process. Even though edits run on the PC, the tool results needed by the model travel back through the gateway. Results can contain text and images, so it matters which items we read and which fields we remove.

| Boundary | Message | What the receiver does |
|---|---|---|
| React → WPF | `{ "type": "send", "text": "…" }` | Begin a turn with the user's text |
| Gateway → WPF | `text.delta` | Accumulate a fragment and pass it to the UI |
| WPF → React | `{ "type": "delta", "text": "…" }` | Append to the current answer |
| WPF → React | `{ "type": "textReset", "reason": "…" }` | Prepare to replace the current answer |

If the UI never sees a `delta`, first check whether the host received a `text.delta` from the gateway. The two names belong to different connections.

## Agreeing on the tools for a session

The host reads the MCP tool list once when starting the local server. Two installations can have a tool named `orionx_update_items` with different input schemas. At session creation the host sends a hash of each definition along with the tool's name.

1. Form a JSON object with the description, input schema and name.
2. Sort object keys at every level, preserving array order.
3. Serialize without extra whitespace and compute SHA-256 over the UTF-8 bytes.
4. The gateway checks each name and hash against its catalog, then applies the session policy.

An unknown definition surfaces at session creation. A known tool withheld by policy goes on the excluded list. The host checks that list again just before calling the tool. This allows editing and saving to be controlled independently.

Sometimes the tool name alone tells us too little. A request for output can optionally include a first-page preview, which may contain actual printed data. When a session disallows sharing data values, the host checks that option and also removes image blocks from output job results before forwarding them.

## How one message can take three turns

Suppose we know the title's item ID but still need its position. Here a **turn** is one request to the model and the response to that request. Returning the results of local tools starts the next turn.

| Turn | What the host sends | What the model returns |
|---|---|---|
| 1 | The user's sentence | A request to read `_7` with `orionx_get_items` |
| 2 | A result giving X as 18 mm | A request to set `x_mm` to 21 |
| 3 | The result of the approved edit | A reply saying the title moved and the file remains unsaved |

`clientTurnId` identifies one turn at the gateway. `toolUseId` pairs a model's tool request with its result. The JSON-RPC `id` pairs a local MCP request with its reply. Sending the number 12 from our first article back as the tool use ID would leave the second turn's request unanswered.

The C# example reads the name and arguments from the previous article's `edit.json`. Without a file it uses the same synthetic input. For this exercise we allow just one specific change to the title.

{% capture source %}{% include_relative examples/ReplayTurn.cs %}{% endcapture %}
{% assign replay = source | split: '// ---' %}
{% capture source %}{% include_relative examples/TurnText.ts %}{% endcapture %}
{% assign text_parts = source | split: '// ---' %}

```csharp
{{ replay[0] | strip }}
```

## Reading events from the response stream

The gateway streams its response as server-sent events (SSE). Here's a text fragment followed by a heartbeat comment.

```text
event: text.delta
data: {"text":"Checking the title."}

: hb

```

A network read can return part of a JSON object or several events at once. In the [SSE format](https://html.spec.whatwg.org/multipage/server-sent-events.html#event-stream-interpretation), a blank line ends an event. Lines starting with a colon are comments. The following code builds a simulated stream for the second turn.

```csharp
{{ replay[1] | strip }}
```

This small reader handles the subset used by the gateway, a named event and one line of JSON. It reads from a `StringReader`. Even a complete final `data` line stays undelivered if the terminating blank line never arrives.

```csharp
{{ replay[2] | strip }}
```

## When is a tool request ready to run?

A `text.delta` can go straight to the screen. Each `tool.call` goes on a waiting list. On a normal stream, `turn.completed` with a stop reason of `toolUse` releases that list for execution checks.

```csharp
{{ replay[3] | strip }}
```

{% include orionx-turn.html %}

If the connection drops immediately after a tool request, the final outcome of that turn is still unknown. The real client checks its status with the same `clientTurnId`. If it recovers a completed result, it uses the calls in that result. Appending the provisional list from the stream would duplicate the edit.

## Matching an approval to a result

The host builds the edit confirmation from the parsed arguments and the tool definitions. Even when the prose says “I'll only move the title,” the user can inspect the actual target and value. If a response contains several proposed edits, the confirmation lists the edits under consideration. The MCP server asks separately about saving or restoring.

The example checks approval, the tool name and the entire argument object. Approval for 21 mm won't pass the check if the requested position changes to 24 mm. The program increments a counter in place of a real edit. A refusal returns an error result bearing the original `toolUseId`. The refusal and approval tests replay the same request as two independent scenarios.

```csharp
{{ replay[4] | strip }}
```

The host executes a batch of calls in order. If the gateway has A and B pending, it needs one result for each. A list of two results both labeled A still leaves B unanswered. The continuation uses a fresh `clientTurnId` and preserves each original `toolUseId`.

If the user has switched designs and a result reports `live.documentFollowed`, the host stops the remaining calls and asks about the switch. The Stop button also interrupts work in progress. To reverse an edit that already ran, check the design's undo history or restore a checkpoint separately.

## Recovering an answer without showing it twice

If the screen shows `Title` and the recovered answer is `Title at 21 mm`, append only ` at 21 mm`. When the two beginnings disagree, reset the current answer. A `text.reset` on the regular stream also clears the accumulated text for that answer.

The TypeScript example below isolates the decision about which changes the host should send to the UI. Earlier turns stay untouched.

```typescript
{{ text_parts[0] | strip }}
```

<details class="sample" markdown="1">
<summary>Test a suffix, a replacement, an identical reply and an empty reply</summary>

```typescript
{{ text_parts[1] | strip }}
```

</details>

## Replaying the exchange offline

Download [ReplayTurn.cs]({{ '/pages/orionx/examples/ReplayTurn.cs' | relative_url }}){:download="ReplayTurn.cs"} and run it with the .NET 10 SDK. Everything runs locally without contacting a model or opening a design.

<details class="sample" markdown="1">
<summary>Check incomplete events, refusals and approvals</summary>

```csharp
{{ replay[5] | strip }}
```

</details>

```sh
dotnet run --file ReplayTurn.cs
```

```text
incomplete, endTurn or error -> 0 edits
declined -> 0 edits
approved -> 1 edit, result for move-title
```

To connect the two articles, save [MoveTitle.cs]({{ '/pages/orionx/examples/MoveTitle.cs' | relative_url }}){:download="MoveTitle.cs"} in the same directory. The second command below also prints the simulated events and the request for the following turn. Look for `move-title` in both places and compare the two turn IDs.

```sh
dotnet run --file MoveTitle.cs -- --emit > edit.json
dotnet run --file ReplayTurn.cs -- edit.json --trace
```

The display recovery example [TurnText.ts]({{ '/pages/orionx/examples/TurnText.ts' | relative_url }}){:download="TurnText.ts"} uses the TypeScript compiler and Node.js. Its four lines are `append`, `reset,append`, `no change` and `reset`.

```sh
tsc --strict --target es2022 TurnText.ts
node TurnText.js
```

These tests separate two similar-looking problems. If an answer appears twice, inspect how the UI combines strings. If the title moves twice, inspect the actual tool calls and the position before and after each one.
