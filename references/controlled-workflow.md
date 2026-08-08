# Controlled workflow

Use this workflow only after the mandatory baseline passes. Commands are PowerShell templates. Resolve absolute paths, replace placeholders, and bind every command to the exact device serial.

## 1. Tool and privacy setup

Use official Android SDK Platform Tools. Define session-local variables; never commit their values:

```powershell
$AdbTool = "C:\path\to\platform-tools\adb.exe"
$FastbootTool = "C:\path\to\platform-tools\fastboot.exe"
$DeviceSerial = "EXPECTED_SERIAL"
$ImageRoot = "D:\private\boox42-staging"
```

Keep the firmware, rollback images, full logs, serial, and MAC outside the Skill repository.

## 2. Read-only Android gate

Run:

```powershell
& ".\scripts\collect-preflight.ps1" -Mode Android -Serial $DeviceSerial -AdbPath $AdbTool -FastbootPath $FastbootTool
```

Require one authorized device, model S1, Android 11, boot complete, A slot, dynamic partitions, and unlocked boot state. Record battery, encryption, free data space, source fingerprints, and visible firmware version.

If USB debugging is hidden, use Android's standard Settings activity through a reputable local activity launcher, then remove it if no longer needed. Do not install an APK from an unverified firmware post.

## 3. Read-only mode round trip

Tell the user before changing modes. From Android:

```powershell
& $AdbTool -s $DeviceSerial reboot bootloader
```

Wait for the old interface to disappear and the fastboot interface to enumerate. Run:

```powershell
& ".\scripts\collect-preflight.ps1" -Mode Bootloader -Serial $DeviceSerial -AdbPath $AdbTool -FastbootPath $FastbootTool
```

Require `product=bengal`, `unlocked=yes`, `secure=no`, `is-userspace=no`, slot A, two slots, `snapshot-update-status=none`, battery OK, and every exact partition size.

Enter fastbootd without flashing:

```powershell
& $FastbootTool -s $DeviceSerial reboot fastboot
```

After re-enumeration:

```powershell
& ".\scripts\collect-preflight.ps1" -Mode Fastbootd -Serial $DeviceSerial -AdbPath $AdbTool -FastbootPath $FastbootTool
```

Require `is-userspace=yes`, `product=BOOX`, A slot, dynamic partitions, shared `super` of 4 GiB, and no snapshot. Return normally:

```powershell
& $FastbootTool -s $DeviceSerial reboot
```

Wait for `sys.boot_completed=1`. A transition may terminate the old USB transport before it returns a final status. Accept only a subsequent correctly identified mode; never ignore a failed flash command.

## 4. Prove stock recovery rescue

Before any write, prove both entry and exit:

1. Enter bootloader from Android.
2. Run `fastboot -s EXPECTED_SERIAL reboot recovery`.
3. Confirm the stock `Android Recovery / ONYX/BOOX/BOOX` menu appears with `Reboot system now` selected.
4. If physical controls are absent, attach a wired USB keyboard through OTG and test only safe cursor movement between `Reboot system now` and `Reboot to bootloader`; return to the first item.
5. Execute `Reboot system now` and verify Android and the same serial return.

Never select update, mount, sideload, wipe, graphics test, locale test, or power-off during this proof.

## 5. Verify local materials

Prepare a private directory with exactly these normalized BOOX source filenames:

- `boot_a.img`
- `dtbo.img`
- `vbmeta.img`
- `vbmeta_system.img`
- `super.img`

Run:

```powershell
& ".\scripts\verify-image-set.ps1" `
  -ManifestPath ".\references\boox42-image-manifest.json" `
  -ImageRoot $ImageRoot
```

Separately hash and size-check the rollback images for the source firmware. Confirm the BOOX boot is clean and not the known Magisk variant. Do not proceed if any required file exists only inside an archive.

## 6. Required user authorization

Present the exact plan, remaining brick risk, certain data wipe, preserved recovery strategy, and AVB tradeoff. Require an unambiguous statement equivalent to:

> I understand the risks and authorize the audited write plan for this exact device.

This authorizes only the listed partition writes. It does not authorize root, 9008, recovery replacement, bootloader relocking, unplanned repair, or factory reset; request the wipe separately in recovery.

## 7. Final zero-write preflight

Immediately before the first write:

- Re-run image and rollback hashes.
- Require sufficient host disk space, battery, USB power, and stable cable.
- Enter bootloader and re-run the Bootloader preflight script.
- Read the first target and source path aloud to the user.

Do not combine the following write commands into a BAT or unattended script. Execute one command, inspect it, record it, then continue.

## 8. Physical A-slot writes

Flash clean boot:

```powershell
& $FastbootTool -s $DeviceSerial flash boot_a (Join-Path $ImageRoot "boot_a.img")
```

Flash DTBO:

```powershell
& $FastbootTool -s $DeviceSerial flash dtbo_a (Join-Path $ImageRoot "dtbo.img")
```

Flash main vbmeta with the audited flags:

```powershell
& $FastbootTool -s $DeviceSerial --disable-verity --disable-verification flash vbmeta_a (Join-Path $ImageRoot "vbmeta.img")
```

Require fastboot to report that it rewrote the vbmeta structure and returned `OKAY` for both sending and writing.

Flash vbmeta_system without disable flags:

```powershell
& $FastbootTool -s $DeviceSerial flash vbmeta_system_a (Join-Path $ImageRoot "vbmeta_system.img")
```

After each command, require exit code 0 plus `Sending OKAY` and `Writing OKAY`. On any failure, stop without rebooting and consult the rollback reference.

## 9. Shared super write in fastbootd

Enter fastbootd:

```powershell
& $FastbootTool -s $DeviceSerial reboot fastboot
```

Re-run Fastbootd preflight. Only then flash the full 4 GiB raw image:

```powershell
& $FastbootTool -s $DeviceSerial flash super (Join-Path $ImageRoot "super.img")
```

Official fastboot may convert the raw image to sparse chunks. Require every sending and writing chunk to return `OKAY`. Do not touch the cable, sleep the host, or assume success from elapsed time alone.

After success, re-read A slot, snapshot state, logical partition presence, and sizes. Expect BOOX 4.2 logical sizes:

- `system_a=0x8C622000`
- `system_ext_a=0x111BB000`
- `product_a=0x1FDFA000`
- `vendor_a=0x1E98F000`

## 10. Enter preserved recovery and wipe

Return from fastbootd to bootloader, then recovery. Confirm the same stock recovery fingerprint and menu. Ask separately:

> Confirm factory reset? This permanently erases all user data and cannot be undone.

Only after confirmation, guide the user to `Wipe data/factory reset` → `Factory data reset`. Require visible completion messages for `/data`, `/metadata`, and `Data wipe complete.` Then select `Reboot system now`.

## 11. First boot

Wait patiently for the BOOX logo and language page. Do not force a reboot for a temporarily blank or static E Ink screen. Confirm language selection, touch, and BOOX home before declaring first-boot pass.
