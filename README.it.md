# Driver open per Sharp MX-3060N

[English](README.md) · Italiano

Un driver di stampa open source per la **Sharp MX-3060N**, multifunzione a
colori: un PPD scritto a mano con le opzioni reali della macchina, un piccolo
filtro CUPS e una riga di comando per stato, toner e default della macchina —
senza il pacchetto driver di Sharp.

| | Linux (CUPS) | Windows |
|---|---|---|
| Stampa | PPD + filtro di questa repo | `windows/SharpPrint.ps1` (PJL + PCL propri) |
| La nostra finestra con anteprima | `tools/sharpwindow` | `windows/SharpPrint.ps1` |
| Solo opzioni standard, col driver incluso | — | `windows/Install-SharpMX3060.ps1` |
| Formato, cassetto, fronte/retro, risoluzione, risparmio toner | opzioni del PPD → PJL | finestra dell'app |
| Colore, chiaro scuro, contrasto, inverti | opzioni del PPD → Ghostscript | finestra dell'app, via Ghostscript |
| Densità toner, fascicola, raggruppa copie | opzioni del PPD → PJL | finestra dell'app |
| Tipo di carta per ogni cassetto e per il multiuso | opzioni del PPD → PJL | finestra dell'app |
| Poster | opzione del PPD → `pdfposter` | non ancora nell'app |
| Profili salvati | `presets/` + `sharpctl preset` + la finestra | *Salva profilo* / *Richiama*, gli stessi JSON |
| Stato e toner | `sharpctl` (PJL + SNMP) | *Stato* nell'app |
| Scansione, fax, rubrica | non supportati | non supportati |

La stampa è completa. Scansione, fax, Sharpdesk e la parte contatori/login delle
utility Sharp **non** sono coperte: nessun progetto open source le implementa per
questa famiglia, e servirebbe un reverse engineering modello per modello.

## Download

Le due versioni sono in questa repo:

- **Linux**: `filter/`, `ppd/`, `scripts/`, `tools/sharpwindow` — installa con
  `sh scripts/install-linux.sh --host <stampante>`, poi apri la finestra con
  `python3 tools/sharpwindow`.
- **Windows**: `windows/SharpPrint.ps1` (l'app, serve Ghostscript per i PDF) o
  `windows/Install-SharpMX3060.ps1` per la sola coda; entrambi come amministratore.

`tools/sharpwindow` richiede `python3-tk` (`sudo apt install python3-tk`) e CUPS con
la coda dello script; `windows/SharpPrint.ps1` richiede Ghostscript per Windows
(`winget install Ghostscript.Ghostscript`) per PDF e PostScript, nient'altro per PCL
e testo.

Su GitHub, *Code → Download ZIP* le prende entrambe senza git; `make dist`
costruisce `sharp-mx3060-open-driver-<versione>.tar.gz`. Il job `release`
pubblica quell'archivio come release GitHub (v1.8.0, e di nuovo a ogni push su
main con una versione nuova): i due installer sono in un solo download.

### Anteprima dell'interfaccia

`index.html` è un mockup delle due finestre di stampa — quella di CUPS su Linux e
quella delle preferenze di Windows — con le stesse impostazioni, il tipo di carta
di ogni cassetto e i profili salvati, collegati alla riga PJL e all'argomento di
Ghostscript che il filtro usa. Si apre con **Run**; è una pagina, non il driver.

<p align="center">
  <img src="docs/screenshot-linux.svg" width="300" alt="Linux: finestra di stampa con formato, cassetto, colore e finitura">
  <img src="docs/screenshot-windows.svg" width="300" alt="Windows: preferenze stampa con le schede Layout e Colore">
</p>

<p align="center">
  <img src="docs/screenshot-console.svg" width="360" alt="Profili preimpostati e l'intestazione PJL che il filtro invia">
</p>

<p align="center">
  <img src="docs/screenshot-proof.svg" width="520" alt="Anteprima con la foto di prova: colore, scala di grigi, invertito e pagine per foglio">
</p>

<p align="center">
  <img src="docs/screenshot-app-linux.svg" width="330" alt="tools/sharpwindow: impostazioni a sinistra, il foglio di prova a destra">
  <img src="docs/screenshot-app-windows.svg" width="330" alt="SharpPrint: impostazioni a sinistra, il foglio di prova a destra">
</p>

Le immagini sono le stesse finestre, lo stesso foglio di prova e le finestre delle
app disegnati in SVG da `index.html`, `tools/sharpwindow` e
`windows/SharpPrint.ps1`.

## Come funziona

