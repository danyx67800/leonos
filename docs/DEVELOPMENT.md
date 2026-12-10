# LeonOS — Development

> Regola d'oro: il Mac è l'editor e l'orchestratore. **Non** è il sistema di build.
> Su macOS non si costruiscono ISO e non gira Wayland. Gli script di build girano in Linux (CI o VM).

## 1. Ambiente sul Mac (Apple Silicon, arm64)

Il Mac sviluppa codice e documenti, lancia CI con `gh`, scarica artefatti e guarda screenshot.
Il codice Linux-specifico (compositor, servizi, installer) compila ed esegue in VM Debian Trixie arm64 su UTM, oppure in CI.

### Strumenti (Homebrew)

```sh
brew install gh actionlint shellcheck gitleaks qemu
```

- **gh** — lancia e segue workflow, scarica artefatti: `gh workflow run`, `gh run watch`, `gh run download`.
- **actionlint** — lint dei workflow (sintassi, espressioni, script injection). Non controlla pin SHA né permessi minimi: quelli si verificano in review.
- **shellcheck** — lint degli script.
- **gitleaks** — scansione segreti (pre-commit + CI).
- **qemu** — test locali opzionali fuori da UTM.
- **UTM** — VM Debian arm64 per sviluppo interattivo.
- **Docker arm64** (container Linux) — solo per controlli rapidi di compilazione, **non** per ISO.

### Attenzione GNU vs BSD sul Mac

Su macOS `sed -i` richiede un argomento (`sed -i ''`), `readlink -f` e `cp --reflink` si comportano diversamente.
**Conseguenza:** nessuno script di build in `scripts/` deve assumere il userland GNU. Gli script di build sono scritti per Linux ed eseguiti in CI/VM; sul Mac girano solo lint e orchestrazione via `gh`.

### VirtualBox

Non funziona su Apple Silicon. I test in VM usano **UTM/QEMU**.

## 2. VM di sviluppo (UTM, Debian Trixie arm64)

Setup da fare una volta (documentato qui, non automatizzato in Fase 1):

1. Scarica l'immagine Debian 13 (Trixie) arm64 ufficiale per ARM64.
2. Crea VM UTM: arm64, ≥ 4 GB RAM, ≥ 20 GB disco, rete NAT o bridged, console seriale abilitata.
3. Installa pacchetti di sviluppo: `build-essential git rustc cargo qt6-base-dev qt6-declarative-dev shellcheck gitleaks age` (elenco da confermare in Fase 3 quando compositor/shell esistono).
4. SSH dal Mac: chiave dedicata in `~/.ssh/`, `IdentitiesOnly yes`, Host entry in `~/.ssh/config` (la chiave **non** entra mai nel repo).
5. La cartella di lavoro nella VM è una copia/clone del repo; il Mac resta la fonte per editing e commit.

Verifica del setup: `ssh <vm> 'uname -m && cat /etc/os-release | head -2'` deve dare `aarch64` e Trixie. Segna la data di verifica nel report di fase.

**Stato 2026-12-09 (Fase 3):** VM **non ancora creata**. La Fase 3 verifica il
compositor in CI, annidato con GL software, e la shell con screenshot headless.
Restano bloccati finché la VM non esiste: sessione Wayland interattiva vera
(compositor + shell sullo stesso socket), input reale, prova del backend DRM.
Nessuno di questi è dichiarato verificato.

## 3. CI (GitHub Actions)

Ogni modifica alla build passa dalla CI. Nessuna ISO costruita sul Mac.

