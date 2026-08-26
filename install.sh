#!/bin/sh
# K1 + CFS + KAMP community installer
# Tested configuration: K1 firmware 2.3.5.34, CFS 1.1.3,
# Guilouz Helper Script b46787a.
#
# This script intentionally requires KAMP to be installed first through the
# official Guilouz Helper Script menu. It automates the CFS/KAMP adaptation,
# creates persistent backups, restores PRINT_PREPARED, and can roll back.

set -eu

KAMP_DIR="/usr/data/printer_data/config/Helper-Script/KAMP"
START_CFG="$KAMP_DIR/Start_Print.cfg"
HELPER_START_CFG="/usr/data/helper-script/files/kamp/Start_Print.cfg"
MACRO_CFG="/usr/data/printer_data/config/gcode_macro.cfg"
PRINTER_CFG="/usr/data/printer_data/config/printer.cfg"
BACKUP_DIR="/usr/data/printer_data/config/K1-CFS-KAMP-backup"
EXPECTED_ADAPTIVE_SHA256="ea1648384a08fc06c9949e5ab2da9c6798ca40b87baaf24cf24d5c5c2c29d983"
EXPECTED_CLASSIC_SHA256="f8c1fd97a6e3af198e7066f418d15a2d37f7e4f01c4e4c3b66dc0009812e9da0"
LEGACY_ADAPTIVE_SHA256="650fac64554f8d4e05c1b58ee81991b74d8b0d9fc6dc29676adf36d3bbf83572"
LEGACY_CLASSIC_SHA256="d385ca559dd49d6a503ca0585bae367eaff90a95153d0a89e7b337ad8115317e"

say() {
  printf '%s\n' "$*"
}

fail() {
  say "ERROR: $*" >&2
  exit 1
}

usage() {
  say "Usage:"
  say "  sh $0 install [Start_Print_CFS_KAMP.cfg]"
  say "  sh $0 check"
  say "  sh $0 rollback"
  exit 1
}

require_root() {
  [ "$(id -u)" = "0" ] || fail "Run this script as root on the K1."
}

require_base_files() {
  [ -d "$KAMP_DIR" ] || fail "KAMP directory not found. Install KAMP through Guilouz Helper Script first."
  [ -e "$HELPER_START_CFG" ] || fail "The original Helper Script KAMP macro was not found at $HELPER_START_CFG"
  [ -f "$MACRO_CFG" ] || fail "Missing $MACRO_CFG"
  [ -f "$PRINTER_CFG" ] || fail "Missing $PRINTER_CFG"
  command -v python3 >/dev/null 2>&1 || fail "python3 is required."
}

print_state() {
  python3 - <<'PY'
import json
import urllib.request

url = "http://127.0.0.1:7125/printer/objects/query?print_stats=state"
try:
    data = json.load(urllib.request.urlopen(url, timeout=4))
    print(data["result"]["status"]["print_stats"]["state"])
except Exception:
    print("unknown")
PY
}

require_idle() {
  state="$(print_state)"
  case "$state" in
    printing|paused)
      fail "The printer is $state. Finish or cancel the job before changing configuration."
      ;;
    unknown)
      fail "Could not verify printer state through Moonraker. Do not modify configuration until Moonraker is available."
      ;;
    *)
      say "Printer state: $state"
      ;;
  esac
}

find_source_file() {
  requested="${1:-}"
  if [ -n "$requested" ]; then
    [ -f "$requested" ] || fail "Configuration file not found: $requested"
    printf '%s\n' "$requested"
    return
  fi

  if [ -f "./Start_Print_CFS_KAMP.cfg" ]; then
    printf '%s\n' "./Start_Print_CFS_KAMP.cfg"
  else
    fail "Place Start_Print_CFS_KAMP.cfg in the current directory or pass its path as the second argument."
  fi
}

file_sha256() {
  file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | awk '{print $1}'
  else
    python3 - "$file" <<'PY'
import hashlib
import sys

h = hashlib.sha256()
with open(sys.argv[1], "rb") as stream:
    for chunk in iter(lambda: stream.read(65536), b""):
        h.update(chunk)
print(h.hexdigest())
PY
  fi
}

