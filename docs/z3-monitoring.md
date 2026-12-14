# Z3-2: Continuous Monitoring – Prometheus & Grafana Stack (`team#25`)

**Verantwortlich (Ops):** Loris Imbrogno (`@Lorisimbrogno`)  
**Aufbauend auf:** `Z3-1` (`team#24` – `/metrics` & strukturiertes JSON-Logging in `ms1` & `ms2` von Karol)  
**Umsetzung:** [`infra#4`](https://github.com/m324-ap23a-team4/infra/pull/4)

---

## 1. Architektur & Compose-Integration

Der Monitoring-Stack wird als optionale Compose-Erweiterung (`docker-compose.monitoring.yml`) im `infra`-Repository betrieben und bindet sich direkt in das bestehende interne Docker-Netzwerk `immo-net` ein:

```text
  ms1:3000/metrics ──┐
                     ├──(Scrape alle 10s)──▶ Prometheus (:9090) ──▶ Grafana (:3000)
  ms2:3000/metrics ──┘                           ▲                     │
                                                 └── Prometheus-UID ───┘
                                                     (provisioned)
```

### Beteiligte Dateien im `infra`-Repository
| Datei | Zweck |
| :--- | :--- |
| `docker-compose.monitoring.yml` | Startet `prom/prometheus:v2.55.1` (`:9090`) und `grafana/grafana-oss:11.3.1` (`:3000`) auf `immo-net` mit persistenten Volumes (`prometheus_data`, `grafana_data`). |
| `monitoring/prometheus.yml` | Scrape-Konfiguration (`scrape_interval: 10s`) für `prometheus:9090`, `ms1:3000/metrics` und `ms2:3000/metrics`. |
| `monitoring/grafana/provisioning/datasources/prometheus.yml` | Automatische Provisionierung der Prometheus-Datasource (`uid: prometheus`, `http://prometheus:9090`). |
| `monitoring/grafana/provisioning/dashboards/dashboards.yml` | Lädt das JSON-Dashboard automatisch beim Container-Start. |
| `monitoring/grafana/dashboards/immo-overview.json` | Vorkonfiguriertes Dashboard **„M324 Immobilienplattform – Monitoring (MS1 & MS2)“**. |
| `.env.example` | Ergänzt um `GRAFANA_ADMIN_USER` und `GRAFANA_ADMIN_PASSWORD` (kein hartcodiertes Passwort im Repo). |

### Startbefehl (zusammen mit Prod-/Staging-Compose)
```bash
docker compose -f docker-compose.prod.yml -f docker-compose.monitoring.yml up -d
```

---

## 2. Überwachte Metriken & PromQL-Queries im Dashboard

Alle Panels im Grafana-Dashboard `immo-overview.json` basieren auf den von `ms1` und `ms2` via `prom-client` exportierten Prometheus-Metriken:

| Panel | PromQL-Query | Bedeutung / Nutzen im Betrieb |
| :--- | :--- | :--- |
| **Scrape Targets UP** | `up{job=~"ms1\|ms2"}` | Zeigt sofort (`1` = UP, `0` = DOWN), ob Prometheus beide Microservices erfolgreich scrapt. |
| **Requests gesamt (MS1 & MS2)** | `sum by (service) (http_requests_total)` | Kumulative Anzahl aller verarbeiteten HTTP-Requests pro Service (ausser `/metrics`). |
| **4xx / 5xx Fehler gesamt** | `sum by (service, status_class) (http_requests_total{status_class=~"4xx\|5xx"})` | Erkennt Client-Fehler (`4xx`, z. B. ungültige Postleitzahl oder 404) und Server-Fehler (`5xx`, z. B. DB-Ausfall). |
| **Heap Memory (MB)** | `nodejs_heap_size_used_bytes{job=~"ms1\|ms2"} / 1024 / 1024` | Überwacht den genutzten V8-Heap-Speicher von Node.js, um Memory-Leaks früh zu erkennen. |
| **Request-Rate (req/s) nach Service & Route** | `sum by (service, method, route) (rate(http_requests_total[1m]))` | Zeigt Lastspitzen pro HTTP-Methode und normalisierter Route (z. B. `GET /ortschaften`, `POST /inserate`). |
| **HTTP Statuscodes (2xx / 4xx / 5xx)** | `sum by (service, status_code) (rate(http_requests_total[1m]))` | Schlüsselt die Request-Rate nach exaktem Statuscode (`200`, `201`, `400`, `404`, `500`) auf. |
| **p95 Antwortzeit (ms)** | `histogram_quantile(0.95, sum by (le, service) (rate(http_request_duration_seconds_bucket[1m]))) * 1000` | Misst das 95.-Perzentil der Antwortzeit – zeigt Latenz-Ausreisser zuverlässiger als der Durchschnitt. |
| **Prozess-CPU & Resident Memory (MB)** | `rate(process_cpu_seconds_total{job=~"ms1\|ms2"}[1m]) * 100` & `process_resident_memory_bytes{job=~"ms1\|ms2"} / 1024 / 1024` | Zeigt den gesamten CPU-Verbrauch (%) sowie den gesamten Resident-RAM (RSS) der Node.js-Prozesse. |

---

## 3. Verifikation & Live-Nachweis (AWS Staging)

Der Monitoring-Stack wurde am **14.12.2026** auf der AWS-Staging-Instanz (`3.220.86.109`) zusammen mit den neuen `Z3-1`-Images (`ms1:sha-61d8251` & `ms2:sha-ab31e92`) gestartet und mit echtem API-Traffic (`2xx` + gezielte `404`/`400`-Requests) geprüft.

### Prometheus Scrape-Targets (`http://127.0.0.1:9090/api/v1/targets`)
Alle drei konfigurierten Targets sind **`up`**:
- `ms1` (`http://ms1:3000/metrics`) → **`up`**
- `ms2` (`http://ms2:3000/metrics`) → **`up`**
- `prometheus` (`http://prometheus:9090/metrics`) → **`up`**

![Prometheus Targets UP](./img/z3-prometheus-targets.png)

### Live-Metriken & Grafana-Dashboard (`m324-immo-monitoring`)
Abfrage `sum by (service, status_class) (http_requests_total)` nach Traffic-Generierung auf AWS Staging:
- `ms1` (`2xx`): `23` Requests, `ms1` (`4xx`): `1` Request
- `ms2` (`2xx`): `14` Requests, `ms2` (`4xx`): `9` Requests

Grafana (`11.3.1`) hat sowohl die Prometheus-Datasource (`uid: prometheus`) als auch das Dashboard **„M324 Immobilienplattform – Monitoring (MS1 & MS2)“** (`uid: m324-immo-monitoring`) automatisch provisioniert und zeigt alle Live-Metriken an:

![Grafana Dashboard Live-Metriken](./img/z3-grafana-dashboard.png)
