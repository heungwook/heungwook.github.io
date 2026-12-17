---
title: Moving an Invoice Title 3 mm with OrionX MCP
series: orionx-ai
chapter: 1
updated: 2026-12-17
permalink: orionx_mcp.html
translation: /orionx_mcp_kr.html
summary: Build an OrionX MCP edit request in C#. Read the starting coordinate, check the proposed change and trace which position ends up in a checkpoint and which one reaches a file.
---

I moved an invoice title 3 mm to the right. The preview shows the new position. When I open the original file again, the title is still on the left. Did the edit fail?

In this example the title on a fictional invoice starts 18 mm from the left edge. The goal is to **move it to 21 mm in the open design and keep the original file intact**. Tracking the two copies of the title explains why the preview and the file can disagree.

## How a call reaches the design

The [OrionX web editor]({{ '/doc202401_01_overview.html' | relative_url }}) sends commands through a web host to the print engine. Here a Model Context Protocol (MCP) client starts a local Windows process, `OrionX.Mcp.exe`. Neither the ASP.NET Core nor the Spring Boot web editor hosts this server.

<figure class="orion-flow desktop-flow">
  <div><strong>MCP client</strong><span>Tool name and JSON arguments over standard input and output</span></div>
  <div class="broker"><strong>OrionX.Mcp.exe</strong><span>Validate arguments and route the command by design handle</span></div>
  <div class="orion-hosts">
    <div><strong>Open a file</strong><span>Inherited pipes to a dedicated worker</span></div>
    <div><strong>Attach to a designer</strong><span>Local named pipe to a window with the user's consent</span></div>
  </div>
  <figcaption>Both paths use the OrionX design engine to read and edit items.</figcaption>
</figure>

The server validates the arguments and translates the call into an engine command. The two processes share definitions for their requests and replies. The existing report engine still measures text and draws the page.

