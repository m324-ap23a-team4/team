# P3: Continuous Integration, Teststufen & Container-Artefakte

> **Modul:** M324 – DevOps Prozesse mit Tools unterstützen (Team 4: Immobilienplattform)  
> **Verantwortung P3 Teil A (Build, Tests & Varianten):** Andrin Ruegg (Lead, `#10`/`#14`), Karol Jakub (Integrationstests, `#15`), Marvin Kropf  
> **Verantwortung P3 Teil B (Artefakte & GHCR):** Cedric Fischer (`ms1`, `#16`), Loris Imbrogno (`ms2` & P4-Übergabe, `#17`)

---

## 1. Übersicht der Gesamt-Pipeline (`ms1` & `ms2`)

Beide Microservices folgen dem Prinzip **Trunk-based Development** mit kurzlebigen Feature-Branches, verpflichtenden Pull-Request-Reviews und geschütztem `main`-Branch (`Branch Protection`):

```text
  Pull Request ─┬─► [ ci.yml: verify ] ──► [ docker-build-check (nur ms2) ] ──► Merge-Freigabe (kein Push nach GHCR)
                │     (npm ci, lint, build, unit-test)
                └─► [ integration.yml: integration ]
                      (echte PostgreSQL 16 + echter HTTP-Call MS2 -> MS1)

  Push auf main ─┬─► [ ci.yml: verify ] ──────────────────────────────────────► [ publish (ms1) / publish-ghcr (ms2) ]
                 │     (muss grün sein!)                                         (Build & Push nach ghcr.io
                 └─► [ integration.yml: integration ]                             nur aus main: sha-<7>, latest & Digest)
```

---

## 2. Teil A: Build, Continuous Testing & Pipeline-Varianten

### 2.1 Trigger, Fail-Fast & verifizierte Pipeline-Läufe (`#10`)
- **`pull_request`:** Prüft jede Änderung vor dem Merge nach `main` (`verify` + `integration`; in `ms2` zusätzlich `docker-build-check`).
- **`push` auf `main`:** Führt die Prüfungen erneut auf dem integrierten Stand aus und gibt ausschliesslich auf `main` nach Erfolg (`needs: verify`) den Artefakt-Publish frei (kein Publish von Commits ausserhalb von `main`).
- **`workflow_dispatch`:** Erlaubt der Lehrperson und dem Team jederzeit einen manuellen Pipeline-Start direkt über GitHub Actions.
- **`concurrency` (`cancel-in-progress: true`):** Bricht veraltete Läufe bei schnellen Folge-Commits auf demselben Branch sofort ab.

