---
title: Cropping and Reassembling DCOPAI Results in Swift
series: dcop
chapter: 2
updated: 2026-12-17
permalink: dcopai.html
translation: /dcopai_kr.html
summary: Use Core Image to separate ink from uneven lighting, arrange the candidates on numbered sheets, and recover their positions when replies arrive out of order or skip a cell.
---

Two sheets each have a cell numbered 1. The first reply says R. The next says B. Which letter was near the top left of the original page? An array of answers in arrival order has already lost the information we need.

[DCOPML's detector]({{ '/dcopml.html' | relative_url }}) returns a box and its class in the same row. In DCOPAI's split-image path, the iPhone finds the locations and a remote vision model names the shapes. To join those two results, we have to **save the original coordinates before sending anything**. I'll build the example with letters and synthetic JSON.

## Removing uneven illumination with Core Image

Imagine a shadow across the left half of a sheet. Blank paper on the left can be darker than ink on the right. A single brightness cutoff might select the shadow. DCOPAI crops the area under the camera guide, makes a grayscale working image and blurs it at two scales.

- A light blur `F` suppresses small print dots while preserving strokes.
- A wider blur `B` estimates the local brightness of the paper.
- For dark ink, calculate `D = max(0, B − F)` at each pixel.

Take a blank patch in shadow with `(B, F) = (90, 88)`. Its difference is 2. A stroke on well-lit paper with `(210, 140)` gives 70. The stroke started out brighter than the blank patch and now stands out in the difference image.

{% capture source %}{% include_relative examples/LocalContrast.swift %}{% endcapture %}
{% assign localcontrast_parts = source | split: '// ---' %}

```swift
{{ localcontrast_parts[0] | strip }}
```

`clampedToExtent()` extends the edge pixels before the blur. Crop back to the original bounds afterward. Treating the outside of the picture as black can introduce a dark border. Also, promote both `UInt8` values to integers before subtracting so you can clamp negative differences to zero. The example takes grayscale input.

## From a binary mask to candidate boxes

The app derives a cutoff from the mean and standard deviation of the difference image. A lower bound keeps tiny variations in a nearly flat image from dominating. A morphological opening removes isolated specks. A closing bridges small gaps in a stroke.

Slide a 3 × 3 window over the mask. Erosion keeps the center only if all nine pixels are foreground. Dilation fills the center if even one pixel is foreground. Erode and then dilate to remove a speck and restore the width of a thick stroke. Reverse the order to fill small gaps first.

```swift
{{ localcontrast_parts[1] | strip }}
```

A vertical stroke two pixels wide disappears in the first erosion. Enlarging the window can lose fine strokes along with the noise. The test below draws a four-pixel black stroke on white paper. For this synthetic stroke we threshold the difference image at half its peak, add a stray pixel and check that only the central stroke survives `clean`.

In the following mask, `#` marks a foreground pixel. Counting only horizontal and vertical neighbors gives three components. Include diagonals and the two pixels on the left belong together, leaving **two components**.

```text
#...
.#.#
...#
```

The app labels connected components in two passes with union-find. For a small example, we can walk the same eight-neighbor relation using a stack. Mark a pixel when pushing it, or two neighbors can put it on the stack twice.

```swift
{{ localcontrast_parts[2] | strip }}
```

Each pixel contributes a unit rectangle. The first component therefore starts at `(0, 0)` and is two pixels wide and two high. Pay attention to row order when rendering a real image. The example defines row zero as the top so a Core Image origin can't silently turn into a view coordinate.

<details class="sample" markdown="1">
<summary>Test the full stroke pipeline and diagonal connectivity separately</summary>

```swift
{{ localcontrast_parts[3] | strip }}
```

</details>

## Separating a cluster from stray marks

Lose the bottom of a U to blur and you may get two thin vertical strokes. If we reject tall, narrow shapes immediately, neither piece survives. The app estimates a typical candidate size, joins nearby fragments, then tests the aspect ratio.

DCOPAI uses DBSCAN to collect nearby candidates. For each candidate it finds the distance to the nearest neighbor. The search radius scales with the median of those distances. Move closer to the paper so distances roughly double and the radius follows. The largest cluster supplies the crops for the sheets.

This implementation stores pairwise distances. With `n` candidates a matrix of `Double` values costs `8n²` bytes. For example, 500 candidates need about 2 MB and 5,000 need about 200 MB. The app caps the candidates before allocating the matrix. If we shrank the working image, we divide each box by the resize scale to recover its position in the original guide crop.

## Connecting a contact sheet to the source

A contact sheet packs several crops into one image. With 33 letters on a 4 × 4 grid, only one cell on the last sheet is occupied. Change to 5 × 5 and you need fewer sheets, but each stroke gets fewer pixels.

{% include dcop-sheet.html %}

The app can shuffle the candidates before drawing. Assign cell numbers in **the order in which the crops are drawn**. The example takes an array already in that order. Array indices start at zero. Sheet and cell numbers start at one.

{% capture source %}{% include_relative examples/SheetDemo.swift %}{% endcapture %}
{% assign sheetdemo_parts = source | split: '// ---' %}

```swift
{{ sheetdemo_parts[0] | strip }}
```

The `destination` function handles a crop that runs off the edge of the source. Suppose the letter's box is centered at x = 5 and only the interval `[0, 13)` survives clipping. That interval is centered at 6.5. Center the surviving image in its cell and the letter shifts to the left.

For a target center of 40 and a scale of 10, start drawing at `40 − (5 − 0) × 10 = −10`. The source point at 5 lands exactly at `−10 + 5 × 10 = 40`. Clip drawing to the patch area below the number strip so even an oversized crop can't cover the cell number.

## Distinguishing a missing answer from a duplicate

The adapters for OpenAI, Gemini and Claude extract classification data from different response envelopes. The rest of the app works with a common representation. Here is a fictional format for that second step, using single uppercase letters.

```swift
{{ sheetdemo_parts[1] | strip }}
```

Even if a grid has 16 cells, `occupied` is 1 for the last sheet in our example. A reply for cell 2 has no corresponding crop. Building a dictionary by overwriting entries would also hide a model that answered twice for the same cell.

| Reply | Handling |
|---|---|
| Only cells 1 and 3 answered | Keep the gap at 2. Leave 3 in place. |
| Both B and R assigned to 1 | Reject that response. |
| Cell 2 answered on a sheet with one crop | Reject that response. |

A response can have valid structure and still cover too few cells. DCOPAI can ask another provider about that sheet. If no answer covers enough cells, it can still keep the usable partial response with the widest coverage.

## Keeping order with a Swift task group

The example validates JSON in memory in place of a network request. Each child returns its own sheet index alongside its outcome. Only the parent writes to the results array.

```swift
{{ sheetdemo_parts[2] | strip }}
```

Start two jobs. If the second finishes first, store it at `results[1]` and launch the third immediately. That uses the free slot without waiting for the first sheet. Calling `append` on every completion would risk assigning sheet 2 to the boxes on sheet 1.

In the app a single capture deadline covers preprocessing, requests and retries. If assembling the sheets fails and enough time remains, the app can send a single preprocessed image instead. Both paths matter when reviewing what image data can leave the device.

## Reproducing the result offline

Run [LocalContrast.swift]({{ '/pages/dcop/examples/LocalContrast.swift' | relative_url }}){:download="LocalContrast.swift"} and [SheetDemo.swift]({{ '/pages/dcop/examples/SheetDemo.swift' | relative_url }}){:download="SheetDemo.swift"} on macOS. The second file supplies B and R for cell 1 on two different sheets. It also includes a reply for a nonexistent second cell on the final sheet.

<details class="sample" markdown="1">
<summary>JSON fixtures, result assembly and checks for duplicates and clipping</summary>

```swift
{{ sheetdemo_parts[3] | strip }}
```

</details>

```sh
swift LocalContrast.swift
swift SheetDemo.swift
```

```text
components = 2
B 80 140
R 310 90
invalid sheet 3
```

The model never supplied the coordinates `(310, 90)` for R. We recovered them from the box stored under sheet 2, cell 1. In [DCOPGemma]({{ '/dcopgemma.html' | relative_url }}) the model also writes the coordinates, so we have to teach it their format and test the result.
