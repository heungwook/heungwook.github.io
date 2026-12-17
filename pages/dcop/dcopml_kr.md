---
title: DCOPML의 YOLO 검출 결과를 원본 좌표로 복원하기
series: dcop-ko
chapter: 1
lang: ko
updated: 2026-12-17
permalink: dcopml_kr.html
translation: /dcopml.html
summary: Swift에서는 Vision이 만든 여백을 빼고, Kotlin에서는 잘라낸 영역의 시작점을 더합니다. 서로 다른 모델 입력에서 출발해 같은 인쇄 위치를 찾는 과정을 코드로 확인합니다.
---

도형 위에 상자를 그렸는데 화면 가운데에서는 잘 맞고 가장자리로 갈수록 어긋납니다. 이때 저는 모델을 다시 학습하기 전에 카메라와 검출기 사이에서 영상의 크기가 몇 번 바뀌었는지 확인합니다.

이 글에서는 **1,280 × 800** 크기의 가상 영상에 중심이 `(550, 360)`인 도형을 하나 놓습니다. iOS에서는 전체 영상을 정사각형에 맞추고, Android에서는 도형 주변만 잘라냅니다. 두 프로그램이 마지막에 같은 좌표를 출력하는지 확인해 보겠습니다.

## 2023년 앱에서 바뀐 모델 출력

[이전 iOS 글]({{ '/doc202301_01_kr.html' | relative_url }})에서는 Vision이 `VNRecognizedObjectObservation`을 돌려줬습니다. [Android 글]({{ '/doc202301_02_kr.html' | relative_url }})에서는 `ObjectDetector`가 상자와 범주를 만들어 줬습니다. DCOPML에서 사용하는 YOLO26 모델은 한 번의 추론으로 숫자 배열 하나를 반환합니다. 따라서 **숫자 한 행이 어느 좌표계의 무엇을 뜻하는지**부터 맞춰야 합니다.

| 모델 입출력 | 이 프로젝트에서 사용하는 형식 |
|---|---|
| iOS 입력 | Core ML의 이미지 입력. 너비와 높이는 모델 설명에서 읽습니다. |
| Android 입력 | Float32 `[1, 3, H, W]`. RGB 채널마다 평면이 하나씩 있습니다. |
| 공통 검출 출력 | `[1, N, 6]`. 한 행은 `x1, y1, x2, y2, score, classIndex` 순서입니다. |

`N`은 출력에 마련된 행 수입니다. 화면에 그릴 도형 수는 행을 해석한 뒤에 알 수 있습니다. 아래 예제에서는 한 행은 영상 안에, 다른 한 행은 여백에만 들어가도록 만들었습니다. 클래스 번호는 가상의 값이며 도형 배열을 해석하는 단계는 다루지 않습니다.

## iOS에서 Vision 요청 구성하기

카메라 영상에서 윤곽을 강조하고 방향을 바로잡은 후 `CVPixelBuffer`를 Vision에 전달합니다. 아래 `Detector`는 이미 불러온 `MLModel`을 받아 요청을 한 번 만듭니다. 카메라 방향을 이미 보정했으므로 요청에서 다시 회전하지 않습니다.

{% capture source %}{% include_relative examples/VisionRows.swift %}{% endcapture %}
{% assign visionrows_parts = source | split: '// ---' %}

```swift
{{ visionrows_parts[0] | strip }}
```

`.scaleFit`은 긴 변이 입력에 맞도록 같은 비율로 축소한 뒤 남는 공간을 채웁니다. `.scaleFill`로 정사각형을 가득 채우면 가로와 세로의 확대율이 달라져 원이 타원이 됩니다. 이전 글의 크기 변환 방식을 그대로 가져오면 안 되는 이유입니다.

이 예제는 입력 이미지 하나와 검출 출력 하나를 전제로 합니다. `perform`은 결과를 얻을 때까지 호출한 스레드를 점유하므로 같은 요청을 여러 프레임이 동시에 사용하지 않도록 호출 순서를 정합니다.

