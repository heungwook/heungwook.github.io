---
title: Embedding Fonts and Keeping PDF Text Searchable
series: fonts
chapter: 5
updated: 2026-12-17
summary: For the sample string A가, a PDF reader needs two things. It needs the glyphs to display the page and a mapping back to the original text for search and copy.
permalink: usingfonts_pdf.html
folder: pdfpostscript
---

[Open the two-character PDF]({{ '/pages/usingfonts/ABC.pdf' | relative_url }}) and try copying the letters. The same shapes appear in the [PostScript]({{ '/usingfonts_postscript.html' | relative_url }}) and [Canvas]({{ '/usingfonts_html5canvas.html' | relative_url }}) examples. The PDF preserves text information as well.

![The Latin A and Korean 가 in the original PDF sample]({{ '/pages/usingfonts/PDF_Output.png' | relative_url }})

## Inspect the sample

A large CJK font can add several megabytes to a document. The OrionX PDF writer normally embeds a subset containing the glyphs needed for the job. Two command-line checks show what was written to this particular file.

```sh
pdffonts ABC.pdf
pdftotext -layout ABC.pdf -
```

The first command reports a subset of Malgun Gothic with Identity-H encoding, embedded font data, and a Unicode map. The second extracts `A` and `가` on separate lines. Those checks answer different questions. A page can look right even when copying its text gives the wrong characters.

## Choose the face and the glyph

The .NET 10 report writer uses OrionX's iTextSharp-based library. When the font manager selects a file, the writer checks that the resolved face belongs to that file. It can load the face directly when a name lookup finds a different file.

Some older Korean fonts have a Windows code-page character map and no Unicode map. For supported non-symbol fonts, the library translates the legacy mapping into Unicode while reading the font. This lets the writer find a glyph that would otherwise appear missing.

For a character the face genuinely lacks, the **Text baseline like PDF** setting also affects fallback. With that option and font substitution enabled, the writer can use the configured substitute if the system recognizes it and it contains the glyph. Otherwise the PDF default font is the fallback.

## When the visible letters are paths

A variable font can produce different outlines from the same file. When the font manager is active and the WPF face differs from the file's default instance, OrionX can paint the selected outline for a glyph and add invisible text for search and copy.

There is a practical difference when editing the exported PDF. Changing the invisible text alone leaves the visible outline in place. To change those letters, edit the report and export it again.

## Positioning text

The writer keeps a text cluster together when drawing it. For ordinary unflipped text using the newer placement option, the italic shear is a constant 0.21 about the baseline. The earlier implementation calculated shear from the font size, so changing the point size also changed the slant.

The excerpts below show the rotation and mirroring steps in my original report writer. The [WPF example]({{ '/usingfonts_wpffontgeometry.html' | relative_url }}) shows how other outputs align with the PDF baseline.

<details class="sample" markdown="1">
<summary>Original C# transforms for rotation and mirroring</summary>

**Position and rotate the text**

Set the font size and build an affine transformation for the text. When the rotation angle is zero, a single translation places the text. For rotated text, move to the rotation point, rotate, then apply the position adjustment.

```csharp
lPdfContent.SetFontAndSize(lPdfBFont, lfFontSize * lfFontAdjustScale);
iTextSharp.awt.geom.AffineTransform lTransA = new iTextSharp.awt.geom.AffineTransform();

if (lCD.fRotation == 0F)
{
    lTransA.Translate(lptfAPos.X + lptfAdjPos.X, lptfAPos.Y - lptfAdjPos.Y);
}
else
{
    lTransA.Translate(lptfAPos.X, lptfAPos.Y);
    lTransA.Rotate(-(lCD.fRotation * Math.PI / 180.0));
    lTransA.Translate(lptfAdjPos.X, -lptfAdjPos.Y);
}
lPdfContent.Transform(lTransA);
```

**Flip the text horizontally or vertically**

A negative scale on the horizontal or vertical axis mirrors the text. The translation offsets depend on the character dimensions.

```csharp
if (lCD.cbFontFlipHorz || lCD.cbFontFlipVert)
{
    lPdfContent.SaveState();
    if (lCD.cbFontFlipVert)
        lPdfContent.ConcatCTM(1, 0, 0, -1, 0, OrionConfigInfo.UCNV.GetPointFromPixel((float)lSZFCH.CharHeight, lPD.fHeightDPI) / 2F);
    if (lCD.cbFontFlipHorz)
        lPdfContent.ConcatCTM(-1, 0, 0, 1, OrionConfigInfo.UCNV.GetPointFromPixel((float)lSZFCH.CharWidth, lPD.fWidthDPI) * 1F, 0);
}
```

</details>
