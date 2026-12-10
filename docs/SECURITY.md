# LeonOS — Security and Privacy

> Documento **pubblico**. Non contiene segreti, chiavi private o dettagli che aiutino un attaccante oltre quanto serve a verificare le misure.
> Regola: ogni misura ha una verifica concreta. Niente promesse non verificate.
> Disclosure: vedi `SECURITY.md` in radice (GitHub private vulnerability reporting, mai issue pubbliche).

## 1. Modello delle minacce

### Avversari considerati

| Avversario | Capacità | Cosa lo ferma |
|---|---|---|
| Attaccante di rete su Wi-Fi pubblico | sniffing, MITM, scansione porte | firewall default-deny in ingresso, MAC randomization, DNS cifrato opzionale, nessun servizio in ascolto non necessario |
| App installata malevola o curiosa | chiede camera/mic/posizione/file di nascosto | Flatpak + portali XDG, permessi espliciti e revocabili, Pannello privacy con registro 7 giorni |
| Tracking commerciale / telemetria | raccoglie dati d'uso | nessuna telemetria/analytics/crash-report remoto di default; ogni servizio online è opt-in e documentato |
| Ladro del dispositivo spento | legge il disco | LUKS2 di default, chiave di recupero mostrata una volta |
| Catena di fornitura compromessa | pacchetto o ISO manomessi | firme su pacchetti/ISO/manifest, SHA-256, provenance GitHub (attest-build-provenance), build riproducibili dove possibile |
| Attaccante con accesso locale non privilegiato | escalation verso root | nessun login root diretto, sudo via polkit con prompt esplicito, hardening kernel, AppArmor |

### Cosa proteggiamo

- Dati dell'utente sul disco (cifratura a riposo).
- Integrità del sistema agli aggiornamenti (manifest firmato verificato **prima** di interpretarlo).
- Privacy d'uso: nessun dato lascia la macchina senza azione esplicita dell'utente.

### Cosa NON copriamo (dichiarato, non nascosto)

- Attaccante con accesso fisico a macchina **accesa e sbloccata**.
- Compromissione del firmware/hardware sotto il sistema operativo.
- App di sistema fiduciarie (compositor, shell) compromesse: sono nella TCB (trusted computing base); le riduciamo, non le eliminiamo.
- Microfono/camera: l'indicatore in Barra superiore mostra l'uso, ma un microfono hardware sempre attivo non è rilevabile dal software.

## 2. Principi

1. Default sicuri: cifratura on, firewall on, permessi off finché l'utente non dice sì.
2. Nessuna telemetria di default. Ogni rete "a casa" è opt-in e documentata in `docs/SECURITY.md` (endpoint, dati, come disattivare).
3. Minimo privilegio: servizi con utente dedicato, AppArmor, nessun root login.
4. Verificabilità: ogni riga della checklist (sezione 9) ha un comando o un test che la prova.

## 3. Boot e sistema

| Misura | Dettaglio | Verifica |
|---|---|---|
| Cifratura LUKS2 di default | attiva in installazione; chiave di recupero mostrata una volta (testo + QR), conferma richiesta | installazione in VM: `cryptsetup luksDump` su partizione dati OK; test GUI installer (Fase 6) |
| Secure Boot | shim + GRUB firmati Debian (chiave Microsoft UEFI CA già presente); LeonOS firma solo il necessario; procedura MOK documentata | **solo hardware reale** — in VM si può provare con firmware OVMF+SecureBoot, ma il risultato va marcato "non verificato su hardware" finché non provato su PC reale |
| Hardening kernel (sysctl) | `kernel.kptr_restrict=2`, `kernel.dmesg_restrict=1`, `kernel.unprivileged_bpf_disabled=2`, `kernel.yama.ptrace_scope=1`; lockdown dove compatibile | script in `tests/` che legge `/proc/sys/...` e confronta con i valori attesi; eseguito in CI in boot test |
| Nessun login root | `PermitRootLogin no` (SSH), account root disabilitato in login grafico | boot test: tentativo di login root via console seriale fallisce come atteso |
| sudo via polkit | prompt grafico esplicito, mai password salvata in chiaro | review manuale + test che `sudo -n true` da sessione non interattiva fallisca |
| AppArmor di default | attivo con boot parameter; profili per servizi principali (`leon-updater`, `leon-privacy`, greetd) | `aa-status` in boot test: profili caricati, modalità enforce per i servizi LeonOS |
| Aggiornamenti di sicurezza auto | `unattended-upgrades` per soli pacchetti di sicurezza Debian | `unattended-upgrades --dry-run` in CI pulito |

Chiavi private di firma: **mai nel repo**. Vivono solo come secret dell'Environment GitHub `release` (reviewer obbligatorio). Nel sistema installato sta solo la chiave pubblica, che non cambia via OTA senza procedura dedicata documentata.

