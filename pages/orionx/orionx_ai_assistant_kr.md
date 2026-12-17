---
title: OrionX AI Assistant가 채팅 한 줄을 편집으로 바꾸는 과정
series: orionx-ai-ko
chapter: 2
lang: ko
updated: 2026-12-17
permalink: orionx_ai_assistant_kr.html
translation: /orionx_ai_assistant.html
summary: WPF와 WebView2에서 시작한 요청이 AI 게이트웨이와 로컬 MCP 서버를 왕복하는 과정을 따라갑니다. C#으로 도구 호출을 재생하고 TypeScript로 끊긴 답변을 복구합니다.
---

> 청구서 제목을 오른쪽으로 3mm 옮겨 주세요. 파일은 저장하지 마세요.

[앞 글]({{ '/orionx_mcp_kr.html' | relative_url }})에서는 제목의 X 좌표 18에 3을 더해 `orionx_update_items`에 21을 보냈습니다. 이번에는 채팅창에 위 문장만 입력합니다. 모델이 “옮기겠습니다”라고 쓴 순간, 도구 호출이 도착한 순간, 실제 제목이 움직인 순간을 구분해 보겠습니다.

아래는 이미 열어 둔 가상 청구서를 대상으로 한 실행 예입니다. 같은 질문에도 모델이 요청하는 도구와 순서는 달라질 수 있습니다.

## Windows 앱에서 누가 무엇을 실행하는가

OrionX AI Assistant는 .NET 10 WPF 프로그램입니다. WebView2 안에서 React와 TypeScript로 작성한 채팅 화면이 실행됩니다. 사용자가 전송을 누르면 화면은 WebView2의 메시지 통로를 통해 호스트에 입력을 전달합니다. C# 쪽에서 대화를 관리하고 응답 조각과 확인 요청을 다시 화면에 보냅니다.

<figure class="orion-flow desktop-flow">
  <div><strong>React 채팅 화면</strong><span>WebView2 메시지 · 질문, 답변, 승인</span></div>
  <div class="broker"><strong>WPF 호스트</strong><span>두 통신을 연결하고 실행 여부를 결정</span></div>
  <div class="orion-hosts">
    <div><strong>AI 게이트웨이</strong><span>원격 · 모델 요청과 대화 상태</span></div>
    <div><strong>OrionX MCP</strong><span>로컬 · 항목 조회와 디자인 편집</span></div>
  </div>
  <figcaption>두 통신의 주체는 PC의 호스트입니다. 도구의 결과는 호스트를 거쳐 다음 모델 요청에 들어갑니다.</figcaption>
</figure>

게이트웨이와는 HTTP로 통신하고, 로컬 MCP 프로세스와는 표준 입출력으로 통신합니다. 디자인 편집이 PC에서 실행돼도 모델에 전달할 도구 결과는 게이트웨이로 넘어갑니다. 텍스트와 이미지는 결과로 전달할 수 있으므로 어떤 항목을 조회하고 어떤 값을 제외할지 함께 살펴봐야 합니다.

| 경계 | 전달하는 메시지 | 받는 쪽의 처리 |
|---|---|---|
| React → WPF | `{ "type": "send", "text": "…" }` | 사용자 문장으로 새 턴을 시작 |
| 게이트웨이 → WPF | `text.delta` | 텍스트 조각을 누적하고 화면에 전달 |
| WPF → React | `{ "type": "delta", "text": "…" }` | 현재 답변의 끝에 추가 |
| WPF → React | `{ "type": "textReset", "reason": "…" }` | 현재 답변을 다시 쓰도록 준비 |

화면에서 `delta`가 보이지 않을 때는 호스트가 게이트웨이의 `text.delta`를 받았는지부터 확인합니다. 둘은 서로 다른 통신에서 사용하는 메시지 이름입니다.

## 세션에서 쓸 수 있는 도구 정하기

호스트는 MCP 서버에서 도구 목록을 한 번 읽습니다. 같은 `orionx_update_items`라는 이름이라도 입력 형식이 바뀌면 게이트웨이 쪽에서 알고 있는 방법으로 호출할 수 없습니다. 그래서 세션을 시작할 때 도구 이름과 함께 정의의 해시를 보냅니다.

1. 도구의 설명, 입력 스키마, 이름을 JSON 객체로 만듭니다.
2. 객체 키를 각 단계에서 순서대로 정렬합니다. 배열 안의 원소 순서는 유지합니다.
3. 공백을 추가하지 않고 직렬화한 UTF-8 바이트의 SHA-256을 계산합니다.
4. 게이트웨이는 이름과 해시가 카탈로그에 있는지 확인한 다음 정책에 따라 사용할 도구를 추립니다.

