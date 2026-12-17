---
title: Projects
nav: Projects
description: OrionX Report Designer on .NET 10, DCOP pattern recognition on mobile devices, and a timeline of printing and software projects.
permalink: projects.html
listed: true
---

## OrionX Report Designer
{: #orion }

I built Orion Report Designer to create forms, tax invoices, and financial reports. In OrionX, the Windows desktop designer, command-line tools, and web editor share a .NET 10 rendering engine.

The desktop tools use WPF and WinForms. The React and TypeScript editor works with ASP.NET Core or Spring Boot. The web host passes design changes to the engine, which lays out the page and generates the output.

- Orion produces PDF and PostScript for print runs of more than 10 million pages a month.
- It supports more than 100 linear and 2D barcode formats, including QR Code, Data Matrix, and VOICEYE.
- More than 50 copies have been sold since 2013.

<div class="actions">
  <a class="button primary" href="https://report.oryonsoft.com/">Report Designer {% include icon.html name="external" %}</a>
  <a class="button" href="https://report.oryonsoft.com/DesignAgitIFrame/Komsco_NameCard01/NameCard.txt">Name Card Designer {% include icon.html name="external" %}</a>
</div>

### Engineering notes

- [OrionX MCP]({{ '/orionx_mcp.html' | relative_url }}) — moving a title in an open design, checking the result and saving a copy.
- [OrionX AI Assistant]({{ '/orionx_ai_assistant.html' | relative_url }}) — how the WPF host turns a chat request into an approved local edit. [한국어 연재]({{ '/index_kr.html#orionx-ai-ko' | relative_url }}){:lang="ko"}
- [Web editor]({{ '/doc202401_01_overview.html' | relative_url }}) — how a browser session reaches the report engine over HTTP long polling or WebSockets.
- [Fonts and rendering]({{ '/usingfonts_overview.html' | relative_url }}) — how to keep Latin and Korean text aligned across print and web output.
- [Charts in .NET 10]({{ '/dotnet_datavisualization_01.html' | relative_url }}) — how OrionX places chart labels in PDF and PostScript.

## DCOP Pattern Recognition
{: #dcop }

How much of a printed page should a phone send to a model? I explored three answers while building readers for small printed shapes. Each project puts the work of locating and identifying a shape in a different place.

- [DCOPML]({{ '/dcopml.html' | relative_url }}) runs a detector on iOS and Android. The Android reader can follow a small area as the phone moves.
- [DCOPAI]({{ '/dcopai.html' | relative_url }}) finds candidate shapes on the iPhone and sends numbered crops to a remote vision model for classification.
- [DCOPGemma]({{ '/dcopgemma.html' | relative_url }}) uses a fine-tuned Gemma model on the iPhone to generate labels and bounding boxes. The camera experiment stops at detection.

[Read the series]({{ '/articles.html#dcop' | relative_url }}) · [한국어로 읽기]({{ '/index_kr.html#dcop-ko' | relative_url }}){:lang="ko"}

## Project history

| Period | Project | Technologies |
|---|---|---|
| 2026 | [DCOPML, DCOPAI and DCOPGemma](#dcop) | Swift, Kotlin, Core ML, LiteRT, vision APIs, LoRA, LiteRT-LM |
| From Mar 2024 | [OrionX Web Editor]({{ '/doc202401_01_overview.html' | relative_url }}) | React, TypeScript, ASP.NET Core, Spring Boot, HTTP long polling, WebSocket |
| Jun – Dec 2023 | [Hidden Shape Creation and Detection]({{ '/doc202301_01.html' | relative_url }}) | YOLOv8, TensorFlow Lite, GPUImage, Swift, Kotlin, .NET 8, WPF |
| Aug – Nov 2023 | [Hidden Image Viewer and Barcode Detector]({{ '/doc202302_01.html' | relative_url }}) | Swift, Kotlin, GPUImage, OpenCV |
| May – Dec 2022 | Security Pattern Generation for Electronic Passports | .NET Framework, WPF |
| Aug – Nov 2022 | 2D Barcode System for Authentication | ASP.NET MVC, JavaScript, CUBRID |
| Dec 2020 – Apr 2021 | Security Pattern Generation for Foreigner ID Cards | .NET Framework, WPF |
| Sep – Dec 2020 | DB Life, Encrypted Document Printing | .NET Framework, WPF, Oracle |
| Jun – Oct 2020 | Hidden-Tree Creation Software | .NET Framework, WPF |
| Jul – Nov 2019 | Hidden Data Matrix Barcode Generator and Detector | .NET Framework, WPF, CUBRID, ASP.NET MVC, Objective-C, Java, GPUImage, OpenCV |
| Jun – Oct 2018 | Smartsee Hidden Image Creation Software | .NET Framework, WPF |
| Mar – Apr 2017 | KB Kookmin Bank, Printing System for Shareholder Dividend Notices | .NET Framework, WinForms |
| Aug – Dec 2015 | Hyundai Motor Securities, Encrypted Document Printing | .NET Framework, WPF, Oracle |
{: .history }
