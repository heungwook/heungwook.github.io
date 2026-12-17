---
title: OrionX MCP로 청구서 제목을 3mm 옮기기
series: orionx-ai-ko
chapter: 1
lang: ko
updated: 2026-12-17
permalink: orionx_mcp_kr.html
translation: /orionx_mcp.html
summary: C#으로 OrionX MCP에 보낼 편집 요청을 만듭니다. 항목의 좌표를 읽고 변경을 검증한 뒤, 체크포인트와 디자인 파일에 각각 어떤 값이 남는지 확인합니다.
---

청구서 제목을 오른쪽으로 3mm 옮겼습니다. 미리 보기에는 새 위치가 보이는데 파일을 다시 열어 보니 제목은 여전히 왼쪽에 있습니다. 편집이 실패한 걸까요?

이 글에서 사용할 가상 청구서의 제목은 왼쪽 가장자리에서 18mm 떨어져 있습니다. 목표는 **열려 있는 디자인에서 제목을 21mm로 옮기고 원본 파일은 그대로 두는 것**입니다. 작업 중인 디자인과 디스크에 저장한 파일을 따로 추적하면 두 화면이 서로 다른 이유를 알 수 있습니다.

## 도구 호출이 디자인에 도달하는 경로

[OrionX 웹 편집기]({{ '/doc202401_01_overview.html' | relative_url }})는 브라우저에서 웹 서버를 거쳐 인쇄 엔진으로 명령을 보냅니다. 이번에는 Windows 데스크톱에서 MCP(Model Context Protocol) 클라이언트가 로컬 프로세스인 `OrionX.Mcp.exe`를 실행합니다. ASP.NET Core와 Spring Boot 웹 편집기에는 이 MCP 서버가 없습니다.

<figure class="orion-flow desktop-flow">
  <div><strong>MCP 클라이언트</strong><span>표준 입출력으로 도구 이름과 JSON 인수 전달</span></div>
  <div class="broker"><strong>OrionX.Mcp.exe</strong><span>도구 인수 검사 · 디자인 핸들로 명령 전달</span></div>
  <div class="orion-hosts">
    <div><strong>파일 열기</strong><span>전용 작업 프로세스와 파이프로 통신</span></div>
    <div><strong>디자이너 연결</strong><span>사용자가 허용한 창과 로컬 명명된 파이프로 통신</span></div>
  </div>
  <figcaption>두 경로 모두 OrionX 디자인 엔진이 항목을 읽고 편집합니다.</figcaption>
</figure>

서버는 도구 인수를 검사하고 엔진이 이해하는 명령으로 변환합니다. 서버와 엔진은 명령과 응답의 자료형을 공유합니다. 글자의 크기를 재거나 페이지를 그리는 일은 기존 엔진이 담당합니다.

