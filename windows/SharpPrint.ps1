<#
.SYNOPSIS
  SharpPrint, a small printing app for the Sharp MX-3060N, without Sharp's driver.

.DESCRIPTION
  The app owns the print job: it reads a PDF, PostScript, PCL or plain text
  file, turns PDF/PostScript into PCL-XL with Ghostscript (pxlcolor or pxlmono,
  the same devices the Linux filter uses), wraps it in a PJL header built from the
  settings in this window, and sends it to the printer on TCP 9100.

  The sheet on the right redraws as you move a control: colour mode, brightness,
  contrast, invert, pages per sheet and orientation all show up at once.

  Ghostscript for Windows (gswin64c.exe) is required for PDF and PostScript;
  PCL and text files go straight out. Pages per sheet and poster print the file
  as it is, with a warning, because printing several pages on one sheet needs a
  layout step the Windows app does not do yet.

  Nothing here comes from Sharp: the PJL lines are the ones in the public PJL
  specification, and the colour adjustments are a PostScript transfer function.

.PARAMETER Address
  Printer address, also editable in the window.

.PARAMETER Queue
  Unused by the direct path; kept so the same settings work with a CUPS queue.

.EXAMPLE
  .\SharpPrint.ps1
#>
[CmdletBinding()]
param(
    [string]$Address = "192.168.1.50",
    [string]$Queue = "Sharp-MX-3060N"
)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$script:PresetFile = Join-Path $PSScriptRoot "SharpPrint-presets.json"

$script:State = @{
    PageSize = "A4"
    Tray = "Auto"
    TrayType = "Auto"
    Duplex = "LongEdge"
    Resolution = "600"
    Colour = "Colour"
    Brightness = 0
    Contrast = 0
    Invert = $false
    DensityBlack = 5
    DensityCyan = 5
    DensityMagenta = 5
    DensityYellow = 5
    Staple = $true
    Group = "Yes"
    Pages = "1"
    Poster = "Off"
    Copies = 1
}

$script:Paper = @{
    A4 = @(595, 842)
    A3 = @(842, 1191)
    A5 = @(420, 595)
    B5 = @(499, 709)
    SRA3 = @(907, 1276)
    Letter = @(612, 792)
    Legal = @(612, 1008)
    Executive = @(522, 756)
}

$script:TrayName = @{
    Auto = $null
    Tray1 = "TRAY1"
    Tray2 = "TRAY2"
    Tray3 = "TRAY3"
    Tray4 = "TRAY4"
    Bypass = "TRAY5"
}

$script:ColourName = @{
    Plain = "PLAIN"
    Recycled = "RECYCLED"
    Letterhead = "LETTERHEAD"
    Preprinted = "PREPRINTED"
    Prepunched = "PREPUNCHED"
    Bond = "BOND"
    Cardstock = "CARDSTOCK"
    Labels = "LABELS"
    Transparency = "TRANSPARENCY"
    Envelope = "ENVELOPE"
}

function Get-Ink {
    param([double]$Red, [double]$Green, [double]$Blue)

    $values = @($Red, $Green, $Blue)
    if ($script:State.Colour -eq "Grayscale") {
        $grey = 0.299 * $Red + 0.587 * $Green + 0.114 * $Blue
        $values = @($grey, $grey, $grey)
    }
    $factor = 1 + ($script:State.Contrast / 10)
    $offset = $script:State.Brightness / 20
    for ($index = 0; $index -lt 3; $index++) {
        $value = ($values[$index] - 0.5) * $factor + 0.5 + $offset
        if ($script:State.Invert) { $value = 1 - $value }
        $value = [Math]::Min(1, [Math]::Max(0, $value))
        $values[$index] = [byte][Math]::Round($value * 255)
    }

    $color = [System.Windows.Media.Color]::FromRgb(
        [byte]$values[0], [byte]$values[1], [byte]$values[2])
    return (New-Object System.Windows.Media.SolidColorBrush -ArgumentList $color)
}

function Get-Density([int]$Value) {
    if ($Value -lt 3) { return "80" }
    if ($Value -lt 5) { return "90" }
    if ($Value -eq 5) { return "100" }
    if ($Value -lt 8) { return "110" }
    return "120"
}

