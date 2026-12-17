---
title: Measuring a 2,000-Chart Print Job
series: charts
chapter: 2
updated: 2026-12-17
summary: A useful speed comparison starts with the same page count, physical chart size, and labels. Here’s how I check the output before comparing times.
permalink: dotnet_high_performance_01.html
folder: dotnetdev
---

The [original chart comparison]({{ '/dotnet_datavisualization_01.html' | relative_url }}) recorded 14 seconds for PDF and 10 seconds for PostScript. Those figures describe one workload on the earlier implementation. The files still tell us what the test produced, even though they can't tell us how fast the current engine will run.

## Check the artifacts

Download the [PDF]({{ '/pages/dotnetdev/Charts_2000Charts_1000Pages_14sec.pdf' | relative_url }}) and [PostScript]({{ '/pages/dotnetdev/Charts_2000Charts_1000Pages_10sec.ps' | relative_url }}) samples into the same directory. These commands use Poppler and standard shell tools.

```sh
pdfinfo Charts_2000Charts_1000Pages_14sec.pdf
pdfimages -list Charts_2000Charts_1000Pages_14sec.pdf
pdffonts Charts_2000Charts_1000Pages_14sec.pdf
grep -a '^%%Pages:' Charts_2000Charts_1000Pages_10sec.ps
```

The PDF contains 1,000 A4 pages. The PostScript trailer also reports 1,000 pages. For this particular PDF, `pdfimages` lists no image objects and `pdffonts` reports embedded subsets, including Malgun Gothic and Gulim. That is useful evidence that these charts weren't saved as a collection of page-sized bitmaps.

## Time the entire export

For a new .NET 10 comparison, keep the design, data records, fonts, page size, and machine fixed. Record the output color space and the resolution used for raster images. Use a fresh filename for each run.

This small C# helper measures elapsed time and the size of the completed file. The caller supplies a synchronous export action that finishes writing and closes the document before returning.

```csharp
using System;
using System.Diagnostics;
using System.IO;

public static class ExportTiming
{
    public static (TimeSpan Elapsed, long Bytes) Measure(
        string file, Action<string> export)
    {
        var start = Stopwatch.GetTimestamp();
        export(file);
        var elapsed = Stopwatch.GetElapsedTime(start);
        return (elapsed, new FileInfo(file).Length);
    }
}
```

Timing only a call that submits work to a queue would measure submission latency. Stopping before document close would also miss work such as writing font subsets. Record the first run separately, then compare the median of several warm runs for each format.

## Check the labels before calling it faster

Inspect a simple numeric label, a mixed-language value such as `1,200원`, and a wrapped title. Compare the first and last pages as well as a page where the label changes length.

The OrionX chart tests compare the baseline recorded in the PDF with the baseline reconstructed from the PostScript glyph position and outline. Their tolerance is 0.02 points for the covered cases. That is a test threshold, not a guarantee for every font or job. Check the actual faces too, especially on a machine with different installed fonts.