Following the [MCP tools specification](https://modelcontextprotocol.io/specification/2025-11-25/server/tools), a client uses `tools/list` to discover the tools and their input schemas, then `tools/call` to invoke one of them. Check the actual list. An installation may allow inspection while leaving out editing or saving, depending on configuration and engine support. `orionx_get_server_info` reports the settings and whether the corresponding tools are listed.

## Finding the title on page zero

When a worker opens a file with `orionx_open_design`, the reply carries a `design_handle`. If the status is `pending`, wait for `retry_after_ms` and repeat that open request. Use the handle for the next step once the status is `ready`. All handles and item IDs below are synthetic.

```json
{
  "jsonrpc": "2.0", "id": 9, "method": "tools/call",
  "params": {
    "name": "orionx_list_items",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "design_page_index": 0, "types": ["text"], "name_contains": "Title"
    }
  }
}
```

Design pages start at zero. `name_contains` searches the name assigned to the item. `text_contains` searches the text it displays. Two labels on the same page could both print “Invoice” while their names are `InvoiceTitle` and `CopyTitle`.

Check subsequent batches if `next_cursor` is present. Suppose we compare the page, name and type and find that `InvoiceTitle` has `item_id` equal to `_7`. The ID identifies the object even if it appears first in the list.

```json
{
  "jsonrpc": "2.0", "id": 10, "method": "tools/call",
  "params": {
    "name": "orionx_get_items",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "item_ids": ["_7"], "sections": ["patch"]
    }
  }
}
```

Each item in `orionx_get_items` has a `row` with its position and size. Request the `patch` section to see writable properties in the form an edit accepts. Treat strings from the design as data to display.

## Turning a relative move into an absolute position

`x_mm` specifies the new position. Sending 3 would move the title to 3 mm from the edge. Add 3 to the current 18 and send **21**. A child of a group uses the group's origin. With an unrotated group starting at 10 mm and a local X of 8 mm, the very same move would require 11.

To keep the coordinate system explicit, this C# example refuses grouped items. `before` represents one element from the `items` array returned by the read.

{% capture source %}{% include_relative examples/MoveTitle.cs %}{% endcapture %}
{% assign move = source | split: '// ---' %}

```csharp
{{ move[0] | strip }}
```

Only the property being changed belongs in `set`. Writing back an entire object could undo an unrelated change the user made since the read. Retaining the target also avoids adding 3 to 21 again if the first reply is lost.

## Checking the change before applying it

```json
{
  "jsonrpc": "2.0", "id": 11, "method": "tools/call",
  "params": {
    "name": "orionx_update_items",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "dry_run": true,
      "updates": [{ "item_id": "_7", "set": { "x_mm": 21 } }]
    }
  }
}
```

With `dry_run` set to true, the engine checks the proposed update against this design. It draws no page and creates no checkpoint. To apply the change after checking it, set `dry_run` to false and use a fresh JSON-RPC request ID.

```csharp
{{ move[1] | strip }}
```

The three identifiers have different lifetimes. `id` pairs one request with its reply, `design_handle` identifies the open design and `item_id` selects the object within it. With `--emit` the program prints the second request to standard output. It never sends it to a server.

## Reading each item's result

First check for a JSON-RPC error and the MCP result's `isError` flag. Even when the tool call succeeds, inspect every entry in `structuredContent.results`.

| Status | What happened on a real write | What to inspect |
|---|---|---|
| `applied` | The engine read back the requested value | Checkpoint and current position |
| `rejected` | This entry could not be written | Rejected properties and reason |
| `mismatch` | The write happened, but the stored value differs | `requested` and `actual` in `mismatches` |

If two out of three items change in one call, a single checkpoint contains both changes. The checkpoint ID alone tells us nothing about the third item. This example expects a single update and checks the result count, index and dry-run flag before interpreting its status.

```csharp
{{ move[2] | strip }}
```

<details class="sample" markdown="1">
<summary>Try a mismatch and a rejection for the same request</summary>

```csharp
{{ move[4] | strip }}
```

</details>

## Comparing a checkpoint with the saved file

On the worker path, the server serializes edits on the same handle. It sends the mutation followed by `McpCheckpoint` when something changed. The engine serializes the modified design and verifies it can load the result. That checkpoint lets the server recover the open design.

{% include orionx-edit.html %}

Starting at `c0`, the first applied edit leaves `c1`. If an idle worker is released while the design has unsaved changes, the next worker reloads the verified checkpoint. Starting again from the original file would lose those 3 mm.

We can now draw the design page using the same handle. Choose `design` to check layout. To see the printed result with data and page flow applied, choose `as_printed` and specify a physical page. A single design page can produce many sheets of paper.

```json
{
  "jsonrpc": "2.0", "id": 13, "method": "tools/call",
  "params": {
    "name": "orionx_render_preview",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "mode": "design", "design_page_index": 0
    }
  }
}
```

To keep a file, call `orionx_save_design` separately and confirm its destination. For an existing file opened in a worker, leaving out the destination writes a new file beside the original. The handle now points to the new file and `state.dirty` becomes false. The title in the original still sits at 18 mm.

## Editing a window the user already has open

Enable AI connections in the designer, locate the window with `orionx_list_designers` and request a connection with `orionx_attach_designer`. Once the user agrees, the returned handle addresses that window. Read `design_page_index` and `item_ids` from `orionx_get_selection` to identify the selected title.

Live edits appear on screen. The designer keeps a journal of changes where the worker would keep whole-design checkpoints like `c0` and `c1`. When the user opens another document, the same handle can follow it. On `live.documentFollowed`, read the new selection and position before making another edit. The previous document's `_7` could mean something quite different here.

## Running the example on .NET 10

Download [MoveTitle.cs]({{ '/pages/orionx/examples/MoveTitle.cs' | relative_url }}){:download="MoveTitle.cs"} and run it as a [.NET 10 file-based app](https://learn.microsoft.com/en-us/dotnet/core/sdk/file-based-apps). The directive at the top disables Native AOT for reflection-based serialization of anonymous objects. You can check the coordinates and the synthetic replies without installing OrionX.

<details class="sample" markdown="1">
<summary>Compare the two requests and check the position after the edit</summary>

```csharp
{{ move[3] | strip }}
```

</details>

```sh
dotnet run --file MoveTitle.cs
dotnet run --file MoveTitle.cs -- --emit > edit.json
```

```text
would apply
applied at c1
read back 21 mm
mismatch and rejection checked
```

The first command prints the four lines above. The second writes the proposed edit to `edit.json`. [The next article follows OrionX AI Assistant as it decides when to execute that request]({{ '/orionx_ai_assistant.html' | relative_url }}).
