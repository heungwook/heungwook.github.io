---
title: Finding Shapes with DCOPGemma on iPhone
series: dcop
chapter: 3
updated: 2026-12-17
permalink: dcopgemma.html
translation: /dcopgemma_kr.html
summary: Gemma can find the same shape on two devices and still return different coordinates. Here’s how I compare the boxes produced on an iPhone and a Mac.
---

In [DCOPAI]({{ '/dcopai.html' | relative_url }}), the phone knew the position of each candidate before asking a model to classify it. For DCOPGemma I wanted to ask an on-device model a broader question. Given a crop of a camera frame, which shapes can you see, and where are they?

I used **Gemma 4 E2B**, a vision-language model. The live experiment draws a box around each detection on the iPhone. It stops there. Reading a final code from a group of shapes is a separate task.

## Matching the images used in training

The training examples came from edge-filtered images of printed sheets. Even a photo of the same page can have a very different texture and contrast. On the iPhone, a Metal filter brings out the edges before the app takes a square crop from the center and resizes it for the model.

I fine-tuned the model in Python with LoRA, which learns a small set of additional weights. After merging them into the base model, I exported a version with 8-bit weights for LiteRT-LM. Swift parses the generated text into labels and boxes for the camera overlay.

## What counts as the same box?

Suppose the Mac and iPhone both find a printed R. Each returns a 60 × 60 pixel box, but the iPhone puts its box 12 pixels farther to the right. The coordinates differ, so the two strings won't match. How different are the pictures?

{% include dcop-overlap.html %}

The shared area is 48 pixels wide and 60 high, or 2,880 square pixels. Add the two box areas and subtract the shared area once to get a union of 4,320. Dividing the intersection by the union gives **IoU**, short for intersection over union. In this example, `2,880 ÷ 4,320 ≈ 0.67`.

Slide the boxes together and IoU reaches 1. If one device calls the letter B, though, the labels still disagree. When comparing runs I check both the label and the overlap, and count detections that have no partner on the other device.

## Agreement and accuracy answer different questions

Both devices could call the letter B and both would be wrong. Comparing their output tells me how closely two runtimes agree. To test accuracy I also need examples labeled independently of either device.

Replaying identical saved inputs removes camera shake and focus changes from the comparison. The live camera adds work back in. The preview filter can share the GPU with the model, and a crowded image gives the model more coordinates to write. That's why time to the first token alone tells us little about when the last box will appear.

Across the three experiments, the source of the coordinates changed. [DCOPML]({{ '/dcopml.html' | relative_url }}) tracks a moving crop. [DCOPAI]({{ '/dcopai.html' | relative_url }}) saves a position for each numbered cell. In DCOPGemma the model writes the coordinates itself, so measuring the overlap becomes part of testing the model.
