#!/bin/sh
# Install the Sharp MX-3060N open PCL6 driver into CUPS.
set -eu

HOST=""
URI=""
NAME="Sharp-MX-3060N"
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
FILTER_DIR="${CUPS_FILTER_DIR:-/usr/lib/cups/filter}"
PPD="$ROOT/ppd/sharp-mx3060n.ppd"
FILTER="$ROOT/filter/sharp-mx3060-filter"

usage() {
    cat <<'EOF'
Usage: scripts/install-linux.sh --host ADDRESS [--name QUEUE] [--uri URI]

  --host ADDRESS   IP or host name of the printer (port 9100)
  --name QUEUE     CUPS queue name (default: Sharp-MX-3060N)
  --uri URI        full device URI, instead of `socket://HOST:9100`
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --host)   HOST="$2"; shift 2 ;;
        --name)   NAME="$2"; shift 2 ;;
        --uri)    URI="$2";   shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

if [ -z "$HOST$URI" ]; then
    usage >&2
    exit 2
fi
[ -n "$URI" ] || URI="socket://${HOST}:9100"

command -v lpadmin >/dev/null 2>&1 || {
    echo "error: lpadmin not found. Install CUPS first." >&2
    exit 1
}
if ! command -v gs >/dev/null 2>&1; then
    echo "warning: Ghostscript not found. PDF and PostScript jobs will fail;" >&2
    echo "         install the 'ghostscript' package." >&2
fi

if [ "$(id -u)" -eq 0 ]; then
    SUDO=""
else
    SUDO="sudo"
fi

echo "Installing filter into $FILTER_DIR"
$SUDO install -m 0755 "$FILTER" "$FILTER_DIR/sharp-mx3060-filter"

echo "Creating queue $NAME -> $URI"
if ! lpadmin -p "$NAME" -E -v "$URI" -P "$PPD" \
        -o PageSize=A4 -o Duplex=DuplexNoTumble -o MediaSource=Auto; then
    echo "lpadmin failed: is the printer reachable at $HOST:9100?" >&2
    exit 1
fi
cupsenable "$NAME" 2>/dev/null || true
cupsaccept "$NAME" 2>/dev/null || true

cat <<EOF

Done. Queue "$NAME" is ready.

  Print a test page:  lp -d $NAME /usr/share/cups/data/testprint
  Printer status:     python3 $ROOT/tools/sharpctl status --host $HOST
  Toner levels:       python3 $ROOT/tools/sharpctl supplies --host $HOST
  Change a default:   python3 $ROOT/tools/sharpctl default DUPLEX=ON --host $HOST
  The window:         python3 $ROOT/tools/sharpwindow
  In the app list:    sh $ROOT/scripts/install-window.sh

If a job stops with "filter failed", read /var/log/cups/error_log: the filter
prints the reason there.
EOF