verify_source() {
  source_file="$1"
  actual_sha256="$(file_sha256 "$source_file")"
  [ "$actual_sha256" = "$EXPECTED_ADAPTIVE_SHA256" ] || {
    say "Expected SHA-256: $EXPECTED_ADAPTIVE_SHA256" >&2
    say "Actual SHA-256:   $actual_sha256" >&2
    fail "The adapted Start_Print file does not match the tested version."
  }
  say "Adapted Start_Print checksum: OK"
}

select_purge_mode() {
  say ""
  say "Select the purge line mode:"
  say ""
  say "  1) Adaptive Purge Line (recommended and tested)"
  say "  2) Classic Creality Purge Line"
  say ""

  while :; do
    printf 'Choice [1]: '
    if ! IFS= read -r answer; then
      fail "Could not read the purge line selection."
    fi

    case "$answer" in
      ""|1)
        PURGE_MODE="adaptive"
        PURGE_MODE_LABEL="Adaptive Purge Line (recommended and tested)"
        return
        ;;
      2)
        PURGE_MODE="classic"
        PURGE_MODE_LABEL="Classic Creality Purge Line"
        return
        ;;
      *)
        say "Invalid choice: select 1 for Adaptive Purge Line or 2 for Classic Creality Purge Line."
        ;;
    esac
  done
}

create_classic_variant() {
  source_file="$1"

  python3 - "$source_file" <<'PY'
import os
import sys
import tempfile

source_path = sys.argv[1]
with open(source_path, "rb") as stream:
    data = stream.read()

header = b"[output_pin ADAPTIVE_PURGE_LINE]"
old_block = (
    b"[output_pin ADAPTIVE_PURGE_LINE]\n"
    b"pin: virtual_pin:ADAPTIVE_PURGE_LINE_pin\n"
    b"# Adaptive purge was validated after CFS loading on this printer.\n"
    b"value: 1\n"
)
new_block = (
    b"[output_pin ADAPTIVE_PURGE_LINE]\n"
    b"pin: virtual_pin:ADAPTIVE_PURGE_LINE_pin\n"
    b"# Classic purge was selected during installation.\n"
    b"value: 0\n"
)

if data.count(header) != 1:
    raise SystemExit(
        "ERROR: [output_pin ADAPTIVE_PURGE_LINE] was not found exactly once."
    )
if data.count(old_block) != 1:
    raise SystemExit(
        "ERROR: the adaptive purge section did not match the tested source exactly once."
    )

updated = data.replace(old_block, new_block, 1)
descriptor, output_path = tempfile.mkstemp(prefix="Start_Print_CFS_KAMP.classic.")
try:
    with os.fdopen(descriptor, "wb") as stream:
        stream.write(updated)
except BaseException:
    try:
        os.unlink(output_path)
    except OSError:
        pass
    raise

print(output_path)
PY
}

verify_classic_variant() {
  variant_file="$1"
  actual_sha256="$(file_sha256 "$variant_file")"
  [ "$actual_sha256" = "$EXPECTED_CLASSIC_SHA256" ] || {
    say "Expected classic SHA-256: $EXPECTED_CLASSIC_SHA256" >&2
    say "Actual classic SHA-256:   $actual_sha256" >&2
    fail "The generated Classic Creality Purge Line variant is not the tested version."
  }
  say "Classic Start_Print variant checksum: OK"
}

installed_start_cfg_variant() {
  if [ -L "$START_CFG" ]; then
    printf '%s\n' "helper-link"
  elif [ ! -f "$START_CFG" ]; then
    printf '%s\n' "missing"
  else
    installed_sha256="$(file_sha256 "$START_CFG")"
    case "$installed_sha256" in
      "$EXPECTED_ADAPTIVE_SHA256") printf '%s\n' "adaptive" ;;
      "$EXPECTED_CLASSIC_SHA256") printf '%s\n' "classic" ;;
      "$LEGACY_ADAPTIVE_SHA256") printf '%s\n' "legacy-adaptive" ;;
      "$LEGACY_CLASSIC_SHA256") printf '%s\n' "legacy-classic" ;;
      *) printf '%s\n' "unknown" ;;
    esac
  fi
}

