# P3: Continuous Integration & Container-Artefakte

> **Modul:** M324 – DevOps Prozesse mit Tools unterstützen (Team 4: Immobilienplattform)  
> **Verantwortung P3 Teil A (Build & Test):** Andrin Ruegg (Lead), Karol Jakub (Integrationstests), Marvin Kropf  
> **Verantwortung P3 Teil B (Artefakte & GHCR):** Cedric Fischer (`ms1`), Loris Imbrogno (`ms2` & P4-Übergabe)

---

## 1. Übersicht der Gesamt-Pipeline (`ms1` & `ms2`)

Beide Microservices folgen dem Prinzip **Trunk-based Development** mit kurzlebigen Feature-Branches, Pull-Request-Reviews und geschütztem `main`-Branch:

```text
  Pull Request ──► [ Job: verify ] ──► [ Job: docker-build-check ] ──► Merge-Freigabe (kein Push nach GHCR)
                     (npm ci, lint,       (Dockerfile Dry-Run)
                      build, test)

  Push auf main ─► [ Job: verify ] ──────────────────────────────────► [ Job: publish-ghcr ]
                     (muss grün sein!)                                   (Build & Push nach ghcr.io
                                                                          mit sha-<commit>, 1.0.<run>, latest)
```

---

## 2. Teil A: Build, Continuous Testing & Pipeline-Varianten

### 2.1 Trigger & Trunk-based Development
- **`pull_request`:** Prüft jede Änderung vor dem Merge nach `main` (`verify` + `docker-build-check`).
- **`push` auf `main` & Tags `v*.*.*`:** Führt alle Qualitätsprüfungen erneut auf dem integrierten Stand aus und gibt erst bei Erfolg (`needs: verify`) den Artefakt-Publish frei.
- **`workflow_dispatch`:** Erlaubt der Lehrperson und dem Ops-Team jederzeit einen manuellen Pipeline-Lauf direkt über die GitHub-Oberfläche.
- **`concurrency` (`cancel-in-progress: true`):** Bricht veraltete Läufe bei schnellen Folge-Commits auf demselben Branch sofort ab und spart Runner-Minuten.

