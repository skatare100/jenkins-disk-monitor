#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    # Dot-sourcing defines the functions without running the check
    # (see the invocation guard at the bottom of check_disk.ps1).
    . (Join-Path $PSScriptRoot '..' 'check_disk.ps1')

    function New-FakeVolume {
        param(
            [string]$DeviceID = 'C:',
            [string]$VolumeName = 'System',
            [double]$SizeGB = 100,
            [double]$FreeGB = 50
        )
        [pscustomobject]@{
            DeviceID   = $DeviceID
            VolumeName = $VolumeName
            Size       = $SizeGB * 1GB
            FreeSpace  = $FreeGB * 1GB
        }
    }
}

Describe 'Get-DiskReportRow' {
    It 'marks a volume OK when free space is at or above the threshold' {
        $rows = @(Get-DiskReportRow -Volumes @(New-FakeVolume -FreeGB 15) -WarningThresholdPercent 15)
        $rows.Count | Should -Be 1
        $rows[0].Status | Should -Be 'OK'
        $rows[0].FreePercent | Should -Be 15
        $rows[0].UsedPercent | Should -Be 85
    }

    It 'marks a volume WARNING when free space is below the threshold' {
        $rows = @(Get-DiskReportRow -Volumes @(New-FakeVolume -FreeGB 10) -WarningThresholdPercent 15)
        $rows[0].Status | Should -Be 'WARNING'
    }

    It 'throws when there are no volumes' {
        { Get-DiskReportRow -Volumes @() } | Should -Throw '*No fixed disk volumes*'
    }
}

Describe 'Invoke-DiskCheck' {
    It 'returns 0 and writes an OK report when all volumes are healthy' {
        $outputPath = Join-Path $TestDrive 'report.html'
        $exitCode = Invoke-DiskCheck -OutputPath $outputPath -WarningThresholdPercent 15 `
            -Volumes @(New-FakeVolume -FreeGB 50)
        $exitCode | Should -Be 0
        $outputPath | Should -Exist
        Get-Content -LiteralPath $outputPath -Raw | Should -Match ">OK<"
    }

    It 'returns 2 and still writes the report when a volume is below threshold' {
        $outputPath = Join-Path $TestDrive 'nested' 'report.html'
        $exitCode = Invoke-DiskCheck -OutputPath $outputPath -WarningThresholdPercent 15 `
            -Volumes @(
                (New-FakeVolume -DeviceID 'C:' -FreeGB 50),
                (New-FakeVolume -DeviceID 'D:' -VolumeName 'Data' -FreeGB 5)
            )
        $exitCode | Should -Be 2
        $outputPath | Should -Exist
        Get-Content -LiteralPath $outputPath -Raw | Should -Match ">WARNING<"
    }

    It 'throws and writes no report when there are no volumes' {
        $outputPath = Join-Path $TestDrive 'empty.html'
        { Invoke-DiskCheck -OutputPath $outputPath -Volumes @() } |
            Should -Throw '*No fixed disk volumes*'
        $outputPath | Should -Not -Exist
    }

    It 'HTML-encodes volume names in the report' {
        $outputPath = Join-Path $TestDrive 'encoded.html'
        $null = Invoke-DiskCheck -OutputPath $outputPath `
            -Volumes @(New-FakeVolume -VolumeName '<script>alert(1)</script>')
        $report = Get-Content -LiteralPath $outputPath -Raw
        $report | Should -Not -Match '<script>alert'
        $report | Should -Match '&lt;script&gt;'
    }
}
