---
name: flash-xiaoyuan-s1-to-boox
description: Audit and guide a controlled conversion of a Xiaoyuan Learning Machine S1 (小猿学练机 S1) to the validated BOOX 4.2 image set, including read-only identity and partition checks, image hash verification, staged fastboot/fastbootd flashing, preserved stock recovery, factory reset, rollback preparation, and post-flash validation. Use when a user asks to inspect, flash, reproduce, recover, or validate an S1-to-BOOX conversion. Do not use for other device models or blind one-click flashing.
---

# Flash Xiaoyuan S1 to BOOX

## Purpose

Reproduce the validated S1-to-BOOX 4.2 workflow without treating a second device as identical by assumption. Keep every device read-only until its own identity, unlock state, partition layout, rescue path, image set, rollback set, and user authorization pass independently.

## Mandatory safety boundary

- Treat flashing as destructive and potentially device-bricking. State this plainly.
- Bind every ADB and fastboot command to the expected serial. Refuse multiple connected Android/fastboot devices.
- Use current official Android SDK Platform Tools and a signed Google USB driver. Do not use executables or BAT files from firmware archives.
- Never unlock a locked bootloader, change slots, relock the bootloader, root the device, enter EDL/9008, or write `xbl`, `abl`, `modem`, `persist`, `fsg`, `modemst*`, `frp`, `keystore`, `onyxconfig`, or any unplanned partition.
- Never upload firmware binaries, ADB keys, serial numbers, MAC addresses, logs containing identifiers, or device-specific backups to GitHub.
- Keep `recovery_a` and `recovery_b` untouched. Do not substitute the historical NoteX 3.5.4 recovery.
- Do not execute a write, wipe, or rollback without a fresh explicit user confirmation for that action class.
- Stop after any unexpected value, nonzero flash result, disconnection during a write, or user hesitation. Do not improvise a rescue method.

Read [references/safety-baseline.md](references/safety-baseline.md) completely before any device action. It defines the validated hardware/image baseline and all mismatch stop conditions.

## State machine

Use these states in the audit record:

1. `NO-GO` — default; device or materials not yet proven.
2. `READ-ONLY-PASS` — Android, bootloader fastboot, fastbootd, and stock recovery round trip proven without partition writes.
3. `READY-FOR-FINAL-CONFIRMATION` — hashes, exact sizes, rollback files, power, cable, disk space, and wipe plan all pass.
4. `AUTHORIZED-PREFLIGHT` — user explicitly accepts AVB integrity reduction, data loss, and nonzero brick risk; final bootloader checks still remain.
5. `FLASHED / FIRST-BOOT-PASS` — all intended writes returned `OKAY`, factory reset completed, BOOX setup/home loaded.
6. `POST-FLASH-VALIDATION-PASS` — display, touch, pen, front light, Wi-Fi/internet, sleep/wake, USB/ADB, battery, and storage pass.

Never skip a state or infer authorization from enthusiasm, earlier read-only consent, or ownership of the device.

## Workflow

### 1. Create a device-local audit

- Create a private audit directory outside this Skill repository.
- Record the expected serial only in that private directory and redact it from shareable reports.
- Ask whether personal files or accounts must be preserved. Back them up before any mode change beyond Android if needed.
- Record the exact source firmware version and visible model.

### 2. Perform read-only inspection

- Locate official `adb` and `fastboot` paths.
- Run `scripts/collect-preflight.ps1` in `Android` mode.
- Verify the hidden Android developer/USB-debug setting if the vendor shell suppresses it.
- Perform a reversible Android → bootloader → fastbootd → Android round trip, running the script in the corresponding mode at each stop.
- Separately prove Android/bootloader → stock recovery → Android and confirm safe navigation. On the buttonless S1, use a wired USB keyboard through OTG if required.
- Do not select wipe, update, mount, or sideload during this test.

Remain `NO-GO` unless every mandatory value in the safety baseline matches. Do not “fix” a mismatch by forcing slot A or rewriting metadata.

### 3. Audit materials

- Stage only clean BOOX 4.2 images in a private local directory.
- Exclude Magisk/root-patched boot images, historical 3.5.4 images, recovery images, archive tools, and BAT files.
- Run `scripts/verify-image-set.ps1` against `references/boox42-image-manifest.json`.
- Confirm image byte sizes equal target partition sizes.
- Prepare a matching source-firmware rollback set for the new device. Treat the known 41666 hashes only as comparison anchors, never as proof that another device matches.
- Ensure both 4 GiB `super` images are fully extracted and independently hashed; archive listings are insufficient.

### 4. Build the execution and rollback plan

Read [references/controlled-workflow.md](references/controlled-workflow.md) and [references/rollback-and-validation.md](references/rollback-and-validation.md) completely before proposing any write.

- Name the exact five intended targets: `boot_a`, `dtbo_a`, `vbmeta_a`, `vbmeta_system_a`, and shared `super`.
- Explain that main `vbmeta_a` is written with verification and verity disabled, reducing integrity protection without providing root.
- Explain why the stock S1 recovery remains untouched.
- Report all remaining risks and stop conditions.
- Obtain explicit authorization for the write plan. Obtain a separate confirmation later for factory reset.

### 5. Execute one checkpoint at a time

- Recompute every image hash immediately before the first write.
- Re-run final bootloader checks: one exact serial, `product=bengal`, unlocked, bootloader mode, slot A, no snapshot, battery OK, exact partition sizes.
- Execute one flash command per checkpoint. Inspect both exit code and output for `Sending OKAY` and `Writing OKAY`.
- After physical A-slot writes, enter fastbootd and prove userspace mode, A slot, no snapshot, and 4 GiB `super` before writing `super`.
- Treat a transition-only “status read failed” as inconclusive, not automatically fatal, only when the old USB interface disappears and the expected new interface immediately appears with every mode check passing. Never apply this exception to a flash command.
- After `super`, return through bootloader into the preserved stock recovery. Ask for separate wipe confirmation, then guide the user through factory reset.

### 6. Validate and document

- Allow a long first boot; do not power-cycle merely because the E Ink screen appears idle.
- Validate every item in the post-flash checklist.
- Record observed values and tool outputs, including empty Android properties without inventing an interpretation.
- Advise the user to keep the bootloader unlocked, avoid BOOX system updates unless separately audited, and retain private rollback material.

## Resource routing

- Always read `references/safety-baseline.md` before touching a device.
- Read `references/controlled-workflow.md` only after read-only checks pass and a write is being considered.
- Read `references/rollback-and-validation.md` before the first write, for any recovery request, and for final acceptance.
- Use `references/boox42-image-manifest.json` only with the hash-verification script and a private staging directory.
- Run scripts directly; do not edit them to weaken device-count, mode, hash, or size failures.

## Evidence standard

Lead with observed results. Distinguish `PASS`, `FAIL`, `NOT EXPOSED`, and `NOT TESTED`. Never turn forum claims, matching filenames, a successful driver install, or a single successful boot into proof of complete compatibility.
