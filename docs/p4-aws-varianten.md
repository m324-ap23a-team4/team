# P4: AWS-Varianten & Rollout-Experimente (AWS Account #2)

> **Ticket:** [team#34](https://github.com/m324-ap23a-team4/team/issues/34) · **Verantwortlich:** Andrin Ruegg · **Datum:** 07.12.2026
> **Zweck:** Risikofreier Vergleich einer alternativen AWS-Plattform und der vier Rollout-Strategien mit unserem **echten GHCR-Image** – ohne die Hauptpipeline (EC2 + Docker Compose auf AWS Account #1, siehe `infra`) zu gefährden.
> Dieser Teil wird in das zentrale Dokument `docs/p4-cd-betrieb.md` (team#35) verlinkt bzw. übernommen.

---

## 1. Aufbau der Testumgebung

```text
                 Internet
                    │  HTTP :80
          ┌─────────▼──────────┐
          │ Application Load   │  Listener-Default: forward → TG blue
          │ Balancer (2 AZs)   │  Regel Prio 10: Header "X-Variant: green" → TG green
          └───┬────────────┬───┘
     TG blue  │            │  TG green        (Health-Check GET /health, alle 5 s)
   ┌──────────▼───┐   ┌────▼─────────┐
   │ ECS-Service  │   │ ECS-Service  │      AWS Fargate (serverless, keine VM-Pflege)
   │ ms1-blue     │   │ ms1-green    │      0.25 vCPU / 512 MB pro Task
   │ sha-9d56077  │   │ sha-1d41a48  │      Image aus GHCR (zum Testzeitpunkt privat, Pull-Token)
   └──────┬───────┘   └──────┬───────┘
          └───────┬──────────┘
          ┌───────▼────────┐
          │ Amazon RDS     │  PostgreSQL 16, db.t3.micro, Single-AZ, nicht öffentlich
          │ m324p4-db      │  DATABASE_URL als Secret (Secrets Manager → ECS)
          └────────────────┘
```

| Baustein | Umsetzung | Warum |
|---|---|---|
| Image | `ghcr.io/m324-ap23a-team4/ms1:sha-9d56077` (Blue) und `:sha-1d41a48` (Green) | Build once, deploy many: exakt die in P3 publizierten Artefakte, kein Neu-Build |
| Registry-Zugriff | `repositoryCredentials` → Secret `ghcr-pull-token` (Scope nur `read:packages`) | GHCR-Pakete waren zum Testzeitpunkt (07.12.2026) noch privat; seit [team#31](https://github.com/m324-ap23a-team4/team/issues/31) sind `ms1`/`ms2` public, der Pull-Token wäre heute nicht mehr nötig. Token nie in Git oder Task-Definition im Klartext |
| Compute | ECS Fargate, `awsvpc`, 2 Tasks pro Service, Rolle `LabRole` | Keine Server-Pflege, horizontal skalierbar per `desiredCount` |
| Netzwerk | Security Groups: ALB `:80` offen → Tasks nur `:3000` vom ALB → DB nur `:5432` von den Tasks | Least Privilege, DB nicht aus dem Internet erreichbar |
| Datenbank | RDS PostgreSQL, Passwort zufällig generiert, nur im Secrets Manager | Managed DB statt Postgres-Container |
| Logs | CloudWatch Log Group `/ecs/m324p4` | Zentrale Logs pro Task |

Alle Ressourcen wurden per Skript in AWS CloudShell erstellt (Präfix `m324p4`) und nach den Messungen wieder vollständig gelöscht (Kosten Learner Lab).

## 2. Messmethode

- Eine **Sonde** fragt während jedes Experiments alle 0.2 s `GET /health` (bzw. `GET /ortschaften`) über den ALB ab und protokolliert den HTTP-Status.
- Ausgewertet werden: Anzahl Anfragen, Fehler (alles ≠ 200), **längster zusammenhängender Ausfall** und die Deploy-Dauer, bis wirklich nur noch die neue Version gesund im Target Group hängt (1 Deployment, N laufende Tasks, N gesunde Targets).
- Target-Group-Einstellungen: Health-Check alle 5 s, 2× OK = gesund, Deregistration-Delay 10 s.

## 3. Ergebnisse der Rollout-Strategien

Alle Messungen mit 2 Tasks pro Version, Wechsel von `sha-9d56077` auf `sha-1d41a48` bzw. Neustart derselben Version.

| Strategie | Umsetzung auf ECS/ALB | Deploy-Dauer | Anfragen während Rollout | Fehler | Längster Ausfall | Rollback |
|---|---|---|---|---|---|---|
| **Recreate** | `minimumHealthyPercent=0`, `maximumPercent=100` – alle alten Tasks stoppen, dann neue starten | 212 s | 1054 | **476 (45.2 %, HTTP 503)** | **102.5 s** | Erneutes Deployment der alten Task-Definition, gleicher Unterbruch nochmals |
| **Rolling** | `minimumHealthyPercent=100`, `maximumPercent=200` – neue Tasks starten, erst nach erfolgreichem Health-Check werden alte abgemeldet | 221 s | 1078 | **0 (0 %)** | **0 s** | Erneutes Rolling auf alte Task-Definition (≈ 3–4 Min.) |
| **Blue/Green** | Zweiter Service `ms1-green` auf eigener Target Group, Vorab-Test per Header `X-Variant: green` (HTTP 200), dann Listener-Default umschalten | Green bereit in 73 s, Umschaltung 0.7 s (API) | 97 | **0 (0 %)** | **0 s** | Listener zurück auf Blue: **0.7 s**, 97 Anfragen, 0 Fehler |
| **Canary** | Listener mit gewichteter Weiterleitung Blue 90 % / Green 10 % | wie Blue/Green | 600 | **0 (0 %)** – davon Blue 557 (92.8 %), Green 43 (7.2 %) | 0 s | Gewicht Green auf 0 % setzen (sofort) |

**Beobachtungen**

- **Recreate** ist der einzige Ansatz mit echtem Unterbruch: Zwischen dem Stoppen der alten und der Gesundmeldung der neuen Tasks antwortet der ALB mit **HTTP 503** (keine gesunden Targets). Das entspricht unserer Hauptlösung mit Docker Compose auf EC2.
- ECS lehnt `maximumPercent=100` ab, solange **Availability Zone Rebalancing** aktiv ist (`InvalidParameterException`). Für Recreate musste die Option explizit auf `DISABLED` gesetzt werden – ECS ist also klar auf unterbruchfreie Rollouts ausgelegt.
- **Rolling** dauert gleich lang wie Recreate, aber ohne einen einzigen Fehler, weil der ALB nur gesunde Targets bedient und alte Tasks erst nach dem Deregistration-Delay (10 s) gestoppt werden.
- **Blue/Green** ist der schnellste Rollback: Ein einziger API-Aufruf schaltet in < 1 s komplett zurück, weil Blue noch läuft. Kosten: doppelte Kapazität während des Wechsels.
- **Canary** verteilt den Traffic tatsächlich gewichtet: Laut CloudWatch-Metrik `RequestCount` pro Target Group gingen 43 von 600 Anfragen (7.2 %) an Green. Die Abweichung zu 10 % ist bei nur 600 Anfragen normaler Zufall (der ALB entscheidet pro Anfrage). Ein Canary braucht deshalb **genug Traffic und Metriken** (Fehlerquote, Latenz pro Target Group), um sinnvoll entscheiden zu können – bei unserer Schul-Last kaum gegeben.
- *Methodischer Hinweis:* Ein erster Canary-Versuch ordnete die Antworten über die Uptime im `/health`-JSON zu und lieferte fälschlich 100 % Blue. Die Nachmessung über CloudWatch ist die verlässliche Quelle.

![ECS-Cluster mit Service ms1-blue und ms1-green parallel (je 2/2 Tasks)](./img/p4-aws-varianten/01-ecs-services-blue-green.png)

![ALB-Listener: Default auf Blue, Regel Prio 10 leitet Header X-Variant: green auf Green (Vorab-Test)](./img/p4-aws-varianten/05-alb-listener-regeln.jpg)

![CloudWatch RequestCount pro Minute: Green erhält während des Canary 43 Anfragen](./img/p4-aws-varianten/04-cloudwatch-requestcount-canary.png)

## 4. Skalierbarkeit & Ausfallsicherheit

| Experiment | Ergebnis | Bewertung |
|---|---|---|
| **Horizontal skalieren 2 → 3 Tasks** (`desiredCount=3`) | 3 Tasks gesund nach **41 s**, verteilt auf us-east-1b, -1c und -1f | ms1 ist zustandslos (kein Session-State, Daten nur in der DB) → skaliert ohne Codeänderung, der ALB verteilt die Last automatisch |
| **Ausfall eines Tasks** (`stop-task` bei 3 Tasks) | 419 Anfragen, **0 Fehler**; ECS hat den Task automatisch ersetzt | Selbstheilung: der ALB nimmt den toten Task aus der Rotation, ECS startet Ersatz |
| **Ausfall der Datenbank** (RDS-Reboot, Single-AZ) | RDS nach 67 s wieder verfügbar. `GET /ortschaften`: **37 von 332 Anfragen HTTP 500, längster Ausfall 8.2 s**. `GET /health`: 341 Anfragen, 0 Fehler | Die DB ist der **Single Point of Failure**: Egal wie viele App-Tasks laufen, ohne DB scheitern alle fachlichen Anfragen |

**Folgerungen**

- Die App-Schicht ist durch Load Balancer + mehrere Tasks über mehrere AZs ausfallsicher. Der Engpass ist die einzelne Datenbank.
- **Lösung für Produktion:** Amazon RDS **Multi-AZ** (synchroner Standby in zweiter AZ, automatisches Failover typischerweise 60–120 s) plus automatische Backups/Point-in-Time-Recovery. In unserer EC2-Hauptlösung ist der Postgres-Container auf derselben VM sogar ein doppelter SPOF (VM und DB).
- **Health-Check-Lücke:** `/health` meldet «ok», obwohl die DB nicht erreichbar ist. Der ALB hat die Tasks deshalb zu Recht nicht ersetzt (ein Task-Neustart hätte nichts genützt), aber für Monitoring wäre ein zusätzlicher **Readiness-Check mit DB-Ping** (z. B. `/ready`) sinnvoll, damit ein DB-Ausfall sofort sichtbar wird.
- Nach dem Reboot erholt sich ms1 ohne Neustart, weil der `pg`-Pool neue Verbindungen aufbaut.

![Target Group m324p4-blue: 3 gesunde Targets in 3 Availability Zones nach Skalierung und Task-Ausfall](./img/p4-aws-varianten/03-target-group-3-tasks-3-azs.png)

## 5. Vergleich der Plattformen

| Kriterium | EC2 + Docker Compose (Hauptlösung, Account #1) | ECS Fargate + ALB (Test, Account #2) |
|---|---|---|
| Einrichtungsaufwand | Gering: 1 VM, Docker, `docker compose up` per SSH | Höher: VPC/Subnetze, 3 Security Groups, ALB, 2 Target Groups, Task-Definitionen, Services, Secrets |
| Betrieb / Pflege | VM-Updates, Docker-Updates, Disk selbst verwalten | Keine Server-Pflege (serverless), AWS ersetzt defekte Tasks automatisch |
| Kosten (Richtwert us-east-1) | 1× t3.small ≈ 0.02 $/h, Postgres im Container gratis | 2 Tasks ≈ 0.025 $/h + ALB ≈ 0.023 $/h + RDS ≈ 0.018 $/h → ca. 3× teurer |
| Skalierung | Manuell (`--scale`), begrenzt auf eine VM, Port-Konflikte | `desiredCount` ändern, Tasks verteilt auf mehrere AZs, ALB verteilt Last |
| Rollout ohne Downtime | Nur mit Zusatzaufwand (2. Container + Reverse-Proxy) | Eingebaut: Rolling, Blue/Green per Listener, Canary per Gewichtung |
| Rollback | Alten Tag neu deployen (`MS1_IMAGE_TAG`), kurzer Neustart | Listener auf alte Target Group zurück (Blue/Green) oder alte Task-Definition |
| Single Point of Failure | VM **und** DB-Container | Nur noch die DB (Single-AZ) → mit Multi-AZ RDS lösbar |

## 6. Fazit & Begründung unserer Wahl

**Für das Modul bleiben wir bei EC2 + Docker Compose (Account #1) als Hauptlösung.** Begründung:

1. **Aufwand & Learner-Lab-Grenzen:** Compose nutzt denselben Stack wie lokal, ein Host pro Umgebung genügt. ECS/ALB/RDS brauchten in unserem Test rund 15 zusätzliche AWS-Ressourcen und erfordern IAM-/Netzwerkwissen.
2. **Kosten:** Die Fargate-Variante ist mit ALB und RDS etwa 3× teurer; ALB und RDS kosten auch ohne Traffic weiter, was das Learner-Lab-Budget (50 $) schnell aufbraucht.
3. **Anforderungen:** Für P4 reichen ein reproduzierbares Deployment, ein Freigabe-Gate und ein dokumentierter Rollback. Der kurze Recreate-Unterbruch ist bei unserer Schul-Last akzeptabel.

**Wann würden wir wechseln?** Sobald echte Nutzer unterbruchfreie Deployments erwarten, würden wir auf **ECS Fargate mit Rolling-Updates als Standard** und **Blue/Green für riskante Releases** (Rollback in < 1 s) umstellen, die DB auf **RDS Multi-AZ** verschieben und Canary erst einsetzen, wenn genug Traffic und Metriken (Fehlerquote, Latenz) für eine aussagekräftige Auswertung vorhanden sind.

---

### Anhang: Rohdaten & Nachweise

![Messergebnisse in AWS CloudShell](./img/p4-aws-varianten/02-messergebnisse-cloudshell.png)

Alle Screenshots liegen in [`docs/img/p4-aws-varianten/`](./img/p4-aws-varianten/). Rohausgabe der Messskripte:

```text
### team#34 Messungen 2026-12-07 10:07 UTC  ALB=m324p4-alb-1047482872.us-east-1.elb.amazonaws.com
=== ROLLING (minimumHealthyPercent=100, maximumPercent=200)
Deploy-Dauer bis stabil: 221 s | Anfragen=1078 Fehler=0 (0.0%) laengster Ausfall=0.0s Codes={'200': 1078}
=== BLUE/GREEN (blue=sha-9d56077, green=sha-1d41a48)
Green bereitgestellt in 73 s (parallel zu Blue, noch ohne Traffic)
Vorab-Test Green per Header X-Variant (normale Nutzer weiter auf Blue): HTTP 200
Umschalten Blue->Green: API-Aufruf 0.7 s | Anfragen=97 Fehler=0 (0.0%) laengster Ausfall=0.0s Codes={'200': 97}
Rollback Green->Blue: API-Aufruf 0.7 s | Anfragen=97 Fehler=0 (0.0%) laengster Ausfall=0.0s Codes={'200': 97}
=== SKALIERUNG 2 -> 3 Tasks
3 Tasks gesund nach 41 s | gesunde Targets: 3
=== AUSFALL eines Tasks (stop-task)
Task gestoppt, ECS hat ersetzt | Anfragen=419 Fehler=0 (0.0%) laengster Ausfall=0.0s Codes={'200': 419}
=== DB-AUSFALL (RDS reboot) - GET /ortschaften vs. /health
RDS wieder verfuegbar nach 67 s
/ortschaften (braucht DB): Anfragen=332 Fehler=37 (11.1%) laengster Ausfall=8.2s Codes={'200': 295, '500': 37}
/health (ohne DB-Check):  Anfragen=341 Fehler=0 (0.0%) laengster Ausfall=0.0s Codes={'200': 341}
=== RECREATE (minimumHealthyPercent=0, maximumPercent=100, AZ-Rebalancing DISABLED)
Deploy-Dauer bis stabil: 212 s | Anfragen=1054 Fehler=476 (45.2%) laengster Ausfall=102.5s Codes={'200': 578, '503': 476}
=== CANARY 90/10 (Nachmessung, CloudWatch RequestCount) 600 Anfragen OK=600 Fehler=0 | Blue=557 (92.8%) Green=43 (7.2%)
```
