"""365일 성경읽기 스케줄(schedule.json) 생성기.

주보 크롭 OCR 으로 파악한 규칙을 토대로 2025(평년) 기준 day_of_year 1~365 각각에
읽을 본문(구약/신약 장범위) + 시편을 배정.

설계:
  - OT 기간: day 1 (1/1) ~ day 276 (10/3) — 창~말 39권
  - NT 기간: day 277 (10/4) ~ day 365 (12/31) — 마~계 27권
  - 책 경계(start_day, end_day)는 주보 OCR 으로 **직접 확인된 값**.
    확인 못 한 경계는 인접 확인점에서 비례 보간 (향후 OCR 보강 시 수정).
  - 책 내부는 (총 장수 / 배정 일수) 로 거의 균등 분할 (끝자리 장수 잉여 분산).
  - 시편: 1차 사이클 day 1~155, 2차 day 156~310, 3차 day 311~365.
    시 119편은 6일 분할(32+32+32+32+24+24절).

출력:
  assets/schedule.json — 365개 일차 레코드
  [
    {
      "day": 1,
      "date_mmdd": "01-01",
      "readings": [
        { "book": "창세기", "chapter_start": 1, "chapter_end": 2 },
        { "book": "시편", "chapter_start": 1, "chapter_end": 1 }
      ]
    },
    ...
  ]
"""
from __future__ import annotations
import json
from dataclasses import dataclass, field
from datetime import date, timedelta
from pathlib import Path

# --- 책 정의 (장수) ---
OT_BOOKS = [
    ("창세기", 50), ("출애굽기", 40), ("레위기", 27), ("민수기", 36), ("신명기", 34),
    ("여호수아", 24), ("사사기", 21), ("룻기", 4),
    ("사무엘상", 31), ("사무엘하", 24), ("열왕기상", 22), ("열왕기하", 25),
    ("역대상", 29), ("역대하", 36), ("에스라", 10), ("느헤미야", 13), ("에스더", 10),
    ("욥기", 42), ("잠언", 31), ("전도서", 12), ("아가", 8),
    ("이사야", 66), ("예레미야", 52), ("예레미야애가", 5), ("에스겔", 48), ("다니엘", 12),
    ("호세아", 14), ("요엘", 3), ("아모스", 9), ("오바댜", 1), ("요나", 4), ("미가", 7),
    ("나훔", 3), ("하박국", 3), ("스바냐", 3), ("학개", 2), ("스가랴", 14), ("말라기", 4),
]
NT_BOOKS = [
    ("마태복음", 28), ("마가복음", 16), ("누가복음", 24), ("요한복음", 21),
    ("사도행전", 28), ("로마서", 16), ("고린도전서", 16), ("고린도후서", 13),
    ("갈라디아서", 6), ("에베소서", 6), ("빌립보서", 4), ("골로새서", 4),
    ("데살로니가전서", 5), ("데살로니가후서", 3),
    ("디모데전서", 6), ("디모데후서", 4), ("디도서", 3), ("빌레몬서", 1),
    ("히브리서", 13), ("야고보서", 5),
    ("베드로전서", 5), ("베드로후서", 3),
    ("요한일서", 5), ("요한이서", 1), ("요한삼서", 1), ("유다서", 1),
    ("요한계시록", 22),
]

# --- 책 경계 (2025 day_of_year 기준, 주보 OCR 확정/추정) ---
#   start_day = 해당 책을 읽기 시작한 day_of_year
#   아래 값은 OCR 확인된 경계 + 장수 기반 역산.
OT_START_DAYS = {
    "창세기":         1,    # 1/1
    "출애굽기":      19,    # 1/19 (주일) 출 1~3
    "레위기":        33,    # 2/2 (주일) 레 시작 (추정: 2/3 레 1~4 이전)
    "민수기":        44,    # 2/13 민 1~2
    "신명기":        59,    # 2/28 신 1~2
    "여호수아":      74,    # 3/15 수 1~3
    "사사기":        83,    # 3/24 삿 1~2
    "룻기":          92,    # 4/2 룻 1~2
    "사무엘상":      94,    # 4/4 삼상 1~2
    "사무엘하":     107,    # 4/17 삼하 1~2
    "열왕기상":     118,    # 4/28 왕상 1~2
    "열왕기하":     134,    # 5/14 왕하 1~2
    "역대상":       146,    # 5/26 대상 21~ (OCR); 추정 5/19 대상 시작
    "역대하":       149,    # 5/29 대하 1~4
    "에스라":       162,    # 6/11 스 1~3
    "느헤미야":     166,    # 6/15 느 1~4 (주일)
    "에스더":       171,    # 6/20 에 1~3
    "욥기":         174,    # 6/23 욥 1~
    "잠언":         184,    # 7/3 잠 1~5
    "전도서":       195,    # 약 7/14 (잠 31장 / 3장 = ~10일)
    "아가":         199,    # 약 7/18
    "이사야":       202,    # 약 7/21
    "예레미야":     213,    # 8/1 렘 1~3
    "예레미야애가": 235,    # 8/23 애 1~2
    "에스겔":       237,    # 8/25 겔 1~3
    "다니엘":       255,    # 9/12 단 1~2
    "호세아":       261,    # 9/18 호 1~4 (3일간)
    "요엘":         264,    # 9/21 (주일) 욜 (3장 1일)
    "아모스":       265,    # 9/22 (월) (2일간 9장)
    "오바댜":       267,    # 9/24 (옵+욘 병합 1일)
    "요나":         267,    # 9/24 (옵과 병합)
    "미가":         268,    # 9/25 (2일간 7장)
    "나훔":         270,    # 9/27
    "하박국":       271,    # 9/28
    "스바냐":       272,    # 9/29
    "학개":         273,    # 9/30 (학+슥 병합: 학 1~2 + 슥 일부)
    "스가랴":       273,    # 9/30 (학과 병합, 이후 슥 이어감)
    "말라기":       275,    # 10/2 ~ 10/3 (2일간 4장)
}

