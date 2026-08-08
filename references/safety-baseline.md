# Safety baseline

Read this file before running any command against a device. Values below describe one successfully validated S1 hardware/firmware family and BOOX 4.2 image set; they are gates for a new device, not a promise that every S1 is identical.

## Mandatory source-device identity

Require all of the following before considering a write:

| Property | Validated value |
|---|---|
| Visible model | S1 |
| Android | 11 / SDK 30 |
| Platform in bootloader | `bengal` |
| Android product family | `ONYX / BOOX / BOOX` |
| Base build | `RKQ1.210614.002` |
| Base display build | `D60_SMT_V02_2022_0309` |
| Source variant tested | `0.41.666` / vendor suffix `/41666` |
| A/B and dynamic partitions | both `true` |
| Current slot | `_a` / `a` |
| Bootloader | already unlocked; Android `flash.locked=0`; fastboot `unlocked=yes` |
| Verified boot before conversion | `orange`; dm-verity may still report enforcing |
| Active snapshot | `none` in bootloader and fastbootd |

Stop if the source version, slot, platform, partition layout, or unlock state differs. A difference may be researchable, but it is outside this validated execution path. Do not unlock, switch slots, or write anything to make it match.

## Mandatory physical partition sizes

| Target family | Required bytes | Hex |
|---|---:|---:|
| `boot_a` / `boot_b` | 100,663,296 | `0x6000000` |
| `dtbo_a` / `dtbo_b` | 25,165,824 | `0x1800000` |
| `vbmeta_a` / `vbmeta_b` | 65,536 | `0x10000` |
| `vbmeta_system_a` / `vbmeta_system_b` | 65,536 | `0x10000` |
| `recovery_a` / `recovery_b` | 100,663,296 | `0x6000000` |
| shared `super` | 4,294,967,296 | `0x100000000` |

The plan writes only A-slot `boot`, `dtbo`, `vbmeta`, `vbmeta_system`, plus shared `super`. It never writes either recovery or any B-slot physical partition.

## Known BOOX 4.2 image set

Use [boox42-image-manifest.json](boox42-image-manifest.json) for deterministic verification. Comparison values:

| Role | Bytes | SHA-256 |
|---|---:|---|
| clean `boot_a` | 100,663,296 | `B7387618959C897CC340C930330ECDEA1DD3188094B64B6456F63E1A7E75F0DE` |
| `dtbo` | 25,165,824 | `B592DEEBAA28DF0660B2DF13C761EF20B40D8F425F3DE5FFD58FF6A37562E5C6` |
| original main `vbmeta` | 65,536 | `514B53B227CE5C401581414AE3A85A61159B58C4CEA101FF02F568A1F5776E3B` |
| `vbmeta_system` | 65,536 | `4FD676E9E4538C11AC183ABE1A2748944E3E943543C6C9F78397E4F691D9684F` |
| raw `super` | 4,294,967,296 | `12F7E6074281319485387E117ED31876022A91E6783317627EF840FE8B0511C7` |

The clean boot hash is not the Magisk-patched boot. The expected main vbmeta hash after official fastboot changes header flags from 0 to 3 is `252FC101245C2ADF24BFC8CDAE2A68137A9231FB3023B98F2654541DC91DD467`; fastboot performs that rewrite during flashing, so the staged source file must retain the original vbmeta hash above.

## Recovery and AVB decision

The BOOX 4.2 main vbmeta describes a 4.2 recovery image that is not part of the validated material. Preserve the proven S1 stock recovery and write main `vbmeta_a` with both official fastboot disable flags. This stops the recovery digest mismatch from blocking the chosen rescue path, but reduces boot-chain and filesystem integrity protection. It does not grant root.

Do not use the historical NoteX 3.5.4 recovery even if it matches an older vbmeta. Never relock the bootloader after this cross-system conversion.

Primary AVB references:

- https://android.googlesource.com/platform/external/avb/+/refs/tags/android-9.0.0_r47/libavb/avb_vbmeta_image.h
- https://android.googlesource.com/platform/system/core.git/+/224d965be0f94484e88c061aa839f9f054cf4f11/fastboot/fastboot.cpp
- https://source.android.com/docs/security/features/verifiedboot/boot-flow

## Rollback comparison anchors for source 41666

These hashes came from a matching source-firmware recovery set and are useful only as comparison anchors. A new device still needs its own version/identity audit and private rollback set.

| Role | SHA-256 |
|---|---|
| stock `boot_a` | `E2A8399010AC70B4CE4D0985A383FB36BABBE63F955AA085BA67368353329C2D` |
| stock `dtbo_a` | `808A3D0EF8CF116ACC854968A6C55A46E10A54785B6E5EE61F63E11260A2F38C` |
| stock `recovery_a` | `2210B166B8D5C6151AA60F48CBEADA0A40574C108AEEF32E46A02521053CD74B` |
| stock `vbmeta_a` | `F0A682CC9569FF2CC547AEA28A5A87C1414382FA9C07901BEC88F07D6FC4DFEB` |
| stock `vbmeta_system_a` | `E1D7CDB5518917803A6332273264FD557AEDC058E0865A276214C361562A563E` |
| stock raw `super` | `1E6FFAF2FEC38A50B3417DBC42F5E190650FFC38009A492078199C66CF3B7735` |

Never restore another device's `persist`, radio/NV, identity, calibration, account, security, or key partitions. Keep all rollback images out of this repository.

## Environmental gates

- One device only; exact serial stable across ADB, bootloader, fastbootd, and recovery ADB.
- Battery preferably 80% or higher, healthy, and USB-powered.
- Stable direct data cable; do not flash `super` through a loose magnetic connector or uncertain hub.
- At least 10 GiB free on the host after both full `super` files are extracted.
- Official Platform Tools; record version and paths.
- Google-signed fastboot driver on Windows. A validated Google R13 archive had SHA-256 `360B01D3DFB6C41621A3A64AE570DFAC2C9A40CCA1B5A1F136AE90D02F5E9E0B`.

## Immediate stop conditions

Stop and return to analysis if any of these occur:

- second device, serial mismatch, unauthorized/offline state, or unstable enumeration;
- locked bootloader, non-`bengal` product, non-A slot, active/unknown snapshot;
- bootloader versus fastbootd mode mismatch;
- missing rollback file, archive-only `super`, hash or size mismatch;
- inability to enter and safely leave stock recovery;
- flash `FAILED`, nonzero exit, timeout, cable disconnect, unexpected reboot, or unexplained progress;
- pressure to run a BAT, flash recovery, root, use 9008, relock, or continue after a mismatch;
- user withdraws or has not given the required explicit consent.
