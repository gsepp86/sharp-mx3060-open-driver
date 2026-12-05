#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Add a Sharp MX-3060N queue on Windows using the inbox Microsoft PCL6 class
  driver instead of Sharp's install package.

.DESCRIPTION
  Sharp's Windows package installs a spooler service, a status monitor, a
  firmware downloader and an address book service on top of the print driver.
  This script uses only the PCL6 class driver that ships with Windows and a
  standard TCP/IP port, so printing works with a much smaller footprint.

  Once the printer is shared by nothing else, the machine still needs Sharp
  software (or scan-to-FTP/e-mail) for scanning: no open driver covers it.

.PARAMETER Address
  IP address or host name of the printer.

.EXAMPLE
  .\Install-SharpMX3060.ps1 -Address 192.168.1.50

.EXAMPLE
  .\Install-SharpMX3060.ps1 -Address 192.168.1.50 -Duplex ShortEdge -PaperSize A3
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Address,

    [string]$PrinterName = "Sharp MX-3060N",

    [ValidateSet("None", "LongEdge", "ShortEdge")]
    [string]$Duplex = "LongEdge",

    [string]$PaperSize = "A4",

    # Left empty, the first installed PCL6 class driver is used.
    [string]$DriverName = ""
)

$ErrorActionPreference = "Stop"

function Get-Pcl6Driver {
    $candidates = @(
        "Microsoft PCL6 Class Driver",
        "Microsoft PostScript Class Driver"
    )
    foreach ($name in $candidates) {
        $driver = Get-PrinterDriver -Name $name -ErrorAction SilentlyContinue
        if ($driver) { return $driver }
    }
    $driver = Get-PrinterDriver | Where-Object { $_.Name -match "PCL6" } | Select-Object -First 1
    if ($driver) { return $driver }
    throw "No inbox PCL6 driver found. Install the 'Microsoft PCL6 Class Driver' feature."
}

if ($DriverName) {
    $driver = Get-PrinterDriver -Name $DriverName -ErrorAction Stop
}
else {
    $driver = Get-Pcl6Driver
}
Write-Host "Using driver: $($driver.Name)"

$portName = "TCPPort:$Address"
if (-not (Get-PrinterPort -Name $portName -ErrorAction SilentlyContinue)) {
    Write-Host "Creating port $portName"
    Add-PrinterPort -Name $portName -PrinterHostAddress $Address
}

$existing = Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "Removing existing queue $PrinterName"
    Remove-Printer -Name $PrinterName
}

Write-Host "Creating queue $PrinterName"
Add-Printer -Name $PrinterName -DriverName $driver.Name -PortName $portName

# Not every driver exposes these settings to PowerShell; a failure here is not fatal.
$duplexMode = @{
    "None"      = "OneSided"
    "LongEdge"  = "TwoSidedLongEdge"
    "ShortEdge" = "TwoSidedShortEdge"
}[$Duplex]

try {
    Set-PrintConfiguration -PrinterName $PrinterName -DuplexingMode $duplexMode -PaperSize $PaperSize
    Write-Host "Defaults: $PaperSize, duplex $Duplex"
}
catch {
    Write-Host "Driver did not accept the defaults; set them in Printer properties."
}

Write-Host ""
Write-Host "Print a test page with:"
Write-Host "  rundll32 printui.dll,PrintUIEntry /k /n `"$PrinterName`""
Write-Host ""
Write-Host "Status and toner, without Sharp's monitor:"
Write-Host "  python tools\sharpctl status --host $Address"
Write-Host "  python tools\sharpctl supplies --host $Address"