function Build-Header {
    $page = $script:State.PageSize
    $pjl = "@PJL JOB NAME=""SharpPrint""" + "`r`n"
    $pjl += "@PJL SET PAPER=" + $page + "`r`n"
    $colour = $script:ColourName[$script:State.TrayType]
    if (-not $colour) { $colour = "PLAIN" }
    $pjl += "@PJL SET MEDIATYPE=" + $colour + "`r`n"
    if ($script:State.Resolution -eq "1200") {
        $pjl += "@PJL SET RESOLUTION=1200`r`n"
    }
    else {
        $pjl += "@PJL SET RESOLUTION=600`r`n"
    }
    $tray = $script:TrayName[$script:State.Tray]
    if ($tray) { $pjl += "@PJL SET MEDIASOURCE=" + $tray + "`r`n" }
    if ($script:State.Duplex -eq "None") {
        $pjl += "@PJL SET DUPLEX=OFF`r`n"
    }
    else {
        $pjl += "@PJL SET DUPLEX=ON`r`n"
        if ($script:State.Duplex -eq "ShortEdge") {
            $pjl += "@PJL SET BINDING=SHORTEDGE`r`n"
        }
        else {
            $pjl += "@PJL SET BINDING=LONGEDGE`r`n"
        }
    }
    $pjl += "@PJL SET DENSITYBLACK=" + (Get-Density $script:State.DensityBlack) + "`r`n"
    $pjl += "@PJL SET DENSITYCYAN=" + (Get-Density $script:State.DensityCyan) + "`r`n"
    $pjl += "@PJL SET DENSITYMAGENTA=" + (Get-Density $script:State.DensityMagenta) + "`r`n"
    $pjl += "@PJL SET DENSITYYELLOW=" + (Get-Density $script:State.DensityYellow) + "`r`n"
    if ($script:State.Staple) { $pjl += "@PJL SET STAPLE=ON`r`n" }
    $copies = [Math]::Min(99, [Math]::Max(1, [int]$script:State.Copies))
    if ($copies -gt 1) { $pjl += "@PJL SET COPIES=" + $copies + "`r`n" }
    $pjl += "@PJL ENTER LANGUAGE=PCLXL`r`n"
    return $pjl
}

function Get-TransferCode {
    $factor = 1 + ($script:State.Contrast / 10)
    $offset = $script:State.Brightness / 20
    $code = "{ 0.5 sub " + $factor.ToString("0.00", [Globalization.CultureInfo]::InvariantCulture)
    $code += " mul 0.5 add " + $offset.ToString("0.00", [Globalization.CultureInfo]::InvariantCulture)
    $code += " add dup 0 lt { pop 0 } if dup 1 gt { pop 1 } if"
    if ($script:State.Invert) { $code += " 1 exch sub" }
    return $code + " }"
}

function Read-FirstBytes {
    param([string]$Path, [int]$Count)

    $stream = [System.IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] $Count
        $read = $stream.Read($buffer, 0, $Count)
        if ($read -le 0) { return , (New-Object byte[] 0) }
        $result = New-Object byte[] $read
        [Array]::Copy($buffer, $result, $read)
        return , $result
    }
    finally {
        $stream.Close()
    }
}

function Find-Ghostscript {
    foreach ($name in @("gswin64c.exe", "gswin32c.exe", "gs.exe")) {
        $found = Get-Command $name -ErrorAction SilentlyContinue
        if ($found) { return $found.Source }
    }
    return $null
}

function Convert-ToPcl {
    param([string]$Path, [byte[]]$Head)

    $ghostscript = Find-Ghostscript
    if (-not $ghostscript) {
        throw "Serve Ghostscript per PDF e PostScript: installalo con 'winget install Ghostscript.Ghostscript'."
    }

    if ($script:State.Pages -ne "1" -or $script:State.Poster -ne "Off") {
        throw "Pagine per foglio e poster non sono ancora supportati da questa app: stampa una pagina per foglio."
    }

    $page = $script:Paper[$script:State.PageSize]
    if (-not $page) { $page = $script:Paper.A4 }
    $width = $page[0]
    $height = $page[1]
    if ($script:State.Colour -eq "Grayscale") { $device = "pxlmono" } else { $device = "pxlcolor" }
    if ($script:State.Resolution -eq "1200") { $resolution = "1200" } else { $resolution = "600" }
    $setup = "<</Orientation 0>> setpagedevice " + (Get-TransferCode) + " settransfer"

    $output = [System.IO.Path]::GetTempFileName()
    $arguments = @(
        "-q", "-dBATCH", "-dNOPAUSE", "-dSAFER",
        "-sDEVICE=$device", "-r$resolution",
        "-dFIXEDMEDIA", "-dPDFFitPage",
        "-dDEVICEWIDTHPOINTS=$width", "-dDEVICEHEIGHTPOINTS=$height",
        "-sOutputFile=$output", "-c", $setup,
        $Path
    )

    $process = Start-Process -FilePath $ghostscript -ArgumentList $arguments -NoNewWindow -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        throw "Ghostscript non e' riuscito a convertire il file (codice $($process.ExitCode))."
    }
    return $output
}