report_available_update() {
  installed_variant="$1"
  case "$installed_variant" in
    legacy-adaptive)
      say "Installed Start_Print.cfg: legacy Adaptive Purge Line version detected; this installation will update it."
      ;;
    legacy-classic)
      say "Installed Start_Print.cfg: legacy Classic Creality Purge Line version detected; this installation will update it."
      ;;
  esac
}

confirm_install() {
  purge_mode_label="$1"
  say ""
  say "This will:"
  say "  - back up the current KAMP Start_Print and gcode_macro.cfg;"
  say "  - install the tested CFS/KAMP Start_Print.cfg;"
  say "  - set the persistent purge mode to: $purge_mode_label;"
  say "  - restore the stock PRINT_PREPARED macro;"
  say "  - restart Klipper through Moonraker."
  printf 'Continue? [y/N]: '
  read answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) fail "Cancelled by user." ;;
  esac
}

create_backups() {
  mkdir -p "$BACKUP_DIR"

  if [ ! -f "$BACKUP_DIR/Start_Print.cfg.original" ]; then
    if [ -e "$START_CFG" ]; then
      cp -L "$START_CFG" "$BACKUP_DIR/Start_Print.cfg.original"
    else
      cp "$HELPER_START_CFG" "$BACKUP_DIR/Start_Print.cfg.original"
    fi
    chmod 600 "$BACKUP_DIR/Start_Print.cfg.original"
  fi

  if [ ! -f "$BACKUP_DIR/gcode_macro.cfg.original" ]; then
    cp "$MACRO_CFG" "$BACKUP_DIR/gcode_macro.cfg.original"
    chmod 600 "$BACKUP_DIR/gcode_macro.cfg.original"
  fi

  say "Persistent backups: $BACKUP_DIR"
}

install_start_cfg() {
  source_file="$1"
  temp_file="$KAMP_DIR/.Start_Print.cfg.cfs-kamp.$$"

  cp "$source_file" "$temp_file"
  chmod 644 "$temp_file"
  rm -f "$START_CFG"
  mv "$temp_file" "$START_CFG"
  say "Installed: $START_CFG"
}

restore_print_prepared() {
  CFS_MACRO_CFG="$MACRO_CFG" python3 - <<'PY'
import os
import re
import stat

path = os.environ["CFS_MACRO_CFG"]
with open(path, "r", encoding="utf-8") as stream:
    text = stream.read()

pattern = re.compile(
    r"(?ms)^\[gcode_macro PRINT_PREPARED\][ \t]*\n.*?(?=^\[|\Z)"
)
replacement = (
    "[gcode_macro PRINT_PREPARED]\n"
    "gcode:\n"
    "  SET_GCODE_VARIABLE MACRO=START_PRINT VARIABLE=prepare VALUE=1\n"
    "  {action_respond_info(\"print prepared\")}\n\n"
)

matches = pattern.findall(text)
if len(matches) != 1:
    raise SystemExit("ERROR: [gcode_macro PRINT_PREPARED] was not found exactly once.")

updated = pattern.sub(replacement, text, count=1)

if updated == text:
    print("PRINT_PREPARED already matches the stock macro.")
    raise SystemExit(0)

mode = stat.S_IMODE(os.stat(path).st_mode)
temp = path + ".cfs-kamp.tmp"
with open(temp, "w", encoding="utf-8", newline="\n") as stream:
    stream.write(updated)
os.chmod(temp, mode)
os.replace(temp, path)
print("Restored the stock PRINT_PREPARED macro.")
PY
}

restart_klipper() {
  python3 - <<'PY'
import json
import urllib.request

payload = json.dumps({"script": "FIRMWARE_RESTART"}).encode()
request = urllib.request.Request(
    "http://127.0.0.1:7125/printer/gcode/script",
    data=payload,
    headers={"Content-Type": "application/json"},
    method="POST",
)
try:
    urllib.request.urlopen(request, timeout=8).read()
    print("FIRMWARE_RESTART sent successfully.")
except Exception as exc:
    raise SystemExit("Could not restart Klipper automatically: %s" % exc)
PY
}

