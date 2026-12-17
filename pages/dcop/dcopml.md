---
title: Mapping YOLO Boxes Back to the Camera in DCOPML
series: dcop
chapter: 1
updated: 2026-12-17
permalink: dcopml.html
translation: /dcopml_kr.html
summary: Swift removes the padding that Vision added. Kotlin restores the origin of a moving crop. Both examples should put a box around the same spot on the printed page.
---

The boxes line up in the center of the camera view and drift away from the shapes near the edges. Before retraining a detector for this symptom, I count how many times the image changed size between the camera and the overlay.

I'll put a single object at `(550, 360)` in a synthetic **1,280 × 800** frame. The iOS example fits the entire picture into a square. The Android example looks at a small region around the object. We can test the two paths against each other by checking the final coordinates.

## What changed since the 2023 reader

In the [earlier iOS and Android implementation]({{ '/doc202301_03.html' | relative_url }}), Vision returned `VNRecognizedObjectObservation` objects on iOS and `ObjectDetector` supplied boxes and categories on Android. The YOLO26 exports used by DCOPML return one array. That leaves the app responsible for interpreting the numbers in each row.

| Input or output | Layout used here |
|---|---|
| iOS input | An image whose dimensions come from the Core ML model description |
| Android input | Float32 `[1, 3, H, W]`, one plane per RGB channel |
| Detection output on both platforms | `[1, N, 6]`, with `x1, y1, x2, y2, score, classIndex` in each row |

`N` is the number of available rows. Some may never become visible boxes. We'll make two rows, one over the picture and another entirely inside the padding. The class IDs are placeholders. We'll stop at the geometry, before interpreting any arrangement of shapes.

## Setting up a Vision request in Swift

The camera pipeline brings out the edges and supplies an upright `CVPixelBuffer`. The initializer takes an already loaded `MLModel` and creates a reusable request. Since the pixels are already upright, we don't rotate them again in the handler.

{% capture source %}{% include_relative examples/VisionRows.swift %}{% endcapture %}
{% assign visionrows_parts = source | split: '// ---' %}

```swift
{{ visionrows_parts[0] | strip }}
```

With `.scaleFit`, both axes use the same scale and Vision pads the remaining space. With `.scaleFill`, the wide frame stretches to fill the square and a circle becomes an ellipse. This difference changes how we have to interpret the output from the new model.

The example expects one image input and one detection output. `perform` occupies the calling thread until the request finishes. I serialize calls that reuse the same request so a second frame can't replace its results while the first one is being decoded.

## Removing the padding and clipping a box

For a 400 × 400 input the scale is `min(400/1280, 400/800) = 0.3125`. The picture occupies 400 × 250 pixels, with 75 pixels above it and 75 below. This is the letterbox transform.

| Step | X | Y |
|---|---:|---:|
| Center reported by the model | 171.875 | 187.5 |
| Subtract padding | 171.875 | 112.5 |
| Divide by 0.3125 | 550 | 360 |

Skip the subtraction and the Y coordinate becomes 600. The 75-pixel border introduces a **240-pixel error** in the camera frame. A constant offset suggests a padding error. Drift that increases toward the edges is a reason to inspect the scale and the input dimensions.

```swift
{{ visionrows_parts[1] | strip }}
```

Indexing `MLMultiArray` by dimension lets the array handle its own memory layout. When using a pointer instead, the element offset for batch zero is `row × strides[1] + column × strides[2]`. Six logical columns alone tell us very little about the distance between rows in memory.

After transforming the two corners, intersect the box with the original image. A detection entirely inside the padding disappears. This export uses input pixels measured from the top left, so the Y flip familiar from normalized Vision rectangles would put the box in the wrong place.

<details class="sample" markdown="1">
<summary>Check two synthetic tensor rows in Swift</summary>

```swift
{{ visionrows_parts[2] | strip }}
```

</details>

## Packing RGB planes on Android

The Android app separates CameraX preview and analysis. `ImageAnalysis` uses `STRATEGY_KEEP_ONLY_LATEST` to retain a recent frame when analysis falls behind. Once the analyzer has copied the pixels it needs, it must call `ImageProxy.close()` even on an exceptional exit.