La MX-3060N è a colori e parla PCL6 (PCL-XL) con compatibilità PCL5 e PJL. Il
driver è quindi in tre parti:

1. **Rendering** — il device `pxlcolor` (colore) o `pxlmono` (scala di grigi) di
   Ghostscript trasforma PDF o PostScript in PCL-XL. È open source, già pacchettizzato
   ovunque ed è veloce.
2. **Regolazione colori** — luminosità, contrasto e inversione sono una funzione di
   trasferimento PostScript passata a Ghostscript con `-c … settransfer`, applicata
   a ogni pagina mentre viene resa. Qui non si indovina nessun comando della
   stampante.
3. **Opzioni del lavoro e finitura** — il filtro avvolge il risultato in un header
   PJL costruito dalle opzioni del PPD (carta, tipo, cassetto, fronte/retro e
   rilegatura, risoluzione, risparmio toner, densità, fascicolazione, copie). Il
   poster si fa prima del rendering, con `pdfposter`. Sono le parti che il
   pacchetto CUPS di Sharp non esprime.

Il PPD è nostro: ogni opzione mappa su un argomento di Ghostscript o su una riga
PJL in `filter/sharp-mx3060-filter`, nelle tabelle in cima al file. Quando la
macchina ignora un'impostazione, si modifica la tabella — nessuna ricompilazione.

Requisiti: CUPS 2.2 o più recente, Ghostscript con i device `pxlcolor` e
`pxlmono` (`ghostscript` su Debian/Ubuntu e Fedora), `pdfposter` per la stampa
poster e `pdfjam` per le pagine per foglio.

## Linux: installazione

```sh
git clone https://github.com/gsepp86/sharp-mx3060-open-driver
cd sharp-mx3060-open-driver
sh scripts/install-linux.sh --host 192.168.1.50
```

(`sh` funziona anche prima che lo script abbia il permesso di esecuzione.)

Lo script installa il filtro in `/usr/lib/cups/filter`, crea la coda
`Sharp-MX-3060N` con A4, fronte/retro lato lungo e cassetto automatico, e
stampa i comandi successivi. Con `--name` e `--uri` si cambiano il nome della
coda o l'indirizzo della stampante (`ipp://`, `lpd://`, …).

Equivalente manuale:

```sh
sudo install -m 0755 filter/sharp-mx3060-filter /usr/lib/cups/filter/
sudo lpadmin -p Sharp-MX-3060N -E -v socket://192.168.1.50:9100 \
     -P "$PWD/ppd/sharp-mx3060n.ppd" -o PageSize=A4 -o Duplex=DuplexNoTumble
```

Cambiare un default dopo passa da CUPS come sempre:

```sh
lpadmin -p Sharp-MX-3060N -o MediaSource=Tray2 -o Resolution=1200dpi
```

## Windows: installazione

Il pacchetto di Sharp installa un servizio spooler, uno status monitor, un
downloader del firmware e una rubrica accanto al driver vero e proprio. Questo
script invece aggiunge la coda con il **driver PCL6 di Microsoft** incluso in
Windows:

```powershell
# PowerShell come Amministratore
.\windows\Install-SharpMX3060.ps1 -Address 192.168.1.50 -Duplex LongEdge -PaperSize A4
```

Opzioni: `-PrinterName`, `-Duplex None|LongEdge|ShortEdge`, `-PaperSize`,
`-DriverName` per forzare un driver PCL6 già installato.

Le impostazioni stanno in *Proprietà stampante → Preferenze*, e la coda si può
distribuire con le criteri di gruppo o `Add-Printer -ConnectionName` come le
altre. Per togliere del tutto il pacchetto di Sharp basta disinstallarlo da
*App e funzionalità*: la coda del driver continua a funzionare.

La scansione su Windows richiede ancora il software Sharp, oppure la scansione su
FTP/SMB/e-mail configurata dal pannello della macchina — nessun driver.

## `sharpctl`: stato, toner, default

```sh
python3 tools/sharpctl status   --host 192.168.1.50   # stato (PJL)
python3 tools/sharpctl id       --host 192.168.1.50   # modello, firmware
python3 tools/sharpctl supplies --host 192.168.1.50   # toner (Printer MIB, SNMP)
python3 tools/sharpctl default DUPLEX=ON --host ...  # default della macchina (PJL)
python3 tools/sharpctl pjl 'INFO CONFIG' --host ...  # una riga PJL qualsiasi
python3 tools/sharpctl testpage --host ...           # pagina di allineamento
```

`supplies` percorre il Printer MIB standard (`1.3.6.1.2.1.43.11`) su UDP 161 con
community `public`, quindi non servono i file MIB di Sharp. Se la macchina riporta
i toner solo nel suo MIB privato, lo strumento stampa quello che ha ricevuto
invece di indovinare.

