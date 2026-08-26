# Changelog

## [Unreleased]

### Added

- Initial community adaptation of the Guilouz Creality Helper Script KAMP integration for a Creality K1 with the standard CFS upgrade.
- `Start_Print_CFS_KAMP.cfg`, validated on a real K1 with the standard CFS upgrade. Adaptive meshing, CFS loading, adaptive purging, printing, cutting, and unloading all worked in the test.
- Release-candidate `install.sh` with checksum verification, persistent backups, installation checks, and rollback. The installer has not yet been executed on a real K1.
- Persistent purge mode selection during installation, with Adaptive Purge Line as the recommended default and a deterministically generated Classic Creality Purge Line variant.
- Manual installation and safety documentation.

### Changed from the supplied installer candidate

- Updated source-file discovery and usage text to use the repository filename `Start_Print_CFS_KAMP.cfg`, while retaining support for an explicit path.
- Made `PRINT_PREPARED` replacement abort unless exactly one matching macro exists, preventing an ambiguous edit when duplicate definitions are present.
- Updated `check` to identify both approved purge variants by checksum while remaining read-only.

### Not yet validated

- Multicolor printing.
- OrcaSlicer.
- CFS-C.