function Send-Pcl {
    param([string]$Address, [byte[]]$Payload)

    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect($Address, 9100)
        $stream = $client.GetStream()
        $stream.Write($Payload, 0, $Payload.Length)
        $stream.Flush()
    }
    finally {
        $client.Close()
    }
}

function Send-Job {
    param([string]$Path, [string]$Address)

    if (-not (Test-Path $Path)) { throw "File non trovato: $Path" }
    if (-not $Address) { throw "Manca l'indirizzo della stampante." }
    if ($script:State.Group -eq "No" -and [int]$script:State.Copies -gt 1) {
        throw "A fascicoli non è supportato dall'app: scegli «Raggruppa copie Sì», oppure una copia."
    }

    $head = Read-FirstBytes -Path $Path -Count 8
    $header = [System.Text.Encoding]::ASCII.GetBytes((Build-Header))
    $uel = [byte[]](0x1b, 0x25, 0x2d, 0x31, 0x32, 0x33, 0x34, 0x35, 0x58)
    $job = New-Object System.Collections.Generic.List[byte]
    foreach ($byte in $uel) { $job.Add($byte) }
    foreach ($byte in $header) { $job.Add($byte) }

    $isPdf = $false
    $isPostScript = $false
    if ($head.Length -ge 4) {
        $isPdf = ($head[0] -eq 0x25) -and ($head[1] -eq 0x50) -and
                 ($head[2] -eq 0x44) -and ($head[3] -eq 0x46)
        $isPostScript = ($head[0] -eq 0x25) -and ($head[1] -eq 0x21)
    }

    if ($isPdf -or $isPostScript) {
        $converted = Convert-ToPcl -Path $Path -Head $head
        try {
            $bytes = [System.IO.File]::ReadAllBytes($converted)
            # Ghostscript writes its own UEL and @PJL header: ours comes first.
            $start = 0
            if ($bytes.Length -gt 9 -and $bytes[0] -eq 0x1b) {
                $start = 9
                while ($start -lt $bytes.Length) {
                    $newline = [Array]::IndexOf($bytes, [byte]10, $start)
                    if ($newline -lt 0) { $start = $bytes.Length; break }
                    $line = [System.Text.Encoding]::ASCII.GetString(
                        $bytes, $start, $newline - $start + 1).Trim()
                    if ($line.StartsWith("@PJL")) { $start = $newline + 1; continue }
                    break
                }
            }
            for ($index = $start; $index -lt $bytes.Length; $index++) {
                $job.Add($bytes[$index])
            }
        }
        finally {
            Remove-Item $converted -ErrorAction SilentlyContinue
        }
    }
    else {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
        foreach ($byte in $bytes) { $job.Add($byte) }
    }

    Send-Pcl -Address $Address -Payload $job.ToArray()
}

function Read-Status {
    param([string]$Address)

    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect($Address, 9100)
        $client.ReceiveTimeout = 3000
        $stream = $client.GetStream()
        $uel = [byte[]](0x1b, 0x25, 0x2d, 0x31, 0x32, 0x33, 0x34, 0x35, 0x58)
        $query = [System.Text.Encoding]::ASCII.GetBytes("@PJL INFO STATUS`r`n")
        $stream.Write($uel, 0, $uel.Length)
        $stream.Write($query, 0, $query.Length)
        $stream.Flush()
        $reader = New-Object System.IO.StreamReader($stream)
        return $reader.ReadToEnd()
    }
    catch {
        return "Nessuna risposta: " + $_.Exception.Message
    }
    finally {
        $client.Close()
    }
}

function Load-Presets {
    if (-not (Test-Path $script:PresetFile)) { return @{} }
    $text = Get-Content -Raw -Path $script:PresetFile
    if (-not $text) { return @{} }
    $data = $text | ConvertFrom-Json
    $result = @{}
    foreach ($property in $data.PSObject.Properties) {
        $values = @{}
        foreach ($inner in $property.Value.PSObject.Properties) {
            $values[$inner.Name] = $inner.Value
        }
        $result[$property.Name] = $values
    }
    return $result
}

