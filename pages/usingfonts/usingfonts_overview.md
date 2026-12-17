---
title: How OrionX Keeps Text Aligned Across Formats
series: fonts
chapter: 1
updated: 2026-12-17
summary: A line of text can have the right font and still sit too high in PostScript or drift left on a canvas. OrionX treats the shape, baseline, and advance of each glyph separately.
permalink: usingfonts_overview.html
folder: usingfonts
---

Consider the two characters `A` and `가`. A reader should see the same pair in the WPF designer, the web preview, and the printed report. But a PDF viewer can draw text using an embedded font, while a browser drawing an outline only knows the points on a path.

The [sample PDF]({{ '/pages/usingfonts/ABC.pdf' | relative_url }}), [PostScript file]({{ '/pages/usingfonts/ABC.ps' | relative_url }}), and [Canvas page]({{ '/pages/usingfonts/ABC000001.html' | relative_url }}) show the same pair. Try selecting the text in the PDF, then open the Canvas page and inspect the drawing commands.

## Which machine has the font?

The OrionX .NET 10 engine can run on a different machine from the browser and web server. The [web editor]({{ '/doc202401_01_overview.html' | relative_url }}) asks that engine for its font catalog. This gives the editor access to the same list used for output, even when the web host runs on another operating system.

A family name alone can still be ambiguous. Two files can share a name, and a selected face may lack a particular character. OrionX checks the face and the characters it can draw. When a character needs a substitute, the substitute brings its own measurements.

## What each output needs

| Output | What OrionX supplies |
|---|---|
| [WPF]({{ '/usingfonts_wpffontgeometry.html' | relative_url }}) | The outline and its measured baseline from the same text layout. |
| [PostScript]({{ '/usingfonts_postscript.html' | relative_url }}) | Named glyph procedures that the page can reuse at different positions. |
| [HTML5 Canvas]({{ '/usingfonts_html5canvas.html' | relative_url }}) | JavaScript functions for paths and translations between glyphs. |
| [PDF]({{ '/usingfonts_pdf.html' | relative_url }}) | Usually text and embedded font data. Some variable-font instances need visible outlines as well. |

## Two settings for two different problems

**Text baseline like PDF** aligns ordinary and rich text in outline-based outputs with the PDF reference. **Chart text position like PDF** controls the vertical position of PostScript chart labels and the order of wrapped lines in charts. A chart title can move independently of a text box placed directly above it.

The engine enables both options for a new design. Files saved before each option existed keep the earlier behavior for that option. A new document created from a web template inherits the template's settings. When comparing a blank design with an existing report, check those settings before changing font sizes.

For a worked example with labels, see [PDF and PostScript charts in OrionX]({{ '/dotnet_datavisualization_01.html' | relative_url }}).

## Earlier Orion designer interfaces

These screenshots show the three interfaces from the original report designer project.

### Web

![Web Version of Designer UI]({{ '/pages/usingfonts/OrionDesigner_WebUI.png' | relative_url }})

### WPF

![WPF Version of Designer UI]({{ '/pages/usingfonts/OrionDesigner_WPF.png' | relative_url }})

### WinForms

![WinForms Version of Designer UI]({{ '/pages/usingfonts/OrionDesigner_WinForms.png' | relative_url }})
