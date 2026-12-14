# Z2 – Support-Ticketsystem im Gesamtprozess

> **Ticket:** [team#23](https://github.com/m324-ap23a-team4/team/issues/23) · **Verantwortlich:** Andrin Ruegg · **Auftrag:** [Z2_Ticketsystem](https://gitlab.com/ch-tbz-it/Stud/m324/-/blob/nuy/Projekt/Z2_Ticketsystem.md)
> **Ziel:** Kunden erfassen Tickets, der 1st Level bewirtschaftet sie, der 2nd Level (Dev/Ops = wir) übernimmt eskalierte Tickets **ohne Neuerfassung** und behebt sie über unseren normalen Prozess (Fix-Branch → PR-Review → CI → Deploy). Die Tickets liefern Kennzahlen für [Z1](./z1-kennzahlen-report.md).

## 1. Evaluation

Bewertet wurden drei Systeme nach den Kriterien des Auftrags. Gewichtung: Einbindung in den Gesamtprozess zählt doppelt, weil ein losgelöstes Ticketsystem laut Auftrag wenig bringt.

| Kriterium | GitHub Issues + Issue Forms + Actions | Zammad (Open Source, self-hosted) | Jira Service Management (Cloud) |
| --- | --- | --- | --- |
| Kunden-Erfassung | Formular mit Pflichtfeldern (Issue Form); Kunde braucht GitHub-Konto | Web-Portal, E-Mail, Chat – auch ohne Konto | Kundenportal, E-Mail, ohne Agent-Lizenz |
| Übergabe 1st → 2nd Level ohne Neuerfassung (×2) | ✅ Label `level:2nd` am **selben** Ticket | ⚠️ Gruppenwechsel in Zammad, Entwickler arbeiten aber in GitHub → Ticket muss gespiegelt werden | ⚠️ Eskalation in Jira, Code in GitHub → Verknüpfung nur über App/Integration |
| Commits & PRs direkt am Ticket (×2) | ✅ nativ: `Refs owner/repo#nr` und `Fixes …` verlinken bzw. schliessen automatisch, auch repo-übergreifend | ❌ nur über Webhook/Eigenbau | ⚠️ über «GitHub for Jira»-App mit Ticket-Key in Branch/Commit |
| Fix-Branch, Review, CI im Prozess (×2) | ✅ gleiche Plattform wie Branch Protection, Reviews und Actions | ❌ getrennte Welt | ⚠️ sichtbar, aber gesteuert in GitHub |
| Kennzahlen für Z1 | ✅ API/`gh`: Zeitstempel, Label-Events, Close-Zeit | ✅ eingebaute Reports (SLA) | ✅ starke SLA-Reports |
| Aufwand & Kosten | Kein Betrieb, kostenlos, im bestehenden Repo | Eigener Server (Docker, Elasticsearch ≥ 4 GB RAM), Wartung | Kostenlos bis 3 Agents, Einrichtung von Projekt + Integration |
| SLA, E-Mail-Eingang, Wissensdatenbank | ❌ nicht eingebaut | ✅ | ✅ |

**Entscheid: GitHub Issues mit Issue Form, Triage-Labels und einem Actions-Workflow.** Für unser Team ist die Einbindung entscheidend: Ticket, Branch, Commit, Review, CI und Deploy liegen auf derselben Plattform, die Übergabe an den 2nd Level ist ein Label am selben Ticket, und Kennzahlen kommen direkt aus der API. Zammad und Jira wären für echte Endkunden komfortabler (E-Mail-Eingang ohne Konto, SLA), bringen aber genau den Medienbruch zwischen Support- und Entwicklungswelt, den der Auftrag vermeiden will. **Grenze:** Kunden brauchen ein GitHub-Konto. In einem echten Produkt würden wir das Kundenformular vor ein E-Mail- oder Web-Gateway setzen, das GitHub-Issues anlegt.

## 2. Einrichtung

| Baustein | Datei / Ort | Funktion |
| --- | --- | --- |
| Kundenformular | [`.github/ISSUE_TEMPLATE/support-ticket.yml`](../.github/ISSUE_TEMPLATE/support-ticket.yml) | Pflichtfelder Bereich (MS1/MS2), Umgebung, Problem, Schritte, Erwartung, Dringlichkeit. Setzt `support` + `level:1st`. |
| Labels | Repo `team` | `support`, `level:1st`, `level:2nd`, `prio:hoch`, `prio:normal`, `service:ms1`, `service:ms2` |
| Triage-Automatik | [`.github/workflows/support-triage.yml`](../.github/workflows/support-triage.yml) | Eingangsbestätigung + Priorität; bei `level:2nd` Eskalationskommentar mit Branch-Name und Commit-Konvention; beim Schliessen Kennzahlen-Kommentar. Rechte nur `issues: write`. |
| Kennzahlen | [`scripts/support-kennzahlen.sh`](../scripts/support-kennzahlen.sh) | Tabelle aller Support-Tickets mit Zeit bis Eskalation und Durchlaufzeit |

## 3. Prozessfluss

```text
Kunde ──Formular──▶ Ticket #nr  [support, level:1st, prio:*]          (team-Repo)
                        │ 1st Level: Rückfragen, Reproduktion, Service-Label
                        │ nicht lösbar (Fehler im Code)?
                        ▼
                  Label level:2nd  ──▶ Bot: level:1st entfernt + Anleitung   (gleiches Ticket)
                        │
                        ▼ 2nd Level (Dev/Ops)
   ms1/ms2: Branch fix/ticket-<nr>-<kurztitel>  (kurzlebig, Trunk-based)
            Commits «… Refs m324-ap23a-team4/team#<nr>»  → erscheinen im Ticket
            PR «Fixes m324-ap23a-team4/team#<nr>» → 1 Approval + grüne CI (verify, integration)
            Merge auf main → neues GHCR-Image sha-<7>
                        │
                        ▼
   infra: Deploy to AWS → Staging + Smoke-Test → Freigabe → Production
                        │
                        ▼
   Ticket schliesst sich über den PR  ──▶ Bot: Kennzahlen-Kommentar  ──▶ Z1
```

## 4. End-to-End-Nachweis: Support-Ticket #47

Reales Beispiel am 14.12.2026: MS1 akzeptierte ein Gründungsdatum in der Zukunft. Der Fehler war echt – der neue Test schlägt ohne Fix fehl (`actual: 201`).

| # | Zeit (UTC) | Schritt | Wer | Nachweis |
| --- | --- | --- | --- | --- |
| 1 | 09:27:31 | **Kunde erfasst Ticket** über das Formular «Support-Anfrage (Kunde)» – Labels `support` + `level:1st` automatisch | Kunde | [team#47](https://github.com/m324-ap23a-team4/team/issues/47) |
| 2 | 09:27:42 | **Eingangsbestätigung** + `prio:normal` (Dringlichkeit «Normal») | Bot (1st Level) | Kommentar im Ticket |
| 3 | 09:27:53 | **Triage:** Fehler nachgestellt (`2999-01-01` → 201), kein Bedienfehler, Label `service:ms1` | 1st Level | Kommentar im Ticket |
| 4 | 09:27:57 | **Eskalation** per Label `level:2nd` – `level:1st` entfernt, Branch- und Commit-Regel gepostet. **Gleiches Ticket, keine Neuerfassung.** | 1st → 2nd Level | Bot-Kommentar |
| 5 | 09:28:22 | **Fix-Branch** `fix/ticket-47-gruendungsdatum-zukunft` in `ms1`, Commit mit `Refs m324-ap23a-team4/team#47` (erscheint automatisch im Ticket) | 2nd Level (Andrin) | Commit [`499d0e2`](https://github.com/m324-ap23a-team4/ms1/commit/499d0e2) |
| 6 | 09:28:45 | **Pull Request** mit `Fixes m324-ap23a-team4/team#47` → im Ticket unter «Development» verknüpft | 2nd Level | [ms1#12](https://github.com/m324-ap23a-team4/ms1/pull/12) |
| 7 | 09:29:13 | **CI grün:** `verify` (Lint, Unit-Tests 17/17, Build) und `integration` (gegen echte PostgreSQL) | GitHub Actions | Checks in ms1#12 |
| 8 | 09:33:26 | **Code-Review:** 1 Approval (Karol: «ohne Fix schlägt der Test fehl») – Branch Protection erzwingt Review + grüne Checks | Team | Review in ms1#12 |
| 9 | 09:51:01 | **Merge auf `main`** → Ticket #47 schliesst sich automatisch, kurzlebiger Branch gelöscht | 2nd Level | Merge-Commit [`fe5a5cb`](https://github.com/m324-ap23a-team4/ms1/commit/fe5a5cb) |
| 10 | 09:51:07 | **Kennzahlen-Kommentar** im geschlossenen Ticket | Bot | Kommentar im Ticket |
| 11 | 09:52 | **Artefakt:** CI auf `main` publiziert `ghcr.io/m324-ap23a-team4/ms1:sha-fe5a5cb` (Digest `sha256:f9080a965aa6…dc5a2c1`) | GitHub Actions | [Run 49258576780](https://github.com/m324-ap23a-team4/ms1/actions/runs/49258576780) |
| 12 | 10:13:15 | **Deploy Staging:** `infra` → «Deploy to AWS» mit `ms1_image_tag=sha-fe5a5cb`, `ms2_image_tag=sha-ab31e92` → Smoke-Test grün | Ops (Loris) | [Run 49262478954](https://github.com/m324-ap23a-team4/infra/actions/runs/49262478954) · [Staging-Job](https://github.com/m324-ap23a-team4/infra/actions/runs/49262478954/job/151559713890) |
| 13 | 10:14:48 | **Freigabe + Deploy Production** (Environment `production`, Required reviewers) → Smoke-Test grün | Ops (Loris) | [Production-Job](https://github.com/m324-ap23a-team4/infra/actions/runs/49262478954/job/151560066218) |
| 14 | 10:2x | **Fix live geprüft:** `/health` auf Staging und Production meldet `version: "sha-fe5a5cb"`; `POST /ortschaften` mit `2999-01-01` auf Production → **400** (vorher 201) | 2nd Level | siehe unten |

**Prüfung auf Production nach dem Deploy (14.12.2026):**

```text
GET  http://3.218.165.71:3001/health   → {"status":"ok","service":"ms1","version":"sha-fe5a5cb",…}
GET  http://3.220.86.109:3001/health   → {"status":"ok","service":"ms1","version":"sha-fe5a5cb",…}
POST http://3.218.165.71:3001/ortschaften  {"gruendungsdatum":"2999-01-01",…}  → HTTP 400 (nichts gespeichert)
```

**Gesamtdauer Kundenmeldung → Fix auf Production: 47 Minuten** (09:27:31 → 10:14:48 UTC).

**Fix im Code** ([ms1#12](https://github.com/m324-ap23a-team4/ms1/pull/12)): Nach der Formatprüfung lehnt `POST /ortschaften` ein Datum nach dem heutigen Tag (UTC) mit `400` und `field: "gruendungsdatum"` ab; das heutige Datum bleibt erlaubt. Die [API-Spezifikation](./api-spezifikation.md) ist entsprechend ergänzt.

> Der Durchlauf war eine Demonstration, deshalb die sehr kurze Triage-Zeit (26 s). Im Betrieb liegt hier die Reaktionszeit des 1st Levels.

## 5. Kennzahlen für Z1

Weil Ticket, Labels, Commits und PRs in GitHub liegen, lassen sich Kennzahlen ohne Zusatzsystem auswerten:

- **Pro Ticket automatisch:** Beim Schliessen (nur `completed`, nicht «not planned») postet der Bot Erfassungszeit, Zeit bis Eskalation und Durchlaufzeit.
- **Gesamtübersicht:** `scripts/support-kennzahlen.sh` liest alle Tickets mit Label `support` über die GitHub-API (`gh`) aus.

Ausgabe am 14.12.2026:

| Ticket | Prio | Status | Zeit bis Eskalation 2nd Level | Durchlaufzeit bis Lösung |
| --- | --- | --- | ---: | ---: |
| [#47](https://github.com/m324-ap23a-team4/team/issues/47) | prio:normal | closed | 26 s | 24 min |

**Total:** 1 Support-Ticket, davon 1 an 2nd Level eskaliert und 1 gelöst.

Zusätzlich manuell aus dem Deploy-Run: **Zeit bis Fix auf Production 47 min** (Ticket erfasst → Production-Job abgeschlossen). Die «Durchlaufzeit bis Lösung» im Skript endet beim Schliessen des Tickets (= Merge), nicht beim Deploy.

| Kennzahl für Z1 | Quelle | Nutzen |
| --- | --- | --- |
| Anzahl Support-Tickets pro Zeitraum / pro Service | Labels `support`, `service:*` | Wo entstehen Fehler? Qualität pro Service |
| Eskalationsquote (2nd Level / alle) | Label-Event `level:2nd` | Wie viel kann der 1st Level selbst lösen? |
| Zeit bis Eskalation | `created_at` → Label-Event `level:2nd` | Reaktionszeit 1st Level |
| Durchlaufzeit bis Lösung (MTTR-ähnlich) | `created_at` → `closed_at` | Wie schnell kommt ein Fix zum Kunden? |
| Change Failure Rate (DORA) | Support-Tickets mit `service:*` im Verhältnis zu Deploys in `infra` | Wie oft verursacht ein Deploy einen Kundenfehler? |

**Bekannte Grenze:** Ein Bot-Kommentar entsteht nur ab dem Zeitpunkt, an dem der Workflow auf `main` liegt; beim Ticket #47 lief noch die erste Version (Anzeige in Stunden). Das Skript rechnet die Werte jederzeit neu aus der API.
