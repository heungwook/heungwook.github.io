---
layout: page
title: 한국어 글
lang: ko
listed: true
permalink: index_kr.html
summary: 모바일 이미지 인식과 도형 디자인에 관한 개발 기록입니다.
---

{% assign chapters = site.pages | where: 'series', 'korean' | sort: 'chapter' %}
{% include chapters.html %}

[영어 글 전체 보기]({{ '/articles.html' | relative_url }})
