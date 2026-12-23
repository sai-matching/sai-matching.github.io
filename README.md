# 사이(SAI) · 20대 매칭 서비스

20대 대학생/청년을 위한 1:1 · 2:2 · 3:3 매칭 웹 서비스입니다.
GitHub Pages(무료·무제한)로 정적 페이지를 제공하고, 신청 접수·조회·매칭 데이터는 Supabase(무료 플랜)에서 처리합니다.

## 라이브 주소

- 사용자 페이지: https://sai-matching.github.io/
- 관리자 페이지: https://sai-matching.github.io/admin.html
- 저장소: https://github.com/sai-matching/sai-matching.github.io

## 파일 구성

| 파일 | 설명 |
| --- | --- |
| `index.html` | 신청자용 페이지 — 닉네임, 성별, 나이(19~35), 만남 희망 지역(20개), 대학생 여부·학교·학과, `같은 대학 만나기 싫음` 토글, 매칭 희망 대상, 키(5cm 단위)·몸무게(5kg 단위), 얼굴상 선택, 사진 자동 압축 업로드, 자기소개, Supabase 실시간 접수 |
| `admin.html` | 운영자용 페이지 — 대시보드 통계, 전체 DB 조회·검색·필터·개별 삭제, UTF-8 CSV 다운로드, 매칭 실행·결과 확인, 상호 희망 호환 로직, 우선순위 배지 |
| `schema.sql` | Supabase PostgreSQL 초기 스키마 (테이블·인덱스·RLS 정책). Supabase Dashboard > SQL Editor에서 실행 |
| `.nojekyll` | GitHub Pages에서 Jekyll 처리 없이 정적 파일을 그대로 서빙 |

## Supabase 연동 구조

- `index.html`과 `admin.html` 상단의 Supabase URL과 **Publishable Key**(`sb_publishable_...`)로 브라우저에서 Supabase JS SDK(v2, jsDelivr CDN)를 통해 직접 통신합니다.
- Publishable Key는 브라우저에 공개되도록 설계된 키이며, 데이터 접근은 Supabase의 **Row Level Security(RLS)** 정책으로 제어합니다.
- **서비스 키(service_role) · DB 비밀번호 등 비밀값은 이 저장소에 넣지 않습니다.**
- 데이터는 Supabase 무료 플랜 프로젝트에 저장되며, 이 저장소는 화면(HTML)만 서빙합니다.

## 수정 및 배포 방법

1. `index.html` 또는 `admin.html`을 수정합니다.
2. `main` 브랜치에 commit & push하면 GitHub Pages가 자동으로 다시 빌드합니다(보통 1~2분 소요).
3. 변경 사항은 위 라이브 주소에서 확인합니다.

## 주의

- 실제 개인정보(실명·연락처·학번 등)를 받기 전에는 Supabase Auth 기반으로 RLS 정책을 좁히고, 운영자 전용 매칭 실행은 Edge Function / service_role로 분리하는 것을 권장합니다. 자세한 내용은 `schema.sql` 주석 참고.
