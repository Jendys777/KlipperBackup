#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-}"
PRINTER_CFG="/home/jendys/printer_data/config/printer.cfg"
SENSOR_ID="/dev/serial/by-id/usb-Klipper_rp2040_454741505282B89A-if00"
MOONRAKER="http://127.0.0.1:7125"

if [[ "$MODE" != "on" && "$MODE" != "off" ]]; then
    echo "Usage: $0 {on|off}"
    exit 1
fi

# Safety check: refuse to toggle while printing or paused
STATE="$(curl -sf "${MOONRAKER}/printer/objects/query?print_stats" | python3 -c "import sys,json; print(json.load(sys.stdin)['result']['status']['print_stats']['state'])" 2>/dev/null || echo "unknown")"
if [[ "$STATE" == "printing" || "$STATE" == "paused" ]]; then
    echo "ABORT: Tiskarna prave tiskne nebo je pozastavena (state=${STATE})."
    exit 1
fi

if [[ "$MODE" == "on" ]]; then
    if [[ ! -e "$SENSOR_ID" ]]; then
        echo "ABORT: BTT LIS2DW nebyl detekovan (${SENSOR_ID}). Nejprve pripoj USB kabel."
        exit 1
    fi
    if grep -qE '^#\[include lis2dw\.cfg\]' "$PRINTER_CFG"; then
        sed -i -E 's/^#\[include lis2dw\.cfg\]/[include lis2dw.cfg]/' "$PRINTER_CFG"
        echo "OK: lis2dw.cfg povolen. Restartuji Klipper..."
    elif grep -qE '^\[include lis2dw\.cfg\]' "$PRINTER_CFG"; then
        echo "INFO: lis2dw.cfg je uz povolen."
        exit 0
    else
        echo "ABORT: Radek [include lis2dw.cfg] nebyl v printer.cfg nalezen."
        exit 1
    fi
else
    if grep -qE '^\[include lis2dw\.cfg\]' "$PRINTER_CFG"; then
        sed -i -E 's/^\[include lis2dw\.cfg\]/#[include lis2dw.cfg]/' "$PRINTER_CFG"
        echo "OK: lis2dw.cfg zakomentovan. Restartuji Klipper..."
    elif grep -qE '^#\[include lis2dw\.cfg\]' "$PRINTER_CFG"; then
        echo "INFO: lis2dw.cfg je uz zakomentovan."
        exit 0
    else
        echo "ABORT: Radek [include lis2dw.cfg] nebyl v printer.cfg nalezen."
        exit 1
    fi
fi

# Trigger delayed firmware restart so shell command exits cleanly
(sleep 1; curl -sf -X POST "${MOONRAKER}/printer/firmware_restart" >/dev/null 2>&1 || true) &
exit 0