# NT 전체 경계는 OCR 로 거의 확정
NT_START_DAYS = {
    "마태복음":     277,    # 10/4
    "마가복음":     288,    # 10/15
    "누가복음":     294,    # 10/21
    "요한복음":     306,    # 11/2 (주일)
    "사도행전":     315,    # 11/11
    "로마서":       325,    # 11/21
    "고린도전서":   331,    # 11/27
    "고린도후서":   337,    # 12/3
    "갈라디아서":   339,    # 12/5
    "에베소서":     341,    # 12/7 (주일)
    "빌립보서":     343,    # 12/9
    "골로새서":     344,    # 12/10
    "데살로니가전서": 345,  # 12/11
    "데살로니가후서": 346,  # 12/12 (+딤전 병합)
    "디모데전서":   346,    # 12/12 (살후와 병합)
    "디모데후서":   348,    # 12/14
    "디도서":       349,    # 12/15 (+몬 병합)
    "빌레몬서":     349,    # 12/15 (딛과 병합)
    "히브리서":     350,    # 12/16
    "야고보서":     354,    # 12/20
    "베드로전서":   356,    # 12/22
    "베드로후서":   357,    # 12/23
    "요한일서":     358,    # 12/24
    "요한이서":     359,    # 12/25 (+요삼+유 병합)
    "요한삼서":     359,    # 12/25
    "유다서":       359,    # 12/25
    "요한계시록":   360,    # 12/26
}

START_YEAR = 2025  # 평년 기준

def day_to_date(day: int) -> date:
    return date(START_YEAR, 1, 1) + timedelta(days=day - 1)

@dataclass
class Reading:
    book: str
    chapter_start: int
    chapter_end: int
    verse_start: int | None = None
    verse_end: int | None = None

    def to_dict(self) -> dict:
        d = {"book": self.book, "chapter_start": self.chapter_start, "chapter_end": self.chapter_end}
        if self.verse_start is not None:
            d["verse_start"] = self.verse_start
            d["verse_end"] = self.verse_end
        return d

def distribute_chapters(total_chapters: int, total_days: int) -> list[tuple[int, int]]:
    """장 총수를 일수에 거의 균등 분배. 앞쪽 일부 날짜에 +1장."""
    if total_days <= 0 or total_chapters <= 0:
        return []
    base = total_chapters // total_days
    extra = total_chapters % total_days
    result = []
    ch = 1
    for i in range(total_days):
        count = base + (1 if i < extra else 0)
        if count == 0:
            result.append((0, 0))  # 읽기 없음
        else:
            result.append((ch, ch + count - 1))
            ch += count
    return result

