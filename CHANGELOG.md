# Changelog

모든 주요 변경 사항은 이 파일에 기록됩니다.
형식은 [Keep a Changelog](https://keepachangelog.com/ko/1.1.0/) 를 따릅니다.

## [Unreleased]

### Added
- 초기 프로젝트 문서화: `README.md`, `CHANGELOG.md`, `LICENSE`, `.gitignore`
- 기획서 초안 — `document/만나_성경읽기앱_기획서-1.md`
- 주보 스크랩 파이프라인 — `document/scrape/`
  - `extract_posts.sh` — 게시판 목록 페이지에서 `(date, document_srl)` 튜플 추출
  - `fetch_posts_and_images.sh` — 각 게시글 본문 HTML 및 첨부 이미지 일괄 다운로드
  - `apply_corrections.sh` — 제목의 연도 오타(예: 2025↔2026) 정정
  - `crop_bible_region.ps1` — 이미지 우측 하단(성경 일정 표) 자동 크롭
- 수집 데이터
  - `posts.tsv` — 77주치 게시글 목록 (2024-11-03 ~ 2026-04-19)
  - `images.tsv` — 이미지 URL 인덱스
  - `html/` — 원본 HTML 스냅샷
  - `images/` — 원본 JPG 77장
  - `crops/` — 성경 일정 표 크롭 PNG 77장
  - `corrections.tsv` — 정정된 날짜 오타 2건

### Known Issues
- 2026년 4월 이후 일부 세로 이미지에서 월/화 일정이 크롭 영역 밖에 있을 가능성 — 크롭 좌측 경계 조정 필요
- 2025-04-03 등 비(非)일요일 게시건 존재 — 특별판 여부 확인 필요
- OCR 또는 수기 전사 파이프라인 미구현

### Next Steps
- 크롭 영역 튜닝(주간 7일 모두 포함) 검증
- 크롭 이미지에서 텍스트 추출 → `schedule.json` 초안 생성
- Flutter 프로젝트 스캐폴딩
