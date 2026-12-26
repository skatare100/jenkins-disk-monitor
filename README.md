# Jenkins disk space monitor

A Jenkins pipeline that measures fixed-disk volumes on a Windows agent, generates a self-contained HTML report, and archives the report with the build.

## Prerequisites
- Jenkins with Pipeline and PowerShell plugins.
- A Windows build agent.
- Git available to Jenkins for checkout.

## Run it
Create a Pipeline job using Pipeline script from SCM and point it at this repository. Run the job; the DISK_WARNING_PERCENT parameter controls the free-space warning threshold (default 15%). Open the build's archived artifacts and view disk_space_report.html.

The pipeline checks out the repository, runs check_disk.ps1, and archives the generated report. The script returns a non-zero exit code if any fixed disk is below the configured free-space threshold. Jenkins therefore marks the build failed while still archiving the report.

## Run locally
From PowerShell, run: ./check_disk.ps1 -OutputPath ./disk_space_report.html -WarningThresholdPercent 15

If no output path is supplied, the script writes to the Jenkins workspace when WORKSPACE is set, or to the current directory otherwise.

## Report
The HTML report uses current Windows fixed-disk data at runtime. It includes volume, total capacity, free capacity, used percentage, and threshold status. It contains no hardcoded sample disk values and does not depend on an external charting CDN.

## Validation
GitHub Actions runs the script on a Windows runner and checks that a report is generated. This does not validate your Jenkins controller, agent permissions, or production alert routing.

## Tests
The report logic in check_disk.ps1 is covered by Pester tests in tests/check_disk.Tests.ps1, using fake volumes so they do not depend on the host's real disks. They cover the OK path, the below-threshold path (exit code 2, report still written), the no-volumes error, and HTML-encoding of volume names.

From PowerShell 7 on Windows:

```powershell
Install-Module Pester -MinimumVersion 5.0.0 -Scope CurrentUser
Invoke-Pester ./tests
```