function Save-Presets {
    param($Presets)

    $data = [ordered]@{}
    foreach ($name in ($Presets.Keys | Sort-Object)) {
        $data[$name] = $Presets[$name]
    }
    $data | ConvertTo-Json -Depth 5 | Set-Content -Path $script:PresetFile -Encoding UTF8
}

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SharpPrint — Sharp MX-3060N" Height="720" Width="1020"
        Background="#101418" Foreground="#e8edf2" FontFamily="Segoe UI">
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="440"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>

    <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" Margin="14">
      <StackPanel>
        <TextBlock Text="Stampante" FontSize="12" Foreground="#8b98a6"/>
        <StackPanel Orientation="Horizontal">
          <TextBox x:Name="AddressBox" Text="192.168.1.50" Width="210" Margin="0,4,6,0"/>
          <Button x:Name="StatusButton" Content="Stato" Width="90" Margin="0,4,0,0"/>
        </StackPanel>
        <TextBlock x:Name="StatusText" Text="" FontSize="11" Foreground="#7ee787"
                   TextWrapping="Wrap" Margin="0,4,0,10"/>

        <TextBlock Text="Formato carta" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="PageSizeBox" Margin="0,4,0,10">
          <ComboBoxItem Content="A4" IsSelected="True"/>
          <ComboBoxItem Content="A3"/>
          <ComboBoxItem Content="A5"/>
          <ComboBoxItem Content="B5"/>
          <ComboBoxItem Content="SRA3"/>
          <ComboBoxItem Content="Letter"/>
          <ComboBoxItem Content="Legal"/>
          <ComboBoxItem Content="Executive"/>
        </ComboBox>

        <TextBlock Text="Cassetto" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="TrayBox" Margin="0,4,0,10">
          <ComboBoxItem Content="Auto" IsSelected="True"/>
          <ComboBoxItem Content="Tray1"/>
          <ComboBoxItem Content="Tray2"/>
          <ComboBoxItem Content="Tray3"/>
          <ComboBoxItem Content="Tray4"/>
          <ComboBoxItem Content="Bypass"/>
        </ComboBox>

        <TextBlock Text="Tipo di carta nel cassetto" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="TrayTypeBox" Margin="0,4,0,10">
          <ComboBoxItem Content="Auto" IsSelected="True"/>
          <ComboBoxItem Content="Plain"/>
          <ComboBoxItem Content="Recycled"/>
          <ComboBoxItem Content="Letterhead"/>
          <ComboBoxItem Content="Preprinted"/>
          <ComboBoxItem Content="Prepunched"/>
          <ComboBoxItem Content="Bond"/>
          <ComboBoxItem Content="Cardstock"/>
          <ComboBoxItem Content="Labels"/>
          <ComboBoxItem Content="Transparency"/>
          <ComboBoxItem Content="Envelope"/>
        </ComboBox>

        <TextBlock Text="Fronte/retro" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="DuplexBox" Margin="0,4,0,10">
          <ComboBoxItem Content="LongEdge" IsSelected="True"/>
          <ComboBoxItem Content="ShortEdge"/>
          <ComboBoxItem Content="None"/>
        </ComboBox>

        <TextBlock Text="Risoluzione" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="ResolutionBox" Margin="0,4,0,10">
          <ComboBoxItem Content="600" IsSelected="True"/>
          <ComboBoxItem Content="1200"/>
        </ComboBox>

        <TextBlock Text="Colore" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="ColourBox" Margin="0,4,0,14">
          <ComboBoxItem Content="Colour" IsSelected="True"/>
          <ComboBoxItem Content="Grayscale"/>
        </ComboBox>

        <TextBlock Text="Luminosità" FontSize="12" Foreground="#8b98a6"/>
        <Slider x:Name="BrightnessSlider" Minimum="-3" Maximum="3"
                TickFrequency="1" IsSnapToTickEnabled="True" Value="0" Margin="0,2,0,10"/>

        <TextBlock Text="Contrasto" FontSize="12" Foreground="#8b98a6"/>
        <Slider x:Name="ContrastSlider" Minimum="-3" Maximum="3"
                TickFrequency="1" IsSnapToTickEnabled="True" Value="0" Margin="0,2,0,10"/>

        <CheckBox x:Name="InvertBox" Content="Inverti colori" Margin="0,4,0,14"/>

        <TextBlock Text="Densità nero" FontSize="12" Foreground="#8b98a6"/>
        <Slider x:Name="BlackSlider" Minimum="0" Maximum="10"
                TickFrequency="1" IsSnapToTickEnabled="True" Value="5" Margin="0,2,0,8"/>
        <TextBlock Text="Densità ciano" FontSize="12" Foreground="#8b98a6"/>
        <Slider x:Name="CyanSlider" Minimum="0" Maximum="10"
                TickFrequency="1" IsSnapToTickEnabled="True" Value="5" Margin="0,2,0,8"/>
        <TextBlock Text="Densità magenta" FontSize="12" Foreground="#8b98a6"/>
        <Slider x:Name="MagentaSlider" Minimum="0" Maximum="10"
                TickFrequency="1" IsSnapToTickEnabled="True" Value="5" Margin="0,2,0,8"/>
        <TextBlock Text="Densità giallo" FontSize="12" Foreground="#8b98a6"/>
        <Slider x:Name="YellowSlider" Minimum="0" Maximum="10"
                TickFrequency="1" IsSnapToTickEnabled="True" Value="5" Margin="0,2,0,14"/>

        <CheckBox x:Name="StapleBox" Content="Fascicola (predefinito attivo)" IsChecked="True"
                  Margin="0,4,0,10"/>

        <TextBlock Text="Raggruppa copie" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="GroupBox" Margin="0,4,0,10">
          <ComboBoxItem Content="Yes" IsSelected="True"/>
          <ComboBoxItem Content="No"/>
        </ComboBox>

        <TextBlock Text="Pagine per foglio" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="PagesBox" Margin="0,4,0,10">
          <ComboBoxItem Content="1" IsSelected="True"/>
          <ComboBoxItem Content="2"/>
          <ComboBoxItem Content="4"/>
          <ComboBoxItem Content="6"/>
          <ComboBoxItem Content="9"/>
          <ComboBoxItem Content="16"/>
        </ComboBox>

        <TextBlock Text="Poster" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="PosterBox" Margin="0,4,0,10">
          <ComboBoxItem Content="Off" IsSelected="True"/>
          <ComboBoxItem Content="2x2"/>
          <ComboBoxItem Content="3x3"/>
          <ComboBoxItem Content="4x4"/>
        </ComboBox>

        <TextBlock Text="Copie" FontSize="12" Foreground="#8b98a6"/>
        <StackPanel Orientation="Horizontal" Margin="0,4,0,14">
          <Button x:Name="LessButton" Content="−" Width="34"/>
          <TextBox x:Name="CopiesBox" Text="1" Width="46" TextAlignment="Center" Margin="4,0"/>
          <Button x:Name="MoreButton" Content="+" Width="34" Margin="4,0,0,0"/>
        </StackPanel>

        <TextBlock Text="Profili" FontSize="12" Foreground="#8b98a6"/>
        <ComboBox x:Name="PresetBox" Margin="0,4,0,4"/>
        <StackPanel Orientation="Horizontal" Margin="0,0,0,4">
          <TextBox x:Name="PresetNameBox" Width="176" Margin="0,0,6,0"/>
          <Button x:Name="SaveButton" Content="Salva" Width="72"/>
        </StackPanel>
        <StackPanel Orientation="Horizontal" Margin="0,0,0,14">
          <Button x:Name="RecallButton" Content="Richiama" Width="86" Margin="0,0,6,0"/>
          <Button x:Name="DeleteButton" Content="Elimina" Width="80"/>
        </StackPanel>

        <Button x:Name="PrintButton" Content="Stampa un file…" Height="38"
                Background="#2f81f7" Foreground="White" BorderThickness="0"/>
        <TextBlock x:Name="ProgressText" Text="" FontSize="11" TextWrapping="Wrap"
                   Foreground="#8b98a6" Margin="0,6,0,0"/>
      </StackPanel>
    </ScrollViewer>

    <Grid Grid.Column="1" Margin="10,14,14,14">
      <Grid.RowDefinitions>
        <RowDefinition Height="*"/>
        <RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <Border Background="#161b22" CornerRadius="10" Padding="10">
        <Border x:Name="Sheet" Background="White" Width="220" Height="300">
          <Canvas x:Name="Sketch"/>
        </Border>
      </Border>
      <TextBlock x:Name="PreviewText" Grid.Row="1" Margin="0,10,0,0"
                 FontSize="11" Foreground="#8b98a6" TextWrapping="Wrap"/>
    </Grid>
  </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