The ARGB integers from `Bitmap.getPixels` on the filtered image need rearranging before LiteRT can use them. Consider two pixels, red followed by green. Each parenthesized group below occupies consecutive memory.

| Layout | Memory order |
|---|---|
| Interleaved RGB, NHWC | `(1, 0, 0) (0, 1, 0)` |
| Planar RGB, NCHW | `(1, 0) (0, 1) (0, 0)` |

Both buffers hold six floats. Checking the byte count will miss a layout error. This Kotlin function gives each channel a different starting offset and divides each byte by 255.

{% capture source %}{% include_relative examples/WindowMap.kt %}{% endcapture %}
{% assign windowmap_parts = source | split: '// ---' %}

```kotlin
{{ windowmap_parts[0] | strip }}
```

Here's the Android call site. It checks the tensor shapes and types before running the interpreter. A view returned by `asFloatBuffer()` has its own cursor. Rewind the output byte buffer before creating the view used for reading.

```kotlin
{% include_relative examples/LitePass.kt %}
```

For clarity the example allocates buffers per call. In a camera loop I reuse buffers until the input dimensions change and make sure no other frame writes to a buffer while the interpreter is reading it.

## Following a crop through a moving frame

While searching for a rectangular pattern, the Android reader alternates full-frame passes with probes near the center. Once it has a target it crops a square directly from the original buffer. Shrinking the whole page first can erase a fine stroke before we get a chance to enlarge it. The reader still examines the entire image periodically.

{% include dcop-window.html %}

Shrinking a 400-pixel square to 200 × 200 gives an inverse scale of two. Starting at `(400, 120)`, the input point `(75, 120)` maps to `(400 + 75 × 2, 120 + 120 × 2)`. Move the left edge to 500 in the diagram. The model's X coordinate changes to 25.

```kotlin
{{ windowmap_parts[1] | strip }}
```

If an 800 × 1,280 sensor buffer rotates 90 degrees clockwise for display, we have to rotate the crop back. The horizontal interval `[400, 800)` in the upright frame corresponds to the vertical interval `[480, 880)` in the sensor buffer. The sensor crop starts at `(120, 480)`. The calculation uses the edges of a half-open interval, so there's no extra one-pixel subtraction.

## Overlapping preparation and inference

We can prepare frame B while frame A is running. The complication is that A's output determines which region we actually want from B.

1. The analyzer writes A to input buffer 0 and submits it for inference.
2. While the worker runs A, the analyzer uses the predicted location to prepare B in buffer 1.
3. Decode A's output first and update the planned window. If the prepared crop is no longer usable, prepare B again.
4. Map B's boxes using **the crop that supplied its pixels**. Applying the origin of a newer window moves the overlay.

There are two input buffers. Calls to the same interpreter and reads of its shared output still happen in sequence. Swap the origins in the next test and the point moves 100 pixels sideways.

```kotlin
{{ windowmap_parts[2] | strip }}
```

## Running the examples

Save [VisionRows.swift]({{ '/pages/dcop/examples/VisionRows.swift' | relative_url }}){:download="VisionRows.swift"} and [WindowMap.kt]({{ '/pages/dcop/examples/WindowMap.kt' | relative_url }}){:download="WindowMap.kt"} in the same folder. The Swift script builds a Core ML array on macOS. The Kotlin program checks channel order and geometry on the JVM.

```sh
swift VisionRows.swift
kotlinc WindowMap.kt -include-runtime -d map.jar
java -jar map.jar
```

Swift prints `center = 550 360` and Kotlin prints `center = Point(x=550.0, y=360.0)`. These checks run without a camera or model file. The separate [LitePass.kt]({{ '/pages/dcop/examples/LitePass.kt' | relative_url }}){:download="LitePass.kt"} integration needs Android LiteRT and a model with the input and output layouts shown above.

Next, [DCOPAI stores a box before it knows the label]({{ '/dcopai.html' | relative_url }}) and joins it to an answer from a remote model.
