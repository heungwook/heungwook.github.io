---
layout: page
title: 한국어 글
lang: ko
listed: true
permalink: index_kr.html
summary: 스마트폰으로 인쇄된 도형을 읽는 방법과 도형 편집기의 개발 과정을 기록합니다.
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