### 3.1 Installer (Fase 6)

- LUKS2 su tutto il root (btrfs `@`/`@home`), Argon2id. `/boot` resta fuori da LUKS per compatibilità con GRUB; kernel e initrd non contengono dati utente. La manomissione di `/boot` è rilevabile solo con Secure Boot, non ancora integrato (limite dichiarato).
- Nome ISO e versione: il nome file della ISO di release usa la versione del tag (`leonos-<versione>-<arch>.iso`) e `/etc/leonos-release` nella ISO riporta la stessa `VERSION`. Nel sistema installato l'installer copia `VERSION` dal rootfs live se il formato (`x.y.z`) è valido, altrimenti usa `0.1.0`. Un nome che non corrisponde al tag è un difetto di release: impedisce all'utente di distinguere ISO diverse.
- Utente demo live: la ISO di prova crea l'utente `demo` (password `demo`) solo per la sessione live. Non è presente nel sistema installato (l'installer crea l'account reale), non ha `sudo` nella ISO minima e root resta bloccato. Chiunque tenga la ISO può entrare come `demo`; i dati della sessione live non vanno trattati come privati.
- Utente live predefinito: `user` è il nome predefinito di Debian live-config; senza `username=demo` nei parametri di boot la ISO creerebbe anche `user` a ogni avvio. La ISO imposta `username=demo`: al login l'unico utente proposto è `demo`, nessun secondo account noto.
- GUI live (post v0.1.4): la sessione grafica live entra in automatico come `demo` su `tty1` (autologin systemd, solo ISO live). Il livello di fiducia non cambia: `demo` resta senza `sudo`, root resta bloccato e l’autologin non concede privilegi. Nel sistema installato l’installer spegne autologin e sessione live: nessun ingresso automatico sul disco. Correzione: il tentativo precedente (servizio di sistema `leonos-gui.service` + Xorg root su vt7) è stato sostituito dalla sessione di login di `demo`; nessun servizio root per la GUI. Il display Xorg `:99` è un servizio di sistema come root (solo il display: la GUI resta nella sessione di `demo`); come utente, Xorg non può aprire vt7. Socket locale senza TCP, nessun altro servizio root per la GUI. La sessione non rimuove il lock di Xorg di root; i marcatori di sessione stanno anche in un file sotto `/run/user/<uid>` (0700, visibile solo a `demo`). Il servizio display scrive il log Xorg nello stesso runtime dir (`StandardOutput=append:...`): niente nuovo accesso a dati, solo diagnostica che `demo` può leggere.
- Recovery key: seconda chiave LUKS generata, scritta una volta su file 0600. Senza di essa il disco non si recupera.
- Account: root bloccato (`passwd -l root`), l'utente installato è in `sudo`; SSH non abilitato.
- Hardening sysctl scritto su `/etc/sysctl.d/90-leonos-hardening.conf`; verifica nel test di installazione.
- Il backend rifiuta una configurazione leggibile da gruppo/altri, un target già montato, un disco sotto 8 GiB e (senza `wipe`) un disco con firme esistenti. La passphrase non appare mai sulla riga di comando.
- Verifica: `tests/install-test.sh` controlla LUKS2, recovery key, fstab/crypttab, account, permessi e boot del disco installato (amd64, passphrase su seriale fino al login). arm64: installazione e verifiche, senza boot.

## 4. Rete

