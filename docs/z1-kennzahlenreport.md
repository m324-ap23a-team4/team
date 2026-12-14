# Z1 – DevOps-Kennzahlen und Verbesserungsmassnahmen

**Management-Report für Team 4 · Stand 14.12.2026.** Die Auswertung umfasst den P3-Arbeitstag vom 30.11. sowie die P4-Tickets #31–#35 und die zugehörigen AWS-Deployments vom 07.12. bis zum P4-Abschluss am 14.12. Datumsgrenzen beziehen sich auf Europe/Zurich. [Auftrag #21](https://github.com/m324-ap23a-team4/team/issues/21)

## Management-Übersicht

In P3 waren **28 von 30 CI-Läufen erfolgreich**. In P4 schlossen zwei von fünf Tickets am ersten Arbeitstag, die übrigen drei am folgenden Schultag. Die P4-Lead-Time lag im Median bei **6 Tagen 23 Std. 49 Min.** Staging bestand **3 von 4 Deployment-Versuchen**. Der getestete Staging-Rollback dauerte vom manuellen Start bis zum grünen Smoke-Test **42 Sekunden**.

Team 4 sollte Live-Nachweise direkt beim Test erfassen und im Morgenmeeting die fehlenden Nachweise pro offenem Ticket prüfen. Vor dem nächsten Deployment sollte ein kurzer Docker-/Compose-Preflight Fehler auf den Zielhosts sichtbar machen, bevor der Rollout startet.

## P3 – CI und Zusammenarbeit

Am P3-Arbeitstag waren 28 von 30 regulären CI-Läufen erfolgreich. Beide Fehlläufe traten bei den MS1-Unit-Tests auf. Die typische Zeit bis zum ersten PR-Review lag bei rund 45 Minuten. Ein länger offener PR zeigt, weshalb das Team auch alternde Reviews beobachten sollte. Die sechs erfolgreichen Image-Builds inklusive GHCR-Push dauerten im Mittel rund 17 Sekunden.

| Kennzahl | Gemessener Wert | Was Team 4 daraus ableitet |
| --- | --- | --- |
| Ticket Lead Time bis Abschluss | **3 Std. 14 Min.** Median, 7 P3-Tickets | Zwei Tickets waren bereits seit der Vorwoche offen. Im Morgenmeeting die ältesten offenen Tickets zuerst auf Blocker und nächste Schritte prüfen. |
| CI-Erfolgsquote | **93,3 %** (28/30 Läufe). MS1 14/16, MS2 14/14 | Die beiden roten MS1-Läufe stoppen im Unit-Test-Schritt. Rote Checks vor dem nächsten Merge prüfen und wiederkehrende Fehler derselben Teststufe erfassen. |
| Dauer von Image-Build und GHCR-Push | **17,2 s** im Mittel (6 Schritte). MS1 16,7 s, MS2 17,7 s | Eine Ausgangsbasis für spätere Änderungen an Docker-Builds und Caching. Bei einem Anstieg zuerst Build/Push, übrige Job-Schritte und Runner-Wartezeit getrennt messen. |
| PR-Durchlaufzeit bis zum ersten Review | **45 Min. 6 s** Median. Für 6 von 7 gemergten Team-PRs liegt ein eingereichtes Review vor. | Ein PR wartete knapp sieben Tage. Im Morgenmeeting offene Reviews nach Alter durchgehen und für länger wartende PRs eine Person fürs Review festlegen. |

Die P3-Stichprobe deckt einen Arbeitstag ab. Die P4-Lead-Time verwendet dieselbe Definition für fünf P4-Tickets über zwei Schultage. Der Vergleich beschreibt diese beiden Ticketgruppen.

### Messdefinitionen und Quellen

#### Ticket Lead Time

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

#### CI-Erfolgsquote und Build-Dauer