`pjl` serve proprio quando un'impostazione non resta: manda esattamente la riga
che gli dai e mostra la risposta, così un comando rifiutato si vede come errore
invece di essere ignorato in silenzio.

## La finestra con anteprima

`tools/sharpwindow` è la finestra su Linux: mostra ogni opzione, tiene aggiornato
il foglio a destra mentre si muove un controllo e stampa tramite CUPS con quelle
impostazioni (`lp -d <coda> -o PageSize=A4 … file.pdf`), quindi fanno il lavoro il
PPD e il filtro. Si apre con `python3 tools/sharpwindow`; coda e indirizzo sono
nella finestra. *Salva profilo* e *Richiama* leggono gli stessi JSON di
`sharpctl preset`, e *Stato* interroga la stampante con PJL.

`windows/SharpPrint.ps1` è l'app su Windows: la stessa finestra e la stessa
anteprima, ma il lavoro lo manda lei — PDF/PostScript con Ghostscript
`pxlcolor`/`pxlmono`, un header PJL e TCP 9100 — così colore, densità, fascicola
e cassetti funzionano senza il driver di Sharp. Pagine per foglio e poster per ora
stampano una pagina per foglio, con un avviso. `windows/Install-SharpMX3060.ps1`
resta per la coda semplice col driver PCL6 di Microsoft e le sue opzioni standard.

Le due finestre salvano i profili in `~/.config/sharp-mx3060` (Linux) o accanto
allo script (Windows), con le stesse chiavi di `presets/`.

### La finestra nella lista applicazioni

```sh
sh scripts/install-window.sh
```

Copia `tools/sharpwindow` in `~/.local/share/sharp-mx3060`, scrive
`~/.local/share/applications/sharpprint.desktop` con quel percorso in `Exec=` e
aggiorna il database delle applicazioni, così *SharpPrint* compare nella lista
(`gtk-launch sharpprint` la avvia dal terminale). A mano è lo stesso: copi i due
file mettendo al posto di `@DIR@` la cartella dello script.

```sh
mkdir -p ~/.local/share/sharp-mx3060 ~/.local/share/applications
install -m 0755 tools/sharpwindow ~/.local/share/sharp-mx3060/sharpwindow
sed "s|@DIR@|$HOME/.local/share/sharp-mx3060|g" tools/sharpwindow.desktop \
    > ~/.local/share/applications/sharpprint.desktop
update-desktop-database ~/.local/share/applications
```

## Profili salvati

Un profilo è un insieme di opzioni del PPD tenuto in JSON, salvato una volta e
applicato a una coda con una riga:

```sh
sharpctl preset save foto --option PageSize=A4 --option MediaType=Recycled
sharpctl preset list
sharpctl preset show foto
sharpctl preset apply foto --queue Sharp-MX-3060N
sharpctl preset delete foto
sharpctl reset --queue Sharp-MX-3060N
```

`reset` rimette quello con cui il driver parte — colore, luminosità, contrasto,
inversione, le quattro densità, risparmio toner, fascicola attivo, copie a gruppi,
nessun poster — ed è quello che fanno i tasti *Ripristina* delle finestre.

I profili stanno in `~/.config/sharp-mx3060` (`SHARP_PRESETS` cambia la
cartella), un file JSON per profilo, quindi si possono modificare, copiare tra
macchine e mettere in una repo. `presets/` ne ha cinque di esempio:

```sh
mkdir -p ~/.config/sharp-mx3060 && cp presets/*.json ~/.config/sharp-mx3060/
sharpctl preset list
```

`apply` esegue `lpadmin -p <coda> -o chiave=valore …`, quindi la coda tiene il
profilo fino al cambio successivo. Su Windows i profili sono quelli del driver
(*Proprietà stampante → Preferenze*): `sharpctl preset show <nome>` stampa i
valori da reinserire lì, oppure quelli che lo script di installazione accetta
(`-Duplex`, `-PaperSize`).

## Corrispondenza delle impostazioni

