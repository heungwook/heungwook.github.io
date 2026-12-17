---
title: From LoRA Training to iPhone Overlays with DCOPGemma
series: dcop
chapter: 3
updated: 2026-12-17
permalink: dcopgemma.html
translation: /dcopgemma_kr.html
summary: Turn a box into a training target in Python and draw that JSON in Swift. Along the way we'll mask prompt tokens, merge a LoRA adapter, call LiteRT-LM and evaluate duplicate detections.
---

[DCOPML]({{ '/dcopml.html' | relative_url }}) reads boxes from a tensor. [DCOPAI]({{ '/dcopai.html' | relative_url }}) finds the boxes first and asks a model for their names. In DCOPGemma **the model writes the coordinates as text**. If Python and Swift disagree about even one axis, a perfectly predicted answer can put a box in the wrong part of the preview.

We'll follow a fictional letter R from a training example to a screen rectangle. The current iPhone camera experiment displays the positions and labels it detects. It stops before the step that would group shapes into a final code.

## Matching the camera input to the training images

The training images emphasize the edges of printed marks. An ordinary color photo of the same sheet still carries the color of the paper and changes in illumination. On the phone, a Metal filter adjusts brightness, uses a Sobel operator to measure changes along both axes and inverts the result. The app takes a square crop from the center of that filtered frame.

I check the input at three points when investigating a difference.

| Stage | What to check |
|---|---|
| Preparing training data | Did an image that was already filtered pass through the filter again? |
| Replaying on two devices | Were the JPEG bytes identical? Decoding and recompressing can change a thin stroke. |
| Using the live camera | Does the outline drawn in the preview enclose the pixels sent to the model? |

Several crops from a single photograph can overlap. Group by original capture before splitting a dataset to keep the same strokes out of both training and evaluation.

## Writing the target for one letter in Python

Start with the synthetic 1,280 × 800 frame from the first article. This time the box at `(550, 360)` is 60 pixels square. Take a 400 × 400 crop starting at `(400, 120)`. The example keeps the same window as the first article so we can compare coordinates.

| Step | Order | Values |
|---|---|---|
| Original pixels | Left, top, right, bottom | `520, 330, 580, 390` |
| Subtract the crop origin | X, Y, X, Y | `120, 210, 180, 270` |
| Map each axis to 0 through 1,000 | X, Y, X, Y | `300, 525, 450, 675` |
| Output JSON | **Y, X, Y, X** | `[525, 300, 675, 450]` |

The `target` function clips the box to the crop boundaries and drops an extent that vanishes on rounding. A training dataset also needs a policy for partial objects at the edge. A barely visible character may have to be excluded from scoring. For this example we'll isolate the coordinate transform.

{% capture source %}{% include_relative examples/box_study.py %}{% endcapture %}
{% assign box_study_parts = source | split: '# ---' %}

```python
{{ box_study_parts[0] | strip }}
```

### Supervising the answer tokens

For Gemma 4 E2B, the image and question are the input. Here's the text we want the model to generate, with R as our example label.

```json
[{"label":"R","box":[525,300,675,450]}]
```

Render the chat template twice using the same image and question. One rendering ends at the start of the assistant's reply. The other includes the answer and its end token. A single image expands into multiple tokens, so a character count of the question won't locate the boundary.

`answer_labels([1, 9], [1, 9, 5, 2])` returns `[-100, -100, 5, 2]`. The prompt remains visible to the model, but those first positions are ignored in the loss. Stop if the first two tokens don't actually match. A mask extending just one token too far can leave the opening `[` of the JSON unsupervised.

The model predicts the next token. Given `[1, 9]` it should predict 5. Given `[1, 9, 5]` it should predict the end token 2. If the probabilities assigned to those targets are `p₅` and `p₂`, the mean cross-entropy loss is `−(ln p₅ + ln p₂) / 2`. Only two of the four tokens contribute targets to the loss.

## Merging a LoRA update

DCOPGemma applies LoRA to selected linear projections inside the language model. We freeze the base weight `W` and learn a change `ΔW = (α / r) × B × A` through two smaller matrices. The rank `r` sets the shared dimension and `α` controls the scale of the update.

For a layer with eight inputs and six outputs, the original matrix has 48 weights. With `r = 2`, `A` has dimensions 2 × 8 and `B` has dimensions 6 × 2. That leaves 28 trainable values. This small PyTorch and PEFT example takes one step on that layer, using mean squared error to push each output toward one.

```python
{% include_relative examples/merge_lora.py %}
```

There are two checks here. An adapter that never learned anything could still pass a before-and-after merge check. First verify that an optimization step changed the output. Then check that `merge_and_unload()` produces the same output with the single weight `W + ΔW`.