foreach ($name in @("AddressBox", "StatusButton", "StatusText", "PageSizeBox",
        "TrayBox", "TrayTypeBox", "DuplexBox", "ResolutionBox", "ColourBox",
        "BrightnessSlider", "ContrastSlider", "InvertBox", "BlackSlider",
        "CyanSlider", "MagentaSlider", "YellowSlider", "StapleBox", "GroupBox",
        "PagesBox", "PosterBox", "LessButton", "CopiesBox", "MoreButton",
        "PresetBox", "PresetNameBox", "SaveButton", "RecallButton",
        "DeleteButton", "PrintButton", "ProgressText", "Sheet", "Sketch",
        "PreviewText")) {
    Set-Variable -Name $name -Value $window.FindName($name) -Scope Script
}

$AddressBox.Text = $Address

function Read-Setting($combo, [string]$default) {
    if ($combo.SelectedItem) { return [string]$combo.SelectedItem.Content }
    return $default
}

function Update-Shown {
    $script:State.PageSize = Read-Setting $PageSizeBox "A4"
    $script:State.Tray = Read-Setting $TrayBox "Auto"
    $script:State.TrayType = Read-Setting $TrayTypeBox "Auto"
    $script:State.Duplex = Read-Setting $DuplexBox "LongEdge"
    $script:State.Resolution = Read-Setting $ResolutionBox "600"
    $script:State.Colour = Read-Setting $ColourBox "Colour"
    $script:State.Brightness = [int]$BrightnessSlider.Value
    $script:State.Contrast = [int]$ContrastSlider.Value
    $script:State.Invert = [bool]$InvertBox.IsChecked
    $script:State.DensityBlack = [int]$BlackSlider.Value
    $script:State.DensityCyan = [int]$CyanSlider.Value
    $script:State.DensityMagenta = [int]$MagentaSlider.Value
    $script:State.DensityYellow = [int]$YellowSlider.Value
    $script:State.Staple = [bool]$StapleBox.IsChecked
    $script:State.Group = Read-Setting $GroupBox "Yes"
    $script:State.Pages = Read-Setting $PagesBox "1"
    $script:State.Poster = Read-Setting $PosterBox "Off"
    $script:State.Copies = [Math]::Min(99, [Math]::Max(1, [int]$CopiesBox.Text))
    Draw-Preview
}

