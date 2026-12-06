# Status of this driver

Written from the public PCL5/PCL-XL and PJL specifications and from how the
MX-3060N behaves on its panel. No MX-3060N was available while writing it, and
nothing here has been run against a printer yet: treat the first page as a test
print, not as a job for the office.

## What is expected to work as is

- `tools/sharpctl id`, `status`, `pjl` — plain PJL `INFO` queries over
  TCP 9100; these are the standard PJL commands, answered by every PJL printer.
- `tools/sharpctl supplies` — standard Printer MIB over SNMP.
- `tools/sharpctl testpage` — a PCL5 text page; PCL5 text is unchanged since
  the LaserJet II.
- Colour mode, brightness, contrast and invert — Ghostscript's `pxlcolor` /
  `pxlmono` devices and a `settransfer` function; no printer command is involved.
- Poster sheets — `pdfposter` tiles the PDF before rendering.
- Saved presets — `sharpctl preset` writes JSON files and applies them with
  `lpadmin -o key=value`, which CUPS does as documented.
- The PPD and the CUPS queue: the PPD is checked by `tools/check-ppd` in CI
  against the filter tables, and the filter is plain Python 3 with the standard
  library only.
- `tools/sharpwindow` and `windows/SharpPrint.ps1` are not run on a machine yet:
  they were written against the same PJL lines and Ghostscript arguments as the
  filter, and only their Python half is compiled in CI. Try one page first through
  the window, then a PDF, then a page with colour and one with a density moved.

## What needs a first test on the machine

| Path | Why it is open |
|---|---|
| `@PJL SET MEDIASOURCE=` | the tray name is not part of the PJL standard; Sharp may use another name or reject it |
| `@PJL SET ECONOMODE=` | toner save is a printer-specific PJL variable; the machine may ignore it |
| `@PJL SET DUPLEX=` + `BINDING=` | standard PJL, but the binding names accepted vary between firmwares |
| `@PJL SET DENSITY…=` | per-toner density is a Sharp variable, not part of the PJL standard; names and range are unconfirmed |
| `@PJL SET MEDIATYPE=` from a tray type | the per-tray type overrides the job-wide type only when that tray is chosen; whether the machine takes the type of the tray with the tray number is untested |
| `@PJL SET STAPLE=ON` | finishing names differ between finisher configurations; only plain stapling is offered, and it is the driver default |
| `@PJL SET MEDIASOURCE=` with `TraySelection` | the tray is sent only in manual selection; automatic selection leaves the choice to the machine |
| `@PJL SET COPIES=` and collated copies | the printer groups copies; a collated set is repeated by the filter, which must line up with CUPS' own copy handling |
| Ghostscript `pxlcolor` output | PCL-XL is what the machine speaks, but colour at 1200 dpi and A3/SRA3 rendering must be checked |
| Removing Ghostscript's own PJL header | the filter strips the UEL/`@PJL` preamble of the rendered file so its own header wins; check that duplex, paper and colour still apply |
| `Set-PrintConfiguration` on Windows | the class driver may not expose duplex and paper to PowerShell |

## How to collect what is missing

Print the test page, then probe every setting that did not take effect:

```sh
# what the machine answers to, one line at a time
python3 tools/sharpctl pjl 'INFO VARIABLES' --host 192.168.1.50
python3 tools/sharpctl pjl 'SET MEDIASOURCE=TRAY2' --host 192.168.1.50
python3 tools/sharpctl default DUPLEX=ON --host 192.168.1.50
python3 tools/sharpctl pjl 'SET DENSITYBLACK=110' --host 192.168.1.50
```

Paste the answers into an issue: an accepted command echoes back, a rejected one
answers with an error. With that list the tables at the top of
`filter/sharp-mx3060-filter` (`PAPER`, `MEDIA_TYPE`, `SOURCE`, `DUPLEX`,
`DEVICE`, `DENSITY`, `POSTER`) can be corrected for the whole family, which is
the part of this project no other driver has bothered to write down.