For deployment, the merged model is converted to a LiteRT-LM bundle with 8-bit weights. The check above covers the floating-point merge. To isolate the effects of quantization, run the same images before and after conversion and compare their boxes and labels again.

## Calling LiteRT-LM on the iPhone

The app reuses the expensive engine and creates a fresh conversation for each image. Otherwise earlier shapes and answers can become context for the next frame. If another call arrives while the engine is loading, it awaits the in-progress task. Caching only the finished engine can let a second initialization start during an `await`.

The following integration uses LiteRT-LM 0.18.1 in an iOS project. The caller supplies the model path, cache directory, a prompt appropriate for the model and token budgets.

```swift
{% include_relative examples/LocalVision.swift %}
```

- Set `visionBackend` so the engine initializes the image executor. Check both the language and vision backends when investigating missing detections.
- Using `topK` of 1 removes random selection among competing next tokens. Floating-point calculations can still differ across devices.
- Join text chunks without a separator. If the number `525` arrives as `52` and `5`, inserting a space breaks the JSON.

The example propagates GPU initialization errors. The app also has a CPU fallback, so record which engine was actually created when comparing runs. A crowded image takes more tokens to describe. Time to the first token and time to the last closing bracket answer different questions.

## Projecting a box into the Swift preview

For diagnostics, this parser rejects the entire response if even one item is malformed. It distinguishes the valid empty list `[]` from the truncated response `[`. That gives us a baseline for comparing the app's recovery of partial responses.

{% capture source %}{% include_relative examples/PreviewBoxes.swift %}{% endcapture %}
{% assign previewboxes_parts = source | split: '// ---' %}

```swift
{{ previewboxes_parts[0] | strip }}
```

The original X is `400 + 300 × 400 / 1000 = 520` and Y is `120 + 525 × 400 / 1000 = 330`. Those are pixels in the camera frame. Filling the camera preview requires one more transform.

For a 400 × 400 view the `aspectFill` scale is `max(400/1280, 400/800) = 0.5`. The image becomes 640 × 400. We lose 120 units on each side, so the top left corner of the box becomes `(520 × 0.5 − 120, 330 × 0.5) = (140, 165)`.

```swift
{{ previewboxes_parts[1] | strip }}
```

The detector input in the first article used `min` to fit the whole frame inside the model. The display uses `max` to fill the view. Confuse the two and a correctly decoded box still misses the letter.

## One box's IoU and two lists' agreement

Move a box 12 pixels to the right. The overlap is 48 pixels wide and 60 high. Dividing the intersection area by the union area gives `2880 / (3600 + 3600 − 2880) ≈ 0.67`.

{% include dcop-overlap.html %}

Suppose the first run returns R and B. The second returns two copies of R and one E. Both R boxes overlap the original. Counting each independently would give credit twice for finding the same letter.

```python
{{ box_study_parts[1] | strip }}
```

We pair boxes with matching labels in descending order of IoU. After using a box we remove it from consideration. This greedy approach is easy to implement, although it doesn't guarantee the largest possible sum of overlaps across all assignments.

<details class="sample" markdown="1">
<summary>Python inputs with a duplicate R and a misclassified B</summary>

```python
{{ box_study_parts[2] | strip }}
```

</details>

With `minimum=0.6` in this fictional example, only one pair of R boxes survives. Object agreement across the two lists is `1 / (2 + 3 − 1) = 0.25`. Disable the label check and B and E also match at the same location. This separates a classification difference from a localization difference. To find instances where both models made the same mistake, we need independent ground truth.

## Passing the Python output to Swift

[box_study.py]({{ '/pages/dcop/examples/box_study.py' | relative_url }}){:download="box_study.py"} and [PreviewBoxes.swift]({{ '/pages/dcop/examples/PreviewBoxes.swift' | relative_url }}){:download="PreviewBoxes.swift"} run without a model file. Pipe only the first line of output to the JSON file to check that the two programs agree about coordinate order.

```sh
python3 box_study.py
python3 box_study.py | head -n 1 > sample.json
swift PreviewBoxes.swift sample.json
```

```text
[{"label":"R","box":[525,300,675,450]}]
IoU = 0.667
agreement = 0.25
(140.0, 165.0, 30.0, 30.0)
```

The last line gives the view's X, Y, width and height. All the values above come from synthetic examples. Run [merge_lora.py]({{ '/pages/dcop/examples/merge_lora.py' | relative_url }}){:download="merge_lora.py"} separately with PyTorch and PEFT installed. [LocalVision.swift]({{ '/pages/dcop/examples/LocalVision.swift' | relative_url }}){:download="LocalVision.swift"} belongs in an iOS app with LiteRT-LM and a compatible model.
