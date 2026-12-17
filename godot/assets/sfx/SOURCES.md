# 효과음 출처와 라이선스

모든 효과음은 외부 파일 없이 `tools/gen_sfx.py`가 수식(사각파·삼각파·사인파·잡음과 소리 크기 곡선)으로 직접 만든 소리예요.
다른 사람의 녹음이나 소리 팩은 쓰지 않았어요. 이 소리들은 CC0 1.0(퍼블릭 도메인)으로 공개해요.
출시할 때 저작권 표시가 필요 없어요.

| 파일 | 쓰는 곳 | 출처 | 라이선스 |
|---|---|---|---|
| hit.wav | 보통 타격 | tools/gen_sfx.py | CC0 |
| slash.wav | 근접 베기 | tools/gen_sfx.py | CC0 |
| crit.wav | 치명타 | tools/gen_sfx.py | CC0 |
| shoot.wav | 원거리 발사 | tools/gen_sfx.py | CC0 |
| magic.wav | 마법 피해 | tools/gen_sfx.py | CC0 |
| heal.wav | 회복 | tools/gen_sfx.py | CC0 |
| shield.wav | 보호막 궁극기 | tools/gen_sfx.py | CC0 |
| shield_break.wav | 보호막 깨짐 | tools/gen_sfx.py | CC0 |
| die.wav | 쓰러짐 | tools/gen_sfx.py | CC0 |
| ult.wav | 궁극기 | tools/gen_sfx.py | CC0 |
| knock.wav | 넉백 | tools/gen_sfx.py | CC0 |
| ember.wav | 불씨 떨어짐 | tools/gen_sfx.py | CC0 |
| boom.wav | 불씨 폭발 | tools/gen_sfx.py | CC0 |
| click.wav | 버튼 | tools/gen_sfx.py | CC0 |
| coin.wav | 골드 얻음 | tools/gen_sfx.py | CC0 |
| buy.wav | 골드 씀 | tools/gen_sfx.py | CC0 |
| deny.wav | 더 못 울리는 종 | tools/gen_sfx.py | CC0 |
| recruit.wav | 영입 | tools/gen_sfx.py | CC0 |
| merge.wav | 합성 | tools/gen_sfx.py | CC0 |
| levelup.wav | 레벨업 | tools/gen_sfx.py | CC0 |
| bell.wav | 분노 종 | tools/gen_sfx.py | CC0 |
| roulette.wav | 룰렛 돌아감 | tools/gen_sfx.py | CC0 |
| fight.wav | 전투 시작 | tools/gen_sfx.py | CC0 |
| win.wav | 승리 | tools/gen_sfx.py | CC0 |
| lose.wav | 패배 | tools/gen_sfx.py | CC0 |

다시 만들기: `python3 tools/gen_sfx.py` (numpy 필요). 소리를 바꾸려면 이 파일의 숫자(높이·길이)를 고치면 돼요.
