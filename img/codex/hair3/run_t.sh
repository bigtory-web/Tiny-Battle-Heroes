#!/usr/bin/env bash
# 고친 록시 민머리(rbald6) + 머리 유형 → 머리만 3안.  usage (project root): bash img/codex/hair3/run_s.sh a b c
CODEX="$(cygpath -u "$(powershell -NoProfile -Command "(Get-AppxPackage OpenAI.Codex).InstallLocation" | tr -d '\r')")/app/resources/codex.exe"
D=img/codex/hair3
for id in "$@"; do
  "$CODEX" exec --skip-git-repo-check -s workspace-write -m gpt-6.2-sol -c model_reasoning_effort=medium --image=$D/rbase8_x8.png --image=$D/ref_$id.png - < $D/prompt_t$id.txt > $D/t$id.log 2>&1 &
done
wait
for id in "$@"; do [ -f $D/t${id}_src.png ] && echo "t$id: ok" || echo "t$id: FAILED"; done
