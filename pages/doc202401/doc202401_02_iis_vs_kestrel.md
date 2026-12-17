---
title: IIS, Kestrel, and the OrionX Browser Connection
series: websockets
chapter: 2
updated: 2026-12-17
summary: A page can load over HTTPS even when the editor cannot exchange commands. I check the browser connection and the engine connection separately.
permalink: doc202401_02_iis_vs_kestrel.html
folder: doc202401
---

## What happened in 2024

For the original storefront integration, I used IIS to handle HTTPS and secure WebSocket connections. During testing, the TCP connection to the report server became unstable. I could reproduce the difference between that setup and my Kestrel development environment, but I never isolated the cause. The experience was specific to that deployment.

At the time, I configured the certificate directly in Kestrel. The [original integration notes]({{ '/web_websocket_01.html' | relative_url }}) show the .NET 8 approach. The current .NET 10 host uses the ASP.NET Core hosting configuration for its endpoints. Its startup code registers both WebSocket middleware and HTTP polling routes.

## What a working session looks like

With the editor open, inspect the browser's Network panel. The first useful indication is the reply to `GetServerConfig`. Its `BrowserTransportMode` value tells the TypeScript client how to connect.

| Configured mode | Expected browser activity |
|---|---|
| `polling` | A connection request, a pending HTTP poll, and separate requests for editor commands. Each completed poll starts the next wait. |
| `websocket` | A WebSocket connection to `/ws` carries editor commands and replies. Collaboration has its own channel. |

The ASP.NET Core host exposes both choices through the web application. They share its HTTP listener. Spring Boot supports the polling routes only. For that host, set `orion.transport-mode` explicitly to `polling` and verify the returned value.

## Why a pending request can be healthy

With the default settings, an idle poll can stay open for up to 25 seconds. If the engine responds after 40 milliseconds, the server can return that reply immediately. There is no 25-second delay between edits.

Try opening the font menu in a fresh session. In polling mode, look for a send request and a result on the poll that was already waiting. A successful send means the web host accepted the message. It says nothing yet about which fonts the engine returned.

## Separating two kinds of failure

- **The editor never connects.** Check the selected mode first. In polling mode a missing WebSocket upgrade is expected. In WebSocket mode, the browser should establish the connection through the proxy.
- **The connection opens but commands never finish.** Check whether the response channel stays open and whether the web host has an engine process for this session. Switching the browser transport leaves the engine connection unchanged.

The distinction matters when a site uses a reverse proxy. Changing how a browser reaches Kestrel and changing where OrionX runs are independent deployment decisions.
