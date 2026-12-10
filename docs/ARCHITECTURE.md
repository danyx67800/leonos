# LeonOS — Architecture

> Decisioni prese con l'utente in Fase 1 (2026-12-09):
> **Licenza GPL-3.0** · **OTA btrfs+snapshot** · **Browser Firefox ESR** · **Shell Qt 6 + QML**.
> Se una scelta cambia, aggiorna questo documento prima del codice.

## 1. Principio

Non reinventare ciò che Debian fa bene. Il valore proprietario sta in interfaccia,
comportamento e default di sicurezza — non in kernel o driver riscritti.

## 2. Stack

| Componente | Scelta | Alternativa scartata | Motivo |
|---|---|---|---|
| Base | Debian 13 (Trixie), amd64 + arm64 | — | decision from the product brief |
| Compositor | **Smithay (Rust)** su Wayland | wlroots (C) | Safety in Rust, damage tracking, animations control; same team language for services | 
| Shell (Barra superiore, Dock, Centro di controllo, Ricerca, Impostazioni, Pannello privacy) | **Qt 6 + QML** | GTK4 | Faster prototypes/animations; decision confirmed by user in Phase 1. Qt licensing: use only LGPL/open modules in Debian repos; verify each Qt module licence before linking (log in section 7). |
| Login | greetd + greeter proprio (Qt/QML) | SDDM | Small attack surface, simple protocol |
| IPC | D-Bus: NetworkManager, BlueZ, PipeWire, UPower, polkit, portali XDG | — | Standard Debian services; do not replace them |
| Audio | PipeWire | PulseAudio | Modern stack, sandbox-friendly portals |
| Rete | NetworkManager (MAC randomization via config) | — | Mature Wi-Fi management |
| Sessione | Wayland nativa; XWayland solo come compatibilità opzionale | X11 | Wayland-only session by default |
| Browser | **Firefox ESR** (Debian), profilo hardening documentato | Chromium | decision confirmed by user in Phase 1; no custom browser engine in 1.0 |
| App sandbox | **Flatpak** + `xdg-desktop-portal` | — | Permissions revocable from Privacy panel |
| Cifratura disco | LUKS2 (cryptsetup) | — | Default in installer |
| Bootloader | GRUB2 + shim Debian (Secure Boot via Microsoft UEFI CA) | — | No custom signing chain in 1.0; MOK procedure documented |
| Firewall | nftables, default-deny in ingresso | ufw | Direct nftables rules generated from GUI settings |
| Live/install ISO | **live-build** (Debian) in Fase 1 per la ISO minima avviabile | mkosi | live-build is the Debian-native tool; produces a bootable ISO from a config tree in `image/` |

## 3. Modello di aggiornamento (OTA) — decisione

**Scelta: btrfs + snapshot (Snapper-style) prima di ogni aggiornamento.**

| Criterio | btrfs+snapshot (scelto) | OSTree immutabile (scartato per la 1.0) |
|---|---|---|
| Pacchetti | Debian normali via apt/dpkg | Layout OSTree da ripensare (`/etc`, Flatpak, stato) |
| Rollback | Snapshot pre-update + boot counting (GRUB); il sistema corrente resta avviabile durante il download | Atomico e pulito, ma richiede più lavoro di porting |
| Rischio sulla 1.0 | Minore: riusa il modello Debian | Maggiore: nuovo modello di sistema |

Motivazione registrata qui perché la decisione è dell'utente (Fase 1). Se in Fase 7
i test mostrano che snapshot+boot-counting non bastano, si riapre la decisione
aggiornando questo documento con misure, non opinioni.

### Canale GitHub Releases

