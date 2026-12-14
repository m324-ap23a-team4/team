# P4 – Continuous Delivery und Betrieb

Die Immobilienplattform von Team 4 besteht aus MS1 (Ortschaften), MS2 (Immobilien) und einer eigenen PostgreSQL-Datenbank pro Service und Umgebung. Die sieben Abschnitte dokumentieren die gewählte Architektur, den Betriebsablauf und die Abnahmen für [P4](https://gitlab.com/ch-tbz-it/Stud/m324/-/blob/nuy/Projekt/P4_Praxis_CD.md).

**Stand der Abnahme:** Der AWS-Workflow mit Compose-Datei und verpflichtendem Smoke-Test liegt auf `infra/main` ([Infra-PR #3](https://github.com/m324-ap23a-team4/infra/pull/3)). Beide AWS-Umgebungen (`Staging` & `Production`), das manuelle Production-Gate, die Smoke-Checks sowie der praktische Rollback und die Wiederherstellung auf Staging sind live verifiziert und unten dokumentiert.

## 1. Deployment-Repository und Hauptvariante

Das [Repository `infra`](https://github.com/m324-ap23a-team4/infra) hält die gemeinsame Compose-Konfiguration für MS1, MS2, deren Datenbanken, Netzwerk und Healthchecks sowie den Deploy-Workflow und das Runbook. Ops kann Änderungen am gesamten Stack in einem Pull Request prüfen. Die Service-Repos bleiben für Code, Tests und die Veröffentlichung ihrer Images zuständig.

Wir wählen zwei AWS-EC2-Instanzen mit je einer Elastic IP, je einen Host für Staging und Production. Die stabilen Adressen vereinfachen SSH-Zugriff und externe Healthchecks. Auf jedem Host startet Docker Compose v2 den vollständigen Stack. GitHub Actions überträgt die Compose-Datei und die Laufzeitkonfiguration über SSH, zieht die gewählten Images auf EC2 und wartet mit `docker compose up -d --wait` auf die Healthchecks. Der Ansatz nutzt unseren lokalen Compose-Stack als Grundlage und ist mit zwei Hosts im Learner Lab betreibbar.

**Build once, deploy many.** Die CI von [MS1](https://github.com/m324-ap23a-team4/ms1/actions) und [MS2](https://github.com/m324-ap23a-team4/ms2/actions) veröffentlicht die Images auf der GitHub Container Registry (GHCR). Ein Release besteht aus zwei expliziten Image-Tags, je einem `sha-<7>`-Tag pro Service. Der Suffix bezeichnet die ersten sieben Hexzeichen des jeweiligen Service-Commits. Production übernimmt das auf Staging geprüfte Tag-Paar. Auf EC2 findet kein Build statt. Die veröffentlichten Tags bleiben für Promotion und Rollback erhalten und werden nicht überschrieben. Für den Live-Nachweis erfassen wir zu jedem Tag auch den GHCR-Digest, damit die tatsächlich ausgelieferten Image-Inhalte nachvollziehbar sind.

## 2. Umgebungen, Freigabe und Parität

| Umgebung | Zweck und Daten | Auslieferung |
| --- | --- | --- |
| Dev | Lokale Entwicklung und Integration mit Testdaten auf dem eigenen Rechner | `infra/docker-compose.yml` baut die benachbarten Service-Checkouts. Lokale API- und DB-Ports sind an Loopback gebunden. |
| Staging | Abnahme des Releases auf eigener EC2-Instanz mit Testdaten, eigenen DB-Volumes und eigenen Secrets | Push auf `infra/main` startet automatisch den Job `deploy-staging`. Er löst `latest` je Service über die OCI-Commit-Revision zu einem `sha-<7>`-Tag auf und vergleicht die GHCR-Manifest-Digests. Für einen gezielten Lauf akzeptiert `workflow_dispatch` konkrete Tags. |
| Production | Betriebsumgebung auf separater EC2-Instanz mit eigenen Daten, Volumes und Secrets | Der Job `deploy-production` wartet auf erfolgreiches Staging und referenziert das GitHub Environment `production`. Dessen Regel **Required reviewers** hält den Job bis zur Freigabe an. Production verwendet die beiden Tag-Ausgaben des Staging-Jobs. |

Die Service-CI veröffentlicht die Images. Der automatische AWS-Deploy wird durch einen Push im Infra-Repo ausgelöst. Für manuelle Auslieferungen wird `main` als Workflow-Branch gewählt. Das Production-Gate ist eine Einstellung im Repository und muss zusätzlich zum Workflow eingerichtet sein. [GitHub-Dokumentation zu Deployment-Schutzregeln](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments)

Staging und Production verwenden dieselbe `docker-compose.prod.yml`, dieselben App-Images, PostgreSQL 16, dieselben internen Service-Adressen und Healthchecks sowie dieselben Deploy-Schritte. Hosts, Zugangsdaten, Datenbestand und Freigabe unterscheiden sich. In Dev bleiben Datenbankversion, Service-Namen und Aufbau der Laufzeitkonfiguration vergleichbar. Lokale Builds und Loopback-Ports unterstützen die Entwicklung. Staging übernimmt die integrierte Abnahme der GHCR-Images.

### Live-Nachweis zum Production-Gate

- **Staging → Production Gate verifiziert:** Im [Deploy-to-AWS-Run `47796686797`](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797) lief zuerst [`deploy-staging`](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797/job/146555557494) (50 s, grün). Danach pausierte [`deploy-production`](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797/job/146556070410) am Environment-Gate `production` (**Required reviewers:** `Lorisimbrogno`, `cedi254`), wurde manuell freigegeben und rollte exakt dieselben Image-Tags erfolgreich auf Production aus (34 s, grün).
- Bei reinen Staging-Testläufen ([`47799661254`](https://github.com/m324-ap23a-team4/infra/actions/runs/47799661254) und [`47799932039`](https://github.com/m324-ap23a-team4/infra/actions/runs/47799932039)) blieb Production wie vorgesehen blockiert bzw. wurde ohne Freigabe abgebrochen.

## 3. Konfiguration und Secret-Handling

Gemäss Twelve-Factor werden umgebungsspezifische Werte zur Laufzeit als Env-Variablen übergeben. Compose setzt für die Anwendungen unter anderem `DATABASE_URL`, für MS2 zusätzlich `MS1_URL=http://ms1:3000` und für beide Services `APP_VERSION` aus dem jeweiligen Image-Tag. Ins Repo gehört die Vorlage mit Beispielwerten. Echte Passwörter und Schlüssel bleiben ausserhalb von Git und Images. [Twelve-Factor – Konfiguration](https://12factor.net/de/config)

| GitHub Environment Secret | Verwendung je Umgebung |
| --- | --- |
| `SSH_HOST` | Zielhost für das SSH-Deployment |
| `SSH_USER` | Dedizierter Deploy-Benutzer |
| `SSH_PRIVATE_KEY` | Privater SSH-Schlüssel für den Zielhost |
| `MS1_DB_PASSWORD` | Passwort für die PostgreSQL-Instanz von MS1 |
| `MS2_DB_PASSWORD` | Passwort für die PostgreSQL-Instanz von MS2 |

`SSH_KNOWN_HOSTS` enthält den zuvor geprüften Host-Key und `DEPLOY_PUBLIC_HOST` die Adresse für externe Healthchecks. Beide sind Environment-Variablen. Der Workflow prüft den SSH-Host-Key strikt und schreibt die Laufzeitwerte auf EC2 in eine nur für den Deploy-Benutzer lesbare `.env`. Auf dem Runner liegt der private Schlüssel nur temporär vor. Secret-Werte bleiben aus Run-Logs und Screenshots.

**Least Privilege.** Staging und Production erhalten getrennte Zugänge. Jedes Datenbankpasswort gehört nur zum zugehörigen Service und dessen separater PostgreSQL-Instanz. Der Workflow hat auf Repository-Inhalte nur Leserechte. Für private GHCR-Pakete braucht der Staging-Job zum Auflösen von `latest` Paketzugriff für `infra`. EC2 benötigt für den Download einen separaten GHCR-Lesezugang. Der SSH-Benutzer ist dem Deployment vorbehalten. Sein Docker-Zugriff ist praktisch hostweit privilegiert, weshalb der Schlüssel wie ein Administratorzugang geschützt und bei Verdacht rotiert wird.

**AWS Security Group.** TCP 5432 und etwaige lokale DB-Mappings 5433/5434 bleiben für eingehenden Verkehr geschlossen. Die AWS-Compose-Datei veröffentlicht keine DB-Ports. PostgreSQL ist intern im Compose-Netz erreichbar. Eingehendes SSH wird auf die benötigten Deploy-Quellen beschränkt. Die API-Ports 3001/3002 müssen für die vorgesehenen Clients und für die externen Smoke-Checks des Runners erreichbar sein.

## 4. Plattformen, Rollout-Varianten und Ausfallsicherheit

| Plattform | Skalierung und Ausfallsicherheit | Betrieb im Projekt |
| --- | --- | --- |
| **EC2 mit Docker Compose** | Vertikale Skalierung durch eine grössere Instanz. Horizontale Skalierung über Hosts braucht zusätzliche Instanzen und Traffic-Verteilung. Fällt der jeweilige Host aus, fallen auf ihm beide APIs und beide DB-Instanzen aus. | Gewählt. Zwei getrennte Umgebungen, gemeinsame Compose-Konfiguration und überschaubarer Betriebsaufwand. Staging dient der Abnahme und übernimmt bei einem Production-Ausfall keinen Verkehr. |
| **AWS ECS Fargate** | Mehrere App-Tasks über Availability Zones und ein Load Balancer ermöglichen horizontale Skalierung und Ausfallschutz für die APIs. Die Datenbank braucht weiterhin eine eigene HA-Lösung, etwa RDS Multi-AZ. | AWS verwaltet die Compute-Hosts. Task-Definitionen, IAM, Netzwerke, Load Balancer und Datenbank erhöhen den Einrichtungsaufwand. |
| **Kubernetes / Docker Swarm** | Replikate auf mehreren Nodes ermöglichen Rolling Updates und Ersatz ausgefallener App-Instanzen. Host- und Zonenausfälle erfordern verteilte Nodes, einen stabilen Zugangspunkt und eine separate Strategie für persistente Daten. | Kubernetes bietet mehr Steuerungsmöglichkeiten für Rollouts und Autoscaling. Swarm ist näher am Docker-Stack. Beide benötigen einen Cluster und zusätzliche Betriebsarbeit gegenüber Compose. |

[ECS-Dokumentation zu Availability Zones](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/ecs-availability-zone-rebalancing.html) · [Kubernetes-Dokumentation zu Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/) · [Docker-Dokumentation zu Swarm Services](https://docs.docker.com/engine/swarm/how-swarm-mode-works/services/)

| Rollout | Funktionsweise | Eignung für P4 |
| --- | --- | --- |
| **Recreate** | Compose ersetzt geänderte Container. Der neue Container bindet denselben Host-Port. | Gewählt. Einfach auf einem Host. Der betroffene Dienst ist bis zum Start und zur Bereitschaft kurz unterbrochen. Images werden vorher gezogen. |
| **Rolling** | Ein Orchestrator ersetzt Replikate schrittweise und leitet Traffic nur an bereite Instanzen. | Braucht mehrere Replikate, freie Kapazität und einen Load Balancer oder gleichwertiges Routing. Alte und neue Version müssen mit demselben Schema und API-Vertrag zusammenarbeiten. |
| **Blue/Green** | Zwei getrennte App-Stacks laufen parallel. Nach Prüfung von Green schaltet der Router den gesamten Traffic um. | Schnelles Zurückschalten bei kompatiblem Datenbankschema. Braucht parallele Kapazität und einen umschaltbaren Traffic-Einstieg. Unser Staging ist eine eigene Abnahmeumgebung. |
| **Canary** | Ein kleiner Traffic-Anteil geht an die neue Version. Bei guten Fehlerquoten und Latenzen steigt der Anteil schrittweise. | Begrenzt die Auswirkungen auf Kundschaft. Braucht gewichtetes Routing, ausreichend Traffic und aussagekräftige Metriken. |

### Praktischer Test auf AWS-Account #2 (ECS Fargate, ALB, RDS)

Auf einem separaten Learner-Lab-Account haben wir unser publiziertes Image `ghcr.io/m324-ap23a-team4/ms1` (`sha-9d56077` als Blue, `sha-1d41a48` als Green) auf **ECS Fargate hinter einem Application Load Balancer** mit zwei Target Groups und **RDS PostgreSQL** betrieben. Eine Sonde fragte während jedes Experiments alle 0.2 s über den ALB ab. Aufbau, Methode, Screenshots und Rohdaten: [P4: AWS-Varianten & Rollout-Experimente](./p4-aws-varianten.md).

| Experiment | Fehler / längster Ausfall | Dauer |
| --- | --- | --- |
| Recreate (`min 0 % / max 100 %`) | 476 von 1054 Anfragen HTTP 503, **102.5 s Ausfall** | 212 s |
| Rolling (`min 100 % / max 200 %`) | **0 Fehler** | 221 s |
| Blue/Green (Listener-Umschaltung) | **0 Fehler**, Rollback ebenfalls 0 Fehler | Umschalten bzw. Rollback je **0.7 s** |
| Canary 90/10 (gewichteter Listener) | 0 Fehler, Green erhielt 43 von 600 Anfragen (7.2 %) | sofort umstellbar |
| Skalierung 2 → 3 Tasks | 3 gesunde Targets in 3 AZs | 41 s |
| Ausfall eines Tasks (`stop-task`) | **0 Fehler**, ECS ersetzt den Task selbst | – |
| RDS-Reboot (Single-AZ) | `/ortschaften` 37× HTTP 500, **8.2 s Ausfall**, `/health` blieb 200 | DB nach 67 s zurück |

**Erkenntnis:** Die zustandslosen App-Tasks skalieren und überstehen Ausfälle ohne Fehler. Single Point of Failure bleibt die Datenbank, Lösung wäre RDS Multi-AZ. `/health` prüft die DB nicht und meldet bei DB-Ausfall weiter «ok». Unsere Wahl bleibt EC2 + Compose wegen geringerem Aufwand und rund einem Drittel der Kosten. Bei Bedarf an unterbruchfreien Releases wäre ECS mit Rolling bzw. Blue/Green der nächste Schritt. [Aufgabe #34](https://github.com/m324-ap23a-team4/team/issues/34) **Status: erledigt.**

## 5. Live-Nachweis für Release, Smoke-Test und Betrieb

Nach dem Start der Container führt der Workflow automatisch `scripts/smoke-test.sh` vom Runner aus. Er übergibt den öffentlich erreichbaren Zielhost sowie die erwarteten Tags für MS1 und MS2. Das Skript prüft beide `GET /health`-Antworten auf HTTP 200, `status: ok`, die jeweilige Service-ID und die erwartete Version. Beide Services liefern `version` aus `APP_VERSION`, das Compose auf den jeweiligen `sha-<7>`-Tag setzt.

Der Smoke-Test prüft zusätzlich, ob MS1 bei `GET /ortschaften` ein JSON-Array liefert und MS2 beim Anlegen einer Immobilie mit unbekannter Ortschaft die erwartete Ablehnung durch MS1 verarbeitet. Dieser Test speichert keine Immobilie. Ein fehlendes Skript oder ein Testfehler lässt den Job fehlschlagen. Bei einem Staging-Fehler bleibt Production blockiert. [Smoke-Test in `infra`](https://github.com/m324-ap23a-team4/infra/blob/main/scripts/smoke-test.sh)

### Live-Nachweis zum GHCR-Artefakt und Deployment

- **MS1:** `ghcr.io/m324-ap23a-team4/ms1:sha-a0f0d7c` · Digest `sha256:dc0da6afa13c5ffdb947e0dddd42b6177725a723670bb35e76c73be1eb22a9b6` (aus [MS1 PR #10](https://github.com/m324-ap23a-team4/ms1/pull/10))
- **MS2:** `ghcr.io/m324-ap23a-team4/ms2:sha-8951e5a` · Digest `sha256:b8242d9133e6b6bc80150e8cfc409e72f6f96e1c212eff5ab85a263dd383b240` (aus [MS2 PR #8](https://github.com/m324-ap23a-team4/ms2/pull/8))
- **Deploy-Run (Staging & Production):** [Deploy to AWS `47796686797`](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797) (Infra-Commit `98dd2b1`, [Staging-Job](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797/job/146555557494), [Production-Job](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797/job/146556070410)). Beide EC2-Hosts ziehen exakt dieses Tag-Paar unverändert aus GHCR.

### Live-Nachweis zum automatischen Smoke-Test

- In [Deploy to AWS `47796686797`](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797) (Schritt `Deploy and verify from outside EC2`) prüfte `scripts/smoke-test.sh` direkt von aussen gegen `3.220.86.109` (Staging) und `3.218.165.71` (Production): `GET /health` inkl. `version` für `ms1` und `ms2`, `GET /ortschaften` (`200 []`) sowie `POST /immobilien` mit unbekannter UUID (`400`, ohne DB-Eintrag).
- Auch in den beiden Rollback-/Restore-Läufen ([`47799661254`](https://github.com/m324-ap23a-team4/infra/actions/runs/47799661254) und [`47799932039`](https://github.com/m324-ap23a-team4/infra/actions/runs/47799932039)) bestand `scripts/smoke-test.sh` alle Prüfungen.

### Live-Nachweis zur Versionsausgabe von `/health`

Geprüft am 14.12.2026 um 08:45 UTC gegen beide laufenden AWS-Instanzen:

```json
// Staging http://3.220.86.109:3001/health & :3002/health
{"status":"ok","service":"ms1","version":"sha-a0f0d7c","uptime":2984.686622321,"timestamp":"2026-12-14T08:45:46.312Z"}
{"status":"ok","service":"ms2","version":"sha-8951e5a"}

// Production http://3.218.165.71:3001/health & :3002/health
{"status":"ok","service":"ms1","version":"sha-a0f0d7c","uptime":2983.302948308,"timestamp":"2026-12-14T08:45:47.123Z"}
{"status":"ok","service":"ms2","version":"sha-8951e5a"}
```

### Live-Nachweis zu Logs und Monitoring

Geprüft am 14.12.2026 auf beiden EC2-Hosts in `~/m324-deploy`:

```text
=== AWS Staging (3.220.86.109) ===
NAME                   IMAGE                                      STATUS
m324-deploy-db-ms1-1   postgres:16-alpine                         Up 49 minutes (healthy)
m324-deploy-db-ms2-1   postgres:16-alpine                         Up 49 minutes (healthy)
m324-deploy-ms1-1      ghcr.io/m324-ap23a-team4/ms1:sha-a0f0d7c   Up 49 minutes (healthy)
m324-deploy-ms2-1      ghcr.io/m324-ap23a-team4/ms2:sha-8951e5a   Up 49 minutes (healthy)
ms1-1  | MS1 hört auf Port 3000
ms2-1  | MS2 hört auf Port 3000

=== AWS Production (3.218.165.71) ===
NAME                   IMAGE                                      STATUS
m324-deploy-db-ms1-1   postgres:16-alpine                         Up 49 minutes (healthy)
m324-deploy-db-ms2-1   postgres:16-alpine                         Up 49 minutes (healthy)
m324-deploy-ms1-1      ghcr.io/m324-ap23a-team4/ms1:sha-a0f0d7c   Up 49 minutes (healthy)
m324-deploy-ms2-1      ghcr.io/m324-ap23a-team4/ms2:sha-8951e5a   Up 49 minutes (healthy)
ms1-1  | MS1 hört auf Port 3000
ms2-1  | MS2 hört auf Port 3000
```

Nach dem Deploy sind Compose-Healthchecks, der externe Smoke-Test und Containerlogs die vorgesehenen Betriebssignale. Auf dem Zielhost im Verzeichnis `~/m324-deploy` liefern diese Befehle Status und letzte Meldungen.

```sh
docker compose -f docker-compose.prod.yml ps
docker compose -f docker-compose.prod.yml logs --tail=100 ms1 ms2 db-ms1 db-ms2
```

Die Checks zeigen Erreichbarkeit und Containerzustand zum Prüfzeitpunkt. Eine kontinuierliche Alarmierung wird ergänzend im Zusatzauftrag `Z3` aufgebaut.

## 6. Rollback-Strategie und praktischer Nachweis

1. Das aktuell laufende Tag-Paar über `/health` und die Deployment-Summary erfassen. Das letzte erfolgreich validierte Paar aus einem früheren Run auswählen und prüfen, ob beide Images in GHCR verfügbar und mit dem aktuellen Schema kompatibel sind. Beide Images müssen auf `/health` ein `version`-Feld liefern, damit der verpflichtende Smoke-Test das Paar akzeptiert.
2. In `infra` unter **Actions → Deploy to AWS → Run workflow** den Branch `main` wählen. Per `workflow_dispatch` die vorherigen `sha-<7>`-Tags in `ms1_image_tag` und `ms2_image_tag` angeben. Der Workflow zieht die publizierten Images und durchläuft wieder Staging, Smoke-Test und die reguläre Production-Freigabe.
3. Nach der Freigabe auf Production beide Health-Antworten, den Smoke-Test und die Containerlogs kontrollieren. Ein späterer Push auf `infra/main` löst `latest` wieder auf. Vor dem nächsten automatischen Lauf prüfen, welche Versionen die Registry unter `latest` führt.

**Grenzen beim Datenbankschema.** Ein Image-Rollback übernimmt die bestehenden PostgreSQL-Volumes samt Schema und Daten. Für Schemaänderungen verwenden wir **Expand & Contract**. Zuerst ergänzen wir das Schema rückwärtskompatibel, etwa um eine neue Spalte. Danach befüllen wir sie und halten während der Übergangszeit beide Datenpfade kompatibel. Erst wenn die alte Anwendungsversion aus dem Rollback-Fenster fällt, entfernen wir die alte Spalte. Nach einer bereits ausgeführten destruktiven Migration kann ein kompatibler Fix per Roll-forward oder ein Restore nötig werden. Bei einem Restore können neuere Schreibvorgänge verloren gehen.

### Live-Nachweis zum praktischen Rollback

- **Ausgangsstand vor dem Test:** Staging (`3.220.86.109`) lief auf `ms1:sha-a0f0d7c` und `ms2:sha-8951e5a` ([Run `47796686797`](https://github.com/m324-ap23a-team4/infra/actions/runs/47796686797)), dazu wurden die Folgetags `ms1:sha-08d8902` ([PR #11](https://github.com/m324-ap23a-team4/ms1/pull/11)) und `ms2:sha-d3cf6ee` ([PR #9](https://github.com/m324-ap23a-team4/ms2/pull/9)) in GHCR publiziert.
- **Testlauf 1 (neues Paar auf Staging):** Per `workflow_dispatch` wurde im [Run `47799661254`](https://github.com/m324-ap23a-team4/infra/actions/runs/47799661254) auf Staging umgeschaltet (`deploy-staging`: **success**, `scripts/smoke-test.sh` grün; `deploy-production` bewusst ohne Freigabe beendet).
- **Testlauf 2 (Rollback zurück auf `sha-a0f0d7c` & `sha-8951e5a`):** Per `workflow_dispatch` wurden im [Run `47799932039`](https://github.com/m324-ap23a-team4/infra/actions/runs/47799932039) auf Staging exakt die vorherigen Tags `sha-a0f0d7c` und `sha-8951e5a` wiederhergestellt (`deploy-staging`: **success**, `scripts/smoke-test.sh` grün; `deploy-production` als Probelauf auf Staging bewusst abgebrochen).
- **Ergebnis:** `/health` auf Staging (`3.220.86.109`) lieferte danach wieder `version: "sha-a0f0d7c"` (`ms1`) und `version: "sha-8951e5a"` (`ms2`). Production (`3.218.165.71`) blieb während der gesamten Staging-Übung unberührt auf `sha-a0f0d7c` / `sha-8951e5a`.

## 7. Offene Betriebsrisiken und Gegenmassnahmen

| Offenes Risiko | Auswirkung | Gegenmassnahme |
| --- | --- | --- |
| Single-Node-PostgreSQL auf EC2 je Service und Umgebung, ohne RDS Multi-AZ und ohne Offsite-Backup | Die benannten Volumes überstehen Containerwechsel. Bei Host- oder Volume-Verlust drohen Ausfall und Datenverlust. | Regelmässige verschlüsselte Backups ausserhalb der Instanz speichern und Restores testen. Für höheren Verfügbarkeitsbedarf RDS Multi-AZ mit Backups und Wiederherstellung auf einen Zeitpunkt einsetzen. Diese Massnahmen sind offen. |
| Kurzer Recreate-Unterbruch ohne Load Balancer | Beim Austausch eines App-Containers können Anfragen fehlschlagen. Bei Startproblemen dauert der Unterbruch länger. | Images vorab ziehen, Healthchecks und Smoke-Test beobachten sowie Deployments in ein Wartungsfenster legen. Bei strengeren Verfügbarkeitszielen mehrere Replikate, Load Balancer und Rolling Update einführen. |
| Vier-Stunden-Timer im AWS Learner Lab | Läuft die Lab-Session ab, können Hosts und Deploy-Zugriffe ausfallen. Eine Elastic IP hält den Zielhost erreichbar, solange die Instanz in Betrieb und die Adresse zugeordnet ist. | Vor Deploy und Rollback die Restlaufzeit prüfen, Demo und Abnahme in ein aktives Lab-Fenster legen und Zeit für die Freigabe einplanen. Nach einem Neustart Instanzstatus, Elastic-IP-Zuordnung und beide Health-Endpunkte prüfen. |