정의가 맞지 않으면 세션 생성 단계에서 문제가 드러납니다. 정의가 맞아도 사용 권한이 없는 도구는 세션의 제외 목록에 들어갑니다. 호스트는 실행 직전에도 그 목록을 확인합니다. 이 과정으로 편집 허용과 저장 허용을 독립적으로 다룰 수 있습니다.

도구 이름만으로 판단하기 어려운 경우도 있습니다. 같은 출력 요청에 첫 페이지 미리 보기를 포함하면 실제 인쇄 데이터가 이미지에 들어갈 수 있습니다. 데이터 값 전송을 허용하지 않은 세션에서는 호스트가 해당 옵션을 검사하고, 출력 작업 결과를 전달할 때도 이미지 블록을 제외합니다.

## 한 문장에 세 번의 모델 응답이 필요한 경우

제목의 항목 ID만 알고 현재 위치를 모른다고 가정합니다. 한 번의 모델 요청과 그 응답을 여기서는 **턴**이라고 부릅니다. 호스트가 도구 실행 결과를 돌려보내면 모델은 다음 턴에서 그 결과를 읽습니다.

| 턴 | 호스트가 보낸 내용 | 모델의 응답 |
|---|---|---|
| 1 | 사용자의 문장 | `orionx_get_items`로 `_7`을 읽어 달라는 요청 |
| 2 | 항목의 X가 18mm라는 조회 결과 | `x_mm`를 21로 설정하라는 요청 |
| 3 | 사용자가 허용한 편집의 결과 | 제목을 옮겼고 파일은 저장하지 않았다는 답변 |

이때 `clientTurnId`는 게이트웨이에 보낸 한 턴의 ID입니다. `toolUseId`는 모델이 요청한 도구와 그 실행 결과를 짝짓습니다. 로컬 MCP의 JSON-RPC `id`는 PC 안에서 요청과 응답을 연결합니다. 앞 글의 요청 번호 12를 모델에 돌려줄 도구 ID로 사용하면 두 번째 턴의 요청을 찾을 수 없습니다.

다음 C# 코드는 앞 글의 `edit.json`에서 도구의 이름과 인수를 꺼냅니다. 파일 없이 실행할 때는 같은 내용의 가상 입력을 사용합니다. 실습에서 허용하는 편집은 미리 정한 좌표 변경 하나입니다.

{% capture source %}{% include_relative examples/ReplayTurn.cs %}{% endcapture %}
{% assign replay = source | split: '// ---' %}
{% capture source %}{% include_relative examples/TurnText.ts %}{% endcapture %}
{% assign text_parts = source | split: '// ---' %}

```csharp
{{ replay[0] | strip }}
```

## 응답 스트림에서 이벤트 읽기

게이트웨이는 응답을 서버 전송 이벤트(SSE) 형식으로 흘려보냅니다. 아래는 텍스트 조각 하나와 연결 유지용 주석 한 줄입니다.

```text
event: text.delta
data: {"text":"Checking the title."}

: hb

```

