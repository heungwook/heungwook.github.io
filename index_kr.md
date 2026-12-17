---
layout: page
title: 한국어 글
lang: ko
listed: true
permalink: index_kr.html
summary: OrionX MCP와 AI Assistant로 문서를 편집하는 과정, 스마트폰으로 인쇄된 도형을 읽는 방법과 도형 편집기 개발 기록을 담았습니다.
---

{% assign groups = site.data.series | where: 'lang', 'ko' %}
{% for group in groups %}
## {{ group.title }}
{: #{{ group.id }} }

{{ group.summary }}

{% assign chapters = site.pages | where: 'series', group.id | sort: 'chapter' %}
{% include chapters.html %}
{% endfor %}

[영어 글 전체 보기]({{ '/articles.html' | relative_url }})
