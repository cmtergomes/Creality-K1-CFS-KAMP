# Creality K1 CFS KAMP

Community adaptation that combines KAMP adaptive bed meshing and purging with a Creality K1 fitted with the standard Creality CFS upgrade. It preserves the required CFS loading sequence while allowing KAMP to mesh and purge around the printed object.

> [!WARNING]
> This is an unofficial community project. It is not affiliated with or endorsed by Creality or Guilouz. Back up your configuration, supervise the first test in person, and keep SSH access available for rollback.

## Validation status

Validated on August 26, 2026 with:

- Creality K1, 220 × 220 mm bed;
- standard Creality CFS upgrade;
- K1 firmware `2.3.5.34`;
- CFS firmware `1.1.3`;
- Guilouz Creality Helper Script commit `b46787a`;
- Mainsail and Creality Print.

A real single-color test successfully completed adaptive meshing, CFS filament loading, adaptive purging, printing, cutting, and unloading.

The following are not yet validated:

- multicolor printing;
- OrcaSlicer;
- CFS-C;
- **Print Again** from the K1 touchscreen;
- `install.sh` on a real K1—the installer remains a release candidate.

## Prerequisites

- Rooted Creality K1 with SSH access.
- Standard Creality CFS upgrade. Do not assume CFS-C compatibility.
- Guilouz Creality Helper Script installed.
- KAMP installed first from the official Guilouz Helper Script **[Install] Menu** by selecting **Klipper Adaptive Meshing & Purging**. For the tested Creality Print setup, answer `n` when asked about PrusaSlicer macros.
- Git and Python 3 available on the printer.
- No active or paused print.

## Quick installation

Connect to the K1 over SSH as root, then run:

```sh
cd /usr/data
git clone --depth 1 https://github.com/cmtergomes/Creality-K1-CFS-KAMP.git
cd Creality-K1-CFS-KAMP
sh install.sh check
sh install.sh install
```

The installer automatically looks for `Start_Print_CFS_KAMP.cfg` in the current directory. An explicit path is also accepted when necessary:

```sh
sh install.sh install /path/to/Start_Print_CFS_KAMP.cfg
```

The install command verifies the configuration checksum, confirms that the printer is idle, creates persistent backups, and asks for confirmation before changing the printer configuration. Wait for Klipper to return to **Ready** after the restart.

For a step-by-step manual procedure and safety details, see [Manual Installation](docs/Manual_Installation.md).

## Creality Print configuration

Under **Parameter Configuration → G-code Options**:

- enable **Label Objects**;
- enable **Exclude Objects**;
- leave **Print Calibration** disabled when sending the print.

In exported G-code, `EXCLUDE_OBJECT_DEFINE` must appear before `START_PRINT` so KAMP receives the object boundaries.

## Expected print sequence

1. Bed heating and partial nozzle heating.
2. Creality preparation, nozzle cleaning, homing, and probing.
3. KAMP adaptive mesh over the model area.
4. CFS filament loading.
5. Adaptive purge near the model.
6. Printing.
7. CFS cutting and unloading.

Use a small single-color cube for the first supervised test. Before starting, ensure that no filament fragment is trapped in the toolhead and that the CFS path is unloaded up to the toolhead.

## Verification and rollback

Inspect the current installation at any time:

```sh
cd /usr/data/Creality-K1-CFS-KAMP
sh install.sh check
```

Restore the original Helper Script KAMP link and the saved `gcode_macro.cfg`:

```sh
cd /usr/data/Creality-K1-CFS-KAMP
sh install.sh rollback
```

Rollback requires the persistent backup created during installation, refuses to run while a print is active or paused, and asks for confirmation before making changes.

## Credits

`Start_Print_CFS_KAMP.cfg` is based on the KAMP integration supplied by the [Guilouz Creality Helper Script](https://github.com/Guilouz/Creality-Helper-Script). KAMP is developed by the [Klipper Adaptive Meshing & Purging project](https://github.com/kyleisah/Klipper-Adaptive-Meshing-Purging).

This repository is an independent community adaptation and is not affiliated with or endorsed by Creality or Guilouz.
