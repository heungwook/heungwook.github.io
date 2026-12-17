---
title: Drawing Text on Canvas Without Losing Spacing
series: fonts
chapter: 4
updated: 2026-12-17
summary: The browser draws paths that OrionX generates from font outlines. Good spacing depends on keeping the fractional distance between those paths.
permalink: usingfonts_html5canvas.html
folder: pdfpostscript
---

The [HTML output]({{ '/pages/usingfonts/ABC000001.html' | relative_url }}) shows how Orion draws `A` and `가` on a canvas using paths generated from GDI+.

![HTML Output]({{ '/pages/usingfonts/HTML_Output.png' | relative_url }})

## Why a line gets shorter

Suppose each glyph advances the cursor by 2.4 pixels. Dropping the fraction at every step moves the cursor only 10 pixels after five steps. The intended position is 12 pixels. With a long account number, that small difference can put the last digit visibly out of alignment.

The .NET 10 Canvas writer accumulates the fractional advances first. For each positive advance it moves by the difference between the new integer position and the last one. In this example the steps are 2, 2, 3, 2, and 3 pixels.

{% include canvas-advance.html %}

Here is the calculation in JavaScript for the same five advances.

```javascript
let position = 0
let drawn = 0
for (const advance of [2.4, 2.4, 2.4, 2.4, 2.4]) {
  position += advance
  const next = Math.floor(position)
  console.log(next - drawn)
  drawn = next
}
```

This horizontal correction applies to older reports too. The separate **Text baseline like PDF** option controls vertical placement for eligible text.

## Define the glyph paths

The engine can reuse a drawing function when the text cluster, font, output resolution, size, and scale match. In the sample file, `F1` traces the outline of `A` and `F2` traces `가`.

```javascript
function F1(_c){
    _c.beginPath();
    _c.moveTo(52,72);
    _c.bezierCurveTo(51,75,50,78,50,79);
    _c.lineTo(32,129);
    _c.lineTo(72,129);
    _c.lineTo(54,79);
    _c.bezierCurveTo(53,78,52,75,52,72);
    _c.lineTo(52,72);
    _c.closePath();
    _c.moveTo(46,59);
    _c.lineTo(58,59);
    _c.lineTo(102,172);
    _c.lineTo(88,172);
    _c.lineTo(76,140);
    _c.lineTo(27,140);
    _c.lineTo(16,172);
    _c.lineTo(2,172);
    _c.lineTo(46,59);
    _c.lineTo(46,59);
    _c.closePath();
}

function F2(_c){
    _c.beginPath();
    _c.moveTo(20,50);
    _c.lineTo(89,50);
    _c.bezierCurveTo(88,93,66,126,22,151);
    _c.lineTo(13,142);
    _c.bezierCurveTo(29,135,43,125,55,110);
    _c.bezierCurveTo(68,96,75,79,77,61);
    _c.lineTo(20,61);
    _c.lineTo(20,50);
    _c.closePath();
    _c.moveTo(114,37);
    _c.lineTo(126,37);
    _c.lineTo(126,99);
    _c.lineTo(153,99);
    _c.lineTo(153,109);
    _c.lineTo(126,109);
    _c.lineTo(126,186);
    _c.lineTo(114,186);
    _c.lineTo(114,37);
    _c.lineTo(114,37);
    _c.closePath();
}
```

## Draw both glyphs on the canvas

`drawPage1` moves the canvas context (`cx`) into position, calls each function, and fills the resulting path.

```javascript
function drawPage1() {
    cx.save();
    cx.translate(472,354);
    cx.strokeStyle='rgba(0,0,0,1)';
    cx.fillStyle='rgba(0,0,0,1)';
    cx.save();
    cx.translate(0,0);
    cx.translate(0,0);
    F1(cx);
    cx.fill();
    cx.restore();
    cx.restore();
    cx.save();
    cx.translate(472,590);
    cx.strokeStyle='rgba(0,0,0,1)';
    cx.fillStyle='rgba(0,0,0,1)';
    cx.save();
    cx.translate(0,0);
    cx.translate(0,0);
    F2(cx);
    cx.fill();
    cx.restore();
    cx.restore();
}
```

## Convert a GDI+ path to canvas commands

This excerpt from the original exporter shows how `WriteGraphicsPath` reads the points and their types from `PathData` and writes the JavaScript commands used above. Rounding a point within one path is separate from calculating the distance to the next glyph.

<details class="sample" markdown="1">
<summary>Original C# path writer</summary>

