# Sharp MX-3060N open driver

English · [Italiano](README.it.md)

🌐 **Language:** this documentation is in English; the Windows app window currently has Italian labels.

An open-source printing driver for the **Sharp MX-3060N** colour MFP: a
hand-written PPD with the machine's real options, a small CUPS filter, and a CLI
for status, toner and machine defaults — without Sharp's driver package.

| | Linux (CUPS) | Windows |
|---|---|---|
| Printing | PPD + filter in this repo | `windows/SharpPrint.ps1` (own PJL + PCL path) |
| Our window with a live proof | `tools/sharpwindow` | `windows/SharpPrint.ps1` |
| Standard options only, via the inbox class driver | — | `windows/Install-SharpMX3060.ps1` |
| Paper, tray, duplex, resolution, toner save | PPD options → PJL | window of the app |
| Colour, light/dark, contrast, invert | PPD options → Ghostscript | window of the app, via Ghostscript |
| Toner densities, staple, group copies | PPD options → PJL | window of the app |
| Paper type for each tray and the bypass | PPD options → PJL | window of the app |
| Poster printing | PPD option → `pdfposter` | not in the app yet (prints one page per sheet) |
| Saved presets | `presets/` + `sharpctl preset` + the window | *Salva profilo* / *Richiama*, the same JSON |
| Toner and printer status | `sharpctl` (PJL + SNMP) | *Stato* in the app |
| Scanning, fax, address book | not supported | not supported |

The printing path is complete. Scanning, fax, Sharpdesk and the counter/login
part of Sharp's utilities are **not** covered: no open-source project implements
them for this family, and they would need per-model reverse engineering.


If you would like to support my work, press the button below to donate an amount of your choice. Thank you if you do! 😉

<a href="https://paypal.me/PeppeCP"><img src="https://img.shields.io/badge/Donate-PayPal-blue.svg?logo=paypal&style=for-the-badge" alt="Donate via PayPal" width="220"></a>

## Download

Both versions are in this repository:

- **Linux**: `filter/`, `ppd/`, `scripts/`, `tools/sharpwindow` — install with
  `sh scripts/install-linux.sh --host <printer>`, then run the window with
  `python3 tools/sharpwindow`.
- **Windows**: `windows/SharpPrint.ps1` (the app, needs Ghostscript for PDF) or
  `windows/Install-SharpMX3060.ps1` for the queue only; both as Administrator.

`tools/sharpwindow` needs `python3-tk` (`sudo apt install python3-tk`) and CUPS
with the queue from the install script; `windows/SharpPrint.ps1` needs Ghostscript
for Windows (`winget install Ghostscript.Ghostscript`) for PDF and PostScript, and
nothing more for PCL and text.

On GitHub, *Code → Download ZIP* gets both without git; `make dist` builds
`sharp-mx3060-open-driver-<version>.tar.gz`. The `release` job publishes
that tarball as a GitHub release (v1.8.0, and again for every push to main
with a new version), where both installers above are in one download.

### Interface preview

`index.html` is a mockup of the two print dialogs — the CUPS print dialog on
Linux and Print preferences on Windows — with the same settings, the paper type
of each tray, and saved presets, all wired to the PJL line and Ghostscript
argument the filter uses. Open it with **Run**; it is a page, not the driver.

<p align="center">
  <img src="docs/screenshot-linux.svg" width="300" alt="Linux: print dialog with paper, tray, colour and finishing options">
  <img src="docs/screenshot-windows.svg" width="300" alt="Windows: Print preferences with the Layout and Colour tabs">
</p>

<p align="center">
  <img src="docs/screenshot-console.svg" width="360" alt="Saved presets and the PJL header the filter sends">
</p>

<p align="center">
  <img src="docs/screenshot-proof.svg" width="520" alt="Proof preview: the test chart with colour, grayscale, invert and pages per sheet">
</p>

<p align="center">
  <img src="docs/screenshot-app-linux.svg" width="330" alt="tools/sharpwindow: settings on the left, the proof sheet on the right">
  <img src="docs/screenshot-app-windows.svg" width="330" alt="SharpPrint: settings on the left, the proof sheet on the right">
</p>

