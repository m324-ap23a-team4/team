# API-Spezifikation und Teststandard

MS1 verwaltet Ortschaften, MS2 verwaltet Immobilien. Beide APIs senden JSON. POST-Anfragen brauchen den Header `Content-Type: application/json`. Im lokalen Compose-Setup ist MS1 unter `http://localhost:3001` und MS2 unter `http://localhost:3002` erreichbar. Jeder Service schreibt in seine eigene PostgreSQL-Datenbank.

## System- und Service-Architektur

Die Plattform besteht aus zwei eigenständigen Microservices nach dem **Database-per-Service Pattern**.

```text
+-----------------------+                    +-----------------------+
|          ms1          |                    |          ms2          |
|  (Ortschaften-Dienst) | <--- HTTP Call --- |  (Immobilien-Dienst)  |
|      Port: 3001       |   GET /ortschaften |      Port: 3002       |
+-----------+-----------+        /:id        +-----------+-----------+
            |                                            |
            v                                            v
     [ db-ms1 (5433) ]                            [ db-ms2 (5434) ]
     PostgreSQL 16                                PostgreSQL 16
```

### Verbindliche Architektur-Regeln
1. **Getrennte Datenbanken:** Jeder Dienst greift ausschliesslich auf seine eigene Datenbank zu.
2. **Schnittstellen-Validierung:** Bei der Erstellung einer Immobilie ruft `ms2` intern `GET /ortschaften/:id` von `ms1` auf. Antwortet `ms1` mit `404 Not Found`, weist `ms2` den Request mit `400 Bad Request` zurück.
3. **12-Factor-Konfiguration:** Die Dienste beziehen die internen Ports und Verbindungs-URLs aus `PORT`, `DATABASE_URL` und `MS1_URL`.


## Healthchecks

`GET /health` wird auf beiden Services ohne Request-Body aufgerufen und antwortet mit `200 OK`.

**MS1**

```json
{
  "status": "ok",
  "service": "ms1",
  "uptime": 12.34,
  "timestamp": "2026-11-23T10:00:00.000Z"
}
```

**MS2**

```json
{
  "status": "ok",
  "service": "ms2"
}
```

## MS1 · Ortschaft erfassen

`POST /ortschaften` erwartet folgende Felder.

