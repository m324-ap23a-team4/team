# P3: Continuous Integration, Teststufen & Container-Artefakte

> **Modul:** M324 – DevOps Prozesse mit Tools unterstützen (Team 4: Immobilienplattform)  
> **Verantwortung P3 Teil A (Build, Tests & Varianten):** Andrin Ruegg (Lead, `#10`/`#14`), Karol Jakub (Integrationstests, `#15`), Marvin Kropf  
> **Verantwortung P3 Teil B (Artefakte & GHCR):** Cedric Fischer (`ms1`, `#16`), Loris Imbrogno (`ms2` & P4-Übergabe, `#17`)

---

## 1. Übersicht der Gesamt-Pipeline (`ms1` & `ms2`)

Beide Microservices folgen dem Prinzip **Trunk-based Development** mit kurzlebigen Feature-Branches, verpflichtenden Pull-Request-Reviews und geschütztem `main`-Branch (`Branch Protection`):

```text
  Pull Request ─┬─► [ ci.yml: verify ] ──► [ docker-build-check ] ──► Merge-Freigabe (kein Push nach GHCR)
                │     (npm ci, lint, build, unit-test)
                └─► [ integration.yml: integration ]
                      (echte PostgreSQL 16 + echter HTTP-Call MS2 -> MS1)

  Push auf main ─┬─► [ ci.yml: verify ] ───────────────────────────► [ publish / publish-ghcr ]
                 │     (muss grün sein!)                               (Build & Push nach ghcr.io
                 └─► [ integration.yml: integration ]                   mit sha-<7>, latest & Digest)
```

---

## 2. Teil A: Build, Continuous Testing & Pipeline-Varianten

### 2.1 Trigger, Fail-Fast & verifizierte Pipeline-Läufe (`#10`)
- **`pull_request`:** Prüft jede Änderung vor dem Merge nach `main` (`verify` + `integration` + `docker-build-check`).
- **`push` auf `main` (& SemVer-Tags `v*.*.*`):** Führt die Prüfungen erneut auf dem integrierten Stand aus und gibt erst bei Erfolg (`needs: verify`) den Artefakt-Publish frei.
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

Wir trennen zwei automatisierte Teststufen sauber voneinander (siehe auch Testpyramide in [api-spezifikation.md](./api-spezifikation.md)):

| Merkmal | **Unit-Tests (P2)** | **Integrationstests (P3-A3)** |
|---|---|---|
| **Befehl** | `npm test` | `npm run test:integration` |
| **Ordner** | `test/` | `test-integration/` |
| **Datenbank** | keine (Fake-/In-Memory-Repository) | echte PostgreSQL 16 (`postgres:16-alpine`) |
| **MS2 → MS1** | gemockt (`fetch`-Mock liefert 200/404) | echter HTTP-Call an laufenden `ms1` |
| **Dauer** | Millisekunden | wenige Sekunden (inkl. DB-Start in CI) |
| **Prüft** | Validierung & Geschäftslogik pro Endpunkt | SQL-Queries, `UNIQUE`-Constraints, Service-Zusammenspiel |
| **CI-Workflow** | `ci.yml` (Job `verify`) | `integration.yml` (Job `integration`) |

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
- **Lokal ausführen:**
  ```bash
  docker run -d --name it-db-ms1 -p 5433:5432 -e POSTGRES_PASSWORD=postgres postgres:16-alpine
  docker run -d --name it-db-ms2 -p 5434:5432 -e POSTGRES_PASSWORD=postgres postgres:16-alpine

  # In ms1:
  npm run test:integration

  # In ms2 (bei laufendem ms1 auf Port 3001):
  DATABASE_URL=postgres://postgres:postgres@localhost:5433/postgres PORT=3001 npm --prefix ../ms1 run dev
  npm run test:integration
  ```

---

### 2.3 Evaluation der CI-Pipeline-Varianten (`#14`)

*(Messwerte und Vergleichstabelle zwischen **Variante A: Sequenzieller Single-Job** und **Variante B: Parallele Jobs** aus Branch `ci/varianten-vergleich` werden durch Ticket [#14](https://github.com/m324-ap23a-team4/team/issues/14) hier ergänzt.)*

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
In beiden Repositories startet der Publish-Job (`publish` in `ms1`, `publish-ghcr` in `ms2`) **ausschliesslich nach erfolgreichem `verify`-Job (`needs: verify`)** und **nur auf `main`** (bzw. bei `ms2` zusätzlich auf SemVer-Tags `v*.*.*`). Bei Pull Requests läuft stattdessen nur ein unverbindlicher Build-Check ohne Registry-Push.

Beide Services verwenden ein einheitliches, rückverfolgbares Tagging-Schema:

| Referenz / Tag | Beispiel (`ms1` / `ms2`) | Verwendung |
|---|---|---|
| **`sha-<7 Zeichen>`** | `ghcr.io/m324-ap23a-team4/ms1:sha-2fc3e7b`<br>`ghcr.io/m324-ap23a-team4/ms2:sha-6fd484c` | **Unveränderlicher Primär-Tag:** Ordnet jedes Image exakt einem Git-Commit zu. Grundlage für reproduzierbare Deployments und Rollbacks in P4. |
| **`1.0.<run>` / `vX.Y.Z`** | `ghcr.io/m324-ap23a-team4/ms2:1.0.12` / `1.0.0` | Fortlaufende Build-Nummer bzw. SemVer-Release-Tag (`flavor: latest=false` verhindert, dass ältere SemVer-Tags `latest` überschreiben). |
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
- **Zielumgebung (P4):** Zieht ausschliesslich die in P3 getesteten und publizierten Images aus GHCR über explizite `sha-<7>`-Tags:

```yaml
# Referenz-Konfiguration für P4 (Deployment aus GHCR im Repo infra)
services:
  ms1:
    image: ghcr.io/m324-ap23a-team4/ms1:${MS1_IMAGE_TAG:?MS1_IMAGE_TAG muss gesetzt sein}
    restart: unless-stopped
    ports:
      - "3001:3000"
    environment:
      DATABASE_URL: postgresql://ms1:${MS1_DB_PASSWORD}@db-ms1:5432/ms1
    depends_on:
      db-ms1:
        condition: service_healthy
    networks:
      - immo-net

  ms2:
    image: ghcr.io/m324-ap23a-team4/ms2:${MS2_IMAGE_TAG:?MS2_IMAGE_TAG muss gesetzt sein}
    restart: unless-stopped
    ports:
      - "3002:3000"
    environment:
      DATABASE_URL: postgresql://ms2:${MS2_DB_PASSWORD}@db-ms2:5432/ms2
      MS1_URL: http://ms1:3000
    depends_on:
      db-ms2:
        condition: service_healthy
      ms1:
        condition: service_healthy
    networks:
      - immo-net
```

### Rollout, Smoke-Test & Rollback in P4:
1. **Rollout:** Die CD-Pipeline übergibt die exakten Commit-Tags aus P3 (`MS1_IMAGE_TAG=sha-<commit>`, `MS2_IMAGE_TAG=sha-<commit>`) und startet die Container per `docker compose -f docker-compose.prod.yml pull && docker compose -f docker-compose.prod.yml up -d`.
2. **Smoke-Test:** Unmittelbar nach dem Start prüft die Pipeline `GET /health` auf beiden Ports (`HTTP 200 OK`).
3. **Schnelles Rollback (< 15 s):** Schlägt der Smoke-Test fehl, wird kein neuer Build benötigt – das Deployment setzt das Tag auf das vorherige funktionierende `sha-<alt>`-Image aus GHCR zurück und startet den Dienst neu.