```csharp
public static void WriteGraphicsPath(StringBuilder lSB, string Ctx, PathData lPathD)
{
    try
    {
        HtmlPrint.beginPath(lSB, Ctx);
        PointF[] lptfaPathPoint = lPathD.Points;
        List<Point> llptCurveTo = new List<Point>();
        byte[] lbyaPathType = lPathD.Types;
        bool lbIsLastCommandCLOSEPATH = true;
        for (int idx = 0; idx < lptfaPathPoint.Length; idx++)
        {
            Point lPP = Point.Round(lptfaPathPoint[idx]);                    
            byte lPT = lbyaPathType[idx];
            if (llptCurveTo.Count == 3)
            {
                CurveTo(lSB, Ctx, llptCurveTo);
                llptCurveTo.Clear();
            }
            if (lPT >= 0x80)
            {
                if (llptCurveTo.Count == 0)
                {
                    HtmlPrint.lineTo(lSB, Ctx, lPP.X, lPP.Y);
                }
                else
                {
                    llptCurveTo.Add(lPP);
                    CurveTo(lSB, Ctx, llptCurveTo);
                    llptCurveTo.Clear();
                }
            }
            if (lPT == 0x00)    // Indicates that the point is the start of a figure.
            {
                if (!lbIsLastCommandCLOSEPATH)
                    HtmlPrint.closePath(lSB, Ctx);

                HtmlPrint.moveTo(lSB, Ctx, lPP.X, lPP.Y);
                lbIsLastCommandCLOSEPATH = false;
            }
            else if (lPT == 0x01)   // Indicates that the point is one of the two endpoints of a line.
            {
                HtmlPrint.lineTo(lSB, Ctx, lPP.X, lPP.Y);
                lbIsLastCommandCLOSEPATH = false;
            }
            else if (lPT == 0x03)   // Indicates that the point is an endpoint or control point of a cubic Bezier spline.
            {
                llptCurveTo.Add(lPP);
                lbIsLastCommandCLOSEPATH = false;
                //PS_LineTo(lFStream, lPP.X, lPP.Y);
            }
            else if (lPT == 0x07)   // Masks all bits except for the three low-order bits, which indicate the point type.
            {
                lbIsLastCommandCLOSEPATH = false;
            }
            else if (lPT == 0x20)   // Specifies that the point is a marker.
            {
                lbIsLastCommandCLOSEPATH = false;
            }
            else if (lPT == 0x80)   // Specifies that the point is the last point in a closed subpath (figure).
            {
                HtmlPrint.closePath(lSB, Ctx);
                lbIsLastCommandCLOSEPATH = true;
            }
            else if (lPT == 0x83)
            {
                HtmlPrint.closePath(lSB, Ctx);
                lbIsLastCommandCLOSEPATH = true;
            }
            else if (lPT == 0xa3)
            {
                HtmlPrint.closePath(lSB, Ctx);
                lbIsLastCommandCLOSEPATH = true;
            }
            else
            {
            }
        }
        if (llptCurveTo.Count == 3)
        {
            CurveTo(lSB, Ctx, llptCurveTo);
            llptCurveTo.Clear();

        }
        if (!lbIsLastCommandCLOSEPATH)
            HtmlPrint.closePath(lSB, Ctx);
    }
    catch (Exception lExe)
    {
        ORIONDEBUG.LOG(LogInfo.EnumLogLevel.ERROR, "HtmlPrint::WriteGraphicsPath()", lExe);
    }
}

public static void CurveTo(StringBuilder lSB, string Ctx, List<Point> llptCurveTo)
{
    if (llptCurveTo.Count == 2)
        HtmlPrint.quadraticCurveTo(lSB, Ctx, llptCurveTo[0].X, llptCurveTo[0].Y, llptCurveTo[1].X, llptCurveTo[1].Y);
    else if (llptCurveTo.Count == 3)
        HtmlPrint.bezierCurveTo(lSB, Ctx, llptCurveTo[0].X, llptCurveTo[0].Y, llptCurveTo[1].X, llptCurveTo[1].Y, llptCurveTo[2].X, llptCurveTo[2].Y);
}

...

public static void beginPath(StringBuilder lSB, string Ctx)
{
    lSB.Append(Ctx + ".beginPath();\n");
}
public static void closePath(StringBuilder lSB, string Ctx)
{
    lSB.Append(Ctx + ".closePath();\n");
}
//quadraticCurveTo(cp1x, cp1y, x, y)
public static void quadraticCurveTo(StringBuilder lSB, string Ctx, int cp1x, int cp1y, int x, int y)
{
    lSB.Append(Ctx + ".quadraticCurveTo(" + cp1x + "," + cp1y + "," + x + "," + y + ");\n");
}
//bezierCurveTo(cp1x, cp1y, cp2x, cp2y, x, y)
public static void bezierCurveTo(StringBuilder lSB, string Ctx, int cp1x, int cp1y, int cp2x, int cp2y, int x, int y)
{
    lSB.Append(Ctx + ".bezierCurveTo(" + cp1x + "," + cp1y + "," + cp2x + "," + cp2y + "," + x + "," + y + ");\n");
}
//moveTo(x, y)
public static void moveTo(StringBuilder lSB, string Ctx, int x, int y)
{
    lSB.Append(Ctx + ".moveTo(" + x + "," + y + ");\n");
}
//lineTo(x, y)
public static void lineTo(StringBuilder lSB, string Ctx, int x, int y)
{
    lSB.Append(Ctx + ".lineTo(" + x + "," + y + ");\n");
}
```

</details>
