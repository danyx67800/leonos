# LeonOS — Design

> Fonti di verità: questo documento. Se una scelta cambia, aggiornalo prima del codice.
> Priorità: design > sicurezza e privacy > installazione e aggiornamento.

## 1. Concetto

> **Un tavolo di lavoro calmo: poche cose sul tavolo, tutto al suo posto, niente che chieda attenzione senza motivo.**

Il prodotto non imita l'aspetto di un concorrente. Ne usa l'ergonomia (barra superiore, Dock, Centro di controllo, Ricerca) con nomi e componenti propri. Il nome "LeonOS" non usa nomi, loghi o asset proprietari altrui: niente SF Pro, SF Symbols, logo Apple, "macOS", "Finder", "Spotlight".

### Principi

- **Calma.** Poche superfici, poche decisioni, nessun rumore visivo.
- **Privacy leggibile.** L'utente vede sempre quali app accedono ai suoi dati e può revocarlo con un clic. Il Pannello privacy è il componente identitario.
- **Nessuna sorpresa.** Gli aggiornamenti non riavviano da soli. I default sono sicuri.

## 2. Cosa è vietato (vincolante)

- Gradienti viola/blu su bianco, blob decorativi, sfumature casuali.
- Glassmorphism ovunque. Il vetro è ammesso **solo** su: Barra superiore, Pannello notifiche/Centro di controllo. Richiede blur reale e contrasto verificato (sezione 6).
- Card con ombra morbida ovunque; raggi di 16px su ogni elemento.
- Emoji come icone di sistema.
- Font di default senza scelta (Inter, Roboto, Arial, `system-ui` come unico font).
- Icone di librerie generiche (Font Awesome, Material) usate così come sono.
- Animazioni decorative. Ogni movimento spiega uno stato o una relazione.
- Hero section, testi marketing, badge "New!", lorem ipsum nelle schermate.
- Più di un accento forte.

## 3. Palette — token

Massimo 3 neutri + 1 accento per tema. Tutti i testi rispettano **WCAG AA** (rapporto ≥ 4.5:1 per testo normale, ≥ 3:1 per testo grande).

Neutri (scala di superficie, dal fondo agli elementi sollevati):

| Token | Chiaro | Scuro | Contrasto elevato |
|---|---|---|---|
| `--color-surface-0` (sfondo) | `#F4F3F0` | `#17181A` | `#000000` |
| `--color-surface-1` (pannello) | `#FFFFFF` | `#212226` | `#0A0A0A` |
| `--color-surface-2` (elemento sollevato) | `#ECEAE5` | `#2A2B30` | `#1A1A1A` |
| `--color-surface-3` (hover/bordo forte) | `#DDDAD2` | `#3A3B41` | `#2E2E2E` |
| `--color-text-primary` | `#1B1C1E` | `#F2F1ED` | `#FFFFFF` |
| `--color-text-secondary` | `#55534E` | `#B9B7B0` | `#E8E8E8` |
| `--color-text-disabled` | `#86837C` | `#7A7871` | `#9A9A9A` |
| `--color-accent` (un solo accento) | `#0B6E4F` (verde bosco) | `#3ECF8E`→ da verificare AA su scuro, vedi nota | `#7DFFC4` |

Nota accento: `#0B6E4F` su `#F4F3F0` = 5.64:1, su `#FFFFFF` = 6.25:1 (AA per testo, misurato). Su scuro `#3ECF8E` = 8.90:1 su `#17181A`, 7.96:1 su `#212226`. Valori misurati in Fase 2 con `scripts/check-contrast.py` (57/57 coppie PASS, inclusi stati danger/warning e anello di focus ≥3:1). Il testo disabilitato è esente da AA per WCAG ma tenuto ≥3:1 per leggibilità; in Fase 2 è stato scurito (chiaro `#86837C`, scuro `#7A7871`) per rispettare quel minimo. Non dichiarare AA senza misura.

Errori/attenzione (non sono accenti decorativi, solo stati): `--color-danger #B3261E` (chiaro) / `#F2B8B5` (scuro); `--color-warning #8A5A00` / `#FFD28A`. Usati solo per stati reali.