function Draw-Preview {
    $Sketch.Children.Clear()

    $landscape = $false
    $pages = [int]$script:State.Pages
    if ($pages -lt 1) { $pages = 1 }
    $columns = 1
    if ($pages -ge 4) { $columns = 2 }
    if ($pages -ge 9) { $columns = 3 }
    if ($pages -ge 16) { $columns = 4 }
    $rows = [Math]::Max(1, [Math]::Ceiling($pages / $columns))

    $sheetWidth = 220
    $sheetHeight = 300
    $Sheet.Width = $sheetWidth
    $Sheet.Height = $sheetHeight

    $cellWidth = ($sheetWidth - 12) / $columns
    $cellHeight = ($sheetHeight - 12) / $rows

    for ($row = 0; $row -lt $rows; $row++) {
        for ($column = 0; $column -lt $columns; $column++) {
            if (($row * $columns + $column) -ge $pages) { continue }
            $left = 6 + $column * $cellWidth
            $top = 6 + $row * $cellHeight

            $pageBorder = New-Object System.Windows.Controls.Border
            $pageBorder.BorderBrush = New-Object System.Windows.Media.SolidColorBrush `
                -ArgumentList ([System.Windows.Media.Color]::FromRgb(200, 205, 210))
            $pageBorder.BorderThickness = New-Object System.Windows.Thickness -ArgumentList 1
            $pageBorder.Width = $cellWidth - 4
            $pageBorder.Height = $cellHeight - 4
            $pageBorder.Background = New-Object System.Windows.Media.SolidColorBrush `
                -ArgumentList ([System.Windows.Media.Color]::FromRgb(255, 255, 255))
            [System.Windows.Controls.Canvas]::SetLeft($pageBorder, $left)
            [System.Windows.Controls.Canvas]::SetTop($pageBorder, $top)

            $inner = New-Object System.Windows.Controls.Canvas
            $inner.Width = $cellWidth - 6
            $inner.Height = $cellHeight - 6
            $pageBorder.Child = $inner

            $scale = [Math]::Min($inner.Width / 140, $inner.Height / 190)
            $chart = New-Object System.Windows.Controls.Canvas
            $chart.Width = 140 * $scale
            $chart.Height = 190 * $scale

            $bars = @(
                @(10, 10, 15, 22, 0.0, 0.63, 0.91),
                @(27, 10, 15, 22, 0.90, 0.0, 0.49),
                @(44, 10, 15, 22, 1.0, 0.91, 0.0),
                @(61, 10, 15, 22, 0.0, 0.0, 0.0),
                @(78, 10, 15, 22, 0.89, 0.02, 0.07),
                @(95, 10, 15, 22, 0.0, 0.59, 0.25),
                @(112, 10, 15, 22, 0.0, 0.29, 0.60)
            )
            foreach ($bar in $bars) {
                $rectangle = New-Object System.Windows.Shapes.Rectangle
                $rectangle.Width = $bar[2] * $scale
                $rectangle.Height = $bar[3] * $scale
                $rectangle.Fill = Get-Ink $bar[4] $bar[5] $bar[6]
                [System.Windows.Controls.Canvas]::SetLeft($rectangle, $bar[0] * $scale)
                [System.Windows.Controls.Canvas]::SetTop($rectangle, $bar[1] * $scale)
                $chart.Children.Add($rectangle)
            }

            for ($step = 0; $step -lt 8; $step++) {
                $rectangle = New-Object System.Windows.Shapes.Rectangle
                $rectangle.Width = 13 * $scale
                $rectangle.Height = 9 * $scale
                $grey = 1 - ($step / 8.0)
                $rectangle.Fill = Get-Ink $grey $grey $grey
                [System.Windows.Controls.Canvas]::SetLeft($rectangle, (10 + $step * 14.5) * $scale)
                [System.Windows.Controls.Canvas]::SetTop($rectangle, 36 * $scale)
                $chart.Children.Add($rectangle)
            }

            $sky = New-Object System.Windows.Shapes.Rectangle
            $sky.Width = 116 * $scale
            $sky.Height = 62 * $scale
            $sky.Fill = Get-Ink 0.78 0.90 0.97
            [System.Windows.Controls.Canvas]::SetLeft($sky, 12 * $scale)
            [System.Windows.Controls.Canvas]::SetTop($sky, 52 * $scale)
            $chart.Children.Add($sky)

            $sun = New-Object System.Windows.Shapes.Ellipse
            $sun.Width = 22 * $scale
            $sun.Height = 22 * $scale
            $sun.Fill = Get-Ink 1.0 0.83 0.28
            [System.Windows.Controls.Canvas]::SetLeft($sun, 30 * $scale)
            [System.Windows.Controls.Canvas]::SetTop($sun, 62 * $scale)
            $chart.Children.Add($sun)

            $hills = New-Object System.Windows.Shapes.Polygon
            $hills.Fill = Get-Ink 0.25 0.60 0.35
            foreach ($point in @(@(12, 110), @(38, 78), @(58, 96), @(80, 70), @(128, 110))) {
                $hills.Points.Add((New-Object System.Windows.Point -ArgumentList `
                    ($point[0] * $scale), ($point[1] * $scale)))
            }
            $chart.Children.Add($hills)

            $caption = New-Object System.Windows.Controls.TextBlock
            $caption.Text = $script:State.PageSize + " · " + $script:State.Resolution + " dpi"
            $caption.FontSize = 8 * $scale
            $caption.Foreground = Get-Ink 0.2 0.2 0.2
            [System.Windows.Controls.Canvas]::SetLeft($caption, 12 * $scale)
            [System.Windows.Controls.Canvas]::SetTop($caption, 158 * $scale)
            $chart.Children.Add($caption)

            $inner.Children.Add($chart)
            $Sketch.Children.Add($pageBorder)
        }
    }

    $count = "1 pagina"
    if ($pages -gt 1) { $count = "$pages pagine per foglio" }
    $mode = "colore"
    if ($script:State.Colour -eq "Grayscale") { $mode = "scala di grigi" }
    $PreviewText.Text = "$($script:State.PageSize) · $count · $mode · luminosità $($script:State.Brightness), contrasto $($script:State.Contrast)" +
        $(if ($script:State.Invert) { " · invertito" } else { "" })
}

# --- collegamenti ----------------------------------------------------------

foreach ($control in @($PageSizeBox, $TrayBox, $TrayTypeBox, $DuplexBox,
                       $ResolutionBox, $ColourBox, $GroupBox, $PagesBox, $PosterBox)) {
    $control.Add_SelectionChanged({ Update-Shown })
}
foreach ($slider in @($BrightnessSlider, $ContrastSlider, $BlackSlider,
                       $CyanSlider, $MagentaSlider, $YellowSlider)) {
    $slider.Add_ValueChanged({ Update-Shown })
}
foreach ($check in @($InvertBox, $StapleBox)) {
    $check.Add_Click({ Update-Shown })
}
$CopiesBox.Add_LostFocus({ Update-Shown })

$LessButton.Add_Click({
    $CopiesBox.Text = [string][Math]::Max(1, [int]$CopiesBox.Text - 1)
    Update-Shown
})
$MoreButton.Add_Click({
    $CopiesBox.Text = [string][Math]::Min(99, [int]$CopiesBox.Text + 1)
    Update-Shown
})

$StatusButton.Add_Click({
    $StatusText.Text = "Chiedo lo stato…"
    $StatusText.Text = Read-Status $AddressBox.Text
})

$PrintButton.Add_Click({
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $dialog.Title = "Scegli il file da stampare"
    $dialog.Filter = "Documenti (*.pdf;*.ps;*.pcl;*.prn;*.txt)|*.pdf;*.ps;*.pcl;*.prn;*.txt|Tutti i file (*.*)|*.*"
    if ($dialog.ShowDialog() -ne $true) { return }

    $PrintButton.IsEnabled = $false
    $ProgressText.Text = "Preparo il lavoro…"
    try {
        Send-Job -Path $dialog.FileName -Address $AddressBox.Text
        $ProgressText.Text = "Inviato a " + $AddressBox.Text + ":9100." + "`r`n" + (Build-Header)
    }
    catch {
        $ProgressText.Text = "Errore: " + $_.Exception.Message
    }
    finally {
        $PrintButton.IsEnabled = $true
    }
})

$SaveButton.Add_Click({
    $name = $PresetNameBox.Text.Trim()
    if (-not $name) { $PresetNameBox.Focus(); return }
    $presets = Load-Presets
    $presets[$name] = @{
        PageSize = $script:State.PageSize; Tray = $script:State.Tray
        TrayType = $script:State.TrayType; Duplex = $script:State.Duplex
        Resolution = $script:State.Resolution; Colour = $script:State.Colour
        Brightness = $script:State.Brightness; Contrast = $script:State.Contrast
        Invert = $script:State.Invert; DensityBlack = $script:State.DensityBlack
        DensityCyan = $script:State.DensityCyan
        DensityMagenta = $script:State.DensityMagenta
        DensityYellow = $script:State.DensityYellow; Staple = $script:State.Staple
        Group = $script:State.Group; Pages = $script:State.Pages
        Poster = $script:State.Poster; Copies = $script:State.Copies
    }
    Save-Presets $presets
    Fill-Presets $name
    $ProgressText.Text = "Profilo salvato: " + $name
})

$RecallButton.Add_Click({
    $name = [string]$PresetBox.SelectedItem
    if (-not $name) { return }
    $presets = Load-Presets
    if (-not $presets.ContainsKey($name)) { return }
    $values = $presets[$name]
    foreach ($key in $values.Keys) { $script:State[$key] = $values[$key] }
    Apply-State
    $ProgressText.Text = "Profilo richiamato: " + $name
})

$DeleteButton.Add_Click({
    $name = [string]$PresetBox.SelectedItem
    if (-not $name) { return }
    $presets = Load-Presets
    $presets.Remove($name)
    Save-Presets $presets
    Fill-Presets
    $ProgressText.Text = "Profilo eliminato: " + $name
})

function Apply-State {
    $PageSizeBox.SelectedItem = Find-Item $PageSizeBox $script:State.PageSize
    $TrayBox.SelectedItem = Find-Item $TrayBox $script:State.Tray
    $TrayTypeBox.SelectedItem = Find-Item $TrayTypeBox $script:State.TrayType
    $DuplexBox.SelectedItem = Find-Item $DuplexBox $script:State.Duplex
    $ResolutionBox.SelectedItem = Find-Item $ResolutionBox $script:State.Resolution
    $ColourBox.SelectedItem = Find-Item $ColourBox $script:State.Colour
    $BrightnessSlider.Value = $script:State.Brightness
    $ContrastSlider.Value = $script:State.Contrast
    $InvertBox.IsChecked = [bool]$script:State.Invert
    $BlackSlider.Value = $script:State.DensityBlack
    $CyanSlider.Value = $script:State.DensityCyan
    $MagentaSlider.Value = $script:State.DensityMagenta
    $YellowSlider.Value = $script:State.DensityYellow
    $StapleBox.IsChecked = [bool]$script:State.Staple
    $GroupBox.SelectedItem = Find-Item $GroupBox $script:State.Group
    $PagesBox.SelectedItem = Find-Item $PagesBox $script:State.Pages
    $PosterBox.SelectedItem = Find-Item $PosterBox $script:State.Poster
    $CopiesBox.Text = [string]$script:State.Copies
    Update-Shown
}

function Find-Item($combo, [string]$text) {
    foreach ($item in $combo.Items) {
        if ([string]$item.Content -eq $text) { return $item }
    }
    return $null
}

function Fill-Presets([string]$selected) {
    $PresetBox.Items.Clear()
    foreach ($name in ((Load-Presets).Keys | Sort-Object)) {
        $PresetBox.Items.Add($name) | Out-Null
    }
    if ($selected) { $PresetBox.SelectedItem = $selected }
}

Fill-Presets
Update-Shown
$window.ShowDialog() | Out-Null