| Feld | Vorgabe |
| --- | --- |
| `name` | Pflichtfeld, String mit mindestens zwei Zeichen nach Entfernen äusserer Leerzeichen |
| `plz` | Pflichtfeld, String aus vier Ziffern, eindeutig in MS1 |
| `gruendungsdatum` | Pflichtfeld, gültiges Kalenderdatum im Format `YYYY-MM-DD`, nicht in der Zukunft (spätestens heute, UTC; seit [Support-Ticket #47](https://github.com/m324-ap23a-team4/team/issues/47)) |
| `einwohner` | Pflichtfeld, Ganzzahl ab 0. |

**Request**

```json
{
  "name": "Niederhasli",
  "plz": "8155",
  "gruendungsdatum": "1899-05-15",
  "einwohner": 5543
}
```

**201 Created**

```json
{
  "id": "c3f8a4b2-9d1e-4f7a-8b2c-1e4d5a6b7c8d",
  "name": "Niederhasli",
  "plz": "8155",
  "gruendungsdatum": "1899-05-15",
  "einwohner": 5543
}
```

**400 Bad Request** bei einem ungültigen Feld oder einer bereits vergebenen PLZ. Die Antwort nennt das betroffene Feld.

```json
{
  "error": "Validierungsfehler: Einwohnerzahl muss positiv sein.",
  "field": "einwohner"
}
```

Bei einer doppelten PLZ lautet `error` «Validierungsfehler: PLZ ist bereits vorhanden.» und `field` lautet `plz`.

## MS1 · Ortschaften auslesen

`GET /ortschaften` wird ohne Request-Body aufgerufen und liefert bei `200 OK` eine nach Namen sortierte Liste. Ohne Einträge lautet die Antwort `[]`.

```json
[
  {
    "id": "c3f8a4b2-9d1e-4f7a-8b2c-1e4d5a6b7c8d",
    "name": "Niederhasli",
    "plz": "8155",
    "gruendungsdatum": "1899-05-15",
    "einwohner": 5543
  }
]
```

`GET /ortschaften/:id` erwartet die UUID im Pfad und liefert bei `200 OK` ein einzelnes Ortschaftsobjekt in derselben Form wie die POST-Antwort. Für eine unbekannte oder ungültige ID antwortet MS1 mit `404 Not Found`.

```json
{
  "error": "Ortschaft mit ID c3f8a4b2-9d1e-4f7a-8b2c-1e4d5a6b7c8d nicht gefunden"
}
```

Wenn eine Leseoperation fehlschlägt, antwortet MS1 bei beiden GET-Endpunkten mit `500 Internal Server Error` und `{"error": "Ortschaften konnten nicht gelesen werden. Bitte später erneut versuchen."}`.

## MS2 · Immobilie erfassen

`POST /immobilien` erwartet einen nichtleeren Typ, positive Zahlen für `zimmer`, `flaeche` und `preis` sowie eine UUID als `ortschaftId`. Die Zahlen müssen endlich sein. MS2 entfernt äussere Leerzeichen aus `typ`. Das optionale `verkaufsdatum` ist ein gültiges Kalenderdatum im Format `YYYY-MM-DD` oder `null`. Fehlt es im Request, speichert MS2 `null`.

MS2 fragt die Ortschaft per HTTP über `GET ${MS1_URL}/ortschaften/:id` ab. MS1 muss `200 OK` liefern, bevor MS2 die Immobilie speichert. Bei `404` meldet MS2, dass die Ortschaft fehlt. Bei jedem anderen Status ausser `200` oder einem Verbindungsfehler meldet MS2, dass sich die Ortschaft nicht prüfen liess. Beide Fälle liefern `400 Bad Request` mit `field: "ortschaftId"`. Der HTTP-Aufruf hat ein Zeitlimit von fünf Sekunden.

**Request**

```json
{
  "typ": "Haus",
  "zimmer": 5.5,
  "flaeche": 145,
  "ortschaftId": "c3f8a4b2-9d1e-4f7a-8b2c-1e4d5a6b7c8d",
  "preis": 1250000,
  "verkaufsdatum": null
}
```

**201 Created**

```json
{
  "id": "e9b1c2d3-4a5f-4e7b-8c9d-0a1b2c3d4e5f",
  "typ": "Haus",
  "zimmer": 5.5,
  "flaeche": 145,
  "ortschaftId": "c3f8a4b2-9d1e-4f7a-8b2c-1e4d5a6b7c8d",
  "preis": 1250000,
  "verkaufsdatum": null
}
```

**400 Bad Request** bei unbekannter Ortschaft.

```json
{
  "error": "Validierungsfehler: Angegebene Ortschaft existiert nicht in MS1.",
  "field": "ortschaftId"
}
```

### Fehlerbehandlung für POST-Anfragen

Beide Services antworten bei syntaktisch ungültigem JSON mit `400 Bad Request` und `{"error": "Validierungsfehler: Ungültiger JSON-Body.", "field": "body"}`. Ein zu grosser Body ergibt `413 Payload Too Large` mit `{"error": "Request-Body ist zu gross."}`. Bei einem unerwarteten internen Fehler liefern beide `500 Internal Server Error` mit `{"error": "Interner Serverfehler."}`.

## Teststandard und Testpyramide

```text
         / \
        / E2E \       <-- Serviceübergreifender Ablauf
       /-------\
      / Integr. \     <-- PostgreSQL und HTTP
     /-----------\
    /  Unit-Tests \   <-- Isolierte API-Tests mit Test-Doubles
   +---------------+
```

Jeder Testfall erhält einen TSDoc-Kommentar (`/** … */`), der den geprüften Fall und das erwartete Verhalten benennt. Mit `npm ci` und `npm test` werden die Tests im jeweiligen Service-Repository ausgeführt. Die isolierten API-Tests nutzen einen lokalen Express-Testserver, Fake-Repositories und für MS2 einen Mock des ausgehenden HTTP-Aufrufs. Sie brauchen keine laufende Datenbank und keinen separat gestarteten Service.

| Story | Happy Path und Grenzfälle | Fehlerfälle | Tests |
| --- | --- | --- | --- |
| US1 · POST Ortschaft | `201` mit UUID und gespeicherten Werten. Null Einwohner und ein gültiger Schalttag werden akzeptiert. | Negative Einwohnerzahl, doppelte PLZ, fehlender Name, ungültiger Kalendertag und ein Gründungsdatum in der Zukunft ergeben `400`. Datum und Nullwert werden im selben Testfall geprüft. | [5 in MS1-PR #1](https://github.com/m324-ap23a-team4/ms1/pull/1/files) |
| US2 · GET Ortschaften | Gefüllte und leere Liste, vorhandene ID sowie erneuter Abruf einer per POST angelegten Ortschaft ergeben `200`. | Unbekannte ID ergibt `404`. Lesefehler ergibt `500`. | [6 in MS1-PR #2](https://github.com/m324-ap23a-team4/ms1/pull/2/files) |
| US3 · POST Immobilie | MS1 antwortet mit `200`, MS2 speichert und antwortet mit `201`. | MS1 liefert `404` oder einen Serverfehler, Zimmerzahl ist negativ oder Preis ist `0`. MS2 liefert `400` und speichert nichts. | [4 in MS2-PR #1](https://github.com/m324-ap23a-team4/ms2/pull/1/files) |

Die 15 isolierten Tests bilden die Basis. Integrationstests sollen zusätzlich echte SQL-Abfragen, eindeutige PLZ und Speicherung in PostgreSQL prüfen. Der serviceübergreifende Prüffall legt eine Ortschaft in MS1 an und verwendet ihre UUID im POST an MS2. MS2 prüft die Ortschaft über den echten Detail-Endpunkt und speichert die Immobilie in seiner eigenen Datenbank.
