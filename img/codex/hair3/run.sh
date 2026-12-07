#!/usr/bin/env bash
# 윌로 민머리 본 + 머리 유형 그림 → 머리만 3안.  usage (project root): bash img/codex/hair3/run.sh a b c
CODEX="$(cygpath -u "$(powershell -NoProfile -Command "(Get-AppxPackage OpenAI.Codex).InstallLocation" | tr -d '\r')")/app/resources/codex.exe"
D=img/codex/hair3
for id in "$@"; do
  "$CODEX" exec --skip-git-repo-check -s workspace-write -m gpt-6.2-sol -c model_reasoning_effort=medium --image=$D/base_x8.png --image=$D/ref_$id.png - < $D/prompt_$id.txt > $D/$id.log 2>&1 &
done
wait
for id in "$@"; do [ -f $D/${id}_src.png ] && echo "$id: ok" || echo "$id: FAILED"; done
