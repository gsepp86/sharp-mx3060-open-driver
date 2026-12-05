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
- The PPD and the CUPS queue: PPD syntax is checked by `cupstestppd`, and the
  filter is plain Python 3 with the standard library only.

## What needs a first test on the machine

| Path | Why it is open |
|---|---|
| `@PJL SET MEDIASOURCE=` | the tray name is not part of the PJL standard; Sharp may use another name or reject it |
| `@PJL SET ECONOMODE=` | toner save is a printer-specific PJL variable; the machine may ignore it |
| `@PJL SET DUPLEX=` + `BINDING=` | standard PJL, but the binding names accepted vary between firmwares |
| Ghostscript `pxlmono` output | PCL-XL is what the machine speaks, but 1200 dpi and A3/SRA3 rendering must be checked |
| Removing Ghostscript's own PJL header | the filter strips the UEL/`@PJL` preamble of the rendered file so its own header wins; check that duplex and paper still apply |
| `Set-PrintConfiguration` on Windows | the class driver may not expose duplex and paper to PowerShell |

## How to collect what is missing

Print the test page, then probe every setting that did not take effect:

```sh
# what the machine answers to, one line at a time
python3 tools/sharpctl pjl 'INFO VARIABLES' --host 192.168.1.50
python3 tools/sharpctl pjl 'SET MEDIASOURCE=TRAY2' --host 192.168.1.50
python3 tools/sharpctl default DUPLEX=ON --host 192.168.1.50
```

Paste the answers into an issue: an accepted command echoes back, a rejected one
answers with an error. With that list the tables at the top of
`filter/sharp-mx3060-filter` (`PAPER`, `MEDIA_TYPE`, `SOURCE`, `DUPLEX`) can be
corrected for the whole family, which is the part of this project no other driver
has bothered to write down.
