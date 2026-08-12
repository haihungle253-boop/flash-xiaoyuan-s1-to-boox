# Rollback and validation

Read this file before the first write, whenever a flash step fails, and before final acceptance.

## Rollback rules

- Treat rollback as another destructive write requiring explicit user authorization.
- Use only a rollback set proven to match the new device's source version, identity, partition sizes, and hashes.
- Never write another unit's identity, calibration, radio/NV, security, account, or key partitions.
- Never improvise with EDL/9008, root, a BAT file, a historical recovery, or a slot change.
- Keep the device in its current known mode after failure. Do not repeatedly reboot to “see what happens.”

## Failure before `super`

If a physical A-slot flash fails:

1. Stop immediately in bootloader.
2. Record the exact command, output, exit code, completed targets, battery, and enumeration state.
3. Confirm the rollback files again.
4. With separate authorization, restore only physical A-slot targets that were successfully changed, in a dependency-aware order derived from the audited source set.
5. Do not touch B-slot or recovery partitions.
6. Re-read bootloader variables before considering a reboot.

If the cable disconnected during a write or the device no longer enumerates, do not assume the target is unchanged. Stop and escalate to device-specific recovery research.

## Failure during or after `super`

If `super` fails while fastbootd remains available:

1. Stay in fastbootd.
2. Record which sparse chunk failed and all current variables.
3. Re-verify the complete stock raw `super.img`.
4. With separate authorization, restore the complete stock `super` in fastbootd.
5. Return to bootloader only after the stock `super` reports complete success.
6. Restore any changed A-slot physical targets from the matching source set.
7. Enter the preserved stock recovery and factory-reset only if the source system requires it and the user separately confirms.

If fastbootd is unavailable after a partial shared-super write, stop. Do not jump to 9008 or flash extra boot-chain partitions under this Skill.

## Post-flash validation checklist

Record every item as `PASS`, `FAIL`, `NOT EXPOSED`, or `NOT TESTED`.

### Boot and identity

- BOOX logo, setup flow, and home screen load.
- Settings reports model `NoteX` and an intended BOOX 4.2 version.
- Android reports `sys.boot_completed=1`, device `BOOX`, Android 11, and the expected BOOX base fingerprint.
- Current slot remains `_a`; dynamic partitions remain true.
- Bootloader remains unlocked and Android verified-boot state is expected to be `orange`.
- Record `ro.boot.vbmeta.device_state`, `ro.boot.veritymode`, and `ro.boot.vbmeta.digest` exactly. If empty, mark `NOT EXPOSED`; do not infer values.

### Hardware and user experience

- Display renders normally with no persistent corruption.
- Finger touch works across the screen.
- Original EMR pen writes continuous strokes in the built-in Notes app.
- Front light turns on, adjusts smoothly, and remains at the selected level after sleep/wake.
- Manual refresh and at least one appropriate E Ink refresh mode work.
- Sleep, screen-off, wake, charging, and battery reporting work.

### Connectivity and storage

- Wi-Fi associates and actual DNS/internet traffic succeeds.
- USB data connection works; ADB identifies the exact serial and BOOX/NoteX.
- After factory reset, handle `unauthorized` normally: show the RSA prompt or restart only the host ADB daemon, then re-check. Do not disable authentication.
- `/data` reports plausible capacity (about 23 GiB on the validated 32 GB unit) and normal free space.
- ADB identity is ordinary `uid=2000(shell)`.
- No Magisk, KernelSU, or APatch package is present.

### Privacy and stability

- MAC and other identifiers remain the device's own values; record them only in the private audit.
- Reboot once only if needed for validation; confirm settings and front-light persistence.
- Do not sign into sensitive accounts during early validation because AVB integrity protections were deliberately reduced.
- Do not run BOOX System Update or relock the bootloader unless a separate compatibility audit authorizes it.

## Acceptance record

Include:

- redacted device identity and exact source firmware;
- Platform Tools and Windows driver versions;
- all staged and rollback image hashes and sizes;
- preflight variables for Android, bootloader, and fastbootd;
- every write command, exit code, and `OKAY` evidence;
- recovery wipe confirmation and completion evidence;
- BOOX version and the checklist above;
- unresolved or not-exposed properties;
- explicit long-term boundaries: preserve backups, keep bootloader unlocked, avoid unaudited updates and cross-model images.

Declare `POST-FLASH-VALIDATION-PASS` only when every safety-critical item passes and remaining untested items are clearly noncritical and disclosed.