### 2.2 Teststufen in der CI
| Stufe | Befehl / Umsetzung | Abhängigkeiten | Ziel |
|---|---|---|---|
| **Statische Prüfung & Build** | `npm run lint` (`tsc --noEmit`) & `npm run build` | Keine | Typfehler und Kompilierungsprobleme sofort abfangen (*Fail Fast*). |
| **Isolierte Unit-Tests (P2)** | `npm test` (`tsx --test test/*.test.ts`) | Keine (Fake-Repos & HTTP-Mocks) | Geschäftslogik, Datums-/PLZ-Validierung und Fehlercodes in `< 1s` prüfen (`11` Tests in `ms1`, `4` Tests in `ms2`). |
| **Integrationstests (P3-A3)** | `npm run test:integration` *(Ticket #15)* | PostgreSQL 16 Service-Container / laufender `ms1` | Echte SQL-Queries, `UNIQUE`-Constraints und realer HTTP-Call `ms2 → ms1` prüfen. |
| **Container-Build-Check** | `docker/build-push-action` (`push: false`) | Multi-Stage `Dockerfile` | Sicherstellen, dass kein PR das Produktions-Image bricht. |

*(Detaillierter Laufzeit- und Strukturvergleich Single-Job vs. Parallel-Jobs folgt durch Ticket [#14](https://github.com/m324-ap23a-team4/team/issues/14) in diesem Abschnitt.)*

---

## 3. Teil B: Versionierte Artefakte & Artefakt-Repository

### 3.1 Unterscheidung: Sourcecode vs. Build-Artefakt vs. Deployment-Artefakt
- **Sourcecode:** TypeScript-Dateien (`src/*.ts`), Tests (`test/*.ts`) und Konfiguration im Git-Repository. Nicht direkt in Produktion ausführbar.
- **Build-Artefakt (intern):** Durch `npm run build` erzeugtes JavaScript (`dist/*.js`) innerhalb der ersten Stage (`AS build`) des Multi-Stage-Dockerfiles.
- **Deployment-Artefakt (publiziert):** Das fertige, unveränderliche (**immutable**) OCI-Container-Image auf Basis `node:20-alpine` (nur `dist/` + Produktions-Dependencies `npm ci --omit=dev`, ausgeführt als unprivilegierter User `node`).

### 3.2 Wahl und Begründung des Artefakt-Repositories
Wir haben drei Optionen evaluiert und uns für die **GitHub Container Registry (GHCR – `ghcr.io`)** entschieden:

| Option | Vorteile | Nachteile | Entscheid |
|---|---|---|---|
| **GitHub Container Registry (`ghcr.io`)** | Direkt in unserer GitHub-Org `m324-ap23a-team4` integriert; Authentifizierung über kurzlebiges `GITHUB_TOKEN` ohne externe Passwörter; keine strengen Pull-Rate-Limits wie Docker Hub; feingranulare Rechte pro Repo. | An GitHub-Ökosystem gekoppelt. | **Gewählt** |
| **Docker Hub** | Sehr verbreitet, Standard-Registry in Docker CLI. | Erfordert separaten Team-Account + langlebige Access Tokens in GitHub Secrets; strikte Pull-Rate-Limits. | Verworfen |
| **npm Registry** | Schlank für reine Node-Bibliotheken. | Kein vollständiges Laufzeit-Artefakt (Node-Version & OS-Abhängigkeiten auf Zielserver nicht gekapselt; widerspricht unserem Container-Ansatz aus P2/P4). | Verworfen |

**Artefakt-Pfade:**
- Microservice 1 (Ortschaften): `ghcr.io/m324-ap23a-team4/ms1` *(Ticket [#16](https://github.com/m324-ap23a-team4/team/issues/16))*
- Microservice 2 (Immobilien): `ghcr.io/m324-ap23a-team4/ms2` *(Ticket [#17](https://github.com/m324-ap23a-team4/team/issues/17))*

### 3.3 Versionierungs- und Tagging-Konzept
Über `docker/metadata-action@v5` erhält jedes aus `main` gebaute Image automatisch nachvollziehbare Tags:

| Tag-Muster | Beispiel | Zweck |
|---|---|---|
| **`sha-<7-stelliger-commit>`** | `ghcr.io/m324-ap23a-team4/ms2:sha-6fd484c` | **Unveränderlicher Primär-Tag:** Verknüpft jedes Image exakt 1:1 mit dem Git-Commit. Ermöglicht deterministische Deployments und sekundenschnelle Rollbacks in P4. |
| **`1.0.<run_number>`** | `ghcr.io/m324-ap23a-team4/ms2:1.0.12` | Fortlaufende Build-Version für jeden erfolgreichen `main`-Durchlauf. |
| **`v<Major>.<Minor>.<Patch>`** | `ghcr.io/m324-ap23a-team4/ms2:1.0.0` | SemVer-Release-Tag bei Git-Tags (`v*.*.*`) für offizielle Meilenstein-Releases. |
| **`latest`** | `ghcr.io/m324-ap23a-team4/ms2:latest` | Zeigt auf den jeweils letzten erfolgreichen `main`-Build (nur für schnellen lokalen Test, **nicht** für gepinnte Produktions-Rollouts). |

Zusätzlich schreibt jeder Lauf den **OCI-SHA256-Digest** sowie alle erzeugten Tags direkt in die **GitHub Actions Job Summary (`$GITHUB_STEP_SUMMARY`)**.

### 3.4 Zugriffsrechte & Secret-Handling (Least Privilege)
1. **Kein statisches Passwort / kein PAT im Repo:** Es müssen keine manuellen Zugangsdaten angelegt oder rotiert werden. Die Pipeline authentifiziert sich ausschliesslich mit dem automatisch pro Lauf generierten `${{ secrets.GITHUB_TOKEN }}`, das unmittelbar nach Job-Ende abläuft.
2. **Minimale Berechtigungen auf Job-Ebene:**
   - Auf Workflow-Ebene gilt strikt `permissions: contents: read`.
   - Nur der Job `publish` erhält explizit:
     ```yaml
     permissions:
       contents: read
       packages: write
     ```
   - Bei Pull Requests (insbesondere aus Forks) wird `publish` durch die `if:`-Bedingung **nie** ausgeführt; PRs erhalten somit keinerlei Schreibrechte auf unsere Registry.
3. **Sichtbarkeit für Lehrperson & Zielumgebung:** Die Pakete in der Organisation `m324-ap23a-team4` sind für alle Organisationsmitglieder (inkl. Lehrperson `@yvesnussletbz`) direkt einsehbar und können für das P4-Deployment auf `public` (bzw. per Read-Only Deploy-Token) gezogen werden.

### 3.5 Nachweis der publizierten Artefakte
- **Packages-Übersicht der Organisation:** [github.com/orgs/m324-ap23a-team4/packages](https://github.com/orgs/m324-ap23a-team4/packages)
- **Pipeline-Runs `ms1`:** [github.com/m324-ap23a-team4/ms1/actions](https://github.com/m324-ap23a-team4/ms1/actions) *(Job `publish-ghcr` + Job Summary)*
- **Pipeline-Runs `ms2`:** [github.com/m324-ap23a-team4/ms2/actions](https://github.com/m324-ap23a-team4/ms2/actions) *(Job `publish-ghcr` + Job Summary)*

---

## 4. Übergabe & Verwendung der Artefakte in P4 (Continuous Delivery & Deployment)

In **P4** gilt strikt das DevOps-Prinzip **„Build once, deploy anywhere“**: Auf Staging- oder Produktionsservern liegt **kein Applikations-Sourcecode** (`ms1/`, `ms2/`) mehr und es wird dort **niemals `docker compose build` oder `tsc` ausgeführt**.

### Vergleich: Lokale Entwicklung (`infra/docker-compose.yml`) vs. P4-Deployment (`docker-compose.prod.yml`)
- **Lokal (Entwicklung):** Baut direkt aus den lokalen Nachbarordnern (`build: ../ms1` und `build: ../ms2`).
- **Staging / Produktion (P4):** Zieht ausschliesslich die in P3 getesteten, versionierten Artefakte aus GHCR über eine explizite Tag-Variable (`IMAGE_TAG`, z. B. `sha-6fd484c` oder `1.0.12`):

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
        condition: service_started
    networks:
      - immo-net
```

### Wie Rollout, Smoke-Test & Rollback in P4 damit funktionieren:
1. **Rollout:** Die CD-Pipeline übergibt den exakten Tag aus P3 (`MS1_IMAGE_TAG=sha-<neu>`, `MS2_IMAGE_TAG=sha-<neu>`), führt `docker compose -f docker-compose.prod.yml pull` und `docker compose -f docker-compose.prod.yml up -d` aus.
2. **Smoke-Test:** Unmittelbar nach dem Start prüft die Pipeline `GET /health` auf beiden Services (`HTTP 200 OK`).
3. **Deterministisches Rollback (< 15 Sekunden):** Schlägt der Smoke-Test fehl, wird kein neuer Build benötigt – das Deployment setzt `MS2_IMAGE_TAG` einfach auf den letzten funktionierenden `sha-<vorheriger-commit>`-Tag aus GHCR zurück und startet den Container neu.
