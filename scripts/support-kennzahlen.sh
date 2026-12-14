#!/usr/bin/env bash
# Z2 -> Z1 (team#23): Kennzahlen aus den Support-Tickets (Label "support") als Markdown-Tabelle.
# Voraussetzung: GitHub CLI `gh` mit Leserechten auf das Repo.
# Aufruf: scripts/support-kennzahlen.sh [owner/repo]
set -euo pipefail
REPO="${1:-m324-ap23a-team4/team}"

# Dauer zwischen zwei ISO-Zeitstempeln: Sekunden (< 1 min), Minuten (< 1 h), sonst Stunden
dauer() { python3 -c "from datetime import datetime as d;import sys;f=lambda s:d.fromisoformat(s.replace('Z','+00:00'));m=(f(sys.argv[2])-f(sys.argv[1])).total_seconds()/60;print(f'{m*60:.0f} s' if m<1 else f'{m:.0f} min' if m<60 else f'{m/60:.1f} h')" "$1" "$2"; }

echo "| Ticket | Prio | Status | Zeit bis Eskalation 2nd Level | Durchlaufzeit bis Lösung |"
echo "| --- | --- | --- | ---: | ---: |"
total=0; closed=0; esc=0
while IFS=$'\t' read -r nr created closedAt state prio; do
  total=$((total + 1))
  escAt=$(gh api "repos/$REPO/issues/$nr/events" --paginate \
    --jq '[.[] | select(.event=="labeled" and .label.name=="level:2nd")][0].created_at // empty')
  e="–"; l="offen"
  if [ -n "$escAt" ]; then esc=$((esc + 1)); e="$(dauer "$created" "$escAt")"; fi
  if [ "$state" = "closed" ] && [ "$closedAt" != "-" ]; then closed=$((closed + 1)); l="$(dauer "$created" "$closedAt")"; fi
  [ "$prio" = "-" ] && prio="–"
  echo "| [#$nr](https://github.com/$REPO/issues/$nr) | $prio | $state | $e | $l |"
done < <(gh issue list -R "$REPO" --label support --state all --limit 500 \
  --json number,createdAt,closedAt,state,labels \
  --jq '.[] | [.number, .createdAt, (.closedAt // "-"), (.state|ascii_downcase), ([.labels[].name | select(startswith("prio:"))] | join(",") | if . == "" then "-" else . end)] | @tsv')

echo
echo "**Total:** $total Support-Tickets, davon $esc an 2nd Level eskaliert und $closed gelöst."