Verifica (implementata in Fase 2): `scripts/check-contrast.py` calcola i rapporti per ogni coppia testo/superficie dei tre temi e fallisce sotto AA. Gira in CI (job `contrast`).

## 4. Tipografia

Due famiglie con carattere, con licenza libera verificata (vedi `design/fonts/`):

- **Testo/UI:** IBM Plex Sans (OFL 1.1) — scelta da confermare in Fase 2 dopo prototipo. Alternativa: Source Sans 3.
- **Mono/terminale:** IBM Plex Mono (OFL 1.1) — stessa famiglia, coerente.

Scala (base 4px, passo modulare 1.25):

| Token | Dimensione | Uso |
|---|---|---|
| `--text-caption` | 12px | etichette secondarie, stato |
| `--text-body` | 14px | testo standard UI |
| `--text-title` | 17px | titoli di pagina Impostazioni |
| `--text-display` | 26px | primo avvio, Ricerca |

Scalatura del testo di sistema: supportata (multiplicatore utente 100–200%, i layout non si rompono — criterio di review in `docs/design-review.md`). La shell (Fase 4) applica la scala come fattore UI: token di testo, spaziatura e raggi si moltiplicano insieme (`--scale`, default 1.0). Screenshot a 150% in CI. La scala solo-testo separata, se servirà, è una funzione di Impostazioni in una fase successiva.

## 5. Spaziatura, raggi, elevazione

- **Spaziatura:** base **4px**. Scala fissa: 4, 8, 12, 16, 24, 32, 48. Niente valori fuori scala.
- **Raggi (max 3 valori, ciascuno con senso):**
  - `--radius-0: 0` — finestre massimizzate / a tutto schermo.
  - `--radius-1: 6px` — controlli (bottoni, campi, voci di menu).
  - `--radius-2: 12px` — pannelli, finestre, schede (Dock, Centro di controllo).
  Niente raggio 16px ovunque.
- **Elevazione (max 3 livelli), una sola sorgente di luce dall'alto:**
  - L0: nessuna ombra (superfici piane).
  - L1: `0 1px 2px rgba(0,0,0,.08)` — barra superiore, Dock.
  - L2: `0 8px 28px rgba(0,0,0,.18)` — finestre, pannelli modali.
  Ombre coerenti, mai decorative su card in lista.

## 6. Vetro (glass)

Ammesso solo su Barra superiore e pannello Centro di controllo/notifiche. Requisiti: blur reale del compositor (non CSS finto), tinta della superficie sotto, testo sopra sempre ≥ AA anche sullo sfondo più chiaro (misurato in review con wallpaper più chiaro e più scuro).

## 7. Icone

Set proprietario **Leon Icons**, griglia 24px, tratto 1.5px, angoli coerenti, allineamento ottico verificato per forma (cerchio, quadrato, linea orizzontale non stanno nella stessa scatola).

Punto di partenza ammesso: set open source con licenza verificata (es. Lucide, ISC — da adattare a tratto 1.5px e griglia 24px). Vietato usare Font Awesome/Material così come sono. Ogni icona aggiunta va registrata in `design/icons/README.md` con origine e licenza.

## 8. Movimento

- Durate: **150–250 ms** per micro-interazioni; apertura pannelli ≤ 250 ms.
- Curve: ease-out per entrata, ease-in per uscita; spring leggeri solo per Dock (ingrandimento) e finestre.
- Ogni animazione comunica: apertura/chiusura, trascinamento, stato attivo, navigazione.
- `prefers-reduced-motion`: rispettato — animazioni ridotte a dissolvenza istantanea o disattivate, impostazione di sistema collegata.

## 9. Sfondi

Tre wallpaper **originali**, procedurali o disegnati (SVG generato da script versionato in `design/wallpapers/`). Niente gradienti stock, niente foto di terzi senza licenza. Devono superare la prova contrasto con Barra superiore in vetro (sezione 6).

## 10. Componenti (nomenclatura propria)

