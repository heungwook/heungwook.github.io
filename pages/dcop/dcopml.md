---
title: How DCOPML Tracks a Printed Pattern
series: dcop
chapter: 1
updated: 2026-12-17
permalink: dcopml.html
translation: /dcopml_kr.html
summary: Once the phone finds a small group of shapes, the Android reader can follow it with a smaller detector input. The trick is keeping every box in the same coordinate system.
---

Point a phone at a sheet of paper. At first the pattern could be anywhere in the frame. Once the reader has found it, how much of the next frame does it need to examine?

DCOPML builds on my [2023 experiments with hidden shapes]({{ '/doc202301_01.html' | relative_url }}). Both the iOS and Android apps read printed patterns on the device. I'll use the Android reader for rectangular patterns to show how a moving crop works.

## Finding a region and following it

The camera pipeline brings out the edges of the printed shapes. A YOLO26 detector returns labels, bounding boxes and confidence scores. The iOS app runs it with Vision and Core ML in Swift. The Android app uses LiteRT from Kotlin. A separate reader interprets the spatial arrangement of those detections.

During **search**, the Android reader alternates full-frame passes with smaller probes near the center of the image. Once it has a target, it can **track** a square region around it. The reader crops that square from the original camera buffer and runs a model with a smaller input. It still checks the full frame periodically.

The order matters. Shrink a picture of the whole sheet and a fine stroke may disappear. Enlarging the crop afterward can't bring it back. Cropping first gives the detector more pixels to describe the part of the page that matters.

## Putting a detection back on the page

In this example, the camera crop is 400 pixels square. Its top left corner is at `(400, 120)`. We resize it to 200 × 200 for an imaginary detector, which puts the center of the orange dot at `(75, 120)`.

{% include dcop-window.html %}

Each input pixel spans two pixels in the camera image. Multiply by two and add the origin of the crop.

- The horizontal coordinate is `400 + 75 × 2 = 550`.
- The vertical coordinate is `120 + 120 × 2 = 360`.

Move the left edge to 500. The detector now sees the dot at x = 25. The camera coordinate is still `500 + 25 × 2 = 550`. The reader applies the same transform to both corners of each box. This example starts with an upright frame, after accounting for camera rotation.

## Three different clocks

A smooth preview can hide a slow detector. Even after detection, the reader can wait for a stable result across frames. When I time the camera, I keep three questions separate.

1. How often does the preview refresh?
2. How many frames does the detector finish analyzing each second?
3. How long does the user wait between the first frame and a result?

Replaying stored frames gives two implementations the same input. A handheld test brings focus changes and camera motion back into the picture. I count attempts that end without a read separately, since they disappear from a median computed only on successful reads.

In the next experiment, [DCOPAI keeps the coordinates on the phone]({{ '/dcopai.html' | relative_url }}) and asks a remote model to name each shape.