- Manifest scaricato da URL statico, **mai** REST API senza token (60 req/h per IP si esauriscono dietro NAT condivisi):
  - stable: `releases/latest/download/leonos-latest-<arch>.json` (un manifest per architettura; il client rifiuta un manifest di un'altra arch)
  - beta: release mobile con tag `channel-beta`, rigenerata dalla CI a ogni build beta (definito in Fase 7; pubblicazione beta non ancora nel workflow)
- Manifest (JSON, schema 1): `version`, `channel`, `arch`, `release`, `published_at`,
  `changelog`, `artifact` (`name`, `url`, `size`, `sha256`). L'artefatto è il payload
  di sistema `leonos-<release>-<arch>.tar.gz`: l'albero root completo della release.
- **Firma:** ed25519 (minisign). Il client verifica la firma del manifest **prima**
  di leggerne il contenuto; poi verifica dimensione e SHA-256 dell'artefatto prima
  di applicarlo. Chiave privata solo come secret dell'Environment `release`.
  Chiave pubblica nel sistema installato; non cambia via OTA senza procedura dedicata.
- Asset di release max **2 GB**: oltre, immagine divisa o delta.
- Il client `leon-updater` non contiene token, non si riavvia da solo, scarica con
  ripresa (`Range`) su server che lo supportano e con ripartenza pulita altrimenti.

### leon-updater (Fase 7)

`services/leon-updater/leon-updater` è un client CLI in Python 3 (solo standard
library, più `minisign`, `btrfs`, `rsync` di sistema). Comandi: `check`, `update`,
`rollback`, `status`, `record-boot`, `confirm-boot`. Nessun demone, nessun timer,
nessun riavvio: l'aggiornamento parte solo su azione esplicita dell'utente.

Flusso di `update`: scarica manifest + firma → verifica minisign → legge e valida
il manifest (architettura, versione più nuova della corrente: anti-downgrade) →
scarica l'artefatto con ripresa → verifica dimensione e SHA-256 → snapshot btrfs
read-only del root → estrazione sicura del payload in staging (niente percorsi
assoluti, `..`, nodi device o symlink che escono dalla staging) → sincronizzazione
con cancellazione (`rsync --delete`) staging → root → marker `pending`.

- **Snapshot:** la directory snapshot deve stare sullo **stesso filesystem btrfs**
  del root ma **fuori** dal subvolume del root (modello Snapper: es. `/.snapshots`
  sul filesystem btrfs, fuori da `@`). Contiene copie di file di sistema
  (`/etc/shadow` incluso): permessi 0700, proprietà root. Se il root non è btrfs,
  `update` rifiuta salvo `--allow-no-snapshot` esplicito (solo test/debug).
- **Rollback:** `rollback` ripristina lo snapshot pre-update (`rsync --delete`
  snapshot → root) e verifica che `VERSION` in `etc/leonos-release` torni quella
  dello snapshot. Esplicito, su richiesta dell'utente.
- **Boot counting (stato, non GRUB):** dopo un update resta un marker `pending`;
  `record-boot` conta gli avvi; oltre 3 avvi senza `confirm-boot` scatta il
  rollback automatico allo snapshot. Il collegamento a GRUB/boot-counted entries
  **non** è implementato in Fase 7 (gap dichiarato): il conteggio esiste nello
  stato del client, va agganciato al boot loader in una fase successiva.
- **Versione corrente:** letta da `<root>/etc/leonos-release` (`VERSION="x.y.z"`).

## 4. Architetture target

| Arch | Destinazione | Build runner |
|---|---|---|
| amd64 | PC reali | `ubuntu-latest` |
| arm64 | Test su Mac con UTM (QEMU nativo, veloce), PC ARM | `ubuntu-24.04-arm` — **verificato**: runner arm64 gratuiti per repository pubblici (GitHub), 4 vCPU/16 GB/14 GB. Se la verifica fallisce in CI, fallback: cross-build QEMU user-mode (più lento), da documentare. |

Ogni funzione va verificata su entrambe le architetture. Secure Boot, TPM e driver
reali solo su hardware amd64 reale → marcati non verificati finché non provati lì.

## 5. Struttura del repository (implementata in Fase 1)

```
leonos/
  docs/               DESIGN.md, SECURITY.md, ARCHITECTURE.md, DEVELOPMENT.md, design-review.md
  compositor/         compositor Wayland (Smithay) — Fase 3
  shell/              Barra superiore, Dock, Ricerca, Centro di controllo, Impostazioni (Qt 6/QML) — Fasi 3–4
  services/           leon-updater (OTA), leon-privacy, leon-setup — Fasi 4–7
  installer/          installer live + backend partizionamento — Fase 6
  image/              configurazione live-build, hook, profili di sicurezza — Fase 1–2
  design/             token, icone, wallpaper, font (con licenze) — Fase 2
  tests/              boot test QEMU/KVM, script QMP/screendump, checklist SECURITY.md
  scripts/            utilità di build (solo Linux/CI, mai dependenze GNU sul Mac)
  .github/workflows/  ci.yml (lint), build.yml (ISO + boot test + screenshot), release.yml (firma + manifest + provenance)
  SECURITY.md         policy di disclosure (radice, per GitHub)
  LICENSE             GPL-3.0 (decisione utente, Fase 1)
```

## 6. Servizi in ascolto (lista chiusa)

Da tenere aggiornata a ogni modifica. Il boot test confronta `ss -tlnp` con questa
lista e fallisce se compare una porta nuova.

Fase 1 (ISO minima): solo servizi Debian essenziali strettamente necessari al boot
test (sshd **disabilitato di default** nella ISO minima; la console seriale è il
canale di verifica). Ogni servizio aggiunto va motivato qui con porta e motivo.

## 7. Registro dipendenze

Ogni nuova dipendenza va registrata **prima** dell'adozione: licenza, manutenzione
(ultimo rilascio, canale), dimensione stimata, motivo. Niente dipendenze senza riga qui.

| Dipendenza | Licenza | Manutenzione | Dimensione | Motivo | Fase |
|---|---|---|---|---|---|
| live-build (Debian) | GPL-3.0 | Debian ufficiale | ~ qualche MB | Costruisce ISO avviabile Trixie da config in `image/` | 1 |
| Smithay | MIT | attivo (0.7.0, 2025-06) | crate Rust, 218 pacchetti transitivi nel lock | Compositor Wayland | 3 |
| tracing / tracing-subscriber | MIT | attivo (tokio-rs) | piccoli | Log strutturato del compositor | 3 |
| Qt Quick runtime modules (`qml6-module-qtquick`, `-qtqml-workerscript`, …) | LGPL-3.0 | Qt / Debian | pochi MB | Caricano la shell QML nell'app e in CI | 3 |
| Qt 6 (模块 Debian: qt6-base, qtdeclarative) | LGPL-3.0 (moduli open) | Qt Company / Debian | decine di MB | Shell QML; usare solo moduli LGPL da Debian, mai commerciali | 3 |
| greetd | MIT | attivo | piccolo | Login manager | 3 |
| Qt 6 Wayland platform plugin (`qt6-wayland`, Debian main) | LGPL-3.0 | Qt / Debian | ~1 MB | Plugin Qt per eseguire la shell su Wayland | live GUI |
| Xorg modesetting + librerie X11/XCB runtime (Debian main) | MIT/X11 | freedesktop, stabile | decine di MB | Display X reale (vt7) per il compositor winit annidato nella ISO live; la finestra si vede sullo schermo | live GUI |
| x11-utils (`xdpyinfo`, Debian main) | MIT/X11 | freedesktop, stabile | ~1 MB | Attesa che Xorg :99 accetti connessioni prima di avviare il compositor | live GUI |
| Firefox ESR (Debian) | MPL-2.0 | Mozilla/Debian security team | ~ 200 MB | Browser predefinito | 4 |
| Flatpak + xdg-desktop-portal | LGPL-2.1 / MIT | Flatpak community / Debian | moderata | Sandbox app + permessi | 5 |
| minisign | ISC | jedisct1 | piccolo binario | Firma manifest OTA (ed25519) | 7 |
| Qt 6 D-Bus (`Qt6::DBus`, pacchetto `libqt6dbus6`) | LGPL-3.0 | Qt / Debian | già in `qt6-base-dev` | IPC del servizio privacy e client della shell | 5 |
| dbus / gdbus / dbus-run-session | GPL-2.0+ o AFL-2.1 | freedesktop, stabile | strumenti di sistema | Session bus privato per test e screenshot; non spedito come dipendenza dell'app | 5 |
| Strumenti installer: sgdisk, cryptsetup, mkfs.vfat/ext4/btrfs, rsync, debootstrap | GPL-2.0 / GPL-3.0 | Debian, attivi | strumenti di sistema, non linkati | Partizionamento, cifratura, filesystem, copia del rootfs e test dell'installer | 6 |
| gitleaks (CI/pre-commit) | MIT | attivo | tool CI | Blocca segreti nel repo pubblico | 1 |
| actionlint (CI) | MIT | attivo (rhysd) | tool CI | Lint workflow; **non** controlla pin SHA né permessi: per questo servono review + pin manuali | 1 |
| shellcheck (CI) | GPL-3.0 | attivo | tool CI | Lint script shell | 1 |

Azioni GitHub di terze parti: pinnate a **SHA di commit** nei workflow (mai `@v4`).
Dependabot propone gli aggiornamenti di SHA. L'immagine Docker di actionlint è
pinnata per digest `sha256:...` (multi-arch amd64/arm64 da Docker Hub, `rhysd/actionlint:1.7.12`).

### Nota Qt licensing (da non dimenticare)

Qt 6 ha moduli commerciali. Regola: usare **solo** moduli disponibili in Debian main
con licenza LGPL/GPL (qt6-base, qtdeclarative, qtwayland, …) e linkare in modo
conforme LGPL (link dinamico). Qualsiasi modulo non presente in Debian main è vietato
finché la licenza non è verificata e registrata qui.

## 8. ISO minima — Fase 1

La ISO di Fase 1 prova solo: *Debian 13 Trixie parte in QEMU/KVM su amd64 e arm64
e raggiunge un login da console*. Nessuna GUI, nessun installer (Fase 6).
Build: live-build con suite `trixie`, architettura del runner; boot test con QEMU
+ console seriale (`console=ttyS0`), attende il prompt di login con timeout e fallisce
se non arriva. In CI: `/dev/kvm` reso accessibile nel job (regole `udev`/gruppo `kvm`)
per accelerazione hardware su x64; su arm64 la stessa verifica va fatta **prima** di
assumerla (se KVM non è disponibile, fallback documentato: accelerazione software,
più lento — non blocca la fase, ma va scritto nel report).

Stato Fase 1 (verificato in CI, run `48312011451`, 2026-12-09):
ISO minima Trixie costruita in container `debian:trixie` (live-build Debian,
non quello Ubuntu: i default Ubuntu — mirror, casper, upstart, GRUB legacy —
rompevano la build su host Ubuntu). Boot test QEMU verde su entrambe le arch:
amd64 con KVM (`debian login:` su ttyS0), arm64 in emulazione software con
firmware UEFI AAVMF (`debian login:` su seriale). GRUB non ha timeout di
avvio automatico nella config generata: il boot test preme Invio via QMP
(tastiera grafica su amd64, console seriale su arm64). SHA-256 ISO:
amd64 `335f910d…`, arm64 `8939b4ac…` (artefatti del run).
Non verificato: boot su hardware reale, Secure Boot, VM UTM locale (Fase 3).

Spazio runner ~14 GB: la build libera spazio prima di live-build
(azione `jlumbroso/free-disk-space` pinnata a SHA) e usa cache apt dove possibile.
Limite job 6h: build e boot test sono job separati collegati da artefatti.

### Nome file ISO (correzione post v0.1.2, 2026-12-10)

Nelle release v0.1.1 e v0.1.2 il nome del file ISO era sempre
`leonos-0.1.0-phase1-<arch>.iso`, anche se il contenuto era nuovo: il nome
suggeriva una ISO vecchia. Da questa correzione il nome della ISO usa la
versione del tag: `leonos-<versione>-<arch>.iso` (senza `v`, senza suffisso
`phase1`). Senza tag (build di `main`), il nome usa `0.1.0-phase1` come prima.
La stessa regola vale per `/etc/leonos-release` dentro la ISO:
`VERSION="<versione-tag o 0.1.0>"`. Nel sistema installato, l'installer
copia `VERSION` dal file `/etc/leonos-release` del rootfs live quando il
formato è valido; se non lo è, usa `0.1.0`.

### Utente demo live (correzione post v0.1.1, 2026-12-10)

La ISO v0.1.1 non aveva nessun utente utilizzabile: root bloccato e nessun
altro account, quindi ogni login alla console falliva (errore di
autenticazione riportato dal proprietario). La ISO live crea ora un utente
`demo` (password `demo`, solo sessione live da console) tramite l'hook
live-build. L'utente non è copiato nel sistema installato: l'installer crea
l'account reale scelto dall'utente (Fase 6). `sudo` non è incluso nella ISO
minima, quindi `demo` non ha privilegi di amministratore.

Correzione post v0.1.3 (2026-12-10): il login mostrava ancora `user` come
utente predefinito. `user` è il nome utente live predefinito di Debian
live-build/live-config (manuale Debian Live, sezione 10.1): senza
`username=` nei parametri di boot, live-boot crea `user` a ogni avvio
accanto a `demo`. La ISO imposta ora `username=demo` nei parametri live,
  così l'unico utente predefinito proposto al login è `demo`.

### GUI live (post v0.1.4, 2026-12-10)

Fino alla v0.1.4 la ISO era solo console: compositor e shell esistevano nel
repo e in CI, ma nessuno dei due entrava nella ISO (lista pacchetti minima,
essun binario compilato, nessuna sessione grafica). Dopo il login su
console l’utente vedeva solo un prompt di testo.

Ora la ISO live avvia la GUI in automatico:

- La build compila `leon-compositor` (Smithay, backend winit annidato) e
  `leon-shell` (Qt 6/QML) in CI e li mette in `/usr/bin` dentro la ISO,
  con i font IBM Plex in `/usr/share/fonts/leonos`.
- Il compositor winit gira **annidato** in Xorg (`Xorg :99` su vt7,
  avviato dalla sessione di login di `demo` su tty1, socket locale
  senza TCP): Xorg fornisce il display X sullo schermo reale e il
  rendering avviene in software (llvmpipe) quando non c’è un driver GPU.
  Il backend DRM/KMS nativo su hardware reale non esiste ancora (vedi
  Stato Fase 3): questa GUI è una sessione annidata.
- All’avvio, systemd fa login automatico come `demo` su `tty1` (solo
  live; il login seriale con password resta disponibile per i test). La
  shell di login di una console fisica è `/usr/local/bin/leonos-session`:
  Xorg `:99` (servizio di sistema `leon-xorg.service` come root, solo
  display; la sessione aspetta che accetti connessioni) →
  `dbus-run-session` → `leon-privacy` → compositor con
  `--command leon-shell`, tutto come `demo` dentro la sessione logind,
  che crea `/run/user/<uid>` per l’utente. Lo stesso script smista per
  terminale: console seriale (`ttyS*`/`ttyAMA*`) → shell bash normale
  per i test, console fisica → sessione grafica. Lo script punta anche
  `XAUTHORITY` sulla sessione logind e non tocca il lock di Xorg (lo
  rimuove solo il servizio display). I marcatori di sessione
  (`LEONOS_PRIVACY_OK`, `LEONOS_GUI_STARTING`) vanno nel journal della
  sessione utente (`user@1000.service`) e, per ridondanza, in un file
  in `/run/user/<uid>` leggibile dal login seriale. Il servizio display
  scrive il proprio log Xorg in `/run/user/<uid>/leonos-xorg.log` per la
  stessa ragione: `demo` senza gruppi di journal non può leggere il
  journal di sistema, e il boot test deve vedere perché Xorg si ferma.
- Il compositor winit apre la sua finestra X su `:99` e disegna la
  shell a tutto schermo: la GUI resta visibile sullo schermo fisico e
  nello screenshot QMP del boot test. Nessun servizio root per la GUI;
  nessun login automatico fuori dalla ISO live.
- Nel sistema installato la sessione è **spenta**: l’installer rimuove
  l’autologin, lo script di sessione, l’account `demo` e la
  sua home. Xorg resta come pacchetto del sistema, nessun servizio.
  La sessione dell’utente installato arriva con greetd (Fase 3, non
  ancora implementato).
- Verifica: il boot test, dopo il login seriale `demo`, controlla il
  journal della sessione utente e il file marcatore per i marcatori di
  sessione, legge il log Xorg in `/run/user/<uid>` e prende uno
  screenshot QMP
  della GUI (`boot-<arch>-shot.ppm`), caricato come artefatto CI.
  La GUI in QEMU non prova fluidità, input reale o DRM: resta
  `NOT VERIFIED` finché non provata in UTM/hardware.

### Stato Fase 3 (2026-12-09)

- `compositor/`: scheletro Smithay 0.7.0 (derivato dall'esempio `smallvil`, MIT,
  avviso in `compositor/NOTICE.md`), backend **winit annidato**. Esporta
  `wl_compositor`, `wl_shm`, `xdg_wm_base` (toplevel con move/resize grab),
  `wl_seat`, `wl_output`, data device; rendering GLES. Smoke test in CI
  (`tests/compositor-smoke.sh` + `wayland-info`): **verde su amd64 e arm64**,
  run `48329018569`.
- `shell/`: app Qt 6 / QML scheletro (Barra superiore, pannello, Dock) con i
  token di Fase 2 e IBM Plex. `Theme.qml` è verificato contro il JSON dei token
  in CI. Screenshot headless su entrambe le arch: run `48330298371`.
- Non implementato e **non verificato**: backend DRM/KMS (bare metal),
  layer-shell, protocollo screenshot, XWayland, lock screen, multi-output,
  sessione interattiva completa (richiede la VM UTM, non ancora creata).

### Stato Fase 4 (2026-12-09)

- `shell/qml/` diviso in componenti: `TopBar` (nome app, menu app con voce
  disabilitata, indicatore privacy, rete, orologio), `Dock` (tile con focus da
  tastiera, hover, punto dell'app attiva), `PrivacyPanel` (4 app con tipo di
  accesso, ora e interruttore revoca/ripristino), `LeonSwitch` e `BarButton`
  (stati hover, focus, disabled). Il pannello privacy resta il componente
  identitario: revoca e ripristino funzionano, i dati sono di esempio locali.
- Scala UI 100–200% via `--scale`; `--scale 1.5` è la prova 150% in CI. La
  scala moltiplica token di testo, spaziatura e raggi insieme (fattore UI), non
  il solo testo: la scala solo-testo separata arriva con Impostazioni.
- Nessuna nuova dipendenza: solo moduli Qt Quick già registrati, niente
  QtQuick.Controls né QtQuick.Shapes.
- Screenshot headless: 3 temi + 1 stato interattivo + 1 a 150%, su amd64 e arm64 (run `48340058956`). In modalità headless l'hover da puntatore è spento: le schermate di review usano stati forzati espliciti.
- Non implementato e **non verificato**: Ricerca, Centro di controllo,
  notifiche, sessione Wayland interattiva, collegamento ai portali XDG.

### Stato Fase 5 (2026-12-09)

- `services/leon-privacy` implementato con l'API D-Bus descritta nella
  sezione 9, storage JSON 0600/0700, retention 7 giorni e revoca persistente.
- Shell: client `PrivacyClient`, pannello privacy con feed reale e
  Impostazioni (Privacy/Updates/About, sidebar con ricerca, Clear history).
- Verificato in CI: test D-Bus su amd64 e arm64 (run `48346191216`);
  screenshot con feed live, stati forzati e 150% su amd64 e arm64 (run
  `48346968597`), con probe del client `available=true accesses=4`.
- Non collegato: `xdg-desktop-portal`; nessun evento reale registrato in
  questa fase. Gli screenshot usano eventi di test inseriti via D-Bus.
- Non verificato: input di tastiera reale in Impostazioni, sessione Wayland
  interattiva, VM UTM (non creata).

## 9. Servizio privacy (Fase 5)

`services/leon-privacy` è un servizio **per utente** sulla sessione D-Bus.
Non usa root, non parla con la rete e non richiede servizi di sistema.

| Voce | Valore |
|---|---|
| Bus name | `org.leonos.Privacy` |
| Oggetto | `/org/leonos/Privacy` |
| Interfaccia | `org.leonos.Privacy` |
| Metodi | `Record(s app, s kind, t timestamp) → b` · `Revoke(s app, s kind) → b` · `Restore(s app, s kind) → b` · `ClearHistory() → b` · `ListAccesses() → s` (JSON versione 1) |
| Segnale | `Changed()` |
| Tipi di accesso | `camera`, `microphone`, `location`, `files` |
| Stato | `$XDG_STATE_HOME/leonos/privacy.json` (fallback `~/.local/state/leonos/`); override `LEONOS_PRIVACY_STATE` per i test; file 0600, directory 0700 |
| Retention | 7 giorni, massimo 1000 eventi; eventi più vecchi di 7 giorni o nel futuro oltre 5 minuti rifiutati |
| Revoche | restano dopo `ClearHistory` |

`ListAccesses` restituisce gli accessi più recenti per primi:
`{"version":1,"accesses":[{"app":"Camera","kind":"camera","timestamp":1765...,"allowed":true}]}`.

La shell (`shell/src/privacyclient.cpp`) legge il servizio e mostra i dati nel
Pannello privacy e nella pagina Privacy di Impostazioni. Se il servizio non è
in esecuzione, l'interfaccia lo dichiara e non mostra dati finti.

**Non collegato in Fase 5:** `xdg-desktop-portal`. Il servizio ha API, storage,
retention e revoca, ma nessun portale scrive eventi reali. Gli screenshot
usano eventi inseriti via D-Bus dal test. Il collegamento ai portali arriva con
l'integrazione Flatpak (fase successiva).

## 10. Installer (Fase 6)

`installer/leon-install` è un backend non interattivo, guidato da un file
JSON. La UI scrive la configurazione e lo esegue con privilegi. Python 3
(solo standard library), nessun accesso alla rete.

| Passo | Scelta |
|---|---|
| Tabella | GPT: `p1` ESP 512 MiB FAT32 · `p2` /boot 1 GiB ext4 · `p3` LUKS2 |
| Root | btrfs con subvolumi `@` e `@home` dentro LUKS2 (Argon2id) |
| /boot | **fuori** da LUKS: GRUB carica kernel e initrd senza cryptodisk; il root si sblocca nell'initramfs |
| Chiave | passphrase utente + recovery key generata, seconda chiave LUKS, scritta una volta con permessi 0600 |
| Boot | GRUB EFI in modalità `--removable` (EFI/BOOT/BOOTX64.EFI o BOOTAA64.EFI) |
| Account | utente in `sudo`, root bloccato, nessun SSH abilitato |
| Hardening | sysctl di `docs/SECURITY.md` in `/etc/sysctl.d/90-leonos-hardening.conf` |
| Payload | albero root preparato (nella live: debootstrap); il test usa debootstrap in un container `debian:trixie` |

Perché `/boot` è fuori da LUKS: GRUB di Debian non sblocca LUKS2 con
Argon2id. Tenere kernel e initrd su ext4 permette LUKS2 con Argon2id, più
forte. Kernel e initrd non contengono dati utente; la protezione dalla
manomissione dipende da Secure Boot, non ancora integrato (dichiarato).

Verifica di Fase 6: lo script `tests/install-test.sh` installa su un'immagine
disco con un rootfs Debian trixie, controlla LUKS2, subvolumi, fstab,
crypttab, utente, permessi e GRUB, apre il volume con password e recovery
key, e avvia il disco installato in QEMU/OVMF (amd64) chiedendo la
passphrase su console seriale fino al prompt di login. Su arm64 l'installazione
e le verifiche girano; l'avvio del disco arm64 non è coperto in questa fase.

Non fatto in Fase 6: immagine live con la UI dell'installer, rilevamento
dischi reale, collegamento UI→backend privilegiato, Secure Boot/shim, TPM,
installazione su hardware reale.

## 11. OTA (Fase 7)

Implementato in Fase 7: manifest firmato per architettura (schema sopra),
`services/leon-updater` (check/update/rollback/status, snapshot btrfs, ripresa
download), workflow `release.yml` (payload + manifest + firma minisign da tag
`v*`, Environment `release`) e test con server locale
`tests/updater-test.sh` su amd64 e arm64: firma valida accettata, firma errata
rifiutata senza toccare il root, downgrade rifiutato, update applicato con
snapshot, rollback che ripristina byte/file il root precedente.

Non fatto in Fase 7: collegamento della pagina Updates nelle Impostazioni al
client (resta il testo statico onesto di Fase 5), canale beta pubblicato,
aggancio GRUB al boot counting, delta update, demone/timer di controllo
periodico, aggiornamento via transazione `apt` (il payload è un albero completo
sincronizzato, non un insieme di pacchetti Debian applicati da dpkg).

## 12. Rifinitura e QA finale (Fase 8)

La Fase 8 non aggiunge funzioni. Chiude tre cose, con prove:

1. **Revisione finale del design**: una nuova serie di screenshot (shell +
   installer, chiaro/scuro/contrasto elevato/150%) giudicata contro i criteri
   in `docs/design-review.md`, con esito binario per criterio. Vecchie serie
   non valgono come revisione finale.
2. **Test di integrazione**: `tests/integration-test.sh` esegue in un unico
   flusso locale (container privilegiato, stessa forma della CI): lint
   statico su repo → installazione su immagine disco → verifica hardening
   (sysctl, root bloccato, LUKS2) → boot del disco installato (amd64) →
   privacy service su session bus privato → OTA con server locale (firma
   valida/manomessa/downgrade/rollback) → controllo porte in ascolto.
   Il report registra esito e run ID per ogni paso.
3. **Report QA**: `docs/qa-report.md` con, per ogni riga della checklist in
   `docs/SECURITY.md` sezione 9: esito `PASS`, `FAIL` o `NOT VERIFIED`,
   prova (comando/run ID) e limite dichiarato. Una riga senza prova non può
   essere `PASS`.

Regole QA:

- Ogni funzione resta verificata su amd64 e arm64 dove il test lo consente;
  dove no (boot arm64, hardware reale), il report dice `NOT VERIFIED`.
- `lynis` è uno strumento di audit esterno: in Fase 8 si esegue dove
  disponibile e si riporta il punteggio reale; la soglia resta da fissare
  solo con misura, mai a sensazione (vedi `docs/SECURITY.md` sezione 9).
- Firewall/AppArmor/sshd sono misure del sistema installato: se la ISO minima
  o il disco di test non li includono, il report li marca `NOT VERIFIED`
  con il motivo, non li inventa.

## 13. Non-obiettivi

- Nessun kernel/driver riscritto.
- Nessun motore browser custom nella 1.0.
- Nessuna sincronizzazione cloud nella 1.0.
- X11 solo come compatibilità opzionale (XWayland), mai sessione primaria.
