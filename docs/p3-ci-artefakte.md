# P3 Teil B – Container-Artefakt MS1

MS1 wird als OCI-Container-Image publiziert. Das Image bündelt den kompilierten Service, die Laufzeitabhängigkeiten und Node.js. So kann derselbe Build lokal und beim Deployment verwendet werden. GHCR gehört zur gleichen GitHub-Organisation und unterstützt die Authentifizierung mit dem Token des Workflowlaufs.

## Workflow und Tags

Im [MS1-Workflow](https://github.com/m324-ap23a-team4/ms1/actions/workflows/ci.yml) führt `verify` Installation, Linting, Build und Tests aus. `publish` startet nach erfolgreichem `verify` bei einem Push auf `main`.

| Referenz | Verwendung |
| --- | --- |
| `sha-<12 Zeichen>` | Ordnet das Image einem Git-Commit zu. |
| `latest` | Zeigt auf den zuletzt publizierten Build. |
| `sha256:<digest>` | Referenziert den genauen Image-Inhalt unveränderlich. |

## Rechte und Secrets

`verify` erhält `contents: read`. `publish` erhält zusätzlich `packages: write`. Docker bekommt den von GitHub Actions bereitgestellten `GITHUB_TOKEN` beim Login über Standardeingabe. Die OCI-Labels ordnen das Image dem Repository und Commit zu. Für ein bereits vorhandenes Paket muss das Repository `ms1` in dessen Actions-Zugriffseinstellungen Schreibzugriff haben.

## Nachweis

Der erste erfolgreiche Publish-Lauf steht aus. Nach dem ersten Push auf `main` den Lauf unter [MS1 CI](https://github.com/m324-ap23a-team4/ms1/actions/workflows/ci.yml) öffnen. Im Schritt **Build and publish MS1** stehen der Commit-Tag, `latest` und der beim Push ausgegebene Digest. Die Tags mit der Version im [GHCR-Paket MS1](https://github.com/orgs/m324-ap23a-team4/packages/container/package/ms1) abgleichen und den konkreten Lauf sowie den Digest hier ergänzen.
