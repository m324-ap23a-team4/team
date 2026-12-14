#!/usr/bin/env bash
# Z2 -> Z1 (team#23): Kennzahlen aus den Support-Tickets (Label "support") als Markdown-Tabelle.
# Voraussetzung: GitHub CLI `gh` mit Leserechten auf das Repo.
# Aufruf: scripts/support-kennzahlen.sh [owner/repo]
set -euo pipefail
REPO="${1:-m324-ap23a-team4/team}"

hours() { python3 -c "from datetime import datetime as d;import sys;f=lambda s:d.fromisoformat(s.replace('Z','+00:00'));print(f'{(f(sys.argv[2])-f(sys.argv[1])).total_seconds()/3600:.1f}')" "$1" "$2"; }

echo "| Ticket | Prio | Status | Zeit bis Eskalation 2nd Level | Durchlaufzeit bis Lösung |"
echo "| --- | --- | --- | ---: | ---: |"
total=0; closed=0; esc=0
while IFS=$'\t' read -r nr created closedAt state prio; do
  total=$((total + 1))
  escAt=$(gh api "repos/$REPO/issues/$nr/events" --paginate \
    --jq '[.[] | select(.event=="labeled" and .label.name=="level:2nd")][0].created_at // empty')
  e="–"; l="offen"
  if [ -n "$escAt" ]; then esc=$((esc + 1)); e="$(hours "$created" "$escAt") h"; fi
  if [ "$state" = "closed" ]; then closed=$((closed + 1)); l="$(hours "$created" "$closedAt") h"; fi
  echo "| [#$nr](https://github.com/$REPO/issues/$nr) | ${prio:-–} | $state | $e | $l |"
done < <(gh issue list -R "$REPO" --label support --state all --limit 500 \
  --json number,createdAt,closedAt,state,labels \
  --jq '.[] | [.number, .createdAt, (.closedAt // ""), (.state|ascii_downcase), ([.labels[].name | select(startswith("prio:"))] | join(","))] | @tsv')

echo
echo "**Total:** $total Support-Tickets, davon $esc an 2nd Level eskaliert und $closed gelöst."