#### Nachweis: Grüne Läufe & absichtlich roter Fail-Fast-Test (30.11.2026)
| Repository | Pull Request | GitHub-Actions-Lauf | Dauer | Ergebnis |
|---|---|---|---:|---|
| `ms1` | [PR #5](https://github.com/m324-ap23a-team4/ms1/pull/5) | [Roter Lauf mit absichtlich fehlschlagendem Unit-Test](https://github.com/m324-ap23a-team4/ms1/actions/runs/46380283354/job/141717470175) | 14 s | ❌ `Run Unit Tests` schlägt fehl → Merge blockiert |
| `ms1` | [PR #5](https://github.com/m324-ap23a-team4/ms1/pull/5) | [Grüner Lauf nach Entfernen des Testfehlers (`b13773d`)](https://github.com/m324-ap23a-team4/ms1/actions/runs/46386299930/job/141737383937) | 17 s | ✅ Grün |
| `ms2` | [PR #3](https://github.com/m324-ap23a-team4/ms2/pull/3) | [Grüner Lauf (`verify`)](https://github.com/m324-ap23a-team4/ms2/actions/runs/46380188639/job/141717164726) | 17 s | ✅ Grün |

---

### 2.2 Teststufen: Unit-Tests vs. Integrationstests (`#15`)

Wir trennen zwei automatisierte Teststufen sauber voneinander (siehe auch Testpyramide in [api-spezifikation.md](./api-spezifikation.md)); in `ms2` ergänzt ein PR-Dry-Run (`docker-build-check`) die Prüfung des Multi-Stage-Dockerfiles:

| Merkmal | **Unit-Tests (P2)** | **Integrationstests (P3-A3)** | **Container-Build-Check (nur `ms2`)** |
|---|---|---|---|
| **Befehl / Action** | `npm test` | `npm run test:integration` | `docker/build-push-action` (`push: false`) |
| **Ordner / Datei** | `test/` | `test-integration/` | `Dockerfile` |
| **Datenbank** | keine (Fake-/In-Memory-Repository) | echte PostgreSQL 16 (`postgres:16-alpine`) | keine |
| **MS2 → MS1** | gemockt (`fetch`-Mock liefert 200/404) | echter HTTP-Call an laufenden `ms1` | – |
| **Dauer** | Millisekunden | wenige Sekunden (inkl. DB-Start in CI) | ~20–30 s (mit GHA-Layer-Cache) |
| **Prüft** | Validierung & Geschäftslogik pro Endpunkt | SQL-Queries, `UNIQUE`-Constraints, Service-Zusammenspiel | Multi-Stage-Image baut im PR fehlerfrei |
| **CI-Workflow** | `ci.yml` (Job `verify`, `ms1` & `ms2`) | `integration.yml` (Job `integration`, `ms1` & `ms2`) | `ci.yml` (Job `docker-build-check`, nur `ms2`) |

#### Abdeckung der Integrationstests
- **`ms1` (gegen `db-ms1`, [Run `46384818216`](https://github.com/m324-ap23a-team4/ms1/actions/runs/46384818216)):**
  - `POST /ortschaften` → `201`, Zeile steht real in PostgreSQL, `GET /ortschaften/:id` und `GET /ortschaften` liefern sie zurück.
  - Doppelte PLZ → `400` über den echten `UNIQUE`-Constraint in PostgreSQL.
  - Unbekannte ID → `404` (genau der Status, den `ms2` auswertet).
  - Leere Tabelle → `[]`.
- **`ms2` (gegen echt laufenden `ms1` + `db-ms2`, [Run `46384829854`](https://github.com/m324-ap23a-team4/ms2/actions/runs/46384829854)):**
  - *Happy Path:* Ortschaft wird über die echte MS1-API erfasst → `POST /immobilien` → `201` und Zeile steht in `db-ms2`.
  - *Sad Path:* Unbekannte `ortschaftId` → `ms1` antwortet `404` → `ms2` antwortet `400`, nichts wird in `db-ms2` gespeichert.
  - `ms2` greift dabei **nie** auf `db-ms1` zu (*Database-per-Service*).

#### Ausführung in GitHub Actions & Daten-Isolation
- `integration.yml` startet `services: postgres:16-alpine` mit Healthcheck (`pg_isready`) auf den Compose-Ports (`db-ms1: 5433`, `db-ms2: 5434`).
- In `ms2` checkt der Job zusätzlich `ms1` (`main`) aus, baut und startet ihn gegen `db-ms1` und wartet auf `GET /health`, bevor die Tests starten.
- **Isolation:** Jeder Testlauf legt ein eigenes PostgreSQL-Schema (`it_<zufall>`) an und räumt es mit `DROP SCHEMA ... CASCADE` am Ende wieder auf.
- **Umgebungsvariablen:** `TEST_DATABASE_URL` überschreibt die Datenbankverbindung (Standard in `ms1`: `postgres://postgres:postgres@localhost:5433/postgres`, Standard in `ms2`: `postgres://postgres:postgres@localhost:5434/postgres`). In `ms2` steuert zusätzlich `MS1_URL` die Adresse des Ortschaften-Service (Standard: `http://localhost:3001`).
- **Lokal ausführen:**
  ```bash
  # Test-Datenbanken starten (Ports wie in Docker Compose)
  docker run -d --name it-db-ms1 -p 5433:5432 -e POSTGRES_PASSWORD=postgres postgres:16-alpine
  docker run -d --name it-db-ms2 -p 5434:5432 -e POSTGRES_PASSWORD=postgres postgres:16-alpine

  # In ms1:
  npm run test:integration

  # Für ms2 – zuerst in einem zweiten Terminal im ms1-Repo MS1 starten:
  DATABASE_URL=postgres://postgres:postgres@localhost:5433/postgres PORT=3001 npm run dev

  # Danach im ersten Terminal im ms2-Repo die Integrationstests starten:
  npm run test:integration
  ```

---

### 2.3 Pipeline-Varianten: Single-Job vs. Parallel-Jobs (Ticket [#14](https://github.com/m324-ap23a-team4/team/issues/14))

Beide Varianten liefen am 30.11.2026 real in GitHub Actions, im Repo `ms1` auf dem Test-Branch [`ci/varianten-vergleich`](https://github.com/m324-ap23a-team4/ms1/tree/ci/varianten-vergleich). Jeder Push startete **beide Varianten gleichzeitig** auf demselben Commit, damit die Bedingungen identisch sind.

| | **Variante A: Single-Job** | **Variante B: Parallel-Jobs** |
|---|---|---|
| Aufbau | 1 Job: `npm ci` → `lint` → `build` → `unit-test` nacheinander (wie unser `verify`) | 3 Jobs: `lint` und `unit-test` **parallel**, danach `build` (`needs: [lint, unit-test]`) |
| Workflow | [`variante-a-single-job.yml`](https://github.com/m324-ap23a-team4/ms1/blob/ci/varianten-vergleich/.github/workflows/variante-a-single-job.yml) | [`variante-b-parallel-jobs.yml`](https://github.com/m324-ap23a-team4/ms1/blob/ci/varianten-vergleich/.github/workflows/variante-b-parallel-jobs.yml) |

#### Messung (5 grüne Läufe pro Variante)

| Lauf | Commit | A: Dauer | A: Runner-Zeit | B: Dauer | B: Runner-Zeit |
|---|---|---|---|---|---|
| 1 (ohne npm-Cache) | `aee47de` | [16 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46388705276) | 13 s | [33 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46388705399) | 42 s |
| 2 | `f126dfd` | [16 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46388815320) | 14 s | [36 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46388815394) | 42 s |
| 3 | `bc7e141` | [19 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46388949504) | 17 s | [34 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46388949496) | 41 s |
| 4 | `5db1c41` | [21 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46389071854) | 18 s | [33 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46389071982) | 39 s |
| 6 | `cd18ab9` | [21 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46389268412) | 18 s | [28 s](https://github.com/m324-ap23a-team4/ms1/actions/runs/46389268356) | 34 s |
| **Mittelwert** | | **18,6 s** | **16,0 s** | **32,8 s** | **39,6 s** |

- **Dauer** = Zeit vom Start des Laufs bis das Ergebnis da ist (Wartezeit am PR).
- **Runner-Zeit** = Summe der Laufzeiten aller Jobs (verbrauchtes Kontingent an Runner-Minuten).

#### Fehlerlauf (Lauf 5): absichtlicher Typfehler **und** fehlschlagender Test

| | Variante A: Single-Job | Variante B: Parallel-Jobs |
|---|---|---|
| Lauf | [16 s, rot](https://github.com/m324-ap23a-team4/ms1/actions/runs/46389197300) | [15 s, rot](https://github.com/m324-ap23a-team4/ms1/actions/runs/46389197309) |
| Gemeldete Fehler | nur `lint` (`TS2322`). `build` und `unit-test` werden **übersprungen**, der Testfehler bleibt unsichtbar. | `lint` (`TS2322`) **und** `unit-test` (1 von 12 Tests rot) gleichzeitig. `build` übersprungen. |

#### Auswertung

| Kriterium | A: Single-Job | B: Parallel-Jobs |
|---|---|---|
| Laufzeit bis Ergebnis | ✅ ~19 s | ❌ ~33 s (fast doppelt so lang) |
| Runner-Minuten | ✅ ~16 s | ❌ ~40 s (2,5×) |
| Fehlerübersicht | ❌ nur der erste Fehler sichtbar | ✅ alle Fehler auf einmal |
| Fail Fast | ✅ bricht beim ersten Fehler ab | ✅ `build` startet nur, wenn `lint` und `unit-test` grün sind |
| npm-Cache | Kaum Wirkung bei uns: `npm ci` dauert ohne Cache 0,9 s, mit Cache-Treffer 0,7 s (nur 96 Pakete) | gleich, aber `npm ci` läuft in jedem Job einzeln |

**Warum B langsamer ist:** Jeder Job startet eine eigene VM und führt Checkout, Node-Setup und `npm ci` neu aus (gemessen 7–10 s pro Job plus VM-Start). Unsere eigentlichen Prüfungen dauern nur wenige Sekunden (`lint` 1–3 s, `build` 2 s, `unit-test` 1 s). Der Overhead frisst den Parallelisierungs-Gewinn mehrfach auf, und `build` muss zusätzlich auf beide Jobs warten.

#### Entscheid

Wir bleiben bei **Variante A (Single-Job `verify`)**: Sie liefert das Ergebnis fast doppelt so schnell und braucht 2,5× weniger Runner-Minuten. Parallele Jobs lohnen sich erst, wenn einzelne Schritte deutlich länger dauern als der Job-Overhead. Genau dort setzen wir Parallelisierung bereits gezielt ein: Die Integrationstests (PostgreSQL-Service, MS1-Start) laufen in einem **eigenen Workflow `integration` parallel zu `verify`** (Ticket #15).

Den Nachteil von A (nur der erste Fehler ist sichtbar) können wir bei Bedarf ohne zweiten Job lösen, indem der Test-Schritt `if: ${{ !cancelled() }}` erhält und so auch nach einem Lint-Fehler ausgeführt wird.

---

## 3. Teil B: Versionierte Artefakte & Artefakt-Repository (`#16` & `#17`)

### 3.1 Unterscheidung: Sourcecode vs. Build-Artefakt vs. Deployment-Artefakt
- **Sourcecode:** TypeScript-Dateien (`src/*.ts`), Tests (`test/*.ts`) und Konfiguration im Git-Repository. Nicht direkt auf einer Produktionsumgebung ausführbar.
- **Build-Artefakt (intern):** Durch `npm run build` erzeugtes JavaScript (`dist/*.js`) innerhalb der ersten Stage (`AS build`) des Multi-Stage-Dockerfiles.
- **Deployment-Artefakt (publiziert):** Das fertige, unveränderliche (**immutable**) OCI-Container-Image auf Basis `node:20-alpine` (enthält nur `dist/`, Produktions-Dependencies via `npm ci --omit=dev` und Node.js, ausgeführt als unprivilegierter User `node`). So kann exakt derselbe Build lokal wie auch beim Deployment verwendet werden.

### 3.2 Wahl und Begründung des Artefakt-Repositories
Wir haben drei Optionen evaluiert und uns für die **GitHub Container Registry (GHCR – `ghcr.io`)** entschieden:

| Option | Vorteile | Nachteile | Entscheid |
|---|---|---|---|
| **GitHub Container Registry (`ghcr.io`)** | Gehört zur selben GitHub-Organisation (`m324-ap23a-team4`); Authentifizierung direkt mit dem kurzlebigen Workflow-Token (`GITHUB_TOKEN`) ohne externe Passwörter; keine strengen Pull-Rate-Limits; feingranulare Paket-Rechte. | An GitHub gekoppelt. | **Gewählt** |
| **Docker Hub** | Bekannte Standard-Registry in Docker CLI. | Erfordert separaten Team-Account + langlebige Access Tokens in GitHub Secrets; enge Pull-Rate-Limits. | Verworfen |
| **npm Registry** | Schlank für reine JS/TS-Bibliotheken. | Kein vollständiges Laufzeit-Artefakt (Node-Version & OS-Umgebung auf Zielserver nicht gekapselt). | Verworfen |

**Publizierte Container-Artefakte:**
- **MS1 (Ortschaften):** `ghcr.io/m324-ap23a-team4/ms1` ([MS1 CI-Workflow](https://github.com/m324-ap23a-team4/ms1/actions/workflows/ci.yml) · [GHCR-Paket `ms1`](https://github.com/orgs/m324-ap23a-team4/packages/container/package/ms1))
- **MS2 (Immobilien):** `ghcr.io/m324-ap23a-team4/ms2` ([MS2 CI-Workflow](https://github.com/m324-ap23a-team4/ms2/actions/workflows/ci.yml) · [GHCR-Paket `ms2`](https://github.com/orgs/m324-ap23a-team4/packages/container/package/ms2))

### 3.3 Workflow-Integration, Versionierung & Tags
In beiden Repositories startet der Publish-Job (`publish` in `ms1`, `publish-ghcr` in `ms2`) **ausschliesslich nach erfolgreichem `verify`-Job (`needs: verify`)** und **ausschliesslich für `refs/heads/main`** (Trunk-based Development – kein Publish von Commits ausserhalb von `main`). Bei Pull Requests wird `publish` übersprungen (`ms1` führt im PR `verify` aus, `ms2` führt im PR `verify` + den `docker-build-check` Dry-Run ohne Push aus).

Beide Services verwenden ein einheitliches, rückverfolgbares Tagging-Schema:

| Referenz / Tag | Beispiel (`ms1` / `ms2`) | Verwendung |
|---|---|---|
| **`sha-<7 Zeichen>`** | `ghcr.io/m324-ap23a-team4/ms1:sha-2fc3e7b`<br>`ghcr.io/m324-ap23a-team4/ms2:sha-6fd484c` | **Unveränderlicher Primär-Tag:** Ordnet jedes Image exakt einem `main`-Commit zu. Grundlage für reproduzierbare Deployments und Rollbacks in P4. |
| **`1.0.<run>`** *(in `ms2`)* | `ghcr.io/m324-ap23a-team4/ms2:1.0.12` | Fortlaufende Build-Version pro `main`-Pipeline-Durchlauf (`flavor: latest=false` hält `latest` strikt auf `main`). |
| **`latest`** | `ghcr.io/m324-ap23a-team4/ms1:latest` | Zeigt immer auf den zuletzt erfolgreich von `main` publizierten Build. |
| **`sha256:<digest>`** | `ghcr.io/m324-ap23a-team4/ms1@sha256:...` | Kryptografischer OCI-Digest, referenziert den exakten Image-Inhalt unveränderlich. |

Zusätzlich setzen beide Pipelines **OCI-Image-Labels** (`org.opencontainers.image.source` und `org.opencontainers.image.revision`), die das Paket in GitHub automatisch mit Repository und Commit verknüpfen.

### 3.4 Zugriffsrechte & Secret-Handling (Least Privilege)
1. **Kein statisches Secret im Repository:** Der Login bei `ghcr.io` erfolgt ausschliesslich über `${{ secrets.GITHUB_TOKEN }}` (in `ms1` via `--password-stdin` und `persist-credentials: false`, in `ms2` via `docker/login-action@v3`). Das Token gilt nur für die Dauer des Laufs.
2. **Minimale Berechtigungen pro Job:**
   - Standardmässig erhalten alle Jobs nur `contents: read`.
   - Ausschliesslich der `publish`-Job erhält `packages: write`. Pull Requests erhalten niemals Schreibrechte auf GHCR.
3. **Paket-Zugriffseinstellungen:** Für bestehende GHCR-Pakete hat das jeweilige Service-Repository (`ms1` bzw. `ms2`) in den Actions-Paket-Einstellungen Schreibzugriff; Organisationsmitglieder (inkl. Lehrperson) haben vollen Einblick.

### 3.5 Nachweis der publizierten Artefakte
- **Organisations-Übersicht aller Pakete:** [github.com/orgs/m324-ap23a-team4/packages](https://github.com/orgs/m324-ap23a-team4/packages)
- **Nachweis im Pipeline-Log:** Nach jedem Merge auf `main` gibt **MS1** im Schritt `Build and publish MS1` und **MS2** direkt in der **GitHub Actions Job Summary (`$GITHUB_STEP_SUMMARY`)** den exakten `sha-<7>`-Tag, `latest` sowie den `sha256`-Digest aus *(konkrete Run-Links des ersten `main`-Publishes werden unmittelbar nach dem Merge von `ms1#7` und `ms2#5` hier ergänzt)*.

---

## 4. Übergabe & Verwendung der Artefakte in P4 (Continuous Delivery & Deployment)

In **P4** gilt strikt **„Build once, deploy anywhere“**: Auf der Zielumgebung liegt **kein Applikations-Sourcecode** (`ms1/`, `ms2/`) mehr und es wird dort **kein `docker compose build`** ausgeführt.

### Vergleich: Lokales Compose (`infra/docker-compose.yml`) vs. P4-Deployment (`docker-compose.prod.yml`)
- **Lokal (Entwicklung, Ticket `#7`):** Baut aus den Nachbarordnern (`build: ../ms1`, `build: ../ms2`).
- **Zielumgebung (P4):** Vollständige, eigenständig lauffähige Compose-Referenz inkl. PostgreSQL-Datenbanken, Healthchecks, Volumes und Netzwerk `immo-net`, die ausschliesslich die versionierten Images aus GHCR über explizite `sha-<7>`-Tags zieht:

```yaml
# Vollständige Referenz-Konfiguration für P4 (docker-compose.prod.yml im Repo infra)
x-http-healthcheck: &http-healthcheck
  test: ["CMD", "node", "-e", "fetch('http://127.0.0.1:3000/health').then(r => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]
  interval: 5s
  timeout: 3s
  retries: 12

x-postgres-healthcheck: &postgres-healthcheck
  test: ["CMD-SHELL", "pg_isready -h 127.0.0.1 -U \"$$POSTGRES_USER\" -d \"$$POSTGRES_DB\""]
  interval: 5s
  timeout: 3s
  retries: 12

services:
  ms1:
    image: ghcr.io/m324-ap23a-team4/ms1:${MS1_IMAGE_TAG:?MS1_IMAGE_TAG muss gesetzt sein}
    restart: unless-stopped
    ports:
      - "3001:3000"
    environment:
      DATABASE_URL: postgresql://ms1:${MS1_DB_PASSWORD:?Set MS1_DB_PASSWORD in .env}@db-ms1:5432/ms1
    depends_on:
      db-ms1:
        condition: service_healthy
    healthcheck: *http-healthcheck
    networks:
      - immo-net

  db-ms1:
    image: postgres:16-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: ms1
      POSTGRES_DB: ms1
      POSTGRES_PASSWORD: ${MS1_DB_PASSWORD:?Set MS1_DB_PASSWORD in .env}
    volumes:
      - db_ms1_data:/var/lib/postgresql/data
    healthcheck: *postgres-healthcheck
    networks:
      - immo-net

  ms2:
    image: ghcr.io/m324-ap23a-team4/ms2:${MS2_IMAGE_TAG:?MS2_IMAGE_TAG muss gesetzt sein}
    restart: unless-stopped
    ports:
      - "3002:3000"
    environment:
      DATABASE_URL: postgresql://ms2:${MS2_DB_PASSWORD:?Set MS2_DB_PASSWORD in .env}@db-ms2:5432/ms2
      MS1_URL: http://ms1:3000
    depends_on:
      db-ms2:
        condition: service_healthy
      ms1:
        condition: service_healthy
    healthcheck: *http-healthcheck
    networks:
      - immo-net

  db-ms2:
    image: postgres:16-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: ms2
      POSTGRES_DB: ms2
      POSTGRES_PASSWORD: ${MS2_DB_PASSWORD:?Set MS2_DB_PASSWORD in .env}
    volumes:
      - db_ms2_data:/var/lib/postgresql/data
    healthcheck: *postgres-healthcheck
    networks:
      - immo-net

volumes:
  db_ms1_data:
  db_ms2_data:

networks:
  immo-net:
    driver: bridge
```

### Rollout, Smoke-Test & Rollback in P4:
1. **Rollout:** Die CD-Pipeline übergibt die exakten Commit-Tags aus P3 (`MS1_IMAGE_TAG=sha-<commit>`, `MS2_IMAGE_TAG=sha-<commit>`) und startet die Container per `docker compose -f docker-compose.prod.yml pull && docker compose -f docker-compose.prod.yml up -d --wait`.
2. **Smoke-Test:** Unmittelbar nach dem Start prüft die Pipeline `GET /health` auf beiden Ports (`HTTP 200 OK`).
3. **Schnelles Rollback (< 15 s):** Schlägt der Smoke-Test fehl, wird kein neuer Build benötigt – das Deployment setzt das Tag auf das vorherige funktionierende `sha-<alt>`-Image aus GHCR zurück und startet den Dienst neu.
