# Z1 – DevOps-Kennzahlen und Verbesserungsmassnahmen

**Entwurf für Team 4.** Die erste Auswertung betrachtet den P3-Arbeitstag vom **30.11.2026** (Europe/Zurich). Sie kombiniert abgeschlossene P3-Tickets, Reviews im Team-Repo und CI-Läufe von MS1 und MS2. Cycle Time und tatsächlich erfasster Aufwand folgen, sobald die jeweiligen Quelldaten vorliegen. [Auftrag #21](https://github.com/m324-ap23a-team4/team/issues/21)

## Management-Übersicht

Am P3-Arbeitstag waren 28 von 30 regulären CI-Läufen erfolgreich. Beide Fehlläufe traten bei den MS1-Unit-Tests auf. Die typische Zeit bis zum ersten PR-Review lag bei rund 45 Minuten. Ein länger offener PR zeigt, weshalb das Team auch alternde Reviews beobachten sollte. Die sechs erfolgreichen Image-Builds inklusive GHCR-Push dauerten im Mittel rund 17 Sekunden.

| Kennzahl | Gemessener Wert | Was Team 4 daraus ableitet |
| --- | --- | --- |
| Ticket Lead Time bis Abschluss | **3 Std. 14 Min.** Median, 7 P3-Tickets | Zwei Tickets waren bereits seit der Vorwoche offen. Im Morgenmeeting die ältesten offenen Tickets zuerst auf Blocker und nächste Schritte prüfen. |
| CI-Erfolgsquote | **93,3 %** (28/30 Läufe). MS1 14/16, MS2 14/14 | Die beiden roten MS1-Läufe stoppen im Unit-Test-Schritt. Rote Checks vor dem nächsten Merge prüfen und wiederkehrende Fehler derselben Teststufe erfassen. |
| Dauer von Image-Build und GHCR-Push | **17,2 s** im Mittel (6 Schritte). MS1 16,7 s, MS2 17,7 s | Eine Ausgangsbasis für spätere Änderungen an Docker-Builds und Caching. Bei einem Anstieg zuerst Build/Push, übrige Job-Schritte und Runner-Wartezeit getrennt messen. |
| PR-Durchlaufzeit bis zum ersten Review | **45 Min. 6 s** Median. Für 6 von 7 gemergten Team-PRs liegt ein eingereichtes Review vor. | Ein PR wartete knapp sieben Tage. Im Morgenmeeting offene Reviews nach Alter durchgehen und für länger wartende PRs eine Person fürs Review festlegen. |

Die Stichprobe deckt einen Arbeitstag ab. Für einen Trend dieselben Kennzahlen mit derselben Abgrenzung nach P4 erneut erheben.

## Messdefinitionen und Quellen

### Ticket Lead Time

Gemessen wird die Kalenderzeit zwischen `created_at` und `closed_at` in GitHub Issues für die sieben laut Meeting-Protokoll in P3 abgeschlossenen Tickets. Zwei davon wurden bereits am 23.11. eröffnet. Diese Definition misst die Zeit bis zum Ticketabschluss. Die Auslieferungszeit bis Production braucht je Ticket eine Zuordnung zum Deploy-Run. [P3-Rückblick](./meetings/2026-12-07.md)

| Ticket | Zeit bis Abschluss |
| --- | ---: |
| [#7](https://github.com/m324-ap23a-team4/team/issues/7) | 7 Tage 57 Min. 13 s |
| [#10](https://github.com/m324-ap23a-team4/team/issues/10) | 7 Tage 55 Min. 35 s |
| [#13](https://github.com/m324-ap23a-team4/team/issues/13) | 3 Std. 17 Min. 51 s |
| [#14](https://github.com/m324-ap23a-team4/team/issues/14) | 3 Std. 6 Min. 6 s |
| [#15](https://github.com/m324-ap23a-team4/team/issues/15) | 3 Std. 1 Min. 5 s |
| [#16](https://github.com/m324-ap23a-team4/team/issues/16) | 3 Std. 14 Min. 6 s |
| [#17](https://github.com/m324-ap23a-team4/team/issues/17) | 3 Std. 4 Min. 36 s |

### CI-Erfolgsquote und Build-Dauer

Die Quote zählt abgeschlossene Läufe von `ci.yml` und `integration.yml`, gestartet am 30.11. auf Pull Requests oder durch Pushes auf `main`. Varianten-Workflows und Pushes auf Feature-Branches liegen ausserhalb der Stichprobe. Die zwei Fehlläufe brachen bei `Run Unit Tests` im Job `verify` ab. [MS1 Actions](https://github.com/m324-ap23a-team4/ms1/actions) · [MS2 Actions](https://github.com/m324-ap23a-team4/ms2/actions) · [MS1-Fehllauf 1](https://github.com/m324-ap23a-team4/ms1/actions/runs/46380283354) · [MS1-Fehllauf 2](https://github.com/m324-ap23a-team4/ms1/actions/runs/46386152867)

Die Dauer ist `completed_at − started_at` des erfolgreichen Build/Push-Schritts in den Publish-Jobs auf `main`. Runner-Wartezeit, Tests und Post-Schritte liegen ausserhalb dieser Messung.

| Service | Gemessene Build/Push-Schritte |
| --- | --- |
| MS1 | [15 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46398902722), [17 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46403371849), [18 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46403511330) |
| MS2 | [22 s](https://github.com/m324-ap23a-team4/ms2/actions/runs/46400200971), [22 s](https://github.com/m324-ap23a-team4/ms2/actions/runs/46402967023), [9 s](https://github.com/m324-ap23a-team4/ms2/actions/runs/46403231442) |

### PR-Review-Durchlaufzeit

Berücksichtigt sind Team-PRs, die am 30.11. nach `main` gemergt wurden. Gemessen wird die Kalenderzeit vom Öffnen bis zum ersten vor dem Merge eingereichten Review einer anderen Person. Ein Approval, eine Änderungsanforderung oder ein eingereichtes Kommentar-Review zählt. Für [PR #20](https://github.com/m324-ap23a-team4/team/pull/20) lieferte GitHub kein eingereichtes Review. Er zählt zur Abdeckung von 6/7 und fliesst nicht in den Median ein. [PR #12](https://github.com/m324-ap23a-team4/team/pull/12) · [PR #19](https://github.com/m324-ap23a-team4/team/pull/19) · [PR #26](https://github.com/m324-ap23a-team4/team/pull/26) · [PR #27](https://github.com/m324-ap23a-team4/team/pull/27) · [PR #29](https://github.com/m324-ap23a-team4/team/pull/29) · [PR #30](https://github.com/m324-ap23a-team4/team/pull/30)

## Ergänzungen nach P4

- **Cycle Time.** Den ersten Wechsel nach «In Arbeit» bis zum abschliessenden Wechsel nach «Done» pro Ticket aus der Board-Historie messen. Der aktuelle API-Zugang liefert diese Historie nicht. Fehlende Start- oder Endzeitpunkte bei der Auswertung mit Stückzahl ausweisen. [Kanban-Board](https://github.com/orgs/m324-ap23a-team4/projects/1)
- **Aufwand Soll/Ist.** Pro Ticket die Tymeprint-Minuten aller beteiligten Personen addieren und mit der Schätzung vergleichen. Die Differenz in Minuten als `Ist − Soll` ausweisen. Die Schätzwerte stammen aus dem P4-Morgenmeeting. Die Istwerte sind offen. [P4-Morgenmeeting](./meetings/2026-12-07.md)

| P4-Ticket | Soll | Ist | Abweichung |
| --- | ---: | --- | --- |
| [#31](https://github.com/m324-ap23a-team4/team/issues/31) | 120 Min. | offen | offen |
| [#32](https://github.com/m324-ap23a-team4/team/issues/32) | 120 Min. | offen | offen |
| [#33](https://github.com/m324-ap23a-team4/team/issues/33) | 120 Min. | offen | offen |
| [#34](https://github.com/m324-ap23a-team4/team/issues/34) | 135 Min. | offen | offen |
| [#35](https://github.com/m324-ap23a-team4/team/issues/35) | 105 Min. | offen | offen |