Die Quote zählt abgeschlossene Läufe von `ci.yml` und `integration.yml`, gestartet am 30.11. auf Pull Requests oder durch Pushes auf `main`. Varianten-Workflows und Pushes auf Feature-Branches liegen ausserhalb der Stichprobe. Die zwei Fehlläufe brachen bei `Run Unit Tests` im Job `verify` ab. [MS1 Actions](https://github.com/m324-ap23a-team4/ms1/actions) · [MS2 Actions](https://github.com/m324-ap23a-team4/ms2/actions) · [MS1-Fehllauf 1](https://github.com/m324-ap23a-team4/ms1/actions/runs/46380283354) · [MS1-Fehllauf 2](https://github.com/m324-ap23a-team4/ms1/actions/runs/46386152867)

Die Dauer ist `completed_at − started_at` des erfolgreichen Build/Push-Schritts in den Publish-Jobs auf `main`. Runner-Wartezeit, Tests und Post-Schritte liegen ausserhalb dieser Messung.

| Service | Gemessene Build/Push-Schritte |
| --- | --- |
| MS1 | [15 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46398902722), [17 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46403371849), [18 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46403511330) |
| MS2 | [22 s](https://github.com/m324-ap23a-team4/ms2/actions/runs/46400200971), [22 s](https://github.com/m324-ap23a-team4/ms2/actions/runs/46402967023), [9 s](https://github.com/m324-ap23a-team4/ms2/actions/runs/46403231442) |

#### PR-Review-Durchlaufzeit

Berücksichtigt sind Team-PRs, die am 30.11. nach `main` gemergt wurden. Gemessen wird die Kalenderzeit vom Öffnen bis zum ersten vor dem Merge eingereichten Review einer anderen Person. Ein Approval, eine Änderungsanforderung oder ein eingereichtes Kommentar-Review zählt. Für [PR #20](https://github.com/m324-ap23a-team4/team/pull/20) lieferte GitHub kein eingereichtes Review. Er zählt zur Abdeckung von 6/7 und fliesst nicht in den Median ein. [PR #12](https://github.com/m324-ap23a-team4/team/pull/12) · [PR #19](https://github.com/m324-ap23a-team4/team/pull/19) · [PR #26](https://github.com/m324-ap23a-team4/team/pull/26) · [PR #27](https://github.com/m324-ap23a-team4/team/pull/27) · [PR #29](https://github.com/m324-ap23a-team4/team/pull/29) · [PR #30](https://github.com/m324-ap23a-team4/team/pull/30)

## P4 – Ticketfluss und Aufwand

Die **Lead Time** reicht wie in P3 von der Issue-Erstellung bis zum Abschluss (Kalenderzeit). Median: **6 Tage 23 Std. 49 Min. 7 s** (5 Tickets). #31 und #35 schlossen mit dem gemeinsamen Live-Nachweis am 14.12. Für Team 4 zeigt die Kennzahl, wie lange eine Zusage bis zum dokumentierten Abschluss offen bleibt. Beim nächsten Rollout Live-Nachweise direkt beim Test ans Ticket hängen und im Check-in die ältesten offenen Tickets auf fehlende Abnahmen prüfen. [P4-Morgenmeeting](./meetings/2026-12-07.md) · [Live-Nachweise, PR #44](https://github.com/m324-ap23a-team4/team/pull/44)

**Cycle Time** soll vom ersten Board-Wechsel nach «In Arbeit» bis zum abschliessenden Wechsel nach «Done» reichen. Die zugängliche Issue-API liefert Statuswechselzeiten ohne Statusnamen. Als messbaren Anhaltspunkt zeigt die Tabelle **erste Zuweisung bis Issue-Abschluss**, Median **6 Tage 22 Std. 55 Min. 32 s** (5 Tickets). Dieser Zeitraum enthält Wartezeit. Bei #32 war bereits vor der Zuweisung ein PR verknüpft. Für Team 4 macht die Kennzahl sichtbar, wie lange zugewiesene Arbeit offen bleibt. Beim nächsten Block Arbeitsbeginn, Review und Abschluss beim Statuswechsel festhalten, damit Start und Ende eindeutig auswertbar sind. [Kanban-Board](https://github.com/orgs/m324-ap23a-team4/projects/1)

**Aufwand Soll/Ist** vergleicht die Schätzung mit den aufsummierten Tymeprint-Personenminuten aller Beteiligten pro Ticket. Die Abweichung ist `Ist − Soll`. Die Schätzsumme beträgt **600 Min. (10 Std.)**. Für **0 von 5 Tickets** lagen vollständige Tymeprint-Summen zur Auswertung vor. Die Datenabdeckung ist daher 0/5 und die Abweichung offen. Für Team 4 zeigt der Vergleich, bei welchen Aufgabentypen die Planung angepasst werden muss. Beim Wrap-up pro Ticket die aggregierten Minuten erfassen, damit das nächste Morgenmeeting die grössten Abweichungen besprechen kann. [P4-Schätzungen](./meetings/2026-12-07.md) · [Tymeprint-Rückmeldung zu #33](https://github.com/m324-ap23a-team4/team/pull/39#issuecomment-7690987377)

| P4-Ticket | Lead Time | Zuweisung bis Abschluss | Soll | Ist (Tymeprint) | Abweichung |
| --- | ---: | ---: | ---: | ---: | ---: |
| [#31 – AWS-Umgebungen](https://github.com/m324-ap23a-team4/team/issues/31) | 7 T 1 Std. 29 Min. 35 s | 7 T 36 Min. 44 s | 120 Min. | offen | offen |
| [#32 – CD-Pipeline](https://github.com/m324-ap23a-team4/team/issues/32) | 2 Std. 29 Min. 13 s | 1 Std. 35 Min. 53 s | 120 Min. | offen | offen |
| [#33 – Smoke-Test und Rollback](https://github.com/m324-ap23a-team4/team/issues/33) | 5 Std. 13 Min. 55 s | 4 Std. 19 Min. 30 s | 120 Min. | offen | offen |
| [#34 – AWS-Varianten](https://github.com/m324-ap23a-team4/team/issues/34) | 6 T 23 Std. 49 Min. 7 s | 6 T 22 Std. 55 Min. 32 s | 135 Min. | offen | offen |
| [#35 – P4-Dokumentation](https://github.com/m324-ap23a-team4/team/issues/35) | 7 T 1 Std. 20 Min. 22 s | 7 T 26 Min. 5 s | 105 Min. | offen | offen |

## P4 – Deployment und Wiederherstellung

Die **Deploy-Erfolgsquote** zählt erfolgreiche Deploy-Jobs pro Umgebung inklusive grünem Smoke-Test. Der Nenner umfasst Versuche, die den eigentlichen Deploy-Schritt erreicht haben. Die Wiederholung von Run 47796686797 zählt als eigener Versuch. Die Aufteilung zeigt Team 4, ob ein Problem im Rollout oder vor der Production-Freigabe auftrat. Der erste Staging-Versuch scheiterte vor der Docker-Installation. Den Docker-/Compose-Preflight in den Workflow aufnehmen und abgebrochene Freigaben im Deployment-Protokoll mit Grund erfassen. [Workflow `deploy.yml`](https://github.com/m324-ap23a-team4/infra/actions/workflows/deploy.yml) · [Nachweise aus infra #3](https://github.com/m324-ap23a-team4/infra/pull/3#issuecomment-7479082061)

| Run / Versuch | Staging | Production |
| --- | --- | --- |
| [47796686797 · Versuch 1](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797/attempts/1) | fehlgeschlagen | übersprungen |
| [47796686797 · Versuch 2](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797/attempts/2) | erfolgreich | erfolgreich |
| [47799661254 · neuer Stand für Rollback-Test](https://github.com/m324-ap23a-team4/infra/actions/runs/47799661254) | erfolgreich | vor Deploy abgebrochen |
| [47799932039 · Rückkehr zum alten Stand](https://github.com/m324-ap23a-team4/infra/actions/runs/47799932039) | erfolgreich | vor Deploy abgebrochen |
| **Erfolgsquote** | **75 % (3/4)** | **100 % (1/1)** |

Die **Rollback-Dauer** auf AWS Staging betrug **42 s** vom manuellen Workflow-Start (07.12., 10:25:06 UTC) bis zum Abschluss von «Deploy and verify from outside EC2» (10:25:48 UTC). Der Deploy- und Smoke-Test-Schritt selbst dauerte **35 s** (ab 10:25:13 UTC). Der Test bestätigte die vorherigen Versionen beider Services sowie die fachlichen Smoke-Checks. Für Team 4 ist das ein Richtwert für die technische Rückkehr zu bekannten Image-Tags. Produktionsausfall, Erkennung und Entscheid vor dem Dispatch liegen ausserhalb der Messung. Beim nächsten Drill zusätzlich Alarm, Entscheid und Wiederherstellung zeitlich erfassen und die letzten grünen Tags im Runbook hinterlegen. [Rollback-Job](https://github.com/m324-ap23a-team4/infra/actions/runs/47799932039/job/146563085649) · [P4-Betriebsdokumentation](./p4-cd-betrieb.md#6-rollback-strategie-und-praktischer-nachweis)

Die **Rollout-Verfügbarkeit** im separaten ECS-Experiment zeigt den Nutzen einer unterbruchsfreien Strategie. Recreate verursachte **476 HTTP-503-Antworten bei 1054 Anfragen** und einen längsten zusammenhängenden Ausfall von **102,5 s**. Rolling blieb bei **0 Fehlern in 1078 Anfragen**. Bei Blue/Green dauerte die Listener-Rückschaltung **0,7 s** bei **0 Fehlern in 97 Anfragen**. Die Rückschaltung misst einen Traffic-Wechsel zu bereits laufenden Tasks. Für Team 4 zeigt die Messung, welche Strategie bei einer Vorgabe für unterbruchsfreie Releases getestet werden sollte. Bei der nächsten Variantenprüfung dieselbe externe Sonde gegen den fachlichen Endpunkt laufen lassen und deploybedingte 5xx sowie Ausfalldauer erfassen. [Messaufbau und Rohdaten](./p4-aws-varianten.md#3-ergebnisse-der-rollout-strategien)

## Anbindung an Z2 und Z3

| Zusatzauftrag | Kennzahlen und Nutzen für Team 4 | Konkrete Massnahme |
| --- | --- | --- |
| **Z2 – Support** | Zeit vom Ticketeingang bis zur ersten Eskalation sowie bis zum Abschluss. Damit lassen sich Verzögerungen bei der Übergabe an Dev/Ops und bei der Lösung getrennt beobachten. | Beim ersten nachgewiesenen Durchlauf beide Zeiten mit Ticket, Fix-PR und CI verknüpfen. Den Production-Deploy ergänzen, sobald der Fix ausgeliefert ist. [Auftrag #23](https://github.com/m324-ap23a-team4/team/issues/23) · [Automatische Erhebung, PR #45](https://github.com/m324-ap23a-team4/team/pull/45) |
| **Z3 – Monitoring** | Request-Rate, 4xx-/5xx-Quote und p95-Latenz zeigen die Nutzerwirkung eines Rollouts. CPU und RAM helfen bei der Einordnung von Kapazitätsengpässen. | Bei Deploy und Rollback identische Vorher-/Nachher-Fenster pro Service dokumentieren. Bei 5xx-Spitzen den fachlichen Smoke-Test und die DB-Konnektivität prüfen. [Instrumentierung #24](https://github.com/m324-ap23a-team4/team/issues/24) · [Dashboard #25](https://github.com/m324-ap23a-team4/team/issues/25) · [Monitoring-PR in infra](https://github.com/m324-ap23a-team4/infra/pull/4) |
