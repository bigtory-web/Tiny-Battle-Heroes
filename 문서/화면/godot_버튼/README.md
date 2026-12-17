# Godot 판 버튼 그림

`assets/` 폴더를 Godot 프로젝트에 그대로 넣습니다. 모두 1배 PNG이고, 늘릴 때 필터는 Nearest입니다.

## 9-slice 여백 (px)

| 파일 | 크기 | 위 | 아래 | 왼쪽 | 오른쪽 |
|---|---|---|---|---|---|
| `btn_{색}_normal` `_disabled` `_hover` | 44×32 | 8 | 8 | 30 | 4 |
| `btn_{색}_pressed` | 44×32 | 9 | 7 | 30 | 4 |
| `tab_on` `tab_off` | 16×16 | 6 | 6 | 6 | 6 |
| `slot_empty` `slot_filled` `slot_selected` | 16×16 | 6 | 6 | 6 | 6 |

## 글자 색

| 바탕 | 글자 | 외곽선·그림자 |
|---|---|---|
| yellow | `#3a2208` | 외곽선 없음, 아래 1px `#ffe9a8` |
| green, red, blue, gray | `#ffffff` | 사방 1px + 아래 2px `#17141d` |
| yellow 못 누름 | `#191919` | 아래 1px `#999999` |
| 나머지 못 누름 | `#b3b3b3` | 아래 1px `#101010` |
| `tab_on` | `#fff8e6` | 없음 |
| `tab_off` | `#a3a8c6` | 없음 |

## 글자 자리

| 상태 | 위 | 아래 |
|---|---|---|
| 보통, 못 누름, 올림 | 0 | 5 |
| 누름 | 1 | 4 |

아래 6~8px이 버튼의 두꺼운 단이라 글자는 그만큼 위에 둡니다.

## Godot에서 새로 생긴 버튼

| 버튼 | 쓰는 그림 |
|---|---|
| 장비 | `btn_blue_*` |
| 장비 N G 사기 | `btn_green_*` |
| 장비 N G에 팔기 | `btn_red_*` |
| 장비 닫기, 영구 강화 닫기 | `btn_gray_*` |
| 소리 켬·끔 | `btn_gray_*` + `toggle_sound_on`, `toggle_sound_off` (16×16 아이콘, 버튼 안에 늘리지 않고 올림) |
| 영구 강화 탭 | `tab_on`, `tab_off` |
| N 훈장 | `btn_green_*` |
| MAX | `btn_gray_normal` + 글자 `#ffd34d` |
| 장비 가방 칸, 영웅 장비 칸 | `slot_empty`, `slot_filled`, `slot_selected` |

탭과 칸은 누름 그림이 따로 없습니다. 누를 때 Godot에서 1px 내립니다.

## 원작 아이콘

`assets/ui/icon/`에 원작 그림을 그대로 복사했습니다. 요청서에는 16×16이라고 적혀 있지만 실제 크기는 아래와 같습니다.

| 파일 | 크기 |
|---|---|
| `ui_exit` `ui_reset` `ui_auto` `ui_menu` `ui_book` `ui_event` | 24×24 |
| `ui_goldbag` | 48×56 |
| `ui_lock` | 12×16 |