| Opzione del PPD | valori | inviata come |
|---|---|---|
| `PageSize` | A4, A3, A5, B5, SRA3, Letter, Legal, Executive | `@PJL SET PAPER=` + formato in punti per Ghostscript |
| `PagesPerSheet` | 1, 2, 4, 6, 9, 16 | `pdfjam --nup 2x1 … --outfile nup.pdf`, prima di Ghostscript |
| `Orientation` | Portrait, Landscape | `@PJL SET ORIENTATION=LANDSCAPE` e una page device orizzontale |
| `MediaType` | Plain, Recycled, Letterhead, Preprinted, Prepunched, Bond, Cardstock, Labels, Transparency, Envelope | `@PJL SET MEDIATYPE=` |
| `MediaSource` | Auto, Tray1–4, Bypass | `@PJL SET MEDIASOURCE=TRAYn` (multiuso = `TRAY5`), solo con `TraySelection` `Manual` |
| `TraySelection` | Auto, Manual | `Auto` lascia scegliere il cassetto dalla carta; `Manual` usa `MediaSource` |
| `Tray1Type` … `BypassType` | Auto, Plain, Recycled, Letterhead, Preprinted, Prepunched, Bond, Cardstock, Labels, Transparency, Envelope | `@PJL SET MEDIATYPE=` con il tipo del cassetto usato; `Auto` tiene `MediaType` |
| `Duplex` | None, DuplexNoTumble, DuplexTumble | `@PJL SET DUPLEX=ON\|OFF` + `@PJL SET BINDING=LONGEDGE\|SHORTEDGE` |
| `Resolution` | 600dpi, 1200dpi | `@PJL SET RESOLUTION=` e `-r` per Ghostscript |
| `TonerSave` | Off, On | `@PJL SET ECONOMODE=ON` |
| `ColorMode` | Color, Grayscale | `pxlcolor` / `pxlmono` di Ghostscript |
| `Brightness` | 1–5 | `settransfer`, 1 più chiaro, 5 più scuro |
| `Contrast` | 1–5 | `settransfer`, 1 più tenue, 5 più marcato |
| `Invert` | True, False | `settransfer` con `1 exch sub` |
| `DensityBlack` … `DensityYellow` | 1–5 | `@PJL SET DENSITY…=`, 80–120 % |
| `Staple` | True, False | `@PJL SET STAPLE=ON`; il driver parte da `True` |
| `GroupCopies` | Yes, No | `@PJL SET COPIES=` (a gruppi) o il filtro ripete il documento (a fascicoli) |
| `Poster` | Off, 2x2, 3x3, 4x4 | `pdfposter -p …` prima di Ghostscript |
| copie | attributo del lavoro | `@PJL SET COPIES=` |

Le impostazioni PJL che il firmware non conosce sono ignorate dalla stampante per
progetto, ed è per questo che le tabelle sono il punto in cui si correggono. La
modalità colore e le tre regolazioni del colore non ne hanno bisogno: si
applicano prima che la pagina arrivi alla stampante.

## Limiti

- La finitura offre la fascicolazione semplice (`Staple`), le copie a gruppi o a
  fascicoli (`GroupCopies`) e i fogli poster (`Poster`). Posizione della pinza,
  opuscolo e perforazione non sono offerte: i loro nomi PJL cambiano con la
  configurazione del finisher.
- Copertine davanti/dietro, inserimenti di pagina e conservazione del lavoro non
  sono supportati.
- Scansione, fax, rubrica, contatori di reparto e la parte login delle utility
  Sharp sono fuori ambito.
- Tutto è stato scritto sui manuali PCL6/PJL e sul pannello della macchina. I punti
  che non è stato possibile provare su una MX-3060N vera sono in
  [STATUS.md](STATUS.md) — conviene partire da lì se qualcosa non va.

## Problemi

**Un lavoro si ferma con «filter failed»** — leggi `/var/log/cups/error_log`: il
filtro scrive lì l'errore di Ghostscript. Le cause solite sono Ghostscript
mancante o un device `pxlmono` non compilato in una build minima.

**Cassetto o fronte/retro ignorati** — interroga la macchina:

```sh
python3 tools/sharpctl pjl 'SET MEDIASOURCE=TRAY2' --host 192.168.1.50
```

Un comando accettato risponde; uno rifiutato stampa un errore. Correggi le
tabelle `SOURCE` / `DUPLEX` del filtro in base a quello che la macchina accetta.

**Pagine scalate o spostate** — confronta con `sharpctl testpage`: se la riga non
è larga 60 colonne, controlla `PageSize` e `ImageableArea` nel PPD.

## Note legali

Progetto non ufficiale, non affiliato a Sharp né approvato da Sharp. Non contiene
codice, firmware o binari di Sharp: solo un PPD e filtri scritti dalle specifiche
pubbliche PCL e PJL. PCL, PJL e PCL-XL sono descritti nella documentazione
pubblica delle stampanti; i marchi appartengono ai loro titolari.

## Licenza

MIT, vedi [LICENSE](LICENSE). Ghostscript è usato come programma separato, con la
sua licenza (GPL/AGPL secondo la build).