| Nome LeonOS | Funzione |
|---|---|
| **Barra superiore** | Menu a sinistra (nome app attiva, menu app); a destra: rete, batteria, indicatore privacy, orologio. Indicatore microfono/camera sempre visibile quando in uso. |
| **Dock** | Icone nitide, indicatore discreto dell'app attiva (punto), ingrandimento solo se fluido (60fps su hardware target, verificato fuori CI), configurabile (dimensione, ingrandimento on/off, posizione). |
| **Finestre** | Controlli chiudi/minimizza/massimizza con posizione configurabile (sinistra/destra); decorazione lato client; resize con feedback chiaro (cursore + evidenziazione bordo). |
| **Ricerca** | Overlay globale: campo grande, risultati raggruppati (App, File, Impostazioni), **nessuna pubblicità, nessun risultato web di default**. |
| **Centro di controllo** | Rete, Bluetooth, audio, luminosità, Non disturbare, stato privacy — un solo scopo per controllo, stati leggibili senza aprire Impostazioni. |
| **Pannello privacy** | Elenco app che hanno usato camera, microfono, posizione o file negli ultimi 7 giorni, con orario e interruttore di revoca. Componente identitario: massima cura. |
| **Notifiche** | Silenziose di default per app non essenziali, raggruppate per app, mai in maiuscolo, mai su schermo bloccato se sensibili. |
| **Impostazioni** | Sidebar con ricerca; ogni pagina ha un solo scopo. |

### 10.1 Impostazioni (Fase 5)

- Finestra centrata, larghezza massima 960px logici (limitata allo spazio
  disponibile), sidebar 240px con campo di ricerca; una pagina = uno scopo.
- Pagine di Fase 5: **Privacy** (feed reale dal servizio `leon-privacy`,
  ultimi 7 giorni, revoca/ripristino, "Clear history"), **Updates** (stato
  onesto: nessun servizio OTA in questa build), **About** (versione, base,
  licenza, telemetria assente).
- Il Pannello privacy e la pagina Privacy leggono lo stesso servizio: nessun
  dato finto nell'app. Stati vuoti espliciti: servizio non in esecuzione,
  nessun accesso registrato.
- La ricerca filtra le pagine per titolo; nessun risultato mostra un
  messaggio, non una lista vuota senza spiegazione.

### 10.2 Installer (Fase 6)

- Flusso: **Disk → Account → Confirm**. Una decisione per schermata.
- Card centrata, larghezza massima 720px logici; indicatore di passo
  testuale (1 Disk · 2 Account · 3 Confirm); footer con Back/Continue.
  "Install" è l'unica azione con accento pieno.
- Disk: un solo disco selezionato, dimensione reale, avviso che il disco
  viene cancellato. Nessuna opzione avanzata in questa fase.
- Account: nome completo, username, password; nota che root resta
  disabilitato e che l'utente può usare sudo.
- Confirm: riepilogo (disco, LUKS2, btrfs, utente, hostname) e avviso
  esplicito che i dati vengono cancellati. Dopo l'installazione la chiave
  di recupero è mostrata una volta (testo; QR in una fase successiva).
- Niente marketing, nessun consenso pre-selezionato, niente telemetria.
- In Fase 6 la UI è un prototipo navigabile; il backend reale è testato in
  CI. Il collegamento UI→backend privilegiato arriva con l'immagine live.

## 11. Processo obbligatorio (Fase 2+)

1. Prototipo statico (HTML/CSS o QML) prima dell'implementazione.
2. Screenshot generati dalla CI e scaricati con `gh run download` — si giudicano le immagini, non le descrizioni del codice.
3. Ogni fase UI: review in `docs/design-review.md` in tema chiaro, scuro e contrasto elevato. Criteri: gerarchia visiva, allineamento, densità, coerenza dei raggi, contrasto, stati hover/focus/disabled, testo al 150%.
4. Almeno un giro di critica per componente principale: cosa è cambiato e perché, scritto in `docs/design-review.md`.
5. Se un criterio fallisce, si corregge e si rifà il ciclo build → screenshot.

Rendering in CI è software (llvmpipe): **non** si giudica la fluidità delle animazioni in CI, ma su UTM/hardware reale.
