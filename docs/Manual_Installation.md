# KAMP on a Creality K1 with the CFS Upgrade and Guilouz Helper Script

Community guide for using KAMP adaptive bed meshing and adaptive purging on a Creality K1 fitted with the official Creality CFS upgrade.

> **Warning:** This is neither an official Creality solution nor a configuration endorsed by the Helper Script author. Make backups, supervise the first test in person, and keep SSH access available for rollback.

This document describes the **manual alternative** to `install.sh`. For the recommended beginner workflow, follow [Easy step-by-step installation](../README.md#easy-step-by-step-installation). Do not combine the automated replacement steps with the manual replacement steps below.

Before using either workflow, finish the normal Helper Script setup: enable root and SSH access, install Mainsail or Fluidd and only the optional components you intend to use, complete pending updates, restart the printer, and confirm that Klipper is **Ready**.

## Configuration used for validation

- Printer: Creality K1 with a 220 × 220 mm bed
- Upgrade: standard Creality CFS upgrade — not tested with the CFS-C
- K1 firmware: `2.3.5.34`
- CFS firmware: `1.1.3`
- Guilouz Creality Helper Script: commit `b46787a`
- Interface: Mainsail
- Tested slicer: Creality Print
- Test date: August 26, 2026
- Test performed: single-color cube through the CFS with adaptive mesh and adaptive purge; loading, printing, cutting, and unloading all completed normally

The following have **not yet been validated**:

- multicolor printing;
- OrcaSlicer;
- CFS-C;
- **Print Again** from the K1 touchscreen.

## Why the standard KAMP setup is not enough with the CFS

KAMP installed through the Helper Script replaces the original `START_PRINT`. In the version tested here, the replacement did not preserve CFS commands that are required, especially:

```gcode
BOX_START_PRINT
BOX_START_PRINT_EXTRUDE_MATERIAL START_PRINT=8
```

Without these commands in the correct order, purging may run before the CFS has finished loading filament.

Creality Print also sends `PRINT_PREPARED` even when **Print Calibration** is disabled. In the standard KAMP macro, `prepare=1` causes the adaptive routine to be skipped. Simply suppressing that flag makes the entire preparation run again, including nozzle cleaning and homing.

The adapted file supplied with this guide takes a different approach:

1. It preserves the preparation performed externally by Creality Print.
2. It runs the KAMP mesh even when `prepare=1`.
3. It loads filament through the CFS only after the mesh has finished.
4. It runs the adaptive purge only after filament loading.
5. It prevents the print from starting if the toolhead sensor already detects filament, avoiding a second filament being pushed against a trapped fragment.

It also handles the temperature handoff after CFS loading. The CFS may finish loading at a different nozzle temperature from the slicer's final target. Waiting for the final target while the toolhead is still at the back can produce a strand of oozed material that is then dragged toward the model. With Adaptive Purge Line enabled, `_SMART_PARK` now moves to the purge region immediately after loading; `M109` waits for any required heating or cooling there, `M190` confirms the bed temperature, and `_LINE_PURGE` follows. The Classic Creality Purge Line keeps its previous order and does not use `_SMART_PARK`.

## References

- [Official KAMP documentation for Guilouz Helper Script](https://guilouz.github.io/Creality-Helper-Script-Wiki/helper-script/klipper-adaptive-meshing-and-purging/)
- [Community discussion about the K1 CFS upgrade](https://github.com/Guilouz/Creality-Helper-Script-Wiki/discussions/787)
- [Exclude Objects option in Creality Print](https://wiki.creality.com/en/software/creality-print/parameter-experimental)
- [Report concerning Creality Print over LAN and KAMP](https://github.com/CrealityOfficial/CrealityPrint/issues/560)

## Required files

The adapted configuration is included in this repository as:

```text
Start_Print_CFS_KAMP.cfg
```

For automated installation, use the repository's `install.sh` by following the README workflow. It checks the configuration checksum, asks whether Adaptive or Classic purge should be persistent, creates persistent backups, applies the selected variant, and provides a rollback command. Adaptive is the default, recommended, and tested choice. KAMP must still be installed first through the official Guilouz Helper Script menu; `install.sh` does not install KAMP itself.

The repository's immutable base file always uses Adaptive Purge Line. For Adaptive mode, the installer copies it exactly. For Classic mode, the installer generates a temporary variant after validating the base checksum, changes only the purge setting and its comment, verifies the variant checksum, and installs that copy. The selected mode remains active after Klipper or printer restarts.

For manual installation, the destination filename on the printer must be exactly:

```text
Start_Print.cfg
```

## 1. Install KAMP through the Helper Script

Open the Helper Script over SSH:

```sh
cd /usr/data/helper-script
sh ./helper.sh
```

In the menu:

1. Open **[Install] Menu**.
2. Select **Klipper Adaptive Meshing & Purging**.
3. Confirm with `y`.
4. When asked whether to enable the macros required for PrusaSlicer, answer `n` for this setup tested with Creality Print.
5. Wait for the installation to finish.
6. If the Helper Script does not restart Klipper automatically, run `FIRMWARE_RESTART` in the Mainsail console.
7. Confirm that Klipper is **Ready**.

Do not start a print yet.

## 2. Verify and preserve the original file

The KAMP installation performed by the Helper Script creates a symbolic link:

```sh
ls -l /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg
```

The expected result points to:

```text
/usr/data/helper-script/files/kamp/Start_Print.cfg
```

Make a real copy of the original file:

```sh
cp /usr/data/helper-script/files/kamp/Start_Print.cfg /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg.original
```

Do not edit the target inside `/usr/data/helper-script` directly. Doing so makes the Git repository dirty and may interfere with future updates.

## 3. Replace the link with the adapted file

Remove only the symbolic link:

```sh
rm /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg
```

In Mainsail:

1. Open `Machine → Helper-Script → KAMP`.
2. Upload the repository's `Start_Print_CFS_KAMP.cfg` and name the destination file `Start_Print.cfg`.
3. Confirm replacement if prompted.

Check the resulting file:

```sh
ls -l /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg
```

It must be a normal file whose listing begins with `-`, not a link whose listing begins with `l`.

Ensure that it is readable:

```sh
chmod 644 /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg
```

## 4. Keep the original PRINT_PREPARED macro

Do not apply the workaround that merely suppresses `PRINT_PREPARED`.

In `/usr/data/printer_data/config/gcode_macro.cfg`, keep the following:

```ini
[gcode_macro PRINT_PREPARED]
gcode:
  SET_GCODE_VARIABLE MACRO=START_PRINT VARIABLE=prepare VALUE=1
  {action_respond_info("print prepared")}
```

The adapted `Start_Print.cfg` uses this flag to avoid repeating the cleaning and homing already performed by Creality Print, while still running the KAMP mesh.

## 5. Restart and check the macros

Run this in the Mainsail console:

```gcode
FIRMWARE_RESTART
```

After Klipper returns to **Ready**, run:

```gcode
KAMP_BED_MESH_SETTINGS
```

Select:

```text
ADAPTIVE BED MESH
```

The base file used by this manual procedure enables Adaptive Purge Line persistently. No additional console selection is required. The automated installer instead persists the purge mode selected during its installation prompt.

In either installation workflow, the purge mode can be changed temporarily for the current Klipper session with:

```gcode
KAMP_PURGE_LINE_SETTINGS
```

Select either purge line when prompted. After `FIRMWARE_RESTART`, the persistent mode stored in the installed `Start_Print.cfg` becomes active again. For this manual procedure, that persistent mode is Adaptive Purge Line; for the automated procedure, it is the mode selected in `install.sh`.

## 6. Configure Creality Print

Under **Parameter Configuration → G-code Options**, enable:

- **Label Objects**;
- **Exclude Objects**.

When sending a print, leave **Print Calibration disabled**. If it is enabled, Creality's preparation routine may perform additional checks before KAMP and take longer.

To confirm that the slicer generated the object boundaries correctly, export a G-code file and check for this order:

```gcode
EXCLUDE_OBJECT_DEFINE ...
START_PRINT EXTRUDER_TEMP=... BED_TEMP=...
```

`EXCLUDE_OBJECT_DEFINE` must appear before `START_PRINT`.

## 7. Perform the first test safely

Use a small single-color cube. Before testing:

- Make sure no filament fragment is trapped in the extruder.
- Leave the CFS filament path unloaded up to the toolhead.
- Supervise the printer in person.
- Keep the Mainsail console open.

The expected sequence is:

1. Bed heating and partial nozzle heating.
2. Creality preparation, nozzle cleaning, and homing.
3. Center and four-corner probing performed by Creality's preparation routine.
4. The message `Starting Adaptive Bed Mesh...`.
5. Meshing limited to the area occupied by the model.
6. Saving/loading the `adaptive` mesh profile.
7. Filament loading through the CFS.
8. `_SMART_PARK` moves the toolhead to the adaptive purge region.
9. `M109` waits there for the slicer's final nozzle temperature, whether heating or cooling is required.
10. `M190` confirms the requested bed temperature.
11. The message `Starting Adaptive Purge Line...`.
12. A purge line near the model.
13. Printing begins.

At the end, confirm that the CFS cuts and unloads the filament normally.

## Protection against double loading

The adapted file queries:

```text
filament_switch_sensor filament_sensor_2
```

On the tested configuration, this is the toolhead filament sensor. If the CFS is enabled and this sensor already detects filament before `START_PRINT`, the macro stops the job with an error before running `BOX_START_PRINT_EXTRUDE_MATERIAL`.

This is especially important after a cancelled print. If you hear slipping, clicking, or any unusual noise:

1. Cancel immediately.
2. Do not keep pushing filament.
3. Check the extruder for a trapped fragment.
4. Unload and reload only through the normal CFS controls.
5. Restart the printer if the CFS state does not return to normal.

## Querying the toolhead sensor

With Moonraker running, query the sensor over SSH using:

```sh
python3 -c 'import json,urllib.request; d=json.dumps({"objects":{"filament_switch_sensor filament_sensor_2":["filament_detected","enabled"]}}).encode(); r=urllib.request.Request("http://127.0.0.1:7125/printer/objects/query",d,{"Content-Type":"application/json"}); print(urllib.request.urlopen(r).read().decode())'
```

On the tested configuration:

- `"filament_detected": false` means that the toolhead path is empty.
- `"filament_detected": true` means that filament is present in the toolhead.

## Rollback

If Klipper reports an error, or if you want to return to the original KAMP configuration, do not print. Over SSH, run:

```sh
rm /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg
ln -s /usr/data/helper-script/files/kamp/Start_Print.cfg /usr/data/printer_data/config/Helper-Script/KAMP/Start_Print.cfg
```

Then run:

```gcode
FIRMWARE_RESTART
```

To restore the complete pre-KAMP behavior, use the Helper Script **[Remove]** menu to uninstall **Klipper Adaptive Meshing & Purging**.

## Updates and maintenance

- To update an existing installation, run:

  ```sh
  cd /usr/data/Creality-K1-CFS-KAMP
  git pull --ff-only
  sh install.sh check
  sh install.sh install
  ```

  Known older Adaptive and Classic checksums are reported as legacy versions with an update available. Keep the printer idle, select the desired persistent purge mode again, review the summary, and confirm. Existing persistent backups are preserved.
- Keep a copy of `Start_Print_CFS_KAMP.cfg` outside the printer. Use `Start_Print.cfg` as the destination filename whenever it must be uploaded manually.
- Reinstalling KAMP may recreate the original symbolic link, requiring the adapted file to be applied again.
- After updating the printer firmware, Helper Script, or CFS components, repeat a supervised test with a small cube.
- Do not use this file on another printer model, firmware version, or CFS-C without reviewing and testing it first.
- Before trying OrcaSlicer, inspect an exported G-code file. `Label Objects`, `Exclude Objects`, `START_PRINT`, and the order of `T0/T1/...` commands must all be correct, especially for multicolor printing.

## Validated result

During the test described in this guide, the printer completed the following sequence:

```text
Creality preparation
→ KAMP adaptive mesh
→ CFS filament loading
→ adaptive purge
→ printing
→ cutting and unloading
```

The goal was achieved without running a full-bed mesh before every print and without allowing a second loading attempt when the toolhead sensor already detected filament.