## 여백을 제거하고 상자 경계 자르기

입력이 400 × 400이면 배율은 `min(400/1280, 400/800) = 0.3125`입니다. 영상은 400 × 250이 되고 위아래에 각각 75픽셀이 남습니다. 이처럼 원래 비율을 보존하며 남는 부분을 채우는 방식을 레터박스라고 합니다.

| 계산 단계 | 가로 좌표 | 세로 좌표 |
|---|---:|---:|
| 모델이 출력한 중심 | 171.875 | 187.5 |
| 여백 제거 | 171.875 | 112.5 |
| 0.3125로 나누기 | 550 | 360 |

여백을 빼지 않고 바로 나누면 세로 좌표가 600입니다. 75픽셀의 여백이 원본에서 **240픽셀의 오차**가 됩니다. 반대로 중앙은 맞고 양쪽 끝이 벌어진다면 입력 크기나 축별 배율부터 확인합니다.

```swift
{{ visionrows_parts[1] | strip }}
```

`MLMultiArray`의 인덱스를 배열로 넘기면 각 축의 실제 간격에 맞게 값을 읽습니다. 포인터로 최적화할 때는 `row × strides[1] + column × strides[2]`가 원소 위치입니다. 여섯 열이라는 이유로 다음 행이 메모리에서도 정확히 여섯 칸 뒤에 온다고 가정하지 않습니다.

두 모서리를 변환한 뒤 원본과 겹치는 부분을 남깁니다. 여백에만 있는 상자는 여기서 제거됩니다. 왼쪽 위가 원점인 모델 입력 픽셀을 사용하므로 Vision의 정규화된 사각형을 처리할 때 쓰던 Y축 반전도 필요 없습니다.

<details class="sample" markdown="1">
<summary>가상 출력 두 행으로 Swift에서 검증하기</summary>

```swift
{{ visionrows_parts[2] | strip }}
```

</details>

## Android에서 RGB를 평면별로 채우기

Android 앱은 CameraX의 미리 보기와 분석을 분리합니다. `ImageAnalysis`에는 `STRATEGY_KEEP_ONLY_LATEST`를 사용해 분석이 밀릴 때 가장 최근 프레임을 남깁니다. 필요한 픽셀을 복사한 뒤에는 예외가 생겨도 `ImageProxy.close()`를 호출해야 다음 프레임을 받을 수 있습니다.

필터를 거친 비트맵에서 `getPixels`로 얻은 ARGB 정수 배열을 LiteRT에 바로 넘길 수는 없습니다. 빨강과 초록 픽셀이 하나씩 있는 경우를 보겠습니다. 아래 각 괄호는 메모리에서 연속한 값입니다.

| 배치 | 메모리 순서 |
|---|---|
| 픽셀 단위 RGB · NHWC | `(1, 0, 0) (0, 1, 0)` |
| 채널 단위 RGB · NCHW | `(1, 0) (0, 1) (0, 0)` |

둘 다 실수 여섯 개라서 버퍼 크기를 검사해도 순서 오류를 잡을 수 없습니다. 아래 코드는 색상마다 시작 위치를 달리하고 각 바이트를 255로 나눕니다.

{% capture source %}{% include_relative examples/WindowMap.kt %}{% endcapture %}
{% assign windowmap_parts = source | split: '// ---' %}

```kotlin
{{ windowmap_parts[0] | strip }}
```

다음은 Android 프로젝트에서 호출할 수 있는 연결 코드입니다. 입력 크기와 자료형을 먼저 검사합니다. `asFloatBuffer()`로 만든 뷰와 원래 바이트 버퍼의 커서는 별개이므로 추론이 끝난 뒤 출력 버퍼를 처음으로 되돌립니다.

```kotlin
{% include_relative examples/LitePass.kt %}
```

예제는 입력과 출력을 호출마다 할당합니다. 카메라 루프에서는 모델 입력 크기가 바뀔 때만 버퍼를 다시 마련하고, 한 프레임이 사용하는 동안 다른 프레임이 같은 메모리에 쓰지 않게 합니다.

