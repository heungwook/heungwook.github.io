---
title: Editor Sessions in ASP.NET Core on .NET 10
series: websockets
chapter: 4
updated: 2026-12-17
summary: The ASP.NET Core host assigns an OrionX process to an editor session. WebSockets and HTTP long polling give the browser two ways to exchange messages with it.
permalink: doc202401_04_websocket_server.html
folder: doc202401
---

## Start with the process

When the React editor requests its server configuration, the host acquires a process for the session. In local mode it draws from a pool of OrionX processes. In remote mode the host asks an agent to manage the process on another machine.

That assignment keeps the report open across a sequence of edits. The user can move a field, change its font, and request a new preview without opening a fresh report for every HTTP request.

## Follow a command through long polling

The .NET host keeps a store of polling sessions. A background service removes idle entries. The four operations below all live under `/orionwsapi/` and serve different purposes.

| Operation | What happens |
|---|---|
| `POST connect` | Opens a polling session and returns its ID and maximum wait time. |
| `GET poll` | Waits for the first queued frame, then returns it together with any other frames ready to deliver. |
| `POST send` | Accepts a command. The engine's result travels back on the poll. |
| `POST disconnect` | Closes the polling session. |

Only one poll can wait on a session at a time. If a second poll overlaps the first, the ASP.NET Core host returns HTTP 409. A single receive loop avoids having two requests compete for the same reply.

Suppose the browser asks for a preview while a poll is waiting. The host forwards the command to the assigned process. When the preview is ready, the reply wakes the poll, the client finds the pending handler by message ID, and the browser starts another poll.

## The WebSocket path

In WebSocket mode, Kestrel accepts the editor connection at `/ws`. The gateway relays messages in both directions for the lifetime of that connection. An edit can travel toward the engine while the browser receives the result of an earlier command. The collaboration channel uses `/ws/collab`.

The original .NET 8 prototype adapted a [WebSocket server and client example](https://github.com/MV10/WebSocketExample). The .NET 10 host now registers the gateway alongside the polling controller and its cleanup service. The Java edition shares the polling workflow and does not register WebSocket routes.

## A practical check

Try the same report in two separate ASP.NET Core sessions, one per transport. Compare the page preview and the [available fonts]({{ '/usingfonts_overview.html' | relative_url }}). With the same engine and design, the network traces should differ while the report content stays the same.
