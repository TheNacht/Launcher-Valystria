$ErrorActionPreference = 'Stop'

function Get-LauncherFileHash([string]$LiteralPath) {
    $stream = [IO.File]::OpenRead($LiteralPath)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return @{Hash=[BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','')} }
    finally { $algorithm.Dispose(); $stream.Dispose() }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

function Show-StartupSplash([string]$assets) {
    $window = New-Object Windows.Forms.Form
    $window.Text = 'Valystria Outbreak'
    $window.StartPosition = 'CenterScreen'
    $window.FormBorderStyle = 'None'
    $window.ClientSize = [Drawing.Size]::new(650,346)
    $window.BackColor = [Drawing.Color]::FromArgb(26,14,23)
    $window.Icon = [Drawing.Icon]::new((Join-Path $assets 'outbreak.ico'),32,32)
    $window.BackgroundImageLayout = 'Stretch'
    $artPath = Join-Path $assets 'outbreak-eclipse.png'
    if (!(Test-Path -LiteralPath $artPath)) { $artPath = Join-Path $assets 'zombies.png' }
    $canvas = [Drawing.Bitmap]::new(650,346)
    $graphics = [Drawing.Graphics]::FromImage($canvas)
    $art = [Drawing.Image]::FromFile($artPath)
    $bounds = [Drawing.Rectangle]::new(0,0,650,346)
    $shade = [Drawing.Drawing2D.LinearGradientBrush]::new($bounds,[Drawing.Color]::FromArgb(247,24,13,21),[Drawing.Color]::FromArgb(52,26,11,19),0)
    $border = [Drawing.Pen]::new([Drawing.Color]::FromArgb(137,65,76))
    try {
        $graphics.InterpolationMode = 'HighQualityBicubic'
        $graphics.DrawImage($art,$bounds)
        $graphics.FillRectangle($shade,$bounds)
        $graphics.DrawRectangle($border,0,0,649,345)
        $graphics.FillRectangle([Drawing.Brushes]::LightSalmon,35,87,39,2)
    } finally { $border.Dispose(); $shade.Dispose(); $art.Dispose(); $graphics.Dispose() }
    $window.BackgroundImage = $canvas

    $logo = New-Object Windows.Forms.PictureBox
    $logo.SetBounds(29,24,50,50)
    $logo.SizeMode = 'Zoom'
    $logo.BackColor = [Drawing.Color]::Transparent
    $logo.Image = [Drawing.Image]::FromFile((Join-Path $assets 'logo-outbreak.png'))
    $window.Controls.Add($logo)
    $brandName = New-Object Windows.Forms.Label
    $brandName.SetBounds(87,36,230,27)
    $brandName.Font = [Drawing.Font]::new('Segoe UI Semibold',12)
    $brandName.ForeColor = [Drawing.Color]::LightSalmon
    $brandName.BackColor = [Drawing.Color]::Transparent
    $brandName.Text = 'VALYSTRIA'
    $window.Controls.Add($brandName)
    $title = New-Object Windows.Forms.Label
    $title.SetBounds(30,100,586,77)
    $title.Font = [Drawing.Font]::new('Segoe UI Black',42)
    $title.ForeColor = [Drawing.Color]::MistyRose
    $title.BackColor = [Drawing.Color]::Transparent
    $title.Text = 'OUTBREAK'
    $window.Controls.Add($title)
    $loading = New-Object Windows.Forms.Label
    $loading.SetBounds(37,249,570,32)
    $loading.Font = [Drawing.Font]::new('Segoe UI Semibold',12)
    $loading.ForeColor = [Drawing.Color]::MistyRose
    $loading.BackColor = [Drawing.Color]::Transparent
    $loading.Text = 'Comprobando actualizaciones del launcher…'
    $window.Controls.Add($loading)
    $track = New-Object Windows.Forms.Panel
    $track.SetBounds(37,287,576,6)
    $track.BackColor = [Drawing.Color]::FromArgb(77,42,53)
    $bar = New-Object Windows.Forms.Panel
    $bar.SetBounds(0,0,138,6)
    $bar.BackColor = [Drawing.Color]::FromArgb(248,105,98)
    $track.Controls.Add($bar)
    $window.Controls.Add($track)
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 32
    $motion = [Diagnostics.Stopwatch]::StartNew()
    $timer.Add_Tick({
        $phase = ($motion.Elapsed.TotalSeconds % 1.8) / 1.8
        $bar.Left = [int](($track.Width-$bar.Width) * (1-[Math]::Cos($phase*2*[Math]::PI)) / 2)
        $logo.Top = 24 + [int](3*[Math]::Sin($motion.Elapsed.TotalSeconds*2.4))
    }.GetNewClosure())
    $window.Add_FormClosed({ $timer.Stop() }.GetNewClosure())
    $window.Show()
    $window.Refresh()
    $timer.Start()
    return @{
        Window=$window; Label=$loading; Bar=$bar; Timer=$timer; Art=$canvas; Logo=$logo.Image
        Icon=$window.Icon; Fonts=@($brandName.Font,$title.Font,$loading.Font)
    }
}
$intro = Show-StartupSplash $PSScriptRoot
$splash = $intro.Window
$loading = $intro.Label
$bar = $intro.Bar
$launcher = Join-Path $PSScriptRoot 'Valystria.ps1'
$updateWork = {
    param($root,$hashFunction)
    $ErrorActionPreference = 'Stop'
    Set-Item Function:Get-LauncherFileHash ([scriptblock]::Create($hashFunction))
$launcher = Join-Path $root 'Valystria.ps1'
$settings = Join-Path $root 'actualizaciones.json'
$temporary = $null
try {
    $source = (Get-Content -LiteralPath $settings -Raw | ConvertFrom-Json).origen
    if ($source) {
        $cache = Join-Path $env:LOCALAPPDATA 'ValystriaOutbreak\actualizaciones/v21'
        $sha = [Security.Cryptography.SHA256]::Create()
        try {
            $key = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($source))).Replace('-','')
        } finally { $sha.Dispose() }
        $cache = Join-Path $cache $key
        [void][IO.Directory]::CreateDirectory($cache)
        $installed = Join-Path $cache 'Valystria.ps1'
        if ([IO.File]::Exists($installed)) { $launcher = $installed }
        $temporary = Join-Path $cache ([guid]::NewGuid().ToString() + '.ps1')
        $remoteTag = $null
        $stampFile = Join-Path $cache 'revision.json'
        $unchanged = $false
        if ($source -match '^https://') {
            $stamp = $null
            if (Test-Path -LiteralPath $stampFile) {
                try { $stamp = Get-Content -LiteralPath $stampFile -Raw | ConvertFrom-Json } catch {}
            }
            if ($stamp.tag -and $stamp.hash -eq (Get-LauncherFileHash -LiteralPath $launcher).Hash) {
                $headers = Invoke-WebRequest -Method Head -Uri $source -UseBasicParsing -TimeoutSec 8 -MaximumRedirection 0
                $unchanged = $stamp.tag -ceq [string]$headers.Headers['ETag']
            }
            if (!$unchanged) {
                $response = Invoke-WebRequest -Uri $source -OutFile $temporary -PassThru -UseBasicParsing -TimeoutSec 8 -MaximumRedirection 0
                $remoteTag = [string]$response.Headers['ETag']
            }
        } elseif ([IO.Path]::IsPathRooted($source)) {
            $unchanged = (Get-LauncherFileHash $source).Hash -eq (Get-LauncherFileHash $launcher).Hash
            if (!$unchanged) { [IO.File]::Copy($source,$temporary) }
        } else { throw 'El origen debe ser una URL HTTPS directa o una ruta absoluta.' }
        if (!$unchanged) {
            $errorsFound = $null
            $ast = [Management.Automation.Language.Parser]::ParseFile($temporary,[ref]$null,[ref]$errorsFound)
            $packSync = $ast.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Sync-Pack'}, $true)
            if (!$ast.Extent.Text.Contains('# Interfaz Valystria 21') -or !$packSync -or $errorsFound.Count -or !$ast.EndBlock.Statements.Count -or $ast.Extent.Text.TrimStart().StartsWith('<')) {
                throw 'El archivo recibido no es un launcher valido.'
            }
            if ((Get-LauncherFileHash -LiteralPath $temporary).Hash -ne (Get-LauncherFileHash -LiteralPath $launcher).Hash) {
                if ([IO.File]::Exists($installed)) { [IO.File]::Replace($temporary,$installed,($installed + '.bak')) }
                else { [IO.File]::Move($temporary,$installed) }
                $launcher = $installed
            }
            if ($remoteTag) {
                @{tag=$remoteTag;hash=(Get-LauncherFileHash -LiteralPath $launcher).Hash} | ConvertTo-Json | Set-Content -LiteralPath $stampFile -Encoding UTF8
            }
        }
    }
} catch {
    Write-Warning $_.Exception.Message
} finally {
    if ($temporary -and [IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
}
    return $launcher
}
$updater = [PowerShell]::Create()
try {
    [void]$updater.AddScript($updateWork.ToString()).AddArgument($PSScriptRoot).AddArgument(${function:Get-LauncherFileHash}.ToString())
    $job = $updater.BeginInvoke()
    while (!$job.AsyncWaitHandle.WaitOne(30)) {
        [Windows.Forms.Application]::DoEvents()
    }
    $candidate = $updater.EndInvoke($job) | Select-Object -Last 1
    if ($candidate) { $launcher = [string]$candidate }
} catch {
    Write-Warning $_.Exception.Message
} finally { $updater.Dispose() }
$env:VALYSTRIA_LAUNCHER_DIR = $PSScriptRoot
try { & $launcher } finally {
    $intro.Timer.Stop()
    $intro.Timer.Dispose()
    $splash.Dispose()
    foreach($resource in (@($intro.Art,$intro.Logo,$intro.Icon) + $intro.Fonts)) { $resource.Dispose() }
}