| Workflow | Trigger | Cosa fa |
|---|---|---|
| `ci.yml` | push a `main`, PR verso `main` | actionlint, shellcheck, gitleaks. `permissions: {}` di base; job con solo `contents: read` |
| `build.yml` | `workflow_dispatch` + push che tocca `image/`, `tests/`, il workflow stesso | build ISO amd64 (`ubuntu-latest`) e arm64 (`ubuntu-24.04-arm`) con GUI live (compositor + shell compilati in CI e messi in `/usr/bin` nella ISO), boot test QEMU/KVM, upload di ISO (o suo checksum) e log come artefatti |
| `design.yml` | push/PR su `design/**`, `docs/DESIGN.md` | gate contrasto WCAG AA + screenshot del prototipo (4 varianti) |
| `compositor.yml` | push/PR su `compositor/**`, `tests/compositor-smoke.sh` | build Smithay su amd64 e arm64, smoke test Wayland reale (Xvfb, GL software) |
| `shell.yml` | push/PR su `shell/**`, `services/leon-privacy/**`, `tests/shell-screenshots.sh`, `design/tokens/**` | `Theme.qml` vs token JSON, build Qt 6, screenshot headless su amd64 e arm64: 3 temi, stati interattivi, Impostazioni (Privacy con feed live dal servizio) e scala 150% |
| `services.yml` | push/PR su `services/leon-privacy/**`, `tests/privacy-*.sh` | build e test D-Bus del servizio privacy su amd64 e arm64 (record, revoca, retention, permessi file) |
| `installer.yml` | push/PR su `installer/**`, `tests/install-*.sh` | installazione reale su immagine disco con debootstrap, verifica LUKS2/fstab/GRUB/utente su amd64 e arm64; avvio del disco installato su amd64 (passphrase su seriale, login prompt) |
| `services.yml` | push/PR su `services/leon-updater/**`, `tests/updater-test.sh`, il workflow stesso | test OTA con server locale (python3 http.server) su amd64 e arm64: manifest firmato accettato, firma errata e downgrade rifiutati, update con snapshot btrfs, rollback byte-identico |
| `integration.yml` | push/PR su `tests/integration-test.sh`, `docs/qa-report.md`, il workflow stesso; `workflow_dispatch` | test di integrazione completo in container privilegiato su amd64 e arm64: lint statico, installazione+boot (amd64), privacy, OTA, controlli hardening/porte; carica `qa-integration-<arch>.log` come artefatto |
| `release.yml` | **solo tag protetti `v*`** | payload tarball + manifest per architettura firmati (minisign, chiave solo nell'Environment `release`), provenance, pubblicazione. Environment `release` con reviewer obbligatorio; `contents: write` solo qui |

### Regole di sicurezza CI (non negoziabili)

- `permissions: {}` a livello di workflow.
- Ogni action di terze parti pinnata a **SHA di commit** (tag mobili vietati). Dependabot apre PR per aggiornare gli SHA.
- Mai `pull_request_target` con checkout del codice della PR. I fork non ricevono segreti.
- Runner arm64 gratuiti per repo pubblici: **verificato** (GitHub, standard runner `ubuntu-24.04-arm`, 4 vCPU/16 GB/14 GB). Regressione da rivalutare se cambia il pricing.
- Liberare disco prima della build ISO (runner ~14 GB) con azione pinnata a SHA; cache per cargo/apt quando servono (Fase 3+).
- `SOURCE_DATE_EPOCH` impostato dalla data dell'ultimo commit per build riproducibili.
- Gate CI di lint: `actionlint`, `shellcheck`, `gitleaks` devono passare. Un workflow rosso si corregge, non si ignora.

### Boot test in CI

- Abilita `/dev/kvm` nel job (gruppo `kvm` / regola udev) per QEMU con accelerazione hardware su x64.
- Avvia la ISO, passa `console=ttyS0` al kernel, attende il prompt di login sulla seriale con timeout. Esito verificato dal contenuto della console, **mai assunto**.
- Su arm64: verifica `/dev/kvm` prima di assumerlo. Se assente, fallback software documentato nel report (lento, ma non bloccante per la Fase 1).
- Dalla Fase 6: screenshot GUI via QMP `screendump`, artefatti per la design review.
- Dalla Fase 3: screenshot compositor headless (`weston --backend=headless` come riferimento, poi il nostro compositor) con `grim`.

Osservazione onesta: il rendering in CI è software (llvmpipe). La fluidità delle animazioni si giudica su UTM/hardware reale, mai dai log CI.

### Comandi utili

```sh
gh workflow run build.yml
gh run watch
gh run download <run-id> --name leonos-iso-amd64
gh run download <run-id> --name boot-log-amd64
```

## 4. Git — repository pubblico

> **Tutto ciò che viene committato è pubblico.** Mai chiavi private, token, password, `.env`, immagini VM o dati personali.

- Licenza: **GPL-3.0** (decisione utente, Fase 1) — file `LICENSE` in radice.
- Pre-commit: `gitleaks protect --staged` (hook locale) + job gitleaks in CI.
- `.gitignore` deve coprire almeno: `.env`, `*.key`, `*.pem`, `*.img`, `*.qcow2`, `*.iso` (artefatti CI, non sorgenti), `target/`, chiavi SSH locali.
- Commit piccoli e descrittivi, un intento per commit.
- Protezione branch/tag e impostazioni GitHub: vedi sezione 5.

### Pre-commit locale (una volta)

```sh
brew install gitleaks   # oppure: il binario dai release ufficiali gitleaks
gitleaks version
```

Hook `.githooks/pre-commit` nel repo (versionato) chiama `gitleaks protect --staged` e fallisce il commit se trova un segreto. Attivazione per clone:

```sh
git config core.hooksPath .githooks
```

## 5. Configurazione GitHub (da applicare alla creazione del repo pubblico)

Fase 1 crea questi file; le impostazioni server-side si applicano con `gh` al momento della creazione del repository (servono i permessi admin sull'account `danyx67800`):

```sh
# Repository pubblico (dopo verifica nome libero)
gh repo create <owner>/leonos --public --description "LeonOS — Debian 13 (Trixie) with a calm, private, macOS-like desktop"
```

Impostazioni da abilitare (UI GitHub o API), tutte da documentare con data nel report di fase:

1. **Branch protection su `main`**: PR obbligatorie, review ≥ 1, check CI (actionlint/shellcheck/gitleaks) obbligatori, dismiss stale approvals, blocca force-push.
2. **Tag protection su `v*`**: solo maintainer possono creare/spostare tag di release.
3. **Dependabot**: aggiornamenti per `github-actions` (propone nuovi SHA) e dipendenze.
4. **Secret scanning + push protection**: abilitati.
5. **Private vulnerability reporting**: abilitato (vedi `SECURITY.md`).
6. **Environment `release`**: reviewer obbligatorio; secret di firma solo qui.
7. **Actions permissions**: workflow possono scrivere solo con `GITHUB_TOKEN`; contenuti/permessi minimi come da sezione 3.

La creazione del repo pubblico **non** avviene in Fase 1 senza conferma esplicita dell'utente: la licenza è decisa (GPL-3.0), ma pubblicare è un'azione esterna irreversibile — si chiede prima.

## 6. Definition of done per fase (sintesi)

Vedi sezione 9 del brief e `docs/SECURITY.md` sezione 9. Una fase si chiude solo con prove:
build CI verde, boot test verificato, screenshot valutati (dalla Fase 2), checklist sicurezza
con esito. Ciò che richiede hardware reale resta marcato non verificato.
