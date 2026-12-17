---
title: One TypeScript Client for Long Polling and WebSockets
series: websockets
chapter: 3
updated: 2026-12-17
summary: The editor can have several commands in flight. Each reply carries the ID of the command it completes, even when replies arrive out of order.
permalink: doc202401_03_webwocket_client.html
folder: doc202401
---

Imagine opening a report and asking for the font list while the first page is drawing. The smaller font request might finish first. If the client simply ran the oldest callback, the drawing code would receive a list of font names.

## Choose the transport once

The React clients for ASP.NET Core and Spring Boot read the server configuration before opening the editor session. Despite its historical name, `WebSocketConfig` also manages HTTP long polling.

- In polling mode, the client opens a logical session and starts waiting for replies. It sends commands with separate HTTP requests.
- In WebSocket mode, the ASP.NET Core edition uses a [reconnecting WebSocket](https://github.com/pladaria/reconnecting-websocket). The client waits for the connection to open before sending commands.

Both paths expose a ready state and a close operation. That lets a control wait for the editor connection without having to know which transport is active.

## Match the reply before calling the handler

Here is a small TypeScript model of the matching rule. It uses a map to make the lookup explicit. The OrionX client keeps a list of pending handlers, each with a timer.

```typescript
type Reply = { id: number, value: unknown }
type Handler = (value: unknown) => void
const pending = new Map<number, Handler>()

function receive(reply: Reply) {
  const complete = pending.get(reply.id)
  if (!complete) return
  pending.delete(reply.id)
  complete(reply.value)
}

pending.set(41, value => console.log("Page", value))
pending.set(42, value => console.log("Fonts", value))

receive({ id: 42, value: ["Example Sans"] })
receive({ id: 41, value: { page: 1 } })
```

The font handler runs first. Removing the entry before invoking the handler also prevents a duplicate reply from completing the same request twice.

The real client clears the associated timer when it finds a match. A polling response can contain several frames. Editor replies go through the same matching logic as WebSocket messages, while collaboration events go to a separate handler.

## Waiting again and sending again

Once a request has a pending handler, the client starts a timer. Its retry counter can be misleading. With the current default timer, the handler waits ten seconds, then schedules two more waits. After roughly thirty seconds without a matching reply, it reports a timeout through the callback. The timer never resends the edit.

A command sent before the transport is ready may never acquire a pending handler. That’s why the font menu waits for readiness and sets its own deadline for the request.

The difference between a timeout and a retry matters for a command such as inserting a page. A missing reply leaves the outcome uncertain. Sending the command again could insert a second page.

The [ASP.NET Core session handler]({{ '/doc202401_04_websocket_server.html' | relative_url }}) explains why an HTTP send can succeed before the editor sees a result.