def build_book_day_map(books: list[tuple[str, int]], start_days: dict[str, int], period_end_day: int) -> dict[int, list[Reading]]:
    """(day → readings) 매핑. 같은 day 에 여러 권 병합 가능(12/12, 12/15, 12/25)."""
    day_map: dict[int, list[Reading]] = {}
    book_list = list(books)
    # 병합 그룹 감지: 같은 start_day 를 공유하는 연속 권을 한 그룹으로 처리
    i = 0
    while i < len(book_list):
        name, chapters = book_list[i]
        start = start_days[name]
        # 같은 start_day 를 가진 연속 권
        group = [(name, chapters)]
        j = i + 1
        while j < len(book_list) and start_days[book_list[j][0]] == start:
            group.append(book_list[j])
            j += 1
        # 그룹 종료일: 다음 책의 start_day - 1
        if j < len(book_list):
            end = start_days[book_list[j][0]] - 1
        else:
            end = period_end_day
        days = end - start + 1
        if days <= 0:
            # 잘못된 입력 방어
            i = j
            continue
        # 그룹 내 모든 권을 하루(병합)로 배정할지, 권별로 나눌지 결정
        if len(group) > 1 and days < len(group):
            # 장수가 적은 공동서신 병합 (예: 딛+몬=1일, 요이+요삼+유=1일)
            # 모든 권을 start 날짜 하루에 전부 배정
            for gname, gchapters in group:
                day_map.setdefault(start, []).append(Reading(gname, 1, gchapters))
        else:
            # 정상 분배: 전체 장수를 일수에 분배
            total_ch = sum(gch for _, gch in group)
            # 각 책을 순차로 이어서 하루치 장수만큼 할당
            per_day = distribute_chapters(total_ch, days)
            # 책 포인터로 전진
            book_idx = 0
            ch_remaining = group[0][1]
            ch_cursor = 1  # 현재 책 내부에서 다음 읽을 시작 장
            for d_offset, (g_start, g_end) in enumerate(per_day):
                current_day = start + d_offset
                need = g_end - g_start + 1
                if need == 0:
                    continue
                while need > 0 and book_idx < len(group):
                    gname = group[book_idx][0]
                    if ch_remaining <= 0:
                        book_idx += 1
                        if book_idx >= len(group):
                            break
                        ch_remaining = group[book_idx][1]
                        ch_cursor = 1
                        continue
                    take = min(need, ch_remaining)
                    day_map.setdefault(current_day, []).append(
                        Reading(gname, ch_cursor, ch_cursor + take - 1)
                    )
                    ch_cursor += take
                    ch_remaining -= take
                    need -= take
        i = j
    return day_map

def psalm_for_day(day: int) -> Reading:
    """1차 사이클 day 1~155, 2차 156~310, 3차 311~365.
    각 사이클에서 시 1~150 을 읽되, 시 119편은 6일에 걸쳐 32절씩 분할.
    사이클 내 offset (1~155 for cycle1&2, 1~55 for cycle3):
      offset 1~118 → 시 1~118 (1편/일)
      offset 119~124 → 시 119편 32절 분할 (6일)
      offset 125~155 → 시 120~150 (1편/일)
    """
    if day <= 155:
        offset = day  # 1~155
    elif day <= 310:
        offset = day - 155  # 1~155
    else:
        offset = day - 310  # 1~55 (3차 사이클, 시 119 구간에 미도달)
    if offset <= 118:
        return Reading("시편", offset, offset)
    elif offset <= 124:
        # 시 119편 분할
        split_idx = offset - 119  # 0~5
        ranges = [(1, 32), (33, 64), (65, 96), (97, 128), (129, 152), (153, 176)]
        v_start, v_end = ranges[split_idx]
        return Reading("시편", 119, 119, v_start, v_end)
    else:
        # 시 120~150
        psalm = 120 + (offset - 125)
        return Reading("시편", psalm, psalm)

def main():
    ot_day_map = build_book_day_map(OT_BOOKS, OT_START_DAYS, period_end_day=276)
    nt_day_map = build_book_day_map(NT_BOOKS, NT_START_DAYS, period_end_day=365)

    schedule = []
    for day in range(1, 366):
        d = day_to_date(day)
        readings: list[Reading] = []
        # 구약 또는 신약
        if day in ot_day_map:
            readings.extend(ot_day_map[day])
        if day in nt_day_map:
            readings.extend(nt_day_map[day])
        # 시편
        readings.append(psalm_for_day(day))

        schedule.append({
            "day": day,
            "date_mmdd": d.strftime("%m-%d"),
            "weekday": ["월", "화", "수", "목", "금", "토", "일"][d.weekday()],
            "readings": [r.to_dict() for r in readings],
        })

    # 윤년 전용 day 366 — 감사 묵상일 (시 150편 단독)
    # 평년에는 UI 에서 이 엔트리를 무시, 윤년 12/31에만 렌더링.
    # 2024 주보 실측: 12/30 계 22 완독, 12/31 시 150편 단독.
    schedule.append({
        "day": 366,
        "date_mmdd": "12-31",
        "weekday": "*",  # 요일은 연도마다 달라져서 sentinel 처리
        "leap_only": True,
        "title": "감사 묵상일",
        "readings": [
            {"book": "시편", "chapter_start": 150, "chapter_end": 150}
        ],
    })

    out_path = Path(__file__).resolve().parent.parent.parent / "assets" / "schedule.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(schedule, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {out_path} -- {len(schedule)} entries")

    # 검증 샘플 출력
    for sample_day in [1, 19, 109, 277, 359, 365, 366]:
        entry = schedule[sample_day - 1]
        print(f"  day {sample_day} ({entry['date_mmdd']} {entry['weekday']}): {entry['readings']}")

if __name__ == "__main__":
    main()
