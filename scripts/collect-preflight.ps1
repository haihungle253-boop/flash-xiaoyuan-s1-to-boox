[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("Android", "Bootloader", "Fastbootd")]
    [string]$Mode,

    [Parameter(Mandatory = $true)]
    [ValidatePattern("^\S+$")]
    [string]$Serial,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string]$AdbPath,

    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
    [string]$FastbootPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Invoke-CheckedTool {
    param(
        [Parameter(Mandatory = $true)][string]$Tool,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    $savedErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $toolOutput = @(& $Tool @Arguments 2>&1 | ForEach-Object { "$_" })
        $toolExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $savedErrorActionPreference
    }
    if ($toolExitCode -ne 0) {
        throw "Tool failed ($toolExitCode): $Tool $($Arguments -join ' ')`n$($toolOutput -join "`n")"
    }
    return $toolOutput
}

function Get-AdbProperty {
    param([Parameter(Mandatory = $true)][string]$Name)
    $value = Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "getprop", $Name)
    return ($value -join "`n").Trim()
}

function Get-FastbootVariable {
    param([Parameter(Mandatory = $true)][string]$Name)

    $raw = Invoke-CheckedTool -Tool $FastbootPath -Arguments @("-s", $Serial, "getvar", $Name)
    $escapedName = [regex]::Escape($Name)
    foreach ($line in $raw) {
        if ($line -match "^(?:\(bootloader\)\s*)?${escapedName}:\s*(.*?)\s*$") {
            return $Matches[1]
        }
    }
    throw "Fastboot variable '$Name' was not returned. Raw output:`n$($raw -join "`n")"
}

function Assert-SingleAdbDevice {
    $raw = Invoke-CheckedTool -Tool $AdbPath -Arguments @("devices", "-l")
    $devices = @()
    foreach ($line in $raw) {
        if ($line -match "^(\S+)\s+(device|unauthorized|offline)\b") {
            $devices += [pscustomobject]@{ Serial = $Matches[1]; State = $Matches[2]; Raw = $line }
        }
    }
    if ($devices.Count -ne 1) {
        throw "Expected exactly one ADB device, found $($devices.Count)."
    }
    if ($devices[0].Serial -cne $Serial) {
        throw "ADB serial mismatch. Expected '$Serial', found '$($devices[0].Serial)'."
    }
    if ($devices[0].State -ne "device") {
        throw "ADB device is '$($devices[0].State)', not authorized and ready."
    }
}

function Assert-SingleFastbootDevice {
    $raw = Invoke-CheckedTool -Tool $FastbootPath -Arguments @("devices")
    $devices = @()
    foreach ($line in $raw) {
        if ($line -match "^(\S+)\s+fastboot\s*$") {
            $devices += $Matches[1]
        }
    }
    if ($devices.Count -ne 1) {
        throw "Expected exactly one fastboot device, found $($devices.Count)."
    }
    if ($devices[0] -cne $Serial) {
        throw "Fastboot serial mismatch. Expected '$Serial', found '$($devices[0])'."
    }
}

if ($Mode -eq "Android") {
    Assert-SingleAdbDevice

    $batteryRaw = Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "dumpsys", "battery")
    $storageRaw = Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "df", "-h", "/data")
    $identityRaw = Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "id")
    $rootPackagesRaw = Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "pm", "list", "packages")
    $rootPackages = @($rootPackagesRaw | Where-Object { $_ -match "(?i)magisk|kernelsu|apatch" })

    $result = [ordered]@{
        mode                         = "Android"
        serial                       = $Serial
        model                        = Get-AdbProperty "ro.product.model"
        device                       = Get-AdbProperty "ro.product.device"
        manufacturer                 = Get-AdbProperty "ro.product.manufacturer"
        boardPlatform                = Get-AdbProperty "ro.board.platform"
        androidVersion               = Get-AdbProperty "ro.build.version.release"
        sdk                          = Get-AdbProperty "ro.build.version.sdk"
        buildId                      = Get-AdbProperty "ro.build.id"
        displayId                    = Get-AdbProperty "ro.build.display.id"
        fingerprint                  = Get-AdbProperty "ro.build.fingerprint"
        vendorFingerprint            = Get-AdbProperty "ro.vendor.build.fingerprint"
        bootCompleted                = Get-AdbProperty "sys.boot_completed"
        slotSuffix                   = Get-AdbProperty "ro.boot.slot_suffix"
        abUpdate                     = Get-AdbProperty "ro.build.ab_update"
        dynamicPartitions            = Get-AdbProperty "ro.boot.dynamic_partitions"
        flashLocked                  = Get-AdbProperty "ro.boot.flash.locked"
        vbmetaDeviceState            = Get-AdbProperty "ro.boot.vbmeta.device_state"
        verifiedBootState            = Get-AdbProperty "ro.boot.verifiedbootstate"
        verityMode                   = Get-AdbProperty "ro.boot.veritymode"
        vbmetaDigest                 = Get-AdbProperty "ro.boot.vbmeta.digest"
        cryptoState                  = Get-AdbProperty "ro.crypto.state"
        adbEnabled                   = (Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "settings", "get", "global", "adb_enabled") -join "").Trim()
        developerSettingsEnabled     = (Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "settings", "get", "global", "development_settings_enabled") -join "").Trim()
        stayAwakeWhilePlugged        = (Invoke-CheckedTool -Tool $AdbPath -Arguments @("-s", $Serial, "shell", "settings", "get", "global", "stay_on_while_plugged_in") -join "").Trim()
        battery                      = $batteryRaw
        dataFilesystem               = $storageRaw
        shellIdentity                = ($identityRaw -join " ").Trim()
        detectedRootManagerPackages  = $rootPackages
    }

    $result | ConvertTo-Json -Depth 6
    exit 0
}

Assert-SingleFastbootDevice

$common = [ordered]@{
    mode                 = $Mode
    serial               = $Serial
    product              = Get-FastbootVariable "product"
    unlocked             = Get-FastbootVariable "unlocked"
    isUserspace          = Get-FastbootVariable "is-userspace"
    currentSlot          = Get-FastbootVariable "current-slot"
    slotCount            = Get-FastbootVariable "slot-count"
    snapshotUpdateStatus = Get-FastbootVariable "snapshot-update-status"
    superSize            = Get-FastbootVariable "partition-size:super"
}

if ($Mode -eq "Bootloader") {
    if ($common.isUserspace -ne "no") {
        throw "Expected bootloader fastboot (is-userspace=no), found '$($common.isUserspace)'."
    }
    $common.secure              = Get-FastbootVariable "secure"
    $common.batterySocOk        = Get-FastbootVariable "battery-soc-ok"
    $common.bootASize           = Get-FastbootVariable "partition-size:boot_a"
    $common.dtboASize           = Get-FastbootVariable "partition-size:dtbo_a"
    $common.vbmetaASize         = Get-FastbootVariable "partition-size:vbmeta_a"
    $common.vbmetaSystemASize   = Get-FastbootVariable "partition-size:vbmeta_system_a"
    $common.recoveryASize       = Get-FastbootVariable "partition-size:recovery_a"
}
else {
    if ($common.isUserspace -ne "yes") {
        throw "Expected userspace fastbootd (is-userspace=yes), found '$($common.isUserspace)'."
    }
    $common.superPartitionName = Get-FastbootVariable "super-partition-name"
    $common.dynamicPartition   = Get-FastbootVariable "dynamic-partition"
    $common.systemAIsLogical   = Get-FastbootVariable "is-logical:system_a"
    $common.systemASize        = Get-FastbootVariable "partition-size:system_a"
    $common.systemExtAIsLogical = Get-FastbootVariable "is-logical:system_ext_a"
    $common.systemExtASize     = Get-FastbootVariable "partition-size:system_ext_a"
    $common.productAIsLogical  = Get-FastbootVariable "is-logical:product_a"
    $common.productASize       = Get-FastbootVariable "partition-size:product_a"
    $common.vendorAIsLogical   = Get-FastbootVariable "is-logical:vendor_a"
    $common.vendorASize        = Get-FastbootVariable "partition-size:vendor_a"
}

$common | ConvertTo-Json -Depth 5