한 번의 네트워크 읽기에서 JSON 일부만 올 수도 있고 이벤트 여러 개가 함께 올 수도 있습니다. [SSE 형식](https://html.spec.whatwg.org/multipage/server-sent-events.html#event-stream-interpretation)에서 빈 줄은 이벤트의 끝입니다. 콜론으로 시작하는 줄은 주석입니다. 아래 코드는 두 번째 턴의 가상 스트림을 만듭니다.

```csharp
{{ replay[1] | strip }}
```

실습용 판독기는 게이트웨이가 쓰는 이름 있는 이벤트와 한 줄짜리 JSON만 받습니다. 네트워크 대신 `StringReader`에서 읽습니다. 마지막 `data` 줄까지 읽었어도 빈 줄이 없으면 그 이벤트를 넘기지 않습니다.

```csharp
{{ replay[2] | strip }}
```

## 도구 호출을 받는 시점과 실행하는 시점

`text.delta`는 도착한 대로 화면에 붙일 수 있습니다. `tool.call`은 대기 목록에 넣습니다. 정상 스트림에서는 `turn.completed`가 도착하고 종료 사유가 `toolUse`일 때 대기 목록을 실행 단계에 넘깁니다.

```csharp
{{ replay[3] | strip }}
```

{% include orionx-turn.html %}

도구 요청 직후 연결이 끊겼다면 아직 그 턴의 최종 결과를 모릅니다. 실제 클라이언트는 같은 `clientTurnId`로 서버에 상태를 조회합니다. 완료된 결과를 복구하면 그 결과의 도구 목록을 사용합니다. 스트림에서 임시로 모은 목록을 뒤에 다시 붙이면 같은 편집이 두 번 들어갑니다.

## 사용자가 승인한 범위와 실행 결과 연결하기

편집 확인창에 표시할 내용은 호스트가 파싱한 인수와 도구 이름에서 만듭니다. 본문에 “제목만 이동합니다”라고 써 있어도 실제 입력의 대상과 숫자를 확인할 수 있습니다. 한 응답에 편집 요청이 여러 개라면 확인 대상도 함께 표시합니다. 저장과 복원은 MCP 서버가 별도로 확인합니다.

예제는 승인 여부와 도구 이름, 인수 전체를 검사한 뒤 가상 실행 횟수만 올립니다. 21mm로 옮기는 안을 승인했어도 요청 값이 24mm로 바뀌면 이 예제에서는 실행하지 않습니다. 거절하면 해당 `toolUseId`에 `isError`를 표시해 결과를 돌려줍니다. 승인과 거절은 각각 같은 요청을 처음부터 재생한 별도 시나리오입니다.

```csharp
{{ replay[4] | strip }}
```

도구 두 개가 요청되면 호스트는 순서대로 실행합니다. 게이트웨이가 기다리는 ID가 A와 B라면 결과도 A와 B가 한 번씩 있어야 합니다. 결과가 두 개라도 A가 두 번 들어 있으면 B의 답은 비어 있습니다. 새 턴에는 새 `clientTurnId`를 쓰고 각 결과에서 원래의 `toolUseId`를 유지합니다.

도중에 사용자가 다른 디자인을 열어 `live.documentFollowed`가 보고되면 남은 호출을 중단하고 문서 전환을 확인합니다. 중지 버튼도 진행 중인 대화를 멈추는 기능입니다. 이미 적용된 편집을 취소하려면 해당 디자인의 실행 취소나 체크포인트 복원을 별도로 확인해야 합니다.

## 끊긴 답변을 두 번 표시하지 않기

화면에는 `Title`까지 보였고 복구한 완성 문장이 `Title at 21 mm`라면 뒤의 ` at 21 mm`만 추가하면 됩니다. 반대로 화면의 첫 단어와 복구한 문장이 다르면 현재 답변을 초기화합니다. 정상 스트림에서도 `text.reset`을 받으면 해당 답변의 누적 텍스트를 비웁니다.

아래 TypeScript는 호스트가 화면에 보낼 변경을 계산하는 부분을 독립 함수로 옮긴 예제입니다. 이전 턴의 대화는 건드리지 않습니다.

```typescript
{{ text_parts[0] | strip }}
```

<details class="sample" markdown="1">
<summary>뒷부분 추가, 문장 교체, 변경 없음, 빈 답변 검사하기</summary>

```typescript
{{ text_parts[1] | strip }}
```

</details>

## 서버 없이 재생하기

[ReplayTurn.cs]({{ '/pages/orionx/examples/ReplayTurn.cs' | relative_url }}){:download="ReplayTurn.cs"}를 내려받아 .NET 10 SDK로 실행합니다. 실제 모델에 요청을 보내거나 디자인 파일을 열지 않습니다.

<details class="sample" markdown="1">
<summary>끝나지 않은 이벤트와 거절·승인 경로를 검사하는 코드</summary>

```csharp
{{ replay[5] | strip }}
```

</details>

```sh
dotnet run --file ReplayTurn.cs
```

```text
incomplete, endTurn or error -> 0 edits
declined -> 0 edits
approved -> 1 edit, result for move-title
```

두 글을 연결하려면 [MoveTitle.cs]({{ '/pages/orionx/examples/MoveTitle.cs' | relative_url }}){:download="MoveTitle.cs"}도 같은 폴더에 저장합니다. 아래 두 번째 명령은 가상 이벤트와 다음 턴의 요청까지 출력합니다. `move-title`은 두 곳에 똑같이 나타나고 턴 ID는 달라집니다.

```sh
dotnet run --file MoveTitle.cs -- --emit > edit.json
dotnet run --file ReplayTurn.cs -- edit.json --trace
```

화면 복구 예제 [TurnText.ts]({{ '/pages/orionx/examples/TurnText.ts' | relative_url }}){:download="TurnText.ts"}는 TypeScript 컴파일러와 Node.js로 실행합니다. 차례로 `append`, `reset,append`, `no change`, `reset`이 출력됩니다.

```sh
tsc --strict --target es2022 TurnText.ts
node TurnText.js
```

이렇게 나누어 검사하면 답변이 두 번 보이는 현상과 제목이 두 번 움직이는 현상을 구별할 수 있습니다. 화면의 중복은 문자열을 합치는 곳에서, 좌표의 중복은 실제 도구를 호출한 기록과 적용 전후 값에서 찾습니다.
