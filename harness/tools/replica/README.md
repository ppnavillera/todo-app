# replica 도구 (외부, MIT)

출처: https://github.com/Jakeschincariol/replica-skill — 커밋 `77c9436` (2026-10-03). 파일 내용은 고치지 않았다. 라이선스는 `LICENSE`(MIT).

검토(2026-11-06): 파이썬 표준 라이브러리만 쓴다. 네트워크·외부 명령·eval 없음. 파일 쓰기는 `imgdiff.py --out` 하나. 동봉 테스트 57개 통과.

| 파일 | 쓰임 | 이 프로젝트에서의 주의 |
|---|---|---|
| `imgdiff.py` | 원본·우리 화면 스크린샷 비교 점수와 다른 영역 | 기본 `layout` 모드는 색을 무시한다. 원본과 색까지 맞추므로 `--mode pixel` 도 함께 본다. 같은 화면 크기·데이터·상태로 찍는다 |
| `parity.py` | 기능 목록 CSV → 원본 대비 기능 % | `harness/features.json` 을 CSV(feature, area, priority, original, clone, notes)로 바꾸는 변환기가 필요하다 |
| `sweep.py` | 코드에서 원본 이름·도메인 찾기 | `--avoid`(이름)·`--domains` 만 쓴다. 색은 원본과 같게 맞추므로 `--colors` 는 쓰지 않는다 |
| `contrast.py` | 디자인 토큰의 글자·배경 대비(WCAG) | 디자인 토큰을 만든 뒤 |

원본 화면 스크린샷은 git 에 올리지 않는 `harness/reference/` 에 둔다.
