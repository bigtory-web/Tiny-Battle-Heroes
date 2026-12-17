---
name: game-art-chapter
description: 새 챕터에 필요한 그림 목록을 준비하거나, 챕터 전투 배경·앞장식을 만들고 고칠 때 쓴다.
---

# 챕터 · 배경·앞장식 그림

먼저 `game-art-common`을 따른다. 테마·규칙은 "1. 기획" 몫이다(`game-plan-chapter`).

## 1. 시작 전에 기획에 확인

- 테마(땅)와 파일에 쓸 챕터 이름(`cave`, `swamp`처럼)
- 분노 캐릭터
- 기믹과 그것이 보이는 방식(칸, 슬롯, 코드로 그리는 장식)
- 챕터 상인과 파는 물건, 챕터 업그레이드 노드
- 색: 칸 장식·분노 빛 같은 신호색과 겹치지 않게

없는 것은 지어내지 않고 묻는다.

## 2. 새 챕터 에셋 목록 (`게임/img/p/`, `<x>` = 챕터 이름)

| 그림 | 파일 | 크기 | 예 (2챕터 / 3챕터) | 만드는 스킬 |
|---|---|---|---|---|
| 전투 배경 낮·노을·밤 | `bg_<x>.png`, `_dusk`, `_night` | 720×402 | `bg_cave*` / `bg_swamp*`(밤 없음) | 이 문서(3절) |
| 앞장식 낮·노을·밤 | `fg_<x>.png`, `_dusk`, `_night` | 720×80 | `fg_cave*` / `fg_swamp*` | 이 문서(3절) |
| 분노 3단계 + 눈 감은 것 (6장) | `ui_<분노>foe1~3.png`, `_blink` | 24×24 | `ui_golemfoe*` / `ui_swampfoe*` | icon |
| 챕터 상인 정지·대기 8칸 | `ev_<x>shop.png`, `_anim.png` | 64×64, 512×64 | `ev_cryshop*` / `ev_swampshop*` | npc |
| 상인 아이콘 | `ui_<x>shop.png` | 24×24 | `ui_cryshop` / `ui_swampshop` | icon |
| 챕터 특징(기믹) 아이콘 | `ui_<x>cell.png` | 24×24 | `ui_crycell` / `ui_swampcell` | icon |
| 기믹 칸 그림 (칸이 있는 챕터) | 칸 그림 | 94×62 | 코드 장식 / `swamp_cell` | prop |
| 상인이 파는 물건 | 물건마다 1장 | 24×24 | `ui_cry_*` 9개 / `pot_swamp` | icon |
| 챕터 업그레이드 노드 | `up_<x>Reset.png`, `up_<x>Slot.png` 등 | 24×24 | `up_crystal*` / `up_swamp*` | icon |

- 특별 출현 영웅 4명은 기존 그림을 쓴다(새로 안 그린다).
- 챕터마다 다를 수 있다. 기획이 정한 것에 맞춰 목록에 "필요 / 없음"을 표시하고 시작한다.

### 작업 순서

1. 위 목록에 필요 여부를 적어 사용자에게 보여 준다.
2. 배경 낮 1장 시안 → 확인 → 노을·밤·앞장식. 배경 색이 나머지(아이콘·상인)의 기준이 된다.
3. 나머지도 종류마다 1장 먼저.
4. UI에 파일 이름·크기·언제 쓰는지 넘긴다. **앞장식은 화면 코드가 기믹으로 고르므로 새 챕터는 UI가 코드를 더해야 한다.**
5. 못 만든 것과 필요 없는 것을 보고에 적는다.

---

## 3. 배경 · 앞장식 제작 규칙

### 규격

- **배경** `게임/img/p/bg_<챕터>.png`, `_dusk`, `_night`: 720×402. 게임이 위 58줄을 잘라 올리고 아래를 뒤집어 채운다. 땅은 높이 59%에서 시작, 천장·하늘의 중요한 것은 14% 아래.
- **앞장식** `게임/img/p/fg_<챕터>.png`, `_dusk`, `_night`: 720×80, 양쪽 모서리만 높고 가운데는 아주 낮게. 캐릭터보다 앞에 그려진다.

### 검수

- 챕터마다 **구조가** 달라 보여야 한다. ("비슷해 보여서.. 구조를 좀 더")
- 화풍은 기존 배경·캐릭터에 맞춘다. ("그래픽풍이 다른 것 같아" "이질적")
- 바닥은 캐릭터·칸이 서니 조용하게, 그러나 밋밋하지 않게. 벽과 땅 경계는 일자거나 애매하지 않게.
- 앞장식과 배경의 것(웅덩이 등)이 겹쳐 이상한 모양이 되지 않는지 합성해서 본다.

### 만들기

1. 코덱스에 구성부터 받고, 화풍이 다르면 기존 배경을 화풍 기준으로 주고 다시 받는다.
2. `pixelize.ps1`로 360×201 도트 → 720×402(부드럽게 줄이면 도트 느낌이 사라지고, 다수결로 줄이면 외곽선이 끊긴다).
3. 노을·밤은 같은 그림의 색만 `recolor.ps1`(모양이 어긋나지 않는다). 지금 값은 수정 동굴용(채도 높은 색 = 빛나는 것)이라 다른 챕터는 색 값을 고쳐 쓴다.
4. 앞장식은 마젠타 띠로 받아 `fgstrip.ps1`, 색은 같은 `recolor.ps1`.

### 게임 화면에 얹어 보기 (파일·저장 상태를 안 건드림)

(HTML판, 예전) `testbed-qa`(8766)에서 아래를 실행하고 화면을 찍는다. Godot 판에서 보는 방법은 정해지면 바꿔 적는다.

```js
const im=new Image(); im.onload=()=>{const c=document.createElement('canvas');c.width=im.width;c.height=im.height;const x=c.getContext('2d');x.drawImage(im,0,-58);x.translate(0,im.height);x.scale(1,-1);x.drawImage(im,0,im.height-58,im.width,58,0,0,im.width,58);const s=document.createElement('style');s.textContent='.field{background:url('+c.toDataURL()+') 50% 50% / 100% 100.5% no-repeat !important}';document.head.appendChild(s)}; im.src='img/codex/<작업>/<그림>.png';
```
