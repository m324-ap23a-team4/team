# P3 – Continuous Integration & Artefakte

> Sammeldokument für P3. Teil A (CI-Varianten, [#14](https://github.com/m324-ap23a-team4/team/issues/14)) und Teil B (GHCR-Artefakte, [#16](https://github.com/m324-ap23a-team4/team/issues/16) / [#17](https://github.com/m324-ap23a-team4/team/issues/17)) ergänzen ihre Abschnitte hier.

---

## Teststufen (Unit vs. Integration)

> **Ticket:** [#15 – P3-A3 Integrationstests](https://github.com/m324-ap23a-team4/team/issues/15)

Wir trennen zwei Teststufen sauber voneinander (siehe auch Testpyramide in [api-spezifikation.md](./api-spezifikation.md#4-test-standard--testpyramide)):

| | **Unit-Tests** | **Integrationstests** |
|---|---|---|
| Befehl | `npm test` | `npm run test:integration` |
| Ordner | `test/` | `test-integration/` |
| Datenbank | keine (Fake-/In-Memory-Repository) | echte PostgreSQL 16 |
| MS2 → MS1 | gemockt (`fetch`-Mock liefert 200/404) | echter HTTP-Call an laufenden MS1 |
| Dauer | Millisekunden | wenige Sekunden (inkl. DB-Start in CI) |
| Prüft | Validierung & Logik pro Endpunkt | SQL, Constraints, Service-Zusammenspiel |
| CI-Workflow | `ci.yml` (Job `verify`) | `integration.yml` (Job `integration`) |

### Was die Integrationstests abdecken

**ms1** (gegen `db-ms1`):
- `POST /ortschaften` → 201, Zeile steht wirklich in Postgres, `GET /ortschaften/:id` und `GET /ortschaften` liefern sie zurück
- doppelte PLZ → 400 über den echten `UNIQUE`-Constraint
- unbekannte ID → 404 (der Status, den MS2 auswertet)
- leere Tabelle → `[]`

**ms2** (gegen laufenden `ms1` + `db-ms2`):
- Happy Path: Ortschaft wird über die MS1-API erfasst → `POST /immobilien` → 201 und Zeile in `db-ms2`
- Sad Path: unbekannte `ortschaftId` → MS1 meldet 404 → MS2 antwortet 400, nichts gespeichert

MS2 greift dabei nie auf `db-ms1` zu (Database-per-Service).

### Ausführung in GitHub Actions

`integration.yml` läuft bei jedem Pull Request und jedem Push auf `main`:
- `services: postgres:16-alpine` mit Healthcheck (`pg_isready`), Ports wie in Docker Compose: `db-ms1` → 5433, `db-ms2` → 5434
- **ms2** checkt zusätzlich `ms1` (Branch `main`) aus, baut und startet ihn mit eigener Datenbank und wartet auf `/health`, bevor die Tests laufen
- Ein roter Integrationstest (oder ein nicht startender MS1) macht den Workflow rot und blockiert den PR

### Isolation der Testdaten

Jeder Testlauf legt ein eigenes Postgres-Schema (`it_<zufall>`) an und löscht es am Ende. Die Tests können darum auch gegen eine lokale Dev-Datenbank laufen, ohne deren Daten zu verändern.

### Lokal ausführen

```bash
# Test-Datenbanken (Ports wie in Docker Compose)
docker run -d --name it-db-ms1 -p 5433:5432 -e POSTGRES_PASSWORD=postgres postgres:16-alpine
docker run -d --name it-db-ms2 -p 5434:5432 -e POSTGRES_PASSWORD=postgres postgres:16-alpine

# ms1
npm run test:integration

# ms2: zuerst ms1 starten (im ms1-Repo)
DATABASE_URL=postgres://postgres:postgres@localhost:5433/postgres PORT=3001 npm run dev
# dann im ms2-Repo
npm run test:integration
```

Variablen: `TEST_DATABASE_URL` (Standard ms1: Port 5433, ms2: Port 5434) und für ms2 `MS1_URL` (Standard `http://localhost:3001`).