The pictures are the same dialogs, proof sheet and app windows drawn as SVG from
`index.html`, `tools/sharpwindow` and `windows/SharpPrint.ps1`; a capture needs
them open in **Run** or on Windows.

## How it works

The MX-3060N is a colour machine and speaks PCL6 (PCL-XL) with PCL5
compatibility and PJL. So the driver is three parts:

1. **Rendering** — Ghostscript's `pxlcolor` (colour) or `pxlmono` (grayscale)
   turns PDF or PostScript into PCL-XL. It is open source, already packaged
   everywhere, and fast.
2. **Colour adjustment** — brightness, contrast and inversion are a PostScript
   transfer function passed to Ghostscript with `-c … settransfer`, applied to each
   page as it is rendered. Nothing here guesses a printer command.
3. **Job options and finishing** — the filter wraps the result in a PJL header
   built from the PPD options (paper, media type, tray, duplex and binding,
   resolution, toner save, densities, staple, copies). Poster printing is done
   before rendering, by `pdfposter`. These are the parts Sharp's own CUPS package
   does not express.

The PPD is ours: every option in it maps either to a Ghostscript argument or to a
PJL line in `filter/sharp-mx3060-filter`, in the tables at the top of the file.
When the machine ignores a setting, edit the table — no rebuild needed.

Requirements: CUPS 2.2 or newer, Ghostscript with the `pxlcolor` and `pxlmono`
devices (`ghostscript` on Debian/Ubuntu and Fedora), `pdfposter` for poster
printing and `pdfjam` for pages per sheet.

## Linux: install

Requirements: CUPS 2.2 or newer, Ghostscript with the `pxlmono` device
(`ghostscript` on Debian/Ubuntu and Fedora).

```sh
git clone https://github.com/gsepp86/sharp-mx3060-open-driver
cd sharp-mx3060-open-driver
sh scripts/install-linux.sh --host 192.168.1.50
```