## 원본에서 잘라낸 창을 따라가기

직사각형 패턴을 탐색할 때 Android는 전체 프레임 검사와 중앙 영역 검사를 번갈아 수행합니다. 위치를 잡으면 원본 버퍼에서 관심 영역을 직접 잘라냅니다. 전체 영상을 먼저 축소하면 가는 획이 사라질 수 있기 때문입니다. 추적 중에도 주기적으로 전체 영상을 확인합니다.

{% include dcop-window.html %}

가로세로 400픽셀인 창을 200 × 200으로 줄이면 배율의 역수는 2입니다. 창의 원점이 `(400, 120)`일 때 입력 좌표 `(75, 120)`을 원본으로 옮기면 `(400 + 75 × 2, 120 + 120 × 2)`입니다. 위에서 창의 왼쪽 끝을 500까지 옮기면 모델 안의 X는 25로 바뀝니다.

```kotlin
{{ windowmap_parts[1] | strip }}
```

센서 버퍼가 800 × 1,280이고 시계 방향으로 90도 돌려서 본다면 창도 역회전해야 합니다. 화면의 가로 구간 `[400, 800)`은 센서의 세로 구간 `[480, 880)`입니다. 따라서 센서에서 잘라낼 시작점은 `(120, 480)`입니다. 구간의 양 끝을 다루므로 점 하나를 회전할 때처럼 1을 빼지 않습니다.

## 전처리와 추론을 겹칠 때의 순서

프레임 A의 추론을 기다리는 동안 프레임 B를 준비하면 두 작업을 겹칠 수 있습니다. 문제는 A가 끝나야 B에서 실제로 사용할 창을 결정할 수 있다는 점입니다.

1. 분석 스레드가 A를 입력 버퍼 0에 쓰고 추론 작업을 맡깁니다.
2. 작업 스레드가 A를 추론하는 동안 분석 스레드는 예상 위치로 B를 잘라 버퍼 1에 씁니다.
3. A의 출력부터 해석하고 다음 창을 결정합니다. 미리 준비한 영역을 쓸 수 없으면 B를 다시 준비합니다.
4. B의 상자를 원본에 표시할 때는 **실제로 잘라낸 창**을 사용합니다. 그사이 갱신된 창을 적용하면 상자가 이동합니다.

입력 버퍼는 두 개지만 같은 인터프리터의 추론과 출력 읽기는 순서대로 수행합니다. 다음 테스트의 두 창을 바꿔 적용해 보면 같은 점이 가로로 100픽셀 어긋나는 이유를 확인할 수 있습니다.

```kotlin
{{ windowmap_parts[2] | strip }}
```

## 예제 실행과 확인

[VisionRows.swift]({{ '/pages/dcop/examples/VisionRows.swift' | relative_url }}){:download="VisionRows.swift"}와 [WindowMap.kt]({{ '/pages/dcop/examples/WindowMap.kt' | relative_url }}){:download="WindowMap.kt"}를 같은 폴더에 저장합니다. Swift 예제는 macOS에서 Core ML 배열을 직접 만들고, Kotlin 예제는 JVM에서 색상과 좌표를 검사합니다.

```sh
swift VisionRows.swift
kotlinc WindowMap.kt -include-runtime -d map.jar
java -jar map.jar
```

Swift의 출력은 `center = 550 360`, Kotlin의 출력은 `center = Point(x=550.0, y=360.0)`입니다. 모델 파일이나 카메라 없이 좌표 복원 단계만 확인할 수 있습니다. [LitePass.kt]({{ '/pages/dcop/examples/LitePass.kt' | relative_url }}){:download="LitePass.kt"}는 Android용 LiteRT와 해당 입력 형식에 맞는 모델이 필요합니다.

다음 글에서는 [DCOPAI가 도형의 위치를 먼저 저장한 뒤 외부 모델의 분류 결과와 결합하는 과정]({{ '/dcopai_kr.html' | relative_url }})을 살펴봅니다.
