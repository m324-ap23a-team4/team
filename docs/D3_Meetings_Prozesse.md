# D3: Meetings und Arbeitsprozesse

**Team 4:** Immobilienplattform  
**Gültigkeit:** Gesamtes Modul M324 DevOps  
**Board:** [GitHub Projects – M324 Team 4 Board](https://github.com/orgs/m324-ap23a-team4/projects/1)  

---

## 1. Übersicht & Zielsetzung

Dieses Dokument definiert die verbindlichen Arbeitsprozesse, Meeting-Strukturen und Rollen von Team 4 für das Modul M324. Da unser Modulunterricht in 4-Lektionen-Blöcken pro Woche stattfindet, ist unsere Prozesslandschaft auf maximale Effizienz, klare Rollen und schlanke Feedback-Schlaufen ausgelegt.

Ziel ist es:
- Allen Teammitgliedern zu jedem Zeitpunkt Klarheit über ihre Aufgaben zu geben.
- Leerläufe durch vorausschauende Task-Vorbereitung zu verhindern.
- Entwicklung (Dev) und Betrieb (Ops) eng zu synchronisieren.
- Eine kontinuierliche Verbesserung durch wöchentliche Mini-Retrospektiven zu leben.

---

## 2. Meeting-Rhythmus (ein Morgenmeeting pro Blocktag)

Das Team trifft sich zu Beginn jedes Unterrichtsblocks von 08:00 bis spätestens 08:15. Das Morgenmeeting umfasst den Rückblick auf den letzten Block, das Review und die Aufgabenverteilung für den aktuellen Block.

1. **Review und Rückblick:** Status der Tickets und offenen PRs prüfen. Kurz besprechen, was gut lief, wo es stockte und welche Verbesserung das Team umsetzt.
2. **Reihum:** Jedes Mitglied nennt seine erledigten Aufgaben, sein Ziel für den aktuellen Block und allfällige Blocker.
3. **Planung:** Aufgaben aus `Ready` zuweisen, Zuständigkeiten und nächste Schritte festhalten und offene Schnittstellen zwischen Dev und Ops klären.
4. **Protokoll:** Beschlüsse, Blocker und nächste Schritte in `docs/meetings/` ablegen.

Das 15-Minuten-Wrap-Up-Meeting um 11:15 entfällt. Während der Arbeitsphase hält das Team das Board aktuell und teilt Feedback laufend schriftlich.

---

## 3. Feste Rollenverteilung (Gesamtes Modul)

Um maximale Effizienz, klare Verantwortlichkeiten und tiefes Fachwissen aufzubauen, behalten wir die Zuweisung von Dev und Ops über das gesamte Modul fest bei. Es gibt keinen Phasenwechsel / Rollentausch.

| Rolle | Person | Team | Hauptverantwortung im Prozess |
|---|---|---|---|
| **Moderation & Ops Lead** | **Loris Imbrogno** | Ops | Gesamtmoderation der Meetings (Start, Agenda, Timebox), Führung der Infrastruktur, Container-Orchestrierung und Deployments. |
| **Protokoll & Timekeeper** | **Cedric Fischer** | Ops | Führt das wöchentliche Meeting-Protokoll (Beschlüsse, Blocker, Action Items) und überwacht die Timeboxes. Unterstützt Ops. |
| **Dev Lead** | **Karol Jakub** | Dev | Führt das Entwicklerteam, koordiniert die Microservices `ms1` und `ms2` und achtet auf Schnittstellen-Konsistenz. |
| **Quality & Review Lead** | **Andrin Ruegg (AriesDevlo)** | Dev | Überwacht die Testabdeckung, stellt sicher, dass CI-Pipelines grün sind und führt Code-Reviews in PRs durch. |
| **Docs & Release Manager** | **Marvin Kropf** | Dev | Pflegt die Moduldokumentation im Repo `team` und koordiniert Releases und Versionierung. |

### Feste Lead-Verantwortung
- **Loris Imbrogno (Ops Lead)** und **Karol Jakub (Dev Lead)** bilden durchgehend die technische Leitung des Teams.
- Sie stimmen sich vor jedem Check-In kurz bilateral über Schnittstellen (Ports, Umgebungsvariablen, Endpunkte) ab, sodass beide Teams ohne Reibungsverluste Hand in Hand arbeiten.
- *Organisatorische Rotation:* Um das Abwechslungskriterium zu erfüllen, können Moderation, Protokollführung und Timekeeping zwischen den Mitgliedern rotieren.

---

## 4. Aufgabenverwaltung & Kanban-Board

Wir nutzen ausschliesslich das integrierte **[GitHub Project Board (M324 Team 4 Board)](https://github.com/orgs/m324-ap23a-team4/projects/1)**. Dadurch sind Issues, Pull Requests und Code direkt mit dem Board verknüpft.

### Spalten-Definition & Workflow

```text
[ 1. Backlog ] ──► [ 2. Ready ] ──► [ 3. In Progress ] ──► [ 4. In Review ] ──► [ 5. Done ]
```

1. **Backlog:** Alle User Stories, Ideen und groben Anforderungen aus dem Modulauftrag.
2. **Ready (Priorisiert):** Tasks, die vorbereitet sind und sofort begonnen werden können.
   - *Kriterium:* Der Task hat eine klare Beschreibung und ein messbares Akzeptanzkriterium.
3. **In Progress (In Arbeit):** Aufgaben, an denen aktuell aktiv gearbeitet wird.
   - *WIP-Limit (Work in Progress):* **Maximal 1–2 Tasks pro Person gleichzeitig**, um Multitasking und Engpässe zu verhindern.
   - Jede Karte **muss** einer Person zugewiesen sein (`Assignee`).
4. **In Review (Pull Request offen):** Der Code ist geschrieben und getestet. Ein Pull Request ist offen und wartet auf das Review durch das zuständige Team gemäss `CODEOWNERS`.
5. **Done (Abgeschlossen):** Der PR ist erfolgreich durch die CI-Pipeline geprüft, gereviewt und nach `main` gemergt.

### Regeln gegen «vergessene» Karten
- Keine Karte bleibt länger als 2 Schultage ohne Update in `In Progress`.
- Tritt ein Blocker auf, wird die Karte mit dem Label `blocked` markiert und im nächsten Standup besprochen.

---

## 5. Vorausschauende Planung (Kein Leerlauf)

Damit kein Teammitglied auf Arbeit warten muss:
- **Puffer im Ready-Backlog:** Es befinden sich **immer mindestens 3–5 fertig definierte Tasks in der Spalte `Ready`**, bevor die Lektionen beginnen.
- **Definition of Ready (DoR):** Ein Task darf erst in `Ready` verschoben werden, wenn:
  - Das Ziel verständlich beschrieben ist.
  - Klar ist, welches Repository betroffen ist (`ms1`, `ms2`, `infra`, `team`).
  - Abhängigkeiten (z.B. "benötigt zuerst DB-Container") geklärt sind.
- **Definition of Done (DoD):** Ein Task gilt erst als `Done`, wenn:
  - Der Code / Text lokal getestet wurde.
  - Die GitHub Actions CI-Pipeline grün ist.
  - Mindestens 1 Approval eines Teammitglieds im Pull Request vorliegt.
  - Der Merge nach `main` erfolgt ist.

---

## 6. Onboarding & Vertretung (Einführung neuer/abwesender Mitglieder)

Sollte ein Teammitglied krank oder abwesend gewesen sein:
1. **Schritt 1:** Das letzte Protokoll im Verzeichnis `docs/meetings/` lesen.
2. **Schritt 2:** Das [GitHub Project Board](https://github.com/orgs/m324-ap23a-team4/projects/1) öffnen und die Spalte `Ready` bzw. die zugewiesenen Aufgaben prüfen.
3. **Schritt 3:** Im 5-Minuten-Briefing vor dem Morning Check-In mit dem Moderator (Loris) kurz eventuelle Fragen klären.

---

## 7. Vorlagen für Meeting-Protokolle

Für das Morgenmeeting verwendet das Team die [Meeting-Vorlage](./meeting-vorlage.md). Sie enthält Felder für Review, Reihum-Status, Rückblick und Aufgabenverteilung.
