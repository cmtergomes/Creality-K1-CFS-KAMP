# Creality K1 CFS KAMP

Community adaptation that combines KAMP adaptive bed meshing and purging with a Creality K1 fitted with the standard Creality CFS upgrade. It preserves the required CFS loading sequence while allowing KAMP to mesh and purge around the printed object.

> [!WARNING]
> This is an unofficial community project. It is not affiliated with or endorsed by Creality or Guilouz. Back up your configuration, supervise the first test in person, and keep SSH access available for rollback.

## Easy step-by-step installation

Follow these steps in order. Do not start a print until Klipper has returned to **Ready** without configuration errors.

### 1. Finish the normal Helper Script setup

Before adding this integration:

1. Root the K1 and enable SSH access.
2. Install the Guilouz Creality Helper Script.
3. Install Mainsail or Fluidd and only the other optional components you actually intend to use.
4. Complete any pending updates.
5. Restart the printer.
6. Open Mainsail or Fluidd and confirm that Klipper has returned to **Ready**.

### 2. Install KAMP through Guilouz Helper Script

Connect to the K1 over SSH and open the Helper Script:

```sh
cd /usr/data/helper-script
sh ./helper.sh
```

Then:

1. Open **[Install] Menu**.
2. Select **Klipper Adaptive Meshing & Purging**.
3. Confirm with `y`.
4. For the tested Creality Print setup, answer `n` when asked about the macros required for PrusaSlicer.
5. Wait for the installation to finish.
6. If the Helper Script does not restart Klipper automatically, run `FIRMWARE_RESTART` in the Mainsail or Fluidd console.
7. Confirm that Klipper is **Ready** again.

> [!IMPORTANT]
> This repository's `install.sh` does not install the original KAMP package. It only applies the CFS/KAMP integration after KAMP from the Guilouz Helper Script is already installed.

### 3. Configure Creality Print

Under **Parameter Configuration → G-code Options**:

1. Enable **Label Objects**.
2. Enable **Exclude Objects**.
3. Leave **Print Calibration** disabled when sending the print because this integration runs the adaptive mesh as part of its print sequence.

### 4. Make sure the printer is idle

Before running the installer:

- make sure there is no active or paused print;
- check that no filament fragment is trapped in the toolhead;
- keep SSH and Mainsail or Fluidd open if possible;
- plan to supervise the first test at the printer.

### 5. Download this integration on the K1

In the SSH session, run:

```sh
cd /usr/data
git clone --depth 1 https://github.com/cmtergomes/Creality-K1-CFS-KAMP.git
cd Creality-K1-CFS-KAMP
```

### 6. Check the current installation

Run:

```sh
sh install.sh check
```

The `check` command only inspects the required files and reports what it finds. It does not install the integration, replace configuration files, or restart the printer.

### 7. Install the CFS/KAMP integration

Run:

```sh
sh install.sh install
```

The installer:

- confirms that the printer is idle;
- verifies the checksum of the tested configuration file;
- creates persistent backups;
- applies `Start_Print_CFS_KAMP.cfg`;
- restores the original `PRINT_PREPARED` behavior;
- restarts Klipper;
- provides a rollback command.

Read the summary shown by the installer. Confirm with `y` only after you have reviewed it and are ready to continue.

### 8. Wait for Klipper to return to Ready

Wait until Mainsail or Fluidd shows Klipper as **Ready**. Do not continue if Klipper reports a configuration error. Review the console message and use the rollback procedure in step 11 if necessary.

### 9. Select adaptive mesh and adaptive purge

In the Mainsail console, run:

```gcode
KAMP_BED_MESH_SETTINGS
```

Select **ADAPTIVE BED MESH**.

Then run:

```gcode
KAMP_PURGE_LINE_SETTINGS
```

Select **ADAPTIVE PURGE LINE**.

### 10. Run the first supervised test

Use a small, single-color cube sent from Creality Print with **Print Calibration** disabled. Stay with the printer and check that the sequence is:

```text
Creality preparation and nozzle cleaning
→ KAMP adaptive mesh
→ CFS filament loading
→ KAMP adaptive purge
→ printing
→ CFS cutting and unloading
```

Stop the print immediately if you hear slipping, clicking, or any unusual noise.

### 11. Rollback if necessary

From SSH, run:

```sh
cd /usr/data/Creality-K1-CFS-KAMP
sh install.sh rollback
```

Rollback restores the original KAMP link supplied by the Helper Script and the saved backup of `gcode_macro.cfg`. It refuses to run during an active or paused print and asks for confirmation before making changes.

## Technical reference

### Compatibility requirements

- Use a rooted Creality K1 with SSH access and the standard Creality CFS upgrade. CFS-C has not been validated.
- Git and Python 3 must be available on the printer.
- The Guilouz Creality Helper Script and its official KAMP package must be installed before this integration.

### Validation status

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

### Installer source file

The installer automatically looks for `Start_Print_CFS_KAMP.cfg` in the current directory. An explicit path is also accepted when necessary:

```sh
sh install.sh install /path/to/Start_Print_CFS_KAMP.cfg
```

### Verify object labels in exported G-code

Creality Print must place the object definitions before the print macro:

```gcode
EXCLUDE_OBJECT_DEFINE ...
START_PRINT EXTRUDER_TEMP=... BED_TEMP=...
```

`EXCLUDE_OBJECT_DEFINE` must appear before `START_PRINT` so KAMP receives the object boundaries.

For the complete manual procedure, configuration rationale, sensor checks, and maintenance notes, see [Manual Installation](docs/Manual_Installation.md).

## Credits

`Start_Print_CFS_KAMP.cfg` is based on the KAMP integration supplied by the [Guilouz Creality Helper Script](https://github.com/Guilouz/Creality-Helper-Script). KAMP is developed by the [Klipper Adaptive Meshing & Purging project](https://github.com/kyleisah/Klipper-Adaptive-Meshing-Purging).

This repository is an independent community adaptation and is not affiliated with or endorsed by Creality or Guilouz.
