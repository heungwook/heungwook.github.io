---
title: PDF and PostScript Charts in OrionX on .NET 10
series: charts
chapter: 1
updated: 2026-12-17
summary: The designer shows a bitmap preview. The print job can still write the chart’s axes, curves, and labels directly into PDF or PostScript.
permalink: dotnet_datavisualization_01.html
folder: dotnetdev
---

A two-inch square chart at 600 dpi needs 1,200 × 1,200 pixels. That is 1.44 million pixels before compression, even if the chart consists of a few lines and labels. Multiply that work by two charts per statement and a thousand statements, and the choice of output format starts to matter.

![Sample charts in the original Orion project]({{ '/pages/dotnetdev/chart_samples.png' | relative_url }})

## From a chart to a page

I started with the [Windows Forms Data Visualization library](https://github.com/dotnet/winforms-datavisualization/tree/main). I wanted to keep its chart layout and add print output in RGB, CMYK, or grayscale. Today the OrionX engine references the Windows .NET 10 edition of `Orion.DataVisualization`.

The chart can take three routes.

- **PDF.** `SavePDF` can draw into a page that the report writer already has open. The renderer writes PDF drawing operations through the iTextSharp-based output layer.
- **PostScript.** `SavePS` emits paths and calls reusable glyph procedures. Both print paths still use GDI+ for parts of their drawing work.
- **Preview.** For a bitmap preview, the engine creates a temporary RGB PDF of the chart and rasterizes it. This explains why a label can look right in the designer and still need a separate check in the PostScript output.

![The original Orion chart designer]({{ '/pages/dotnetdev/OrionChartDesigner.png' | relative_url }})

## Keep the physical size constant

A two-inch chart on a 300 dpi page occupies 600 page pixels. For chart layout, OrionX converts that rectangle to 1,200 units on a 600 dpi grid. A 600 dpi page starts with 1,200 pixels and needs no conversion. Both print paths lay out the same two-inch chart on the same grid.

This is a coordinate system for layout. It doesn't force the PDF or PostScript writer to embed a 1,200-pixel image.

## When labels move in PostScript

Take a chart label such as `1,200원`. The chart uses the series font for the value label. If that face lacks the last glyph, the renderer may need a substitute with a different baseline.

The **Chart text position like PDF** option positions the PostScript outlines against the PDF text baseline. It also puts wrapped chart lines in top-to-bottom order in both outputs. The separate [Text baseline like PDF setting]({{ '/usingfonts_overview.html' | relative_url }}) controls regular report text.

New designs enable the chart option. Older files without the setting preserve their original placement. When a web design starts from a template, check the template's saved value. Matching the positions alone cannot make two different substitute fonts look identical.

## A 2,000-chart comparison

My original March 2024 run put two charts on each of 1,000 A4 pages. These are the recorded results from that run. I haven't repeated the timing on the .NET 10 engine.

| Output | Time | File size |
|---|---|---|
| [CMYK PDF]({{ '/pages/dotnetdev/Charts_2000Charts_1000Pages_14sec.pdf' | relative_url }}) | 14 seconds | 7,538,214 bytes |
| [PostScript]({{ '/pages/dotnetdev/Charts_2000Charts_1000Pages_10sec.ps' | relative_url }}) | 10 seconds | 2,704,384 bytes |
| 600 dpi images | 35 minutes | About 430 MB |

The next article shows [how to inspect those files and time a new run]({{ '/dotnet_high_performance_01.html' | relative_url }}).

<details class="sample" markdown="1">
<summary>Compare the three original output samples</summary>

![PDF chart sample in CMYK]({{ '/pages/dotnetdev/ChartPDF_CMYK.png' | relative_url }})

![PostScript chart sample]({{ '/pages/dotnetdev/ChartPS.png' | relative_url }})

![PNG chart sample at 600 dpi]({{ '/pages/dotnetdev/ChartPNG_600x600DPI.png' | relative_url }})

</details>

## The original .NET 8 implementation

The public [.NET 8 Data Visualization project](https://github.com/heungwook/NET8_DataVisualization) shows the earlier implementation. It references supporting projects outside that repository. In `ChartWinControl.cs`, start with `SavePDF` and `SavePS`, then follow a single `DrawLine` call through the renderers. The .NET 10 implementation also passes chart text placement options into the print paths.

<details class="sample" markdown="1">
<summary>Original .NET 8 chart writer excerpts</summary>

- SavePDF() Method

    ```csharp
    // -ChartPDF

    public void SavePDF(string lsPdfFile, System.Windows.Point chartLocation, PdfGraphicsInfo.EnumColorSpace lColorSpace, OrionX2.OrionFont.FontManagerConfig fontMgr, bool lbUseKValueCMYKEqual)
    {
        using (FileStream lfsPdf = new FileStream(lsPdfFile, FileMode.Create, FileAccess.ReadWrite, FileShare.ReadWrite))
        {
            SavePDF(lfsPdf, chartLocation, lColorSpace, fontMgr, lbUseKValueCMYKEqual);
            lfsPdf.Close();
        }
        
    }

    public void SavePDF(Stream lStrm, System.Windows.Point chartLocation, PdfGraphicsInfo.EnumColorSpace colorSpace, OrionX2.OrionFont.FontManagerConfig fontMgr, bool lbUseKValueCMYKEqual)
    {
        try
        {
            iTextSharp.text.FontFactory.RegisterDirectory(@"C:\Windows\Fonts");
            iTextSharp.text.Rectangle pdfPageSize = new iTextSharp.text.Rectangle(0, 0, 
                (float)OrionX2.ConfigInfo.UCNV.GetPointFromPixel(this.Width, renderingDpiX),
                (float)OrionX2.ConfigInfo.UCNV.GetPointFromPixel(this.Height, renderingDpiY), 0);
            using (iTextSharp.text.Document pdfDoc = new iTextSharp.text.Document(pdfPageSize))
            {

                iTextSharp.text.pdf.PdfWriter pdfWrt = iTextSharp.text.pdf.PdfWriter.GetInstance(pdfDoc, lStrm);
                pdfDoc.Open();
                pdfDoc.NewPage();

                SavePDF(chartLocation, pdfDoc, pdfWrt, colorSpace, fontMgr, lbUseKValueCMYKEqual);
                pdfDoc.Close();
            }
        }
        finally
        {

        }
    }

    public void SavePDF(System.Windows.Point chartLocation, iTextSharp.text.Document pdfDoc, iTextSharp.text.pdf.PdfWriter pdfWrt, PdfGraphicsInfo.EnumColorSpace colorSpace, OrionX2.OrionFont.FontManagerConfig fontMgr, bool lbUseKValueCMYKEqual)
    {
        PdfGraphicsInfo lPdfInfo = new PdfGraphicsInfo(fontMgr,  new System.Windows.Rect(chartLocation.X, chartLocation.Y, this.Width, this.Height), 
            RenderingDpiX, RenderingDpiY, lbUseKValueCMYKEqual);
        PSGraphicsInfo lPSInfo = new PSGraphicsInfo(null, null, fontMgr,
            new System.Windows.Rect(chartLocation.X, chartLocation.Y, this.Width, this.Height), RenderingDpiX, RenderingDpiY);
        try
        {
            lPdfInfo.cPdfDoc = pdfDoc;
            lPdfInfo.cPdfWrt = pdfWrt;
            lPdfInfo.ceColorSpace = colorSpace;
            lPdfInfo.DpiX = RenderingDpiX;
            lPdfInfo.DpiY = RenderingDpiY;

            SavePDF(lPdfInfo);

        }
        finally
        {

        }
    }

    public void SavePDF(PdfGraphicsInfo lPdfInfo)
    {
        this.chartPicture.isSavingAsImage = true;
        this.chartPicture.GetPDF(lPdfInfo);
        this.chartPicture.isSavingAsImage = false;
    }
    // ChartPDF-
    ```


- SavePS() Method

    ```csharp
    // -ChartPS

    public void SavePS(System.Windows.Point chartLocation, PdfGraphicsInfo.EnumColorSpace colorSpace, OrionX2.OrionFont.FontManagerConfig fontMgr, Dictionary<string, PSFontData> ldctPSFonts, Stream lStrmHeader, Stream lStrmBody)
    {
        PSGraphicsInfo lPSInfo = new PSGraphicsInfo(lStrmHeader, lStrmBody, fontMgr,
            new System.Windows.Rect(chartLocation.X, chartLocation.Y, this.Width, this.Height), RenderingDpiX, RenderingDpiY);
        PdfGraphicsInfo lPdfInfo = new PdfGraphicsInfo(fontMgr, new System.Windows.Rect(chartLocation.X, chartLocation.Y, this.Width, this.Height),
            RenderingDpiX, RenderingDpiY, true);//lbUseKValueCMYKEqual);
        lPSInfo.cdctFontData = ldctPSFonts;
        try
        {
            lPSInfo.ceColorSpace = colorSpace;
            lPSInfo.DpiX = RenderingDpiX;
            lPSInfo.DpiY = RenderingDpiY;

            SavePS(lPSInfo);
        }
        finally
        {

        }
    }

    public void SavePS(PSGraphicsInfo lPSInfo)
    {
        this.chartPicture.isSavingAsImage = true;
        this.chartPicture.GetPS(lPSInfo);
        this.chartPicture.isSavingAsImage = false;
    }
    // ChartPS-
    ```


**Drawing a line in each format**


- RenderGDI Code

    - `_graphics` is a GDI+ `System.Drawing.Graphics` object.

    ```csharp
    ...
    public void DrawLine(
                Pen pen,
                PointF pt1,
                PointF pt2
                )
    {
        _graphics.DrawLine(pen.ToGdiPen(), pt1, pt2);
    }
    ...
    ```

- RenderingGraphicsPDF Code

    - `this.cPdfCnts` writes the line into the PDF content stream.

    ```csharp
    ...
    public void DrawLine(
        Pen pen,
        PointF pt1px,
        PointF pt2px
        )
    {
        if (pen.Color.IsEmpty || pen.Color.A == 0)
            return;
        float x1Pt = (float)UCNV.GetPointFromPixel(pt1px.X, this.DpiX);
        float y1Pt = (float)(this.ChartHeightPt - UCNV.GetPointFromPixel(pt1px.Y, this.DpiY));
        float x2Pt = (float)UCNV.GetPointFromPixel(pt2px.X, this.DpiX);
        float y2Pt = (float)(this.ChartHeightPt - UCNV.GetPointFromPixel(pt2px.Y, this.DpiY));
        this.cPdfCnts.MoveTo(x1Pt, y1Pt);
        this.cPdfCnts.LineTo(x2Pt, y2Pt);
        pen.ToPdfPen(this);
        this.cPdfCnts.Stroke();
    }
    ...
    ```

- PSGraphicsInfo Code

    - `PS_moveto()` and `PS_lineto()` write the PostScript path.

    ```csharp
    ...
    internal static string csPSmoveto = "m";
    internal static string csPSlineto = "l";
    ...
    public void DrawLine(
        Pen pen,
        PointF pt1px,
        PointF pt2px
        )
    {
        if (pen.Color.IsEmpty || pen.Color.A == 0)
            return;
        float x1Pt = (float)UCNV.GetPointFromPixel(pt1px.X, this.DpiX);
        float y1Pt = (float)(this.ChartHeightPt - UCNV.GetPointFromPixel(pt1px.Y, this.DpiY));
        float x2Pt = (float)UCNV.GetPointFromPixel(pt2px.X, this.DpiX);
        float y2Pt = (float)(this.ChartHeightPt - UCNV.GetPointFromPixel(pt2px.Y, this.DpiY));
        this.PS_moveto(x1Pt, y1Pt);
        this.PS_lineto(x2Pt, y2Pt);
        pen.ToPSPen(this);
        this.PS_stroke();
    }
    ...
    internal void PS_moveto(float lfX, float lfY)
    {
        WriteTo_LF(String.Format("{0:0.###} {1:0.###} {2}", lfX, lfY, csPSmoveto));
    }
    internal void PS_lineto(float lfX, float lfY)
    {
        WriteTo_LF(String.Format("{0:0.###} {1:0.###} {2}", lfX, lfY, csPSlineto));
    }
    ```

</details>