check_installation() {
  require_base_files
  say "KAMP directory: OK"

  if [ -L "$START_CFG" ]; then
    say "Start_Print.cfg: symbolic link (original Helper Script configuration)"
  elif [ -f "$START_CFG" ]; then
    checksum="$(file_sha256 "$START_CFG")"
    if [ "$checksum" = "$EXPECTED_ADAPTIVE_SHA256" ]; then
      say "Start_Print.cfg: adapted CFS/KAMP version — Adaptive Purge Line (checksum OK)"
    elif [ "$checksum" = "$EXPECTED_CLASSIC_SHA256" ]; then
      say "Start_Print.cfg: adapted CFS/KAMP version — Classic Creality Purge Line (checksum OK)"
    elif [ "$checksum" = "$LEGACY_ADAPTIVE_SHA256" ]; then
      say "Start_Print.cfg: legacy CFS/KAMP version — Adaptive Purge Line (update available)"
    elif [ "$checksum" = "$LEGACY_CLASSIC_SHA256" ]; then
      say "Start_Print.cfg: legacy CFS/KAMP version — Classic Creality Purge Line (update available)"
    else
      say "Start_Print.cfg: regular file, but checksum does not match a tested version"
    fi
  else
    say "Start_Print.cfg: MISSING"
  fi

  if grep -q 'SET_GCODE_VARIABLE MACRO=START_PRINT VARIABLE=prepare VALUE=1' "$MACRO_CFG" && \
     grep -q 'action_respond_info("print prepared")' "$MACRO_CFG"; then
    say "PRINT_PREPARED: stock behavior detected"
  else
    say "PRINT_PREPARED: stock behavior NOT detected"
  fi

  if grep -q 'Helper-Script/KAMP' "$PRINTER_CFG"; then
    say "printer.cfg KAMP include: detected"
  else
    say "printer.cfg KAMP include: not detected; inspect printer.cfg before printing"
  fi
}

install() {
  require_root
  require_base_files
  require_idle
  source_file="$(find_source_file "${1:-}")"
  verify_source "$source_file"
  current_variant="$(installed_start_cfg_variant)"
  report_available_update "$current_variant"
  select_purge_mode

  generated_file=""
  install_file="$source_file"
  if [ "$PURGE_MODE" = "classic" ]; then
    generated_file="$(create_classic_variant "$source_file")"
    trap 'rm -f "$generated_file"' 0 HUP INT TERM
    verify_classic_variant "$generated_file"
    install_file="$generated_file"
  fi

  confirm_install "$PURGE_MODE_LABEL"
  create_backups
  install_start_cfg "$install_file"
  restore_print_prepared
  check_installation
  restart_klipper
  say ""
  say "Installation complete. Wait for Klipper to return to Ready."
  say "In Creality Print, enable Label Objects and Exclude Objects."
  say "Leave Print Calibration disabled and supervise a small single-color test."
}

rollback() {
  require_root
  require_base_files
  require_idle
  [ -f "$BACKUP_DIR/gcode_macro.cfg.original" ] || fail "No script backup was found in $BACKUP_DIR"

  say "This restores the original Helper Script KAMP link and the saved gcode_macro.cfg."
  printf 'Continue with rollback? [y/N]: '
  read answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) fail "Cancelled by user." ;;
  esac

  rm -f "$START_CFG"
  ln -s "$HELPER_START_CFG" "$START_CFG"
  cp "$BACKUP_DIR/gcode_macro.cfg.original" "$MACRO_CFG"
  chmod 644 "$MACRO_CFG"
  restart_klipper
  say "Rollback complete. Wait for Klipper to return to Ready."
}

command_name="${1:-}"
case "$command_name" in
  install)
    shift
    install "${1:-}"
    ;;
  check)
    require_root
    check_installation
    ;;
  rollback)
    rollback
    ;;
  *)
    usage
    ;;
esac
