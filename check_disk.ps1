[CmdletBinding()]
param(
    [string]$OutputPath = "",
    [ValidateRange(1, 100)]
    [int]$WarningThresholdPercent = 15
)

$ErrorActionPreference = "Stop"

function Get-FixedDiskVolume {
    @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DriveType = 3" |
        Where-Object { $_.Size -gt 0 } |
        Sort-Object DeviceID)
}

function Get-DiskReportRow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Volumes,

        [ValidateRange(1, 100)]
        [int]$WarningThresholdPercent = 15
    )

    if ($Volumes.Count -eq 0) { throw "No fixed disk volumes with capacity were found." }

    foreach ($volume in $Volumes) {
        $totalBytes = [double]$volume.Size
        $freeBytes = [double]$volume.FreeSpace
        $usedPercent = [math]::Round((($totalBytes - $freeBytes) / $totalBytes) * 100, 1)
        $freePercent = [math]::Round(($freeBytes / $totalBytes) * 100, 1)
        [pscustomobject]@{
            Drive = [string]$volume.DeviceID
            Volume = [string]$volume.VolumeName
            TotalGB = [math]::Round($totalBytes / 1GB, 2)
            FreeGB = [math]::Round($freeBytes / 1GB, 2)
            UsedPercent = $usedPercent
            FreePercent = $freePercent
            Status = if ($freePercent -lt $WarningThresholdPercent) { "WARNING" } else { "OK" }
        }
    }
}

function Write-DiskReportHtml {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$ReportRows,

        [Parameter(Mandatory)]
        [string]$OutputPath,

        [ValidateRange(1, 100)]
        [int]$WarningThresholdPercent = 15
    )

    $rowsHtml = foreach ($row in $ReportRows) {
        $drive = [System.Net.WebUtility]::HtmlEncode($row.Drive)
        $volumeName = [System.Net.WebUtility]::HtmlEncode($row.Volume)
        $statusClass = if ($row.Status -eq "WARNING") { "warning" } else { "ok" }
        "<tr><td>$drive</td><td>$volumeName</td><td>$($row.TotalGB)</td><td>$($row.FreeGB)</td><td><div class='bar'><span style='width: $($row.UsedPercent)%'></span></div>$($row.UsedPercent)% used</td><td class='$statusClass'>$($row.Status)</td></tr>"
    }

    $generatedAt = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss K")
    $html = @"
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Disk space report</title><style>
body{font-family:Segoe UI,Arial,sans-serif;margin:2rem;color:#202938}h1{margin-bottom:.25rem}.meta{color:#586579;margin-bottom:1.5rem}
table{border-collapse:collapse;width:100%}th,td{border-bottom:1px solid #d8dee8;padding:.8rem;text-align:left}th{background:#f3f6fa}
.bar{background:#e8edf4;border-radius:4px;height:10px;margin-bottom:.35rem;overflow:hidden}.bar span{background:#4776b8;display:block;height:100%}
.warning{color:#a4262c;font-weight:700}.ok{color:#187044;font-weight:700}
</style></head><body><h1>Disk space report</h1>
<p class="meta">Generated: $generatedAt | Warning threshold: $WarningThresholdPercent% free</p>
<table><thead><tr><th>Drive</th><th>Volume</th><th>Total (GB)</th><th>Free (GB)</th><th>Usage</th><th>Status</th></tr></thead>
<tbody>$($rowsHtml -join [Environment]::NewLine)</tbody></table></body></html>
"@

    $parentDirectory = Split-Path -Parent $OutputPath
    if (-not [string]::IsNullOrWhiteSpace($parentDirectory) -and -not (Test-Path -LiteralPath $parentDirectory)) {
        New-Item -ItemType Directory -Path $parentDirectory -Force | Out-Null
    }
    Set-Content -LiteralPath $OutputPath -Value $html -Encoding UTF8
}

function Invoke-DiskCheck {
    [CmdletBinding()]
    param(
        [string]$OutputPath = "",

        [ValidateRange(1, 100)]
        [int]$WarningThresholdPercent = 15,

        # Injectable for tests; when omitted, real fixed disks are queried.
        [object[]]$Volumes
    )

    if ([string]::IsNullOrWhiteSpace($OutputPath)) {
        $basePath = if (-not [string]::IsNullOrWhiteSpace($env:WORKSPACE)) { $env:WORKSPACE } else { $PWD.Path }
        $OutputPath = Join-Path $basePath "disk_space_report.html"
    }

    if ($null -eq $Volumes) { $Volumes = @(Get-FixedDiskVolume) }

    $reportRows = @(Get-DiskReportRow -Volumes $Volumes -WarningThresholdPercent $WarningThresholdPercent)
    Write-DiskReportHtml -ReportRows $reportRows -OutputPath $OutputPath -WarningThresholdPercent $WarningThresholdPercent
    Write-Host "Disk report written to: $OutputPath"

    $lowSpaceVolumes = @($reportRows | Where-Object { $_.FreePercent -lt $WarningThresholdPercent })
    if ($lowSpaceVolumes.Count -gt 0) {
        $affectedDrives = ($lowSpaceVolumes | ForEach-Object { $_.Drive }) -join ", "
        # Write-Error would terminate here under $ErrorActionPreference = "Stop",
        # so the intended exit code would never be returned. Write to stderr
        # directly and let the caller exit explicitly with this code.
        [Console]::Error.WriteLine("Free disk space is below $WarningThresholdPercent% on: $affectedDrives")
        return 2
    }

    return 0
}

# Only run when executed directly, not when dot-sourced by the Pester tests.
if ($MyInvocation.InvocationName -ne ".") {
    exit (Invoke-DiskCheck -OutputPath $OutputPath -WarningThresholdPercent $WarningThresholdPercent)
}