(`sh` works even before the script's execute bit is set.)

The script installs the filter in `/usr/lib/cups/filter`, creates the queue
`Sharp-MX-3060N` with A4, long-edge duplex and automatic tray, and prints the
next commands to run. Use `--name` and `--uri` to change the queue name or the
device URI (`ipp://`, `lpd://`, …).

Manual equivalent:

```sh
sudo install -m 0755 filter/sharp-mx3060-filter /usr/lib/cups/filter/
sudo lpadmin -p Sharp-MX-3060N -E -v socket://192.168.1.50:9100 \
     -P "$PWD/ppd/sharp-mx3060n.ppd" -o PageSize=A4 -o Duplex=DuplexNoTumble
```

Changing a default afterwards goes through CUPS as usual:

```sh
lpadmin -p Sharp-MX-3060N -o MediaSource=Tray2 -o Resolution=1200dpi
```

## Windows: install

Sharp's package installs a spooler service, a status monitor, a firmware
downloader and an address book alongside the actual driver. This script instead
adds the queue with the **Microsoft PCL6 class driver** that ships with Windows:

```powershell
# PowerShell as Administrator
.\windows\Install-SharpMX3060.ps1 -Address 192.168.1.50 -Duplex LongEdge -PaperSize A4
```

Options: `-PrinterName`, `-Duplex None|LongEdge|ShortEdge`, `-PaperSize`,
`-DriverName` to force a specific installed PCL6 driver.

Settings live in *Printer properties → Preferences*, and the queue can be
deployed by group policy or `Add-Printer -ConnectionName` like any other. To
remove Sharp's package entirely, uninstall it from *Apps & features*; the class
driver queue keeps working.

Scanning on Windows still needs Sharp's software, or scan-to-FTP/SMB/e-mail
configured on the machine panel — no driver is involved.

## `sharpctl`: status, toner, defaults

```sh
python3 tools/sharpctl status   --host 192.168.1.50   # printer state (PJL)
python3 tools/sharpctl id       --host 192.168.1.50   # model, firmware
python3 tools/sharpctl supplies --host 192.168.1.50   # toner (SNMP Printer MIB)
python3 tools/sharpctl default DUPLEX=ON --host ...  # machine default (PJL)
python3 tools/sharpctl pjl 'INFO CONFIG' --host ...  # any PJL line, raw answer
python3 tools/sharpctl testpage --host ...           # small alignment page
```

`supplies` walks the standard Printer MIB
(`1.3.6.1.2.1.43.11`) over UDP 161 with community `public`, so it does not need
Sharp's MIB files. If your machine only reports supplies through its private MIB,
the tool prints what it got instead of guessing.

`pjl` is the probe to use when a setting does not stick: it sends exactly the
line you give and shows the answer, so a rejected command is visible as an error
instead of being silently ignored.

## The window with a live proof

`tools/sharpwindow` is the window on Linux: it shows every option, keeps the sheet
on the right up to date while a control moves, and prints through CUPS with those
settings (`lp -d <queue> -o PageSize=A4 … file.pdf`), so the PPD and the filter do
the work. Run it with `python3 tools/sharpwindow`; the queue and the printer
address are in the window. Its *Salva profilo* and *Richiama* read
the same JSON files as `sharpctl preset`, and *Stato* asks the printer over PJL.

`windows/SharpPrint.ps1` is the app on Windows: same window and proof, but it owns
the job — PDF/PostScript through Ghostscript `pxlcolor`/`pxlmono`, a PJL header,
and TCP 9100 — so the colour, density, staple and tray settings work without
Sharp's driver. Pages per sheet and poster print one page per sheet for now, with a
warning. `windows/Install-SharpMX3060.ps1` remains for the plain queue with
Microsoft's PCL6 class driver and its standard options.

Both windows save presets in `~/.config/sharp-mx3060` (Linux) or next to the
script (Windows), with the same keys as `presets/`.

### The window in the applications list

```sh
sh scripts/install-window.sh
```

It copies `tools/sharpwindow` to `~/.local/share/sharp-mx3060`, writes
`~/.local/share/applications/sharpprint.desktop` with that path in `Exec=` and
refreshes the desktop database, so *SharpPrint* appears in the applications list
(`gtk-launch sharpprint` starts it from a terminal). By hand, the same is a copy of
both files, with `@DIR@` replaced by the folder the script lives in:

```sh
mkdir -p ~/.local/share/sharp-mx3060 ~/.local/share/applications
install -m 0755 tools/sharpwindow ~/.local/share/sharp-mx3060/sharpwindow
sed "s|@DIR@|$HOME/.local/share/sharp-mx3060|g" tools/sharpwindow.desktop \
    > ~/.local/share/applications/sharpprint.desktop
update-desktop-database ~/.local/share/applications
```

## Saved presets

A preset is a set of PPD options kept as JSON, saved once and applied to a queue
in one line:

```sh
sharpctl preset save foto --option PageSize=A4 --option MediaType=Recycled
sharpctl preset list
sharpctl preset show foto
sharpctl preset apply foto --queue Sharp-MX-3060N
sharpctl preset delete foto
sharpctl reset --queue Sharp-MX-3060N
```

`reset` puts back what the driver starts with — colour, brightness, contrast,
inversion, the four densities, toner save, staple on, grouped copies, no poster —
and is what the *Ripristina* buttons in the print dialogs do for their settings.

Presets live in `~/.config/sharp-mx3060` (`SHARP_PRESETS` changes the folder),
one JSON file per preset, so they can be edited, copied between machines and put
in a repository. `presets/` ships four to start from — copy them there:

```sh
mkdir -p ~/.config/sharp-mx3060 && cp presets/*.json ~/.config/sharp-mx3060/
sharpctl preset list
```

`apply` runs `lpadmin -p <queue> -o key=value …`, so the queue keeps the preset
until the next change. On Windows presets are the driver's own *Printer
properties → Preferences*: `sharpctl preset show <name>` prints the values to
type there, or the ones the install script takes (`-Duplex`, `-PaperSize`).

## Settings mapping

| PPD option | values | sent as |
|---|---|---|
| `PageSize` | A4, A3, A5, B5, SRA3, Letter, Legal, Executive | `@PJL SET PAPER=` + page size in points for Ghostscript |
| `PagesPerSheet` | 1, 2, 4, 6, 9, 16 | `pdfjam --nup 2x1 … --outfile nup.pdf`, before Ghostscript |
| `Orientation` | Portrait, Landscape | `@PJL SET ORIENTATION=LANDSCAPE` and a landscape page device |
| `MediaType` | Plain, Recycled, Letterhead, Preprinted, Prepunched, Bond, Cardstock, Labels, Transparency, Envelope | `@PJL SET MEDIATYPE=` |
| `MediaSource` | Auto, Tray1–4, Bypass | `@PJL SET MEDIASOURCE=TRAYn` (bypass = `TRAY5`), only with `TraySelection` `Manual` |
| `TraySelection` | Auto, Manual | `Auto` lets the machine pick the tray by paper size; `Manual` uses `MediaSource` |
| `Tray1Type` … `BypassType` | Auto, Plain, Recycled, Letterhead, Preprinted, Prepunched, Bond, Cardstock, Labels, Transparency, Envelope | `@PJL SET MEDIATYPE=` from the type of the tray actually used; `Auto` keeps `MediaType` |
| `Duplex` | None, DuplexNoTumble, DuplexTumble | `@PJL SET DUPLEX=ON\|OFF` + `@PJL SET BINDING=LONGEDGE\|SHORTEDGE` |
| `Resolution` | 600dpi, 1200dpi | `@PJL SET RESOLUTION=` and `-r` for Ghostscript |
| `TonerSave` | Off, On | `@PJL SET ECONOMODE=ON` |
| `ColorMode` | Color, Grayscale | Ghostscript `pxlcolor` / `pxlmono` |
| `Brightness` | 1–5 | `settransfer`, 1 lightest, 5 darkest |
| `Contrast` | 1–5 | `settransfer`, 1 softest, 5 hardest |
| `Invert` | True, False | `settransfer` with `1 exch sub` |
| `DensityBlack` … `DensityYellow` | 1–5 | `@PJL SET DENSITY…=`, 80–120 % |
| `Staple` | True, False | `@PJL SET STAPLE=ON`; the driver defaults to `True` |
| `GroupCopies` | Yes, No | `@PJL SET COPIES=` (grouped) or the filter repeats the document (collated) |
| `Poster` | Off, 2x2, 3x3, 4x4 | `pdfposter -p …` before Ghostscript |
| copies | job attribute | `@PJL SET COPIES=` |

PJL settings the firmware does not know are ignored by the printer by design,
which is why the tables are the place to adjust them. Colour mode and the three
colour adjustments need none: they are applied before the page reaches the printer.

## Known limits

- Finishing is offered as plain stapling (`Staple`), grouped or collated copies
  (`GroupCopies`) and poster sheets (`Poster`). Staple positions, booklet and
  punch are not offered: their PJL names differ between finisher configurations.
- Front/back covers, page inserts and job retention/box printing are not
  supported.
- Scanning, fax, address book, department counters and the login part of Sharp's
  utilities are out of scope.
- Everything in this repository was written against the PCL6/PJL manuals and the
  printer's own front panel. The code paths that could not be run on a real
  MX-3060N are listed in [STATUS.md](STATUS.md) — start there if something
  misbehaves.

## Troubleshooting

**A job stops and says "filter failed"** — read `/var/log/cups/error_log`: the
filter writes the Ghostscript error there. The usual causes are a missing
Ghostscript or a `pxlmono` device not enabled in a minimal build.

**The tray/duplex is ignored** — probe the machine:

```sh
python3 tools/sharpctl pjl 'SET MEDIASOURCE=TRAY2' --host 192.168.1.50
```

An accepted command echoes back; a rejected one prints an error. Adjust the
`SOURCE` / `DUPLEX` tables in the filter to what the machine accepts.

**Pages are scaled or shifted** — compare with `sharpctl testpage`; if the ruler
is not 60 columns wide, check `PageSize` and `ImageableArea` in the PPD.

## Legal

Unofficial project, not affiliated with or endorsed by Sharp. It contains no
Sharp code, firmware or driver binaries: only a PPD and filters written from the
public PCL and PJL specifications. PCL, PJL and PCL-XL are described in public
printer documentation; the trademark names belong to their owners.

## License

MIT, see [LICENSE](LICENSE). Ghostscript is used as a separate program under its
own license (GPL/AGPL depending on the build).