| Misura | Dettaglio | Verifica |
|---|---|---|
| Firewall nftables default-deny in ingresso | eccezioni solo da interfaccia grafica (azione esplicita dell'utente) | test CI: connessione in ingresso su porta 22 bloccata di default |
| MAC randomization Wi-Fi | in scansione e in connessione, attivabile per-rete | `nmcli` / NetworkManager config verificata in boot test |
| DNS cifrato opzionale | DoH o DoT con provider scelto dall'utente; nessun provider preimpostato che raccolga dati | nessun provider scritto di default nei file di config generati; wizard chiede la scelta (Fase 6) |
| Servizi in ascolto minimi | elenco chiuso e documentato in `docs/ARCHITECTURE.md` | `ss -tlnp` in boot test confrontato con lista attesa; fallisce se compare una porta nuova |

## 5. Applicazioni

- **Flatpak + portali XDG** per file, camera, microfono, posizione, notifiche. Ogni permesso è concesso/negato dall'utente e revocabile dal Pannello privacy. Verifica: app di test Flatpak senza permesso camera → `xdg-desktop-portal` nega; con permesso → funziona; revoca → torna negato (test di integrazione, Fase 5).
- **Browser predefiniti:** Firefox ESR (decisione utente, Fase 1) con profilo di hardening documentato in `docs/` (telemetria off, tracking protection on, cookie di terze parti bloccati di default). Nessun motore browser custom nella 1.0.
- **Indicatore privacy:** microfono/camera in uso → indicatore in Barra superiore. Verifica con app di test che apre la camera.
- **Servizio privacy (`leon-privacy`, Fase 5):** servizio per utente sulla sessione D-Bus, senza root e senza rete. Log locale in `$XDG_STATE_HOME/leonos/privacy.json`, file 0600 e directory 0700; retention 7 giorni (max 1000 eventi); le revoche restano dopo "Clear history". Limite dichiarato: qualsiasi processo dello stesso utente può chiamare il servizio (stesso dominio di fiducia della sessione). I portali XDG non sono ancora collegati: in Fase 5 nessun evento reale viene registrato; i test inseriscono eventi via D-Bus.

## 6. Dati

- Backup locale cifrato come funzione base (Fase 5+); nessuna sincronizzazione cloud nella 1.0.
- Nessun dato dell'utente lascia la macchina senza azione esplicita.
- Log minimi, con rotazione, senza contenuti personali (niente nomi file utente nei log di sistema per default), visibili all'utente. Verifica: `journalctl` su boot test non contiene path della home utente.

## 7. Aggiornamenti (OTA) — sicurezza

- Manifest e artefatti firmati (ed25519/minisign). Il client verifica la **firma del manifest prima** di leggerne il contenuto, poi firma e hash dell'artefatto prima di applicarlo. Verifica fallita → aggiornamento scartato e registrato (test CI con manifest a firma errata, Fase 7).
- Anti-downgrade: mai versioni più vecchie, salvo rollback esplicito (`rollback` esplicito dichiarato, non un downgrade OTA).
- Nessun riavvio forzato: l'utente sceglie l'orario. `leon-updater` è un client CLI invocato esplicitamente; nessun timer, nessun demone in Fase 7.
- Il client non contiene token e non usa la REST API GitHub senza token: scarica un manifest per architettura da URL statico (`leonos-latest-<arch>.json`); il manifest di un'altra architettura viene rifiutato.
- L'aggiornamento è applicato con snapshot btrfs preliminare; rollback automatico se il boot non si completa (boot counting allo stato locale del client: oltre 3 avvi senza conferma → rollback; collegamento GRUB rimandato, gap dichiarato).
- Estrazione sicura del payload: rifiuta membri con percorso assoluto, `..`, device/FIFO, e symlink/hardlink che puntano fuori dalla directory di staging. La directory snapshot è 0700 root: contiene copie di file di sistema.

## 8. Supply chain e CI

- `permissions: {}` a livello di workflow; ogni job solo i permessi necessari (`contents: write` solo al job di release).
- Ogni action di terze parti pinnata a **SHA di commit** (mai tag mobili). Dependabot propone gli aggiornamenti di SHA.
- Niente `pull_request_target` con checkout del codice PR. I fork non ricevono segreti.
- Release e firma: solo da tag protetti `v*`, dentro Environment `release` con reviewer obbligatorio.
- Protezione branch `main`, protezione tag `v*`, Dependabot, secret scanning + push protection abilitati (configurazione documentata in `docs/DEVELOPMENT.md` sezione GitHub).
- Provenance con `actions/attest-build-provenance` per ISO e manifest.
- `SOURCE_DATE_EPOCH` per build riproducibili (eccezioni documentate se non raggiungibili).
- `gitleaks` in pre-commit e in CI: nessun segreto nel repo pubblico. `.env`, chiavi, immagini VM e dati personali sono in `.gitignore` e bloccati da gitleaks.

## 9. Checklist verificabile (gate per ogni release)

Eseguita in CI e registrata nel report QA (`docs/qa-report.md`, Fase 8).
Esito per riga: `PASS` (con prova), `FAIL` (con prova) oppure
`NOT VERIFIED` (con motivo). Una riga senza prova non è mai `PASS`.

- [ ] `lynis audit system` misurato e riportato con punteggio reale; soglia da fissare solo con misura (in Fase 8: audit eseguito su disco installato in CI; se `lynis` è assente lo script registra `LYNIS_MISSING`).
- [ ] Porta 22 in ingresso bloccata di default (nftables). In Fase 8: verificabile solo su un sistema con nftables attivo e servizio in ascolto; sul disco di test senza firewall la riga resta `NOT VERIFIED`.
- [ ] Nessuna porta in ascolto oltre la lista approvata (`ss -tlnp` vs atteso in ARCHITECTURE sezione 6). In Fase 8: controllo su disco installato prima dello shutdown del container di test.
- [ ] sysctl di hardening ai valori attesi (`kernel.kptr_restrict`, `dmesg_restrict`, `unprivileged_bpf_disabled`, `yama.ptrace_scope` in `/etc/sysctl.d/90-leonos-hardening.conf` e attivi a runtime nel test di boot).
- [ ] AppArmor enforce per i servizi LeonOS. In Fase 8: profili LeonOS non spediti nella ISO minima → `NOT VERIFIED` finché i profili esistono davvero.
- [ ] LUKS2 attivo sulla partizione dati dopo installazione.
- [ ] Nessun login root (console e SSH): root bloccato nel disco installato; SSH non abilitato (nessun servizio sshd).
- [ ] Nessuna connessione di rete in uscita di default a endpoint del progetto (nessuna telemetria): verifica con log firewall su boot pulito. In Fase 8: senza firewall la riga resta `NOT VERIFIED`; il codice dei servizi non contiene endpoint di progetto (verifica statico con grep nei sorgenti).
- [ ] Manifest OTA a firma errata rifiutato (test Fase 7: `tests/updater-test.sh`, firma errata e downgrade rifiutati, rollback byte-identico).
- [ ] gitleaks pulito su repo e su ogni PR.
- [ ] ISO e manifest firmati, SHA-256 pubblicati, provenance presente. In Fase 8: verificabile solo dopo un tag `v*` reale con chiave di produzione; senza tag resta `NOT VERIFIED`.

## 10. Stato per fase

| Fase | Implementato | Verificato | Note |
|---|---|---|---|
| 6 Installer | Backend `leon-install`: GPT, LUKS2/Argon2id + btrfs, recovery key, /boot ext4, GRUB EFI, utente sudo, root bloccato, hardening sysctl; prototipo UI Disk/Account/Confirm | test di installazione e boot del disco installato su amd64; install e verifiche su arm64 | live ISO con UI installante e rilevamento dischi non fatti; Secure Boot/TPM non verificati; hardware reale non provato |
| 5 Privacy e Impostazioni | Servizio `leon-privacy` (D-Bus, JSON, retention 7 giorni, revoca persistente), client shell, pannello privacy con dati reali del servizio, finestra Impostazioni con Privacy/Updates/About e ricerca | test D-Bus su amd64 e arm64 (run `48346191216`): record, revoca/ripristino, retention, ordine, permessi 0600/0700; screenshot con feed live (run `48346968597`) | portali XDG non collegati: nessun evento reale nella 1.0 di questa fase; input di tastiera reale non provato; nessun socket di rete aperto dal servizio |
| 4 Shell interattiva | Barra superiore con menu app, Dock, pannello privacy con revoca/ripristino, stati hover/focus/disabled, scala UI 100–200% | screenshot headless in CI su amd64 e arm64 (3 temi, stati, 150%), run `48340058956` | dati di esempio locali: nessun feed reale dai portali XDG (Fase 5); input da tastiera reale non provato; nessun nuovo servizio di rete |
| 3 Compositor e shell | Compositor Smithay minimale, shell QML scheletro, gate contrasto e token | build + smoke Wayland su amd64 e arm64 (run `48329018569`); screenshot shell su amd64 e arm64 (run `48330298371`); nessuna porta di rete aperta dal compositor | DRM hardware, sessione interattiva e XWayland non verificati |
| 1 Fondazioni | Documento, CI lint con gitleaks, permissions minime, ISO minima Trixie + boot test QEMU | actionlint + gitleaks + shellcheck in CI; boot test verde amd64 (KVM) e arm64 (software+AAVMF), run `48312011451`, login prompt verificato su seriale | hook sysctl presente nella ISO; verifica valori a runtime in Fase 5. Non verificato: hardware reale, Secure Boot, VM UTM locale |
| 5 Sicurezza di default | — | — | checklist sezione 9 si attiva qui |
| 7 OTA | Manifest firmato per architettura (minisign/ed25519), payload tarball con SHA-256, `leon-updater` CLI (check/update/rollback/status, snapshot btrfs, boot counting locale), `release.yml` da tag `v*` con Environment `release` | `tests/updater-test.sh` con server locale su amd64 e arm64: firma valida, firma errata rifiutata senza modifiche, downgrade rifiutato, update + snapshot, rollback byte-identico | pagina Updates non collegata al client; canale beta non pubblicato; aggancio GRUB al boot counting non fatto; nessun delta; nessun timer/demone |
| 8 Rifinitura e QA | Revisione finale design (nuova serie screenshot + esito per criterio), `tests/integration-test.sh`, report QA `docs/qa-report.md` | run CI lint/design/shell/compositor/services/installer/updater/build con run ID registrati nel report; integrazione locale in container privilegiato | hardware reale, Secure Boot/TPM, sessione Wayland interattiva, release firmata reale: `NOT VERIFIED` con motivo |

Ciò che richiede hardware reale (Secure Boot, TPM, driver, fluidità animazioni) resta marcato **non verificato** finché non provato su hardware reale amd64.
