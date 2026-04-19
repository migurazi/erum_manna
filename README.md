# 만나 (Manna) — 성경읽기 앱

> 이룸교회 성경통독 프로그램 "만나"를 위한 Flutter 크로스플랫폼 앱

**만나** 는 광야의 이스라엘 백성에게 매일 아침 내려진 하늘의 양식이면서,
동시에 "만나다(meet)"라는 말이기도 합니다.
이 앱은 매일의 말씀을 통해 하나님을 만나는 여정을 도와줍니다.

---

## 프로젝트 상태

현재 기획 + 자료 수집 단계입니다. Flutter 구현은 아직 시작하지 않았습니다.

| 단계 | 상태 |
|------|------|
| 기획서 작성 | 완료 — `document/만나_성경읽기앱_기획서-1.md` |
| 기획서 검토 | 완료 — 시편 배분/윤년/월화 누락 등 이슈 식별 |
| 주보 이미지 수집 | 완료 — 77주(2024-11-03 ~ 2026-04-19) |
| 성경 일정 표 크롭 | 완료 — 우측 하단 자동 추출 |
| OCR / JSON 생성 | 진행 예정 |
| Flutter 구현 | 진행 예정 |

## 저장소 구조

```
manna/
├── README.md                   # 이 문서
├── CHANGELOG.md                # 변경 이력
├── LICENSE                     # MIT
├── .gitignore
└── document/
    ├── 만나_성경읽기앱_기획서-1.md   # 초기 기획서
    └── scrape/                       # 주보 스크랩 자동화
        ├── extract_posts.sh          # 게시판 목록에서 글번호+날짜 추출
        ├── fetch_posts_and_images.sh # 본문 HTML 다운로드 + 이미지 URL 추출 + 다운로드
        ├── apply_corrections.sh      # 날짜 오타(연도) 정정
        ├── crop_bible_region.ps1     # 우측 하단 성경 일정 표 자동 크롭
        ├── corrections.tsv           # 정정 대상 목록
        ├── posts.tsv                 # (date, document_srl) 리스트
        ├── images.tsv                # (date, idx, image_url) 리스트
        ├── html/                     # 수집된 원본 HTML 스냅샷
        ├── images/                   # 수집된 원본 JPG (공개 교회 주보)
        └── crops/                    # 성경 일정 표 영역 크롭 결과 PNG
```

## 데이터 수집 파이프라인

출처: [이룸교회 교회소식 게시판](https://erum.cc/index.php?mid=board_UjKd88) (공개 주보)

1. **목록 수집** — `extract_posts.sh` 로 게시판 페이지 HTML 순회, "YYYY년 M월 DD일 교회소식" 형식 제목 추출
2. **본문/이미지 수집** — `fetch_posts_and_images.sh` 로 각 게시글 상세 HTML + 첨부 이미지 다운로드
3. **오타 정정** — `apply_corrections.sh` 로 제목 연도 오타(예: 2025↔2026) 정정
4. **표 영역 크롭** — `crop_bible_region.ps1` 로 이미지 우측 하단(성경 일정 표) 자동 추출

### 재현 방법

```bash
cd document/scrape

# 1. 게시판 목록 HTML 을 html/list_pN.html 로 저장 (필요한 페이지 수만큼)
for p in 1 2 3 4 5 6 7 8 9 10 11 12; do
  curl -s "https://erum.cc/index.php?mid=board_UjKd88&page=$p" -o "html/list_p$p.html"
done

# 2. 목록에서 게시글 번호 추출
bash extract_posts.sh

# 3. 본문 HTML + 이미지 다운로드
bash fetch_posts_and_images.sh

# 4. 날짜 오타 정정
bash apply_corrections.sh

# 5. 성경 일정 표 영역 크롭 (PowerShell)
powershell.exe -ExecutionPolicy Bypass -File crop_bible_region.ps1
```

## 기획서 요약

- 대상: 이룸교회 성경통독 프로그램
- 통독 주기: 매년 1월 1일 ~ 12월 31일 (365일)
- 플랫폼: Flutter (Android / iOS / Web / macOS / Windows)
- 주요 기능: 오늘의 말씀, 체크 기록, 캘린더 뷰, 진도율 통계, 매일 푸시 알림
- 데이터: 완전 오프라인 (assets/schedule.json + 로컬 저장소)

자세한 내용은 `document/만나_성경읽기앱_기획서-1.md` 참조.

## 라이선스

MIT License — `LICENSE` 파일 참조.

수집된 주보 이미지(`document/scrape/images/`) 는 이룸교회의 공개 주보 자료이며,
본 저장소는 교회 성도 대상 내부용 앱 개발을 목적으로 합니다.

---

# Manna — Bible Reading App (English)

> A Flutter cross-platform app for the "Manna" Bible reading program at Erum Church.

**Manna** refers both to the bread from heaven given daily to the Israelites in the wilderness,
and to the Korean verb *manna-da*, "to meet."
This app supports a daily journey of meeting God through Scripture.

## Project Status

Planning and data-collection stage. Flutter implementation has not yet started.

| Stage | Status |
|-------|--------|
| Planning document | Done — `document/만나_성경읽기앱_기획서-1.md` |
| Planning review | Done — issues identified (Psalm distribution, leap year, missing Mon/Tue) |
| Bulletin image scrape | Done — 77 weeks (2024-11-03 – 2026-04-19) |
| Bible-schedule table crop | Done — bottom-right auto-extracted |
| OCR / JSON generation | Planned |
| Flutter implementation | Planned |

## Repository Layout

See Korean section above — paths are the same regardless of language.

## Data Pipeline

Source: [Erum Church bulletin board](https://erum.cc/index.php?mid=board_UjKd88) (public bulletins).

1. **List scraping** — `extract_posts.sh` iterates board pages and extracts posts titled `YYYY년 M월 DD일 교회소식`.
2. **Post + image fetch** — `fetch_posts_and_images.sh` downloads each post's HTML and attached images.
3. **Typo correction** — `apply_corrections.sh` fixes year typos in post titles (e.g. 2025↔2026).
4. **Table cropping** — `crop_bible_region.ps1` auto-crops the bottom-right region containing the weekly Bible reading table.

See Korean section for reproducible commands.

## License

MIT License — see `LICENSE`.

Bulletin images under `document/scrape/images/` are public materials from Erum Church.
This repository is developed as an internal app for the church congregation.