[MCP의 도구 호출 규약](https://modelcontextprotocol.io/specification/2025-11-25/server/tools)에 따라 클라이언트는 `tools/list`로 도구 목록과 입력 형식을 읽고 `tools/call`로 하나를 호출합니다. 이때 실제 목록이 중요합니다. 설치된 엔진 버전과 설정에 따라 조회는 가능해도 편집이나 저장 도구가 목록에서 빠질 수 있습니다. `orionx_get_server_info`에서 기능 설정과 도구 공개 여부를 확인할 수 있습니다.

## 0번 페이지에서 제목 찾기

작업 프로세스에서 `orionx_open_design`으로 파일을 열면 `design_handle`을 받습니다. 응답이 `pending`이면 `retry_after_ms`만큼 기다렸다가 같은 열기 요청을 다시 확인합니다. `ready`가 된 뒤부터 이 핸들을 사용합니다. 아래의 핸들과 항목 번호는 모두 가상의 값입니다.

```json
{
  "jsonrpc": "2.0", "id": 9, "method": "tools/call",
  "params": {
    "name": "orionx_list_items",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "design_page_index": 0, "types": ["text"], "name_contains": "Title"
    }
  }
}
```

디자인 페이지는 0부터 셉니다. `name_contains`는 항목에 붙인 이름을, `text_contains`는 표시할 문자열을 검색합니다. 화면에는 같은 ‘청구서’가 두 번 나타나더라도 항목의 이름을 각각 `InvoiceTitle`과 `CopyTitle`로 지정할 수 있습니다.

따라서 첫 번째 검색 결과를 바로 수정하면 안 됩니다. `next_cursor`가 있으면 다음 묶음도 확인합니다. 여기서는 페이지, 항목 이름, 종류를 대조해 `InvoiceTitle`의 `item_id`가 `_7`인 것을 확인했다고 합시다. 이 ID는 검색 결과의 일곱 번째 줄을 뜻하지 않습니다.

```json
{
  "jsonrpc": "2.0", "id": 10, "method": "tools/call",
  "params": {
    "name": "orionx_get_items",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "item_ids": ["_7"], "sections": ["patch"]
    }
  }
}
```

`orionx_get_items`의 각 항목에는 위치와 크기를 담은 `row`가 있습니다. `sections`에 `patch`를 지정하면 쓸 수 있는 속성도 편집 요청과 같은 형태로 확인할 수 있습니다. 문서에 들어 있는 텍스트는 출력할 데이터로 취급합니다.

## 상대 이동을 절대 좌표로 바꾸기

`x_mm`는 새 가로 위치입니다. 3을 쓰면 페이지 왼쪽에서 3mm인 곳으로 이동합니다. 현재 값 18에 3을 더한 **21**을 써야 합니다. 또 그룹 안의 항목은 그룹의 원점을 기준으로 합니다. 회전이 없는 그룹의 원점이 10mm이고 그 안에서 제목의 X가 8mm라면, 같은 이동에도 써야 할 값은 11입니다.

아래 C# 예제는 계산의 전제가 달라지는 것을 피하려고 그룹에 속한 항목을 거부합니다. `before`는 조회 응답의 `items`에서 선택한 원소 하나입니다.

{% capture source %}{% include_relative examples/MoveTitle.cs %}{% endcapture %}
{% assign move = source | split: '// ---' %}

```csharp
{{ move[0] | strip }}
```

`set`에는 바꿀 속성 하나만 보냅니다. 읽어 온 전체 항목을 다시 쓰면 그사이에 사용자가 수정한 다른 속성까지 예전 값으로 되돌릴 수 있습니다. 같은 목표 위치를 재사용하면 응답을 놓친 뒤 21에 다시 3을 더하는 실수도 피할 수 있습니다.

## 같은 변경을 먼저 검사하기

```json
{
  "jsonrpc": "2.0", "id": 11, "method": "tools/call",
  "params": {
    "name": "orionx_update_items",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "dry_run": true,
      "updates": [{ "item_id": "_7", "set": { "x_mm": 21 } }]
    }
  }
}
```

`dry_run`이 참이면 엔진은 현재 디자인에서 이 변경이 가능한지 확인합니다. 페이지를 그리거나 체크포인트를 만들지 않습니다. 검사가 끝난 뒤 실제로 적용할 때는 `dry_run`을 거짓으로 바꾸고 새 JSON-RPC 요청 번호를 씁니다.

```csharp
{{ move[1] | strip }}
```

위 코드에서 `id`는 요청과 응답을 연결하고, `design_handle`은 열린 디자인을 찾고, `item_id`는 그 안의 항목을 지정합니다. 세 값의 수명이 다릅니다. `--emit` 옵션은 두 번째 요청을 표준 출력에만 씁니다. 서버로 전송하는 코드는 없습니다.

## 항목별 응답 판독하기

먼저 JSON-RPC 오류와 MCP 결과의 `isError`를 확인합니다. 호출 자체가 성공했더라도 `structuredContent.results`에 있는 각 항목의 결과를 따로 읽어야 합니다.

| 상태 | 실제 편집에서 일어난 일 | 확인할 내용 |
|---|---|---|
| `applied` | 요청한 값을 쓰고 같은 값을 읽음 | 체크포인트와 현재 위치 |
| `rejected` | 해당 항목을 쓰지 못함 | 거부된 속성과 사유 |
| `mismatch` | 썼지만 엔진에서 다시 읽은 값이 다름 | `mismatches`의 `requested`와 `actual` |

한 번에 세 항목을 수정해 두 항목만 적용됐다면 체크포인트 하나에 두 변경이 들어갑니다. 체크포인트 번호만 보고 세 항목이 모두 성공했다고 판단할 수 없습니다. 다음 함수는 한 항목만 보낸 예제에 맞춰 결과 개수, 인덱스, 검사 모드부터 확인합니다.

```csharp
{{ move[2] | strip }}
```

<details class="sample" markdown="1">
<summary>같은 요청에 값 불일치와 거부 응답을 넣어 보기</summary>

```csharp
{{ move[4] | strip }}
```

</details>

## 체크포인트와 저장 파일 비교하기

작업 프로세스에서 변경을 적용하면 서버는 같은 핸들에 대한 다른 편집이 끼어들지 않게 한 상태에서 변경 명령과 `McpCheckpoint`를 차례로 보냅니다. 엔진은 수정된 디자인을 직렬화하고 다시 읽을 수 있는지 확인합니다. 이때 생기는 체크포인트는 작업 중인 디자인을 복구하는 데 쓰입니다.

{% include orionx-edit.html %}

처음 상태가 `c0`이면 첫 편집 후에는 `c1`입니다. 이때 작업 프로세스가 유휴 상태로 해제되더라도 서버는 저장하지 않은 변경이 있으면 검증한 최신 체크포인트를 사용해 디자인을 다시 엽니다. 원본 파일에서 다시 읽으면 방금 옮긴 3mm가 사라지기 때문입니다.

이제 같은 핸들로 디자인 페이지를 그립니다. 디자인 배치를 확인하려면 `mode`를 `design`으로 지정합니다. 데이터와 페이지 흐름까지 적용된 인쇄 결과를 확인하려면 `as_printed`로 물리 페이지를 지정합니다. 한 디자인 페이지가 여러 장으로 인쇄될 수 있습니다.

```json
{
  "jsonrpc": "2.0", "id": 13, "method": "tools/call",
  "params": {
    "name": "orionx_render_preview",
    "arguments": {
      "design_handle": "demoHandleForInvoiceAA",
      "mode": "design", "design_page_index": 0
    }
  }
}
```

파일로 남기려면 별도로 `orionx_save_design`을 호출하고 저장 대상을 확인합니다. 기존 파일을 작업 프로세스에서 연 이 예에서는 대상 경로를 생략하면 원본 옆에 새 파일이 생깁니다. 저장 후 핸들은 새 파일을 가리키며 `state.dirty`는 거짓이 됩니다. 원본에는 여전히 18mm가 남습니다.

## 사용자가 열어 둔 창을 편집할 때

디자이너에서 AI 연결을 허용하고 `orionx_list_designers`로 창을 찾은 뒤 `orionx_attach_designer`로 연결을 요청합니다. 사용자가 동의하면 그 창의 핸들을 받습니다. `orionx_get_selection`의 `design_page_index`와 `item_ids`를 읽어 현재 선택한 제목부터 확인할 수 있습니다.

이 경로에서는 편집이 화면에 나타납니다. 작업 프로세스가 보관하는 파일 단위의 `c0`, `c1`과 달리 디자이너는 변경 이력을 저널에 기록합니다. 다른 문서를 열면 같은 핸들이 새 문서를 따라갈 수 있습니다. `live.documentFollowed`가 보이면 이전 문서의 `_7`을 다음 문서에 그대로 적용하지 말고 선택과 위치를 다시 읽어야 합니다.

## .NET 10에서 실행하기

[MoveTitle.cs]({{ '/pages/orionx/examples/MoveTitle.cs' | relative_url }}){:download="MoveTitle.cs"}는 [.NET 10의 단일 파일 앱](https://learn.microsoft.com/en-us/dotnet/core/sdk/file-based-apps)으로 실행할 수 있습니다. 익명 객체를 JSON으로 변환하기 위해 파일 첫 줄에서 Native AOT를 끕니다. OrionX 설치 없이 가상 응답의 판독과 좌표 계산을 확인할 수 있습니다.

<details class="sample" markdown="1">
<summary>검사 요청과 적용 요청의 차이, 적용 후 좌표 검사 코드</summary>

```csharp
{{ move[3] | strip }}
```

</details>

```sh
dotnet run --file MoveTitle.cs
dotnet run --file MoveTitle.cs -- --emit > edit.json
```

```text
would apply
applied at c1
read back 21 mm
mismatch and rejection checked
```

첫 명령의 출력은 위 네 줄입니다. 두 번째 명령은 새 위치를 담은 요청을 `edit.json`에 씁니다. [다음 글에서는 OrionX AI Assistant가 이 요청을 언제 실행하는지]({{ '/orionx_ai_assistant_kr.html' | relative_url }}) 살펴봅니다.
