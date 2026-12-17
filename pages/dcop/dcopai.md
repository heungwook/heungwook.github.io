---
title: Why DCOPAI Numbers Each Crop
series: dcop
chapter: 2
updated: 2026-12-17
permalink: dcopai.html
translation: /dcopai_kr.html
summary: An iPhone finds promising regions. A remote vision model names the shapes. A sheet number and a cell number put each answer back in the right place.
---

Imagine a photograph dotted with small letters. Shrink the whole picture for upload and each letter gets only a few pixels. Send each letter separately and the number of requests grows with the number of letters. What if we could enlarge the letters and still send several together?

DCOPAI starts in **contact sheet** mode. Much as a photographer arranges a set of exposures on one page, the app collects individual crops in a numbered grid. I'll use letters as stand-ins for the printed shapes.

## How many crops fit on a sheet?

Try packing 33 imaginary crops into square images. A 4 × 4 grid puts 16 crops on the first sheet and 16 on the second. One crop needs a third sheet all to itself. With a 5 × 5 grid, two sheets suffice, at the cost of a smaller image per cell.

{% include dcop-sheet.html %}

At small sizes, the gap between two thick strokes can disappear. A number drawn over that gap can have the same effect. I reserve a strip for each cell number and clip the picture to the area below it.

## When the second sheet arrives first

The iPhone crops the area inside the camera guide and finds regions that are dark relative to their surroundings. It groups connected pixels, joins broken strokes and selects a cluster of nearby candidates. At this point the app knows where the shapes are and how large they are. It still needs their names.

As the app lays out the sheets, it saves the bounding box for each crop. Suppose we use the 4 × 4 grid and the second sheet finishes first. Here's a fictional set of responses paired with the positions the phone saved.

| Sheet | Cell | Reply | Original center |
|---|---|---|---|
| 2 | 1 | R | (310, 90) |
| 1 | 1 | B | (80, 140) |
| 1 | 2 | Missing | (210, 160) |

Both sheets have a cell 1. Appending replies in arrival order could swap R and B. Looking up **sheet 2, cell 1** puts R at `(310, 90)`. The model only has to identify the letter. The position comes from the center of the box the phone saved.

Why use the box center? Picture an uppercase L. Its ink pulls the center of mass toward the lower left. Using the same box for cropping and placement keeps the position consistent when a different letter occupies the same space.

## Handling a missing answer

DCOPAI has Swift adapters for the OpenAI, Gemini and Claude APIs. They convert each service's response to the same three fields per cell — number, label and confidence.

The app sends sheets in parallel and validates cell numbers and classifications as replies arrive. If an answer is missing, that spot stays empty. A duplicate index fails validation for the response. The local reader then works with the usable labels and their original positions.

Trying a different provider for one sheet still uses the time budget of the original capture. If the phone can't assemble the sheets, it may send a single preprocessed image instead, provided enough time remains. That second path matters when deciding what image data can leave the phone.

The [DCOPGemma experiment]({{ '/dcopgemma.html' | relative_url }}) moves both jobs onto the iPhone and asks one model to return the labels and their locations.
