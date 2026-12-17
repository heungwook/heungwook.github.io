---
title: How the OrionX Web Editor Talks to the Print Engine
series: websockets
chapter: 1
updated: 2026-12-17
summary: The editor started with a Web API, moved to WebSockets, and now uses HTTP long polling by default. The same report engine handles the work in each session.
permalink: doc202401_01_overview.html
folder: doc202401
---

Open the font menu in OrionX on a Mac. Which machine should supply the list of fonts? The browser knows what the Mac can display. The web server may run on Linux. The machine that will actually print the report is the one that matters.

The React editor asks the OrionX engine for its font list. Following that request through the system explains why the editor can use more than one transport.

## From the browser to the engine

<figure class="orion-flow">
  <div><strong>React editor</strong><span>TypeScript sends a design command</span></div>
  <div class="orion-hosts">
    <div><strong>ASP.NET Core</strong><span>HTTP long polling or WebSocket</span></div>
    <div><strong>Spring Boot</strong><span>HTTP long polling</span></div>
  </div>
  <div><strong>OrionX engine</strong><span>Windows · .NET 10 · layout and output</span></div>
  <figcaption>A session uses one web host. The result returns through that host to the editor.</figcaption>
</figure>

The Windows desktop designer and the command-line tools use the same .NET 10 report engine. In a browser session, the web host connects the editor to an engine process. The Windows ASP.NET Core host can manage local processes or use a remote agent. The Spring Boot 3.4.6 host runs on Java 21 and can connect to the Windows engine from another machine.

Both editions start with HTTP long polling. The ASP.NET Core edition also supports WebSockets. The client reads the transport setting when it opens a session. It doesn't wait for a WebSocket attempt to fail before trying HTTP.

## A round trip for the font menu

1. The editor loads the server settings and opens the configured connection.
2. It sends `GetFontList` to the engine assigned to the session.
3. The engine returns the names from the same font catalog it uses to render the report.
4. The editor caches the list. If several controls ask for it at once, they share the pending request.

The [TypeScript client]({{ '/doc202401_03_webwocket_client.html' | relative_url }}) handles the reply in the same way over either transport. The [font rendering series]({{ '/usingfonts_overview.html' | relative_url }}) follows the selected face through to the printed page.

## How the design changed

In 2017, the first web editor used JavaScript and ASP.NET Web API on .NET Framework. It let customers design forms in a browser. Earlier HTML5 Canvas files could display a report, but they couldn't edit its layout. In late 2023, I rebuilt the editor with React, TypeScript, and ASP.NET Core on .NET 8.

![Earlier Orion Web Editor using Web API]({{ '/pages/doc202401/WebEdit_WebAPI.png' | relative_url }})

In March 2024, I embedded the editor in a Cafe24 product page. The storefront needed an HTTPS frame or modal, and the editor used a secure WebSocket connection to Kestrel. The diagram below shows that deployment.

![The 2024 WebSocket connection between the editor and Kestrel]({{ '/pages/doc202401/WebEdit_WebSocket.png' | relative_url }})

WebSockets worked for that integration. Other installations had proxies that could carry HTTP requests reliably but interrupted WebSocket traffic. Long polling kept the same command and reply model while giving those installations an HTTP route.
