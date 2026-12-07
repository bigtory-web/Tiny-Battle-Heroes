#!/usr/bin/env bash
# 고친 록시 민머리(rbald6) + 머리 유형 → 머리만 3안.  usage (project root): bash img/codex/hair3/run_s.sh a b c
CODEX="$(cygpath -u "$(powershell -NoProfile -Command "(Get-AppxPackage OpenAI.Codex).InstallLocation" | tr -d '\r')")/app/resources/codex.exe"
D=img/codex/hair3
for id in "$@"; do
  "$CODEX" exec --skip-git-repo-check -s workspace-write -m gpt-6.2-sol -c model_reasoning_effort=medium --image=$D/rbase6_x8.png --image=$D/ref_$id.png - < $D/prompt_s$id.txt > $D/s$id.log 2>&1 &
done
wait
for id in "$@"; do [ -f $D/s${id}_src.png ] && echo "s$id: ok" || echo "s$id: FAILED"; done
