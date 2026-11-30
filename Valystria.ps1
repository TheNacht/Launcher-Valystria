param([string]$LauncherDirectory = $(if ($env:VALYSTRIA_LAUNCHER_DIR) { $env:VALYSTRIA_LAUNCHER_DIR } else { $PSScriptRoot }))
# Marcadores que los ejecutables distribuidos buscan literalmente. Conservar al publicar.
# Interfaz Valystria 9
# Interfaz Valystria 10
# Interfaz Valystria 11
# Interfaz Valystria 12
# Interfaz Valystria 13
# Interfaz Valystria 14
# Interfaz Valystria 15
# Interfaz Valystria 16
# Interfaz Valystria 17
# Interfaz Valystria 18
# Interfaz Valystria 19
# Interfaz Valystria 20
# Interfaz Valystria 21
# Interfaz Valystria 22
# Interfaz Valystria 23
$ErrorActionPreference = 'Stop'

function Get-LauncherFileHash([string]$LiteralPath) {
    $stream = [IO.File]::OpenRead($LiteralPath)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return @{Hash=[BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-','')} }
    finally { $algorithm.Dispose(); $stream.Dispose() }
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName Microsoft.VisualBasic
[Windows.Forms.Application]::EnableVisualStyles()
$settingsDir = Join-Path $env:LOCALAPPDATA 'ValystriaOutbreak'
[void][IO.Directory]::CreateDirectory($settingsDir)
# Pin resources to the same revision so older executables can load this interface.
$resourceRevision = '6ade05a7dd42e05f471848bed808d8847eda2ae6'
$resourceHashes = @{
    'outbreak.ico' = '1E1A05335FDCEB9DC2A58BD01DCB32D9CDBE5044C36683351AB8DD903C7F2D37'
    'zombies.png' = 'FEC27ED6EEE66769D234FB59E9816951E19EE9EA5A51F32F6D376FCFE9EBBFE7'
    'logo-outbreak.png' = '28BF2B8876A2FA3A7F55EBE8594BB5F9F9A3B50CE17BEF40B56D95F6A8493218'
    'nemo-regular.ttf' = 'D0D3F7DE45BEB3BA0046C55BFD9F31DE739EA7AF171B953840C253241354729F'
    'SkinPreview.cs' = @('8D1217BB3A4392862517F78D6C24986EA91BC3B7B75F526B0AAA91B2E1440940','C92F9E7E900D32CC69FDF01ECA30519CC760F27A5A18B043CA314836CB43F531')
    'default-player.png' = '090DA8D92C9F54FCBEA87E6A2FB94125604A5A92A9ED6A52C10EE61C3B84BB79'
}
function Get-InterfaceResource([string]$name) {
    $expected = $resourceHashes[$name]
    $embedded = Join-Path $LauncherDirectory $name
    if ((Test-Path -LiteralPath $embedded) -and $expected -contains (Get-LauncherFileHash -LiteralPath $embedded).Hash) { return $embedded }
    $cache = Join-Path $settingsDir "interfaz/$resourceRevision"
    [void][IO.Directory]::CreateDirectory($cache)
    $target = Join-Path $cache $name
    if ((Test-Path -LiteralPath $target) -and $expected -contains (Get-LauncherFileHash -LiteralPath $target).Hash) { return $target }
    $temp = Join-Path $cache ([guid]::NewGuid().ToString())
    try {
        Invoke-WebRequest "https://raw.githubusercontent.com/TheNacht/Launcher-Valystria/$resourceRevision/$name" -UseBasicParsing -OutFile $temp -TimeoutSec 45
        if ($expected -notcontains (Get-LauncherFileHash -LiteralPath $temp).Hash) { throw "Descarga incompleta de $name" }
        try { [IO.File]::Move($temp,$target) }
        catch [IO.IOException] {
            if (!(Test-Path -LiteralPath $target)) { throw }
            if ($expected -notcontains (Get-LauncherFileHash -LiteralPath $target).Hash) { [IO.File]::Replace($temp,$target,($temp+'.bak')) }
        }
        return $target
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }; [IO.File]::Delete($temp+'.bak') }
}
$settingsFile = Join-Path $settingsDir 'juego.json'
$config = @{ carpeta=''; forge=''; cliente=''; local=$true; nombre=''; ramGB=2; width=1280; height=720; language='es_es'; guiScale=0; fullscreen=$false }
if (Test-Path $settingsFile) {
    $saved = Get-Content $settingsFile -Raw | ConvertFrom-Json
    foreach ($key in @($config.Keys)) { if ($null -ne $saved.$key) { $config[$key] = $saved.$key } }
}
$config.cliente = (Get-Content -LiteralPath (Join-Path $LauncherDirectory 'actualizaciones.json') -Raw | ConvertFrom-Json).microsoftClientId
if (!$config.cliente) { $config.cliente = 'fbf46499-3b2e-4223-9ec0-cf4fe855fe31' }
$config.carpeta = Join-Path $settingsDir 'Modpack'
[void][IO.Directory]::CreateDirectory((Join-Path $config.carpeta 'mods'))
Add-Type -Namespace Valystria -Name Taskbar -MemberDefinition @"
[System.Runtime.InteropServices.DllImport("shell32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
[System.Runtime.InteropServices.DllImport("dwmapi.dll")]
public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int length);
"@
[void][Valystria.Taskbar]::SetCurrentProcessExplicitAppUserModelID('Valystria.Outbreak.Launcher')
$form = New-Object Windows.Forms.Form
$form.Text = 'Valystria Outbreak'
$form.ClientSize = New-Object Drawing.Size(936,548)
$iconPath = Get-InterfaceResource 'outbreak.ico'
if (Test-Path -LiteralPath $iconPath) {
    $form.Icon = New-Object Drawing.Icon($iconPath, 32, 32)
}
$captionColor = 0x00110832
[void][Valystria.Taskbar]::DwmSetWindowAttribute($form.Handle,35,[ref]$captionColor,4)
$captionText = 0x00e4deff
[void][Valystria.Taskbar]::DwmSetWindowAttribute($form.Handle,36,[ref]$captionText,4)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'None'
$form.MaximizeBox = $false
$form.BackColor = [Drawing.ColorTranslator]::FromHtml('#18070c')
$form.ForeColor = [Drawing.Color]::White
function Add-Label($caption,$top,$size,$height) {
    $label = New-Object Windows.Forms.Label
    $label.BackColor = [Drawing.Color]::Transparent
    $label.Text = $caption
    $label.SetBounds(32,$top,496,$height)
    $label.Font = New-Object Drawing.Font('Segoe UI',$size)
    $form.Controls.Add($label)
    return $label
}
function Add-Button($caption,$left,$top,$width,$handler) {
    $button = New-Object Windows.Forms.Button
    $button.Text = $caption
    $button.SetBounds($left,$top,$width,44)
    $button.FlatStyle = 'Flat'
    $button.Add_Click($handler)
    $form.Controls.Add($button)
    return $button
}

$minimize = Add-Button '―' 852 17 30 { $form.WindowState = 'Minimized' }
$close = Add-Button '×' 891 17 30 { $form.Close() }
foreach ($button in $minimize,$close) {
    $button.FlatAppearance.BorderSize = 0
    $button.BackColor = [Drawing.Color]::Transparent
    $button.Font = New-Object Drawing.Font('Segoe UI',11)
}
$minimize.Height = $close.Height = 30
$close.ForeColor = [Drawing.Color]::Salmon
$minimize.AccessibleName = 'Minimizar'
$close.AccessibleName = 'Cerrar'
$form.Add_MouseDown({param($sender,$ev) if ($ev.Button -eq 'Left' -and $ev.Y -lt 78) { $script:dragStart = $ev.Location }})
$form.Add_MouseMove({param($sender,$ev) if ($script:dragStart -and $ev.Button -eq 'Left') { $pointer=[Windows.Forms.Cursor]::Position; $form.Location = New-Object Drawing.Point(($pointer.X-$script:dragStart.X),($pointer.Y-$script:dragStart.Y)) }})
$form.Add_MouseUp({ $script:dragStart=$null })
$scene = [Drawing.Image]::FromFile((Get-InterfaceResource 'zombies.png'))
$canvas = New-Object Drawing.Bitmap(936,548)
$gfx = [Drawing.Graphics]::FromImage($canvas)
$scale = [Math]::Max(936/$scene.Width,548/$scene.Height)
$w = [int]($scale*$scene.Width)
$h = [int]($scale*$scene.Height)
$scene.RotateFlip([Drawing.RotateFlipType]::RotateNoneFlipX)
$gfx.DrawImage($scene,[int]((936-$w)/2),[int]((548-$h)/2),$w,$h)
$bounds = New-Object Drawing.Rectangle(0,0,936,548)
$veil = New-Object Drawing.Drawing2D.LinearGradientBrush($bounds,[Drawing.Color]::FromArgb(80,30,2,10),[Drawing.Color]::FromArgb(10,114,0,20),12.0)
$gfx.FillRectangle($veil,$bounds)
$veil.Dispose()
$veil = New-Object Drawing.Drawing2D.LinearGradientBrush($bounds,[Drawing.Color]::Transparent,[Drawing.Color]::FromArgb(205,15,2,8),90.0)
$gfx.FillRectangle($veil,$bounds)
$veil.Dispose()
# Frameless inset account card and the crimson accent lines are painted into the scene.
$edge = New-Object Drawing.Pen([Drawing.Color]::FromArgb(95,211,136,147))
$gfx.SmoothingMode = 'AntiAlias'
$gfx.DrawLine($edge,36,77,901,77)
$gfx.DrawLine($edge,36,77,901,77)
$gfx.DrawLine($edge,619,164,900,164)
$accent = New-Object Drawing.SolidBrush([Drawing.Color]::FromArgb(232,50,78))
$gfx.FillRectangle($accent,38,286,39,4)
$gfx.FillRectangle($accent,620,160,28,3)
$accent.Dispose()
$edge.Dispose()
$gfx.Dispose()
$scene.Dispose()
$form.BackgroundImage = $canvas
$brand = New-Object Windows.Forms.PictureBox
$brand.SetBounds(27,12,52,52)
$brand.SizeMode = 'Zoom'
$brand.BackColor = [Drawing.Color]::Transparent
$brand.Image = [Drawing.Image]::FromFile((Get-InterfaceResource 'logo-outbreak.png'))
$form.Controls.Add($brand)
$network = Add-Label 'VALYSTRIA' 22 15 30
$network.SetBounds(90,22,120,32)
$network.Font = New-Object Drawing.Font('Segoe UI Black',17)
$heading = Add-Label 'OUTBREAK' 291 46 87
$heading.Font = New-Object Drawing.Font('Segoe UI Black',48)
$heading.ForeColor = [Drawing.ColorTranslator]::FromHtml('#ffdee1')
$fonts = New-Object Drawing.Text.PrivateFontCollection
$fonts.AddFontFile((Get-InterfaceResource 'nemo-regular.ttf'))
$heading.Text = ''
$heading.AccessibleName = 'Outbreak'
$heading.Visible = $false
$titleArt = New-Object Windows.Forms.PictureBox
$titleArt.AccessibleName = 'Valystria: Outbreak'
$titleArt.SetBounds(32,234,437,132)
$titleArt.BackColor = [Drawing.Color]::Transparent
$titleArt.Image = New-Object Drawing.Bitmap(437,132)
$ink = [Drawing.Graphics]::FromImage($titleArt.Image)
$ink.SmoothingMode='AntiAlias'
$glyphs=New-Object Drawing.Drawing2D.GraphicsPath
$family=New-Object Drawing.FontFamily('Segoe UI Black')
$glyphs.AddString('VALYSTRIA:',$family,0,62,[Drawing.PointF]::new(0,-7),[Drawing.StringFormat]::GenericTypographic)
$glyphs.AddString('OUTBREAK',$family,0,62,[Drawing.PointF]::new(0,53),[Drawing.StringFormat]::GenericTypographic)
$gold=New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Rectangle(0,0,410,125)),[Drawing.Color]::LightSalmon,[Drawing.Color]::Wheat,15.0)
$ink.FillPath($gold,$glyphs)
$ink.SetClip($glyphs)
$random=New-Object Random(917)
$ink.CompositingMode='SourceCopy'
for($i=0;$i -lt 1550;$i++){
    $size=$random.Next(1,4)
    $ink.FillEllipse([Drawing.Brushes]::Transparent,$random.Next(420),$random.Next(130),$size,$random.Next(1,4))
}
$ink.Dispose();$gold.Dispose();$glyphs.Dispose();$family.Dispose()
$form.Controls.Add($titleArt)
$network.Text=''
$network.AccessibleName='Valystria'
$paintWave = {
    param($sender,$ev)
    $path=New-Object Drawing.Drawing2D.GraphicsPath
    $path.AddString($sender.AccessibleName.ToUpperInvariant(),$sender.Font.FontFamily,0,([single]$sender.Tag),[Drawing.PointF]::new(0,0),[Drawing.StringFormat]::GenericTypographic)
    $phase = ($clock.Elapsed.TotalSeconds % 5.4)/5.4
    $shift = [int](($sender.Width+122)*[Math]::Min(1,[Math]::Max(0,($phase-0.18)/0.52)))-122
    $rect = New-Object Drawing.Rectangle($shift,0,140,32)
    $brush=New-Object Drawing.Drawing2D.LinearGradientBrush($rect,[Drawing.Color]::Wheat,[Drawing.Color]::Coral,15.0)
    $blend=New-Object Drawing.Drawing2D.ColorBlend
    $blend.Positions=[single[]](0,.38,.49,.54,.66,1)
    $blend.Colors=[Drawing.Color[]]@('#f2cebd','#f2cebd','#fffbdd','#ffb46a','#f2cebd','#f2cebd'|ForEach-Object {[Drawing.ColorTranslator]::FromHtml($_)})
    $brush.InterpolationColors=$blend
    $ev.Graphics.SmoothingMode='AntiAlias';$ev.Graphics.FillPath($brush,$path)
    $brush.Dispose();$path.Dispose()
}
$network.Tag=20
$network.Add_Paint($paintWave)
$meta = Add-Label 'MINECRAFT 1.20.1    /    FORGE 47.4.28' 376 10 26
$meta.ForeColor = [Drawing.ColorTranslator]::FromHtml('#ffc1c8')
function Get-PackFile($relative) {
    if ($relative -notmatch '^(mods|config|defaultconfigs|resourcepacks|shaderpacks|kubejs|scripts|global_packs)/' -or
        $relative -match '[\\:*?"<>|\x00-\x1f]' -or ($relative.Split('/') | Where-Object { !$_ -or $_ -match '[ .]$|^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)' })) {
        throw "Ruta de pack no valida: $relative"
    }
    $file = Join-Path $config.carpeta $relative
    $item = $file
    while ($item -ne $settingsDir) {
        if ((Test-Path -LiteralPath $item) -and ((Get-Item -Force -LiteralPath $item).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Enlace local no permitido: $relative" }
        $item = Split-Path -Parent $item
    }
    return $file
}
function Get-BlobHash($file) {
    $stream = [IO.File]::OpenRead($file)
    $hash = [Security.Cryptography.SHA1]::Create()
    try {
        $prefix = [Text.Encoding]::ASCII.GetBytes("blob $($stream.Length)`0")
        [void]$hash.TransformBlock($prefix,0,$prefix.Length,$prefix,0)
        $buffer = New-Object byte[] 65536
        while (($read = $stream.Read($buffer,0,$buffer.Length)) -gt 0) { [void]$hash.TransformBlock($buffer,0,$read,$buffer,0) }
        [void]$hash.TransformFinalBlock($buffer,0,0)
        return [BitConverter]::ToString($hash.Hash).Replace('-','').ToLowerInvariant()
    } finally { $hash.Dispose(); $stream.Dispose() }
}
function Sync-Pack($progress) {
    $progress.Detail = 'Comprobando mods y configuración…'
    $api = 'https://api.github.com/repos/TheNacht/Launcher-Valystria'
    try {
        $commit = (Invoke-RestMethod "$api/commits/main" -TimeoutSec 20).sha
    } catch {
        if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) {
            throw 'Pack no disponible. Comprueba que TheNacht/Launcher-Valystria sea publico y tenga la rama main.'
        }
        throw
    }
    if ($commit -notmatch '^[a-f0-9]{40}$') { throw 'Respuesta de GitHub no valida.' }
    $tree = Invoke-RestMethod "$api/git/trees/${commit}?recursive=1" -TimeoutSec 30
    if ($tree.truncated -or !$tree.tree) { throw 'GitHub devolvio una lista incompleta.' }
    $files = @($tree.tree | Where-Object { $_.mode -in '100644','100755' -and $_.path -match '^Modpack/(mods|config|defaultconfigs|resourcepacks|shaderpacks|kubejs|scripts|global_packs)/' -and $_.path -notlike '*/.gitkeep' })

    $ledger = Join-Path $settingsDir 'archivos-pack.json'
    $old = @()
    $previous = @{}
    if (Test-Path -LiteralPath $ledger) {
        $saved = Get-Content -LiteralPath $ledger -Raw | ConvertFrom-Json
        $old = @($saved.files)
        if ($saved.blobs) {
            foreach ($blob in $saved.blobs.PSObject.Properties) { $previous[$blob.Name] = [string]$blob.Value }
        }
    }
    $current = @{}
    foreach ($entry in $files) {
        $name = $entry.path.Substring(8)
        $file = Get-PackFile $name
        $current.Add($name,[string]$entry.sha)
        if ([IO.File]::Exists($file)) {
            # Mods can rewrite their own live configuration. Only a new GitHub revision should replace it.
            if ($name -like 'config/*' -and $previous[$name] -eq $entry.sha) { continue }
            if ((Get-BlobHash $file) -eq $entry.sha) { continue }
        }
        $progress.Detail = "Descargando $name"
        [void][IO.Directory]::CreateDirectory((Split-Path $file))
        $tmp = Join-Path $settingsDir ([guid]::NewGuid().ToString())
        try {
            $urlPath = ($entry.path.Split('/') | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
            Invoke-WebRequest "https://raw.githubusercontent.com/TheNacht/Launcher-Valystria/$commit/$urlPath" -OutFile $tmp -UseBasicParsing -TimeoutSec 180
            if ((Get-BlobHash $tmp) -ne $entry.sha) { throw "Descarga incompleta: $name" }
            if ([IO.File]::Exists($file)) { [IO.File]::Replace($tmp,$file,($tmp+'.bak')) }
            else { [IO.File]::Move($tmp,$file) }
        } finally { [IO.File]::Delete($tmp); [IO.File]::Delete($tmp+'.bak') }
    }
    foreach ($name in $old) {
        if ($name -and !$current.ContainsKey($name)) { [IO.File]::Delete((Get-PackFile $name)) }
    }
    $journal = $ledger + '.new'
    @{files=@($current.Keys); blobs=$current} | ConvertTo-Json | Set-Content $journal -Encoding UTF8
    if ([IO.File]::Exists($ledger)) { [IO.File]::Replace($journal,$ledger,($ledger+'.bak')) } else { [IO.File]::Move($journal,$ledger) }
    $progress.Detail = ''
}
function Get-PackStatus {
    $mods = @(Get-ChildItem -LiteralPath (Join-Path $config.carpeta 'mods') -File -Filter '*.jar' -ErrorAction SilentlyContinue)
    if (!$mods.Count) { return '' }
    return "Modpack listo: $($mods.Count) archivos .jar en mods."
}
$status = Add-Label (Get-PackStatus) 365 10 65
$status.SetBounds(619,361,281,103)
$accountTitle = Add-Label 'Cuenta de jugador' 118 17 36
$accountTitle.SetBounds(619,111,303,45)
$accountTitle.Font = New-Object Drawing.Font('Segoe UI Black',17)
$accountTitle.Text = ''
$accountTitle.Tag = 24
$accountTitle.Add_Paint($paintWave)
$accountTitle.ForeColor = [Drawing.Color]::LightSalmon
$account = Add-Label 'Cuenta local · No premium' 188 12 32
$account.SetBounds(619,184,281,40)
$account.Font = New-Object Drawing.Font('Segoe UI Semibold',12)
$nameLabel = Add-Label 'Nombre de jugador' 205 11 25
$nameLabel.SetBounds(619,237,281,25)
$nameLabel.Font = New-Object Drawing.Font('Segoe UI Semibold',11)
$nameLabel.ForeColor = [Drawing.Color]::MistyRose
$nameFrame = New-Object Windows.Forms.Panel
$nameFrame.SetBounds(619,266,281,40)
$nameFrame.BackColor = [Drawing.ColorTranslator]::FromHtml('#32151e')
$form.Controls.Add($nameFrame)
$nameFrame.Add_Paint({param($sender,$ev)
    $pen = if ($nameBox.Focused) {[Drawing.Pens]::LightCoral} else {[Drawing.Pens]::IndianRed}
    $ev.Graphics.DrawLine($pen,0,37,223,37)
})
$nameBox = New-Object Windows.Forms.TextBox
$nameBox.SetBounds(11,8,258,25)
$nameBox.Font = $account.Font
$nameBox.BorderStyle = 'None'
$nameBox.BackColor = $nameFrame.BackColor
$nameBox.ForeColor = $account.ForeColor
$nameBox.AccessibleName = 'Nombre de jugador'
$nameBox.MaxLength = 16
$nameBox.Text = [string]$config.nombre
$nameFrame.Controls.Add($nameBox)
$nameBox.Add_GotFocus({$nameFrame.Invalidate()})
$nameBox.Add_LostFocus({$nameFrame.Invalidate()})
$form.Add_FormClosing({
    $config.nombre = $nameBox.Text
    if (!$script:webReady) { $config.local = $true }
    $tmp = Join-Path $settingsDir ([guid]::NewGuid().ToString()+'.json')
    try {
        $config | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding UTF8 -ErrorAction Stop
        if ([IO.File]::Exists($settingsFile)) { [IO.File]::Replace($tmp,$settingsFile,($settingsFile+'.bak')) }
        else { [IO.File]::Move($tmp,$settingsFile) }
    } finally { [IO.File]::Delete($tmp); [IO.File]::Delete($tmp+'.bak') }
})
Add-Type -Path (Get-InterfaceResource 'SkinPreview.cs') -ReferencedAssemblies System.Drawing,System.Windows.Forms,System.Web.Extensions,System.Core
$avatar = New-Object SkinPreview
$avatar.LoadDefault((Get-InterfaceResource 'default-player.png'))
$avatar.SetBounds(698,313,123,154)
$avatar.BackColor = [Drawing.Color]::Transparent
$avatar.SizeMode = 'Zoom'
$form.Controls.Add($avatar)
$skinDelay = New-Object Windows.Forms.Timer
$skinDelay.Interval = 650
$skinDelay.Add_Tick({
    $skinDelay.Stop()
    $who = $nameBox.Text.Trim()
    $avatar.Choose([string]$who)
})
$nameBox.Add_TextChanged({$skinDelay.Stop();$skinDelay.Start()})
$skinDelay.Start()
$notes = Add-Label "Interfaz del launcher`r`n`r`nGotas de sangre descendentes, panel translúcido y navegación entre cuenta y notas." 185 12 150
$notes.SetBounds(619,184,281,205)
$notes.Visible = $false
$homeInfo = Add-Label "Minecraft Java Edition`r`nMinecraft 1.20.1 · Forge 47.4.28`r`n`r`nPuedes cambiar tu nombre en Cuenta y consultar los cambios en Notas de parche." 183 13 155
$homeInfo.SetBounds(619,184,281,171)
# Reserve memory for Windows. Older installations have no ramGB setting.
$physicalGB = [Math]::Floor((New-Object Microsoft.VisualBasic.Devices.ComputerInfo).TotalPhysicalMemory / 1GB)
$ramLimit = [Math]::Max(1,$physicalGB - 1)
$memoryGB = 2
if ([int]::TryParse([string]$config.ramGB,[ref]$memoryGB) -eq $false) { $memoryGB = 2 }
$config.ramGB = [Math]::Max(1,[Math]::Min($ramLimit,$memoryGB))
$ramLabel = Add-Label 'Memoria máxima para Minecraft (GB)' 184 12 56
$ramLabel.SetBounds(619,184,281,53)
$ramInput = New-Object Windows.Forms.Button
$ramInput.SetBounds(619,232,281,46)
$ramInput.FlatStyle = 'Flat'
$ramInput.FlatAppearance.BorderColor = [Drawing.ColorTranslator]::FromHtml('#974258')
$ramInput.FlatAppearance.MouseOverBackColor = [Drawing.ColorTranslator]::FromHtml('#492031')
$ramInput.BackColor = [Drawing.ColorTranslator]::FromHtml('#30141e')
$ramInput.ForeColor = [Drawing.Color]::MistyRose
$ramInput.Font = New-Object Drawing.Font('Segoe UI Semibold',13)
$ramInput.TextAlign = 'MiddleLeft'
$ramInput.Padding = New-Object Windows.Forms.Padding(14,0,0,0)
$ramInput.Cursor = [Windows.Forms.Cursors]::Hand
$ramInput.Text = "$($config.ramGB) GB"
$ramInput.AccessibleDescription = 'Seleccionar la memoria máxima de Minecraft'
$ramInput.Add_Paint({
    param($sender,$ev)
    $ev.Graphics.SmoothingMode = 'AntiAlias'
    $pen = New-Object Drawing.Pen([Drawing.Color]::LightSalmon,2)
    try {
        $ev.Graphics.DrawLines($pen,[Drawing.Point[]]@([Drawing.Point]::new(249,20),[Drawing.Point]::new(254,25),[Drawing.Point]::new(259,20)))
    } finally { $pen.Dispose() }
})
$form.Controls.Add($ramInput)
$ramList = New-Object Windows.Forms.ListBox
$ramList.BorderStyle = 'None'
$ramList.DrawMode = 'OwnerDrawFixed'
$ramList.ItemHeight = 32
$ramList.Font = $ramInput.Font
$ramList.BackColor = [Drawing.ColorTranslator]::FromHtml('#231018')
$ramList.AccessibleName = 'Memoria disponible en GB'
foreach ($gb in 1..([int]$ramLimit)) { [void]$ramList.Items.Add("$gb GB") }
$ramList.Size = [Drawing.Size]::new(279,32*[Math]::Min(5,$ramList.Items.Count))
$ramList.Add_DrawItem({
    param($sender,$ev)
    if ($ev.Index -lt 0) { return }
    $selected = ($ev.State -band [Windows.Forms.DrawItemState]::Selected) -ne 0
    $background = if ($selected) { [Drawing.ColorTranslator]::FromHtml('#652338') } else { $sender.BackColor }
    $brush = [Drawing.SolidBrush]::new($background)
    try { $ev.Graphics.FillRectangle($brush,$ev.Bounds) } finally { $brush.Dispose() }
    $bounds = $ev.Bounds
    $bounds.X += 16
    [Windows.Forms.TextRenderer]::DrawText($ev.Graphics,[string]$sender.Items[$ev.Index],$sender.Font,$bounds,[Drawing.Color]::MistyRose,([Windows.Forms.TextFormatFlags]::Left -bor [Windows.Forms.TextFormatFlags]::VerticalCenter))
})
$ramList.Location = [Drawing.Point]::new($ramInput.Left,$ramInput.Bottom+3)
$ramList.Width = $ramInput.Width
$ramList.Visible = $false
$form.Controls.Add($ramList)
function Close-RamList {
    $ramList.Visible = $false
    $ramHint.Visible = $ramInput.Visible
}
$ramInput.Add_Click({
    if ($ramList.Visible) { Close-RamList; return }
    $ramHint.Visible = $false
    $ramList.SelectedIndex = [int]$config.ramGB - 1
    $ramList.Visible = $true
    $ramList.BringToFront()
    [void]$ramList.Focus()
})
$ramList.Add_Leave({ if (!$ramInput.Focused) { Close-RamList } })
function Confirm-RamSelection {
    if ($ramList.SelectedIndex -ge 0) {
        $config.ramGB = $ramList.SelectedIndex + 1
        $ramInput.Text = "$($config.ramGB) GB"
    }
    Close-RamList
    [void]$ramInput.Focus()
}
$ramList.Add_MouseClick({param($sender,$ev)
    if ($ev.Button -eq 'Left' -and $sender.IndexFromPoint($ev.Location) -ge 0) { Confirm-RamSelection }
})
$ramList.Add_KeyDown({param($sender,$ev)
    if ($ev.KeyCode -eq 'Enter') { $ev.SuppressKeyPress = $true; Confirm-RamSelection }
    if ($ev.KeyCode -eq 'Escape') { $ev.SuppressKeyPress = $true; Close-RamList; [void]$ramInput.Focus() }
})

$ramHint = Add-Label 'Se aplica al iniciar Minecraft.' 298 11 60
$ramHint.SetBounds(619,298,281,60)
function Select-LauncherTab([string]$page) {
    $ramInput.Visible = $ramLabel.Visible = $ramHint.Visible = ($page -eq 'Ajustes')
    $ramList.Visible = $false
    $isAccount = $page -eq 'Cuenta'
    $homeInfo.Visible = $page -eq 'Inicio'
        $notes.Visible = $page -eq 'Notas de parche'
    $status.Visible = $page -eq 'Inicio'

    $avatar.Visible = $isAccount
    $account.Visible = $isAccount
    $accountTitle.AccessibleName = if ($isAccount) {'CUENTA DE JUGADOR'} else {$page.ToUpperInvariant()}
    $nameLabel.Visible = $isAccount
    $nameFrame.Visible = $isAccount
    foreach ($tab in $tabHome,$tabAccount,$tabNotes,$tabSettings) {
        $tab.Font = if ($tab.Text -eq $page) {$tabBold} else {$tabRegular}
    }
}
$tabRegular = New-Object Drawing.Font('Segoe UI',10)
$tabBold = New-Object Drawing.Font('Segoe UI',10,[Drawing.FontStyle]::Bold)
$tabHome = Add-Button 'Inicio' 213 15 74 { Select-LauncherTab 'Inicio' }
$tabAccount = Add-Button 'Cuenta' 292 15 85 { Select-LauncherTab 'Cuenta' }
$tabNotes = Add-Button 'Notas de parche' 382 15 145 { Select-LauncherTab 'Notas de parche' }
$tabSettings = Add-Button 'Ajustes' 532 15 90 { Select-LauncherTab 'Ajustes' }
foreach ($tabButton in $tabHome,$tabAccount,$tabNotes,$tabSettings) {
    $tabButton.BackColor = [Drawing.Color]::Transparent
    $tabButton.FlatAppearance.BorderSize = 0
    $tabButton.FlatAppearance.MouseOverBackColor = [Drawing.Color]::Transparent
    $tabButton.FlatAppearance.MouseDownBackColor = [Drawing.Color]::Transparent
    $tabButton.Cursor = [Windows.Forms.Cursors]::Hand
}
Select-LauncherTab 'Inicio'
$tabNotes.Font = $tabRegular
function Get-LauncherPython {
    $root = Join-Path $settingsDir 'python-3.12.10'
    $python = Join-Path $root 'tools\python.exe'
    if (!(Test-Path -LiteralPath $python)) {
        $stage = Join-Path $settingsDir ([guid]::NewGuid().ToString())
        [void][IO.Directory]::CreateDirectory($stage)
        try {
            $zip = Join-Path $stage 'python.zip'
            Invoke-WebRequest 'https://api.nuget.org/v3-flatcontainer/python/3.12.10/python.3.12.10.nupkg' -UseBasicParsing -OutFile $zip -TimeoutSec 300
            $unpacked = Join-Path $stage 'unpacked'
            Expand-Archive -LiteralPath $zip -DestinationPath $unpacked
            if (!(Test-Path (Join-Path $unpacked 'tools\python.exe'))) { throw 'Descarga de Python incompleta.' }
            [IO.Directory]::Move($unpacked,$root)
        } finally {
            if (Test-Path -LiteralPath $stage) { [IO.Directory]::Delete($stage,$true) }
        }
    }
    return $python
}
$launchLabel = Add-Label '' 477 10 24
$launchLabel.Left = 38
$launchBar = New-Object Windows.Forms.Panel
$launchBar.SetBounds(38,506,320,7)
$launchBar.BackColor = [Drawing.ColorTranslator]::FromHtml('#441b28')
$launchFill = New-Object Windows.Forms.Panel
$launchFill.BackColor = [Drawing.ColorTranslator]::FromHtml('#fc5269')
$launchFill.Height = $launchBar.Height
$launchBar.Controls.Add($launchFill)
$launchBar.AccessibleName = 'Preparación de Minecraft'
$form.Controls.Add($launchBar)
$launchBar.Visible = $launchLabel.Visible = $false
$launchStages = @('Comprobando el modpack…','Preparando Python…','Comprobando dependencias…','Preparando Minecraft y Java…','Comprobando Forge…','Abriendo Minecraft…')
$webRevision = '20'
$webHashes = @{
    'Muestra Valystria.html' = '26CC2D597CBFB60ACAF630FFE60489C92DB5CB7F1640E378EB2FECAF74D69C93'
    'OutbreakWebView.cs' = 'DF724EEEB8BD71FDB0944B05C6BEE0899E902BF4A30013B3604BF306B480EAA5'
    'outbreak-eclipse.png' = '707A8BB1AB4DA586F7078F776BA6D36383E0F388701E10C2C0324DAF398CC94C'
    'outbreak-trailer.mp4' = '95E72190D5EE53AA0D4EF86C67FFD8EF27F03B5C95087AC7E4102066A12378FA'
    'logo-outbreak.png' = '28BF2B8876A2FA3A7F55EBE8594BB5F9F9A3B50CE17BEF40B56D95F6A8493218'
    'zombies.png' = 'FEC27ED6EEE66769D234FB59E9816951E19EE9EA5A51F32F6D376FCFE9EBBFE7'
    'default-player.png' = '090DA8D92C9F54FCBEA87E6A2FB94125604A5A92A9ED6A52C10EE61C3B84BB79'
    'Microsoft.Web.WebView2.Core.dll' = '88A3B62F45225A811CDB85DF6DFD95C2BFF9A0E43E3B04F813B125EACA56CC9F'
    'Microsoft.Web.WebView2.WinForms.dll' = '29FC954C3FDE1749817D158F3DD5EBE9EFD3B3CE9708D86092FB1E9F023A1CB0'
    'WebView2Loader.dll' = '462B36FD1BE6CA9F7563466A89E57C41EF4A4DEF3E0A84FA885D203AEA4A3AAF'
}
function Save-LauncherSettings {
    $tmp = Join-Path $settingsDir ([guid]::NewGuid().ToString()+'.json')
    try {
        $config | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding UTF8
        if ([IO.File]::Exists($settingsFile)) { [IO.File]::Replace($tmp,$settingsFile,($settingsFile+'.bak')) }
        else { [IO.File]::Move($tmp,$settingsFile) }
    } finally { [IO.File]::Delete($tmp); [IO.File]::Delete($tmp+'.bak') }
}
function Send-WebState([hashtable]$message) {
    if ($script:webView -and !$script:webView.IsDisposed) {
        $script:webView.Send(($message | ConvertTo-Json -Compress))
    }
}
function Get-WebAssets {
    $path = Join-Path $settingsDir "interfaz/web-$webRevision"
    [void][IO.Directory]::CreateDirectory($path)
    foreach ($name in $webHashes.Keys) {
        $target = Join-Path $path $name
        $expected = $webHashes[$name]
        if ((Test-Path -LiteralPath $target) -and (Get-LauncherFileHash -LiteralPath $target).Hash -eq $expected) { continue }
        $embedded = Join-Path $LauncherDirectory $name
        $temp = Join-Path $path ([guid]::NewGuid().ToString())
        try {
            if ((Test-Path -LiteralPath $embedded) -and (Get-LauncherFileHash -LiteralPath $embedded).Hash -eq $expected) { [IO.File]::Copy($embedded,$temp) }
            else {
                $sub = if ($name -like '*WebView2*.dll') { 'WebView2/' } else { '' }
                $uri = 'https://raw.githubusercontent.com/TheNacht/Launcher-Valystria/main/' + $sub + [uri]::EscapeDataString($name)
                Invoke-WebRequest $uri -UseBasicParsing -OutFile $temp -TimeoutSec 30 -MaximumRedirection 0
            }
            if ((Get-LauncherFileHash -LiteralPath $temp).Hash -ne $expected) { throw "No coincide la versión de $name." }
            try { [IO.File]::Move($temp,$target) }
            catch [IO.IOException] {
                if (![IO.File]::Exists($target)) { throw }
                if ((Get-LauncherFileHash -LiteralPath $target).Hash -ne $expected) { [IO.File]::Replace($temp,$target,($temp+'.bak')) }
            }
        } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }; [IO.File]::Delete($temp+'.bak') }
    }
    return $path
}
function Set-WebGameSettings($message) {
    if ($message.name -is [string] -and $message.name.Length -le 16) { $nameBox.Text = $message.name }
    $config.nombre = $nameBox.Text.Trim()
    $config.ramGB = [Math]::Max(1,[Math]::Min($ramLimit,[int]$message.ram))
    $config.width = [Math]::Max(640,[Math]::Min(7680,[int]$message.width))
    $config.height = [Math]::Max(360,[Math]::Min(4320,[int]$message.height))
    $config.guiScale = [Math]::Max(0,[Math]::Min(4,[int]$message.scale))
    $config.fullscreen = $message.fullscreen -eq $true
    if ($message.language -in 'es_es','en_us','fr_fr','pt_br') { $config.language = $message.language }
    $config.local = $message.premium -ne $true
}
function Get-PremiumProfile {
    $path = Join-Path $settingsDir 'perfil-premium.json'
    if (Test-Path -LiteralPath $path) {
        try {
            $profile = Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($profile.name) { return @{name=[string]$profile.name; skin=[string]$profile.skin; slim=[bool]$profile.slim; legacy=$false} }
        } catch {}
    }
    $legacy = Join-Path $settingsDir 'perfil-premium.txt'
    if (Test-Path -LiteralPath $legacy) {
        return @{name=(Get-Content -LiteralPath $legacy -Raw -Encoding UTF8).Trim(); skin=''; slim=$false; legacy=$true}
    }
    return @{name=''; skin=''; slim=$false; legacy=$false}
}

function Complete-LauncherStartup {
    $form.Opacity = 1
    if ($splash -and !$splash.IsDisposed) { $splash.Hide() }
}
function Start-WebInterface {
    try {
        $assets = Get-WebAssets
        $core = Join-Path $assets 'Microsoft.Web.WebView2.Core.dll'
        $winforms = Join-Path $assets 'Microsoft.Web.WebView2.WinForms.dll'
        Add-Type -Path $core
        Add-Type -Path $winforms
        Add-Type -Path (Join-Path $assets 'OutbreakWebView.cs') -ReferencedAssemblies System,System.Core,System.Windows.Forms,System.Drawing,$core,$winforms
        $form.FormBorderStyle = 'Sizable'
        $form.MaximizeBox = $true
        $form.MinimumSize = New-Object Drawing.Size(730,530)
        $work = [Windows.Forms.Screen]::FromControl($form).WorkingArea
        $form.ClientSize = [Drawing.Size]::new([Math]::Min(1240,$work.Width-70),[Math]::Min(785,$work.Height-85))

        # Keep the fallback controls covered through the initial WebView composition.
        $script:webCover = New-Object Windows.Forms.Panel
        $webCover.BackColor = [Drawing.Color]::FromArgb(21,13,20)
        $webCover.Dock = 'Fill'
        $form.Controls.Add($webCover)
        $webCover.BringToFront()
        $script:webView = New-Object OutbreakWebView
        $webView.DefaultBackgroundColor = $webCover.BackColor
        $webView.Dock = 'Fill'
        $webView.Visible = $false
        $form.Controls.Add($webView)
        $webView.BringToFront()
        $script:webTimer = New-Object Windows.Forms.Timer
        $webTimer.Interval = 80
        $webTimer.Add_Tick({
            if ($script:webInit.IsFaulted -or ($clock.Elapsed.TotalSeconds - $script:webStart -gt 20 -and !$script:webReady)) {
                $webTimer.Stop()
                if ($script:webInit.IsFaulted) { $status.Text = $script:webInit.Exception.GetBaseException().Message }
                $webView.Dispose()
                $webCover.Dispose()
                $script:webView = $null
                $form.FormBorderStyle = 'None'
                $form.MinimumSize = [Drawing.Size]::Empty
                $form.ClientSize = [Drawing.Size]::new(936,548)

                Complete-LauncherStartup
                return
            }
            if (!$script:webInit.IsCompleted) { return }
            while ($raw = $webView.ReadMessage()) {
                $request = $null
                try {
                    $request = $raw | ConvertFrom-Json
                    if ($request.type -eq 'ready') {
                        $script:webReady = $true
                        Send-WebState @{
                            premiumProfile=Get-PremiumProfile
                            type='ready'; name=[string]$config.nombre; ram=$config.ramGB; ramLimit=$ramLimit
                            width=$config.width; height=$config.height; language=$config.language
                            fullscreen=$config.fullscreen; scale=$config.guiScale; premium=(!$config.local -and $config.cliente)
                        }
                        $webView.Visible = $true
                        $webView.BringToFront()
                        Complete-LauncherStartup
                    } elseif ($request.type -in 'save','play','connect','logout','profile' -and $play.Enabled) {
                        Set-WebGameSettings $request
                        if ($request.type -eq 'save') { Save-LauncherSettings }
                        else {
                            $script:launchAction = $request.type
                            $play.PerformClick()
                        }
                    }
                } catch {
                    Send-WebState @{type='error'; action=[string]$request.type; text=$_.Exception.Message}
                }
            }
        })
        $form.Add_Shown({
            $script:webStart = $clock.Elapsed.TotalSeconds
            $script:webInit = $webView.InitializeAsync($assetsPath,(Join-Path $settingsDir 'perfil-interfaz'))
            $webTimer.Start()
        })
        $script:assetsPath = $assets
    } catch {
        if ($script:webView) { $webView.Dispose() }
        if ($script:webCover) { $webCover.Dispose() }
        if ($script:webTimer) { $webTimer.Dispose(); $script:webTimer = $null }
        $form.FormBorderStyle = 'None'
        $form.MinimumSize = [Drawing.Size]::Empty
        $form.ClientSize = [Drawing.Size]::new(936,548)
        $status.Text = "Interfaz web no disponible. $($_.Exception.Message)"
    }
}

function Show-LaunchStage([int]$stage,[string]$detail) {
    $launchLabel.Text = if ($detail) { $detail } else { $launchStages[$stage] }
    Send-WebState @{type='progress'; action=$script:launchAction; text=$launchLabel.Text; step=($stage+1); total=$launchStages.Count}
    $launchFill.Width = [int]($launchBar.Width * ($stage + 1) / $launchStages.Count)
    $launchLabel.Visible = $launchBar.Visible = $true
    $launchBar.Refresh()
    $launchLabel.Refresh()
}
$workerCode = {
    param($settingsDir,$pythonFunction,$packFunctions,$gameFolder,$engine,$resultFile,$progress,$action)
    $ErrorActionPreference = 'Stop'

    Set-Item Function:Get-LauncherPython ([scriptblock]::Create($pythonFunction))
    if ($action -notin 'connect','logout','profile') {
        $config = @{carpeta=$gameFolder}
        foreach ($functionName in $packFunctions.Keys) {
            Set-Item ('Function:'+ $functionName) ([scriptblock]::Create($packFunctions[$functionName]))
        }
        $lockPath = Join-Path $settingsDir 'modpack.lock'
        try { $lock = [IO.File]::Open($lockPath,'OpenOrCreate','ReadWrite','None') }
        catch [IO.IOException] { throw 'Otra ventana de Valystria está comprobando el modpack.' }
        try { Sync-Pack $progress } finally { $lock.Dispose() }
    }
    $progress.Detail = ''
    $progress.Stage = 1
    $python = Get-LauncherPython
    $progress.Stage = 2
    & $python -m pip install --disable-pip-version-check 'minecraft-launcher-lib==8.0' 'keyring>=25,<26' | Out-Null
    if ($LASTEXITCODE) { throw 'No se pudieron preparar las dependencias de Python.' }
    $env:VALYSTRIA_HOME = $settingsDir
    $env:VALYSTRIA_RESULT = $resultFile
    $env:VALYSTRIA_ACTION = $action
    $progress.Stage = 3
    $OutputEncoding = [Text.UTF8Encoding]::new($false)
    $engine | & $python - | ForEach-Object {
        if ($_ -eq 'VALYSTRIA_FORGE') { $progress.Stage = 4 }
        if ($_ -eq 'VALYSTRIA_OPEN') { $progress.Stage = 5 }
    }
    if ($LASTEXITCODE) {
        if (Test-Path $resultFile) { throw (Get-Content $resultFile -Raw -Encoding UTF8) }
        throw 'Error al iniciar Minecraft.'
    }
}
$launchTimer = New-Object Windows.Forms.Timer
$launchTimer.Interval = 100
$launchTimer.Add_Tick({
    $stage = $launchProgress.Stage
    $detail = [string]$launchProgress.Detail
    if ($script:lastLaunchStage -ne $stage -or $script:lastLaunchDetail -ne $detail) {
        $script:lastLaunchStage = $stage
        $script:lastLaunchDetail = $detail
        Show-LaunchStage $stage $detail
    }
    if (!$launchTask.IsCompleted) { return }
    $launchTimer.Stop()
    try {
        [void]$launchWorker.EndInvoke($launchTask)
        if ($launchWorker.HadErrors -and $launchWorker.Streams.Error.Count) { throw $launchWorker.Streams.Error[0] }
        if ($script:launchAction -in 'connect','profile') {
            $premium = Get-PremiumProfile
            Send-WebState @{type='connected'; action=$script:launchAction; profile=$premium; text="Cuenta conectada: $($premium.name)"}
        } elseif ($script:launchAction -eq 'logout') {
            $config.local = $true
            Save-LauncherSettings
            Send-WebState @{type='loggedOut'; action='logout'; text='Sesión cerrada.'}
        } else { $form.Close() }
    } catch {
        Select-LauncherTab 'Inicio'
        $status.Text = $_.Exception.GetBaseException().Message
        Send-WebState @{type='error'; action=$script:launchAction; text=$status.Text; profileExpired=($script:launchAction -eq 'profile' -and !(Get-PremiumProfile).name)}
    } finally {
        $launchWorker.Dispose()
        $launchLabel.Visible = $launchBar.Visible = $false
        $play.Enabled = $true
        if ([IO.File]::Exists($launchResult)) { [IO.File]::Delete($launchResult) }
    }
})
$play = Add-Button 'JUGAR' 38 426 208 {
    $play.Enabled = $false
    try {
        $config.forge = '47.4.28'
        if (!$script:webReady) { $config.local = $true }
        $config.nombre = $nameBox.Text.Trim()
        if ($script:launchAction -notin 'connect','logout','profile' -and $config.local -and $config.nombre -notmatch '^[A-Za-z0-9_]{3,16}$') { throw 'Usa un nombre de 3 a 16 caracteres con letras, numeros o guion bajo.' }
        Select-LauncherTab 'Inicio'
        Save-LauncherSettings
        $status.Text = ''
        $script:lastLaunchStage = if ($script:launchAction -in 'connect','logout','profile') { 1 } else { 0 }
        $script:lastLaunchDetail = ''
        Show-LaunchStage $script:lastLaunchStage
        $script:launchProgress = [hashtable]::Synchronized(@{Stage=$script:lastLaunchStage; Detail=''})
        $script:launchResult = Join-Path $settingsDir ('inicio-' + [guid]::NewGuid() + '.txt')
        $script:launchWorker = [PowerShell]::Create()
        [void]$launchWorker.AddScript($workerCode.ToString()).AddArgument($settingsDir).AddArgument(${function:Get-LauncherPython}.ToString()).AddArgument(@{
            'Sync-Pack'=${function:Sync-Pack}.ToString()
            'Get-PackFile'=${function:Get-PackFile}.ToString()
            'Get-BlobHash'=${function:Get-BlobHash}.ToString()
        }).AddArgument($config.carpeta).AddArgument($engine).AddArgument($launchResult).AddArgument($launchProgress).AddArgument([string]$script:launchAction)
        $script:launchTask = $launchWorker.BeginInvoke()
        $launchTimer.Start()
    } catch {
        Select-LauncherTab 'Inicio'
        $status.Text = $_.Exception.Message
        Send-WebState @{type='error'; action=$script:launchAction; text=$status.Text; profileExpired=($script:launchAction -eq 'profile' -and !(Get-PremiumProfile).name)}
        $launchLabel.Visible = $launchBar.Visible = $false
        $play.Enabled = $true
    }
}
$engine = @"
import base64, hashlib, hmac, json, os, re, shutil, struct, subprocess, sys, time, uuid, webbrowser
from pathlib import Path
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlsplit
import keyring
import requests
import minecraft_launcher_lib as mc
from minecraft_launcher_lib.exceptions import AccountNotOwnMinecraft, AzureAppNotPermitted, InvalidRefreshToken

def account(client):
    auth = mc.microsoft_account
    service = "Valystria Outbreak"

    def complete(operation):
        try:
            profile = operation()
        except AzureAppNotPermitted as exc:
            raise RuntimeError("Minecraft rechazó el acceso de esta aplicación. Comprueba que el ID aprobado es el del launcher.") from exc
        except AccountNotOwnMinecraft as exc:
            raise RuntimeError("Esta cuenta no tiene un perfil de Minecraft Java. Revisa qué cuenta usaste en Microsoft.") from exc
        except InvalidRefreshToken:
            raise
        except Exception as exc:
            raise RuntimeError("No se pudo verificar el perfil con Microsoft y Minecraft. Inténtalo de nuevo.") from exc
        keyring.set_password(service, client, profile["refresh_token"])
        return profile

    refresh = keyring.get_password(service, client)
    if refresh:
        try:
            return complete(lambda: auth.complete_refresh(client, None, None, refresh))
        except InvalidRefreshToken:
            pass

    class Callback(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def respond(self, status, text="", location=None):
            data = text.encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            if location:
                self.send_header("Location", location)
            self.end_headers()
            if data:
                self.wfile.write(data)

        def do_GET(self):
            path = urlsplit(self.path)
            if path.path == "/resultado" and server.finished:
                self.respond(200, server.result)
                server.result_seen = True
                return
            if path.path != "/callback" or server.code or server.denied:
                self.respond(404)
                return
            query = parse_qs(path.query)
            received = query.get("state", [])
            if len(received) != 1 or not hmac.compare_digest(received[0].encode(), state.encode()):
                self.respond(400, "La solicitud no corresponde a este inicio de sesión.")
                return
            if query.get("error"):
                server.denied = True
            else:
                try:
                    server.code = auth.parse_auth_code_url(redirect + "?" + path.query, state)
                except (KeyError, ValueError):
                    self.respond(400, "Microsoft no devolvió un código de autorización válido.")
                    return
            self.respond(303, location="http://127.0.0.1:%d/resultado" % server.server_port)

    with HTTPServer(("127.0.0.1", 0), Callback) as server:
        redirect = "http://localhost:%d/callback" % server.server_port
        url, state, verifier = auth.get_secure_login_data(client, redirect)
        server.code = None
        server.denied = server.finished = server.result_seen = False
        if not webbrowser.open(url):
            raise RuntimeError("No se pudo abrir el navegador para conectar Microsoft.")
        deadline = time.monotonic() + 180
        while not server.code and not server.denied:
            server.timeout = max(0, deadline - time.monotonic())
            if not server.timeout:
                raise RuntimeError("El inicio de sesión caducó. Pulsa Conectar Microsoft para volver a intentarlo.")
            server.handle_request()

        try:
            if server.denied:
                raise RuntimeError("Microsoft canceló o rechazó la autorización.")
            profile = complete(lambda: auth.complete_login(client, None, redirect, server.code, verifier))
        except Exception:
            server.result = "No se pudo conectar la cuenta. Vuelve a Valystria Outbreak para ver el motivo."
            raise
        else:
            server.result = "Cuenta conectada. Puedes cerrar esta pestaña y volver a Valystria Outbreak."
            return profile
        finally:
            server.finished = True
            deadline = time.monotonic() + 6
            while not server.result_seen and time.monotonic() < deadline:
                server.timeout = max(0, deadline - time.monotonic())
                server.handle_request()

def save_premium_profile(home, user):
    skin = ""
    slim = False
    active = next((item for item in user.get("skins", []) if item.get("state") == "ACTIVE"), None)
    if active:
        try:
            url = urlsplit(active.get("url", ""))
            if (url.scheme not in ("http", "https") or url.netloc.lower() != "textures.minecraft.net"
                    or not re.fullmatch(r"/texture/[a-fA-F0-9]{32,128}", url.path) or url.query or url.fragment):
                raise ValueError("URL de skin inválida")
            with requests.get("https://textures.minecraft.net" + url.path, stream=True,
                              timeout=8, allow_redirects=False) as response:
                if response.status_code != 200:
                    raise ValueError("Skin no disponible")
                texture = bytearray()
                for chunk in response.iter_content(chunk_size=8192):
                    texture.extend(chunk)
                    if len(texture) > 65536:
                        raise ValueError("Skin demasiado grande")
            if (len(texture) < 24 or texture[:8] != b"\x89PNG\r\n\x1a\n" or texture[12:16] != b"IHDR"
                    or struct.unpack(">II",texture[16:24]) not in ((64,64),(64,32))):
                raise ValueError("Formato de skin inválido")
            skin = "data:image/png;base64," + base64.b64encode(texture).decode("ascii")
            slim = active.get("variant", "").lower() == "slim"
        except (ValueError, requests.RequestException):
            pass
    profile = {"name": user["name"], "skin": skin, "slim": slim}
    if not skin:
        # Reuse a verified texture for the same profile when Mojang's CDN is temporarily unavailable.
        try:
            cached = json.loads((home / "perfil-premium.json").read_text(encoding="utf-8"))
            if cached.get("id") == user["id"]:
                profile["skin"] = cached.get("skin", "")
                profile["slim"] = cached.get("slim", False)
        except (OSError, ValueError, KeyError):
            pass
    profile["id"] = user["id"]
    target = home / "perfil-premium.json"
    temp = home / ("perfil-premium-" + uuid.uuid4().hex + ".tmp")
    try:
        temp.write_text(json.dumps(profile), encoding="utf-8")
        temp.replace(target)
    finally:
        temp.unlink(missing_ok=True)

def clear_premium_profile(home):
    for name in ("perfil-premium.json", "perfil-premium.txt"):
        (home / name).unlink(missing_ok=True)


def save_game_options(game, config):
    path = game / "options.txt"
    values = {"lang": config["language"], "guiScale": str(config["guiScale"]),
              "fullscreen": str(config["fullscreen"]).lower()}
    existing = path.read_text(encoding="utf-8").splitlines() if path.is_file() else []
    lines = [line for line in existing if line.partition(":")[0] not in values]
    lines.extend(key + ":" + value for key, value in values.items())
    temp = path.with_name("options.valystria.tmp")
    temp.write_text("\n".join(lines) + "\n", encoding="utf-8")
    temp.replace(path)

def start():
    home = Path(os.environ["VALYSTRIA_HOME"])
    config = json.loads((home / "juego.json").read_text(encoding="utf-8-sig"))
    game = Path(config["carpeta"])
    action = os.environ.get("VALYSTRIA_ACTION")
    if action in ("connect", "profile", "logout"):
        client = config.get("cliente")
        if not client:
            raise RuntimeError("El acceso Microsoft todavía no está configurado.")
        if action == "logout":
            if keyring.get_password("Valystria Outbreak", client):
                keyring.delete_password("Valystria Outbreak", client)
            clear_premium_profile(home)
            return
        if action == "profile":
            refresh = keyring.get_password("Valystria Outbreak", client)
            if not refresh:
                clear_premium_profile(home)
                raise RuntimeError("La sesión ha caducado. Conecta Microsoft de nuevo.")
            try:
                user = mc.microsoft_account.complete_refresh(client, None, None, refresh)
            except InvalidRefreshToken as exc:
                keyring.delete_password("Valystria Outbreak", client)
                clear_premium_profile(home)
                raise RuntimeError("La sesión ha caducado. Conecta Microsoft de nuevo.") from exc
            keyring.set_password("Valystria Outbreak", client, user["refresh_token"])
        else:
            user = account(client)
        save_premium_profile(home,user)
        return
    runtime = home / "minecraft"
    runtime.mkdir(exist_ok=True)
    version = "1.20.1"
    mc.install.install_minecraft_version(version, str(runtime))
    java = mc.runtime.get_executable_path("java-runtime-gamma", str(runtime))
    if not java:
        raise RuntimeError("No se pudo preparar Java 17 para Minecraft.")
    print("VALYSTRIA_FORGE", flush=True)
    forge = version + "-" + config["forge"]
    version = mc.forge.forge_to_installed_version(forge)
    if not (runtime / "versions" / version / (version + ".json")).is_file():
        mc.forge.install_forge_version(forge, str(runtime), java=java)
    if config.get("local"):
        name = config["nombre"]
        digest = hashlib.md5(("OfflinePlayer:" + name).encode("utf-8")).digest()
        user = dict(name=name, id=uuid.UUID(bytes=digest, version=3).hex, access_token="0")
    else:
        user = account(config["cliente"])
        save_premium_profile(home,user)
    save_game_options(game, config)
    options = dict(username=user["name"], uuid=user["id"], token=user["access_token"],
                   gameDirectory=str(game), executablePath=java, launcherName="Valystria",
                   customResolution=not config.get("fullscreen", False),
                   resolutionWidth=str(config.get("width", 1280)),
                   resolutionHeight=str(config.get("height", 720)),
                   jvmArguments=["-Xmx%dG" % int(config["ramGB"])])
    print("VALYSTRIA_OPEN", flush=True)
    command = mc.command.get_minecraft_command(version, str(runtime), options)
    with (home / "minecraft.log").open("wb") as log:
        subprocess.Popen(command, cwd=game, stdout=log, stderr=log, creationflags=subprocess.CREATE_NO_WINDOW)

try:
    start()
except Exception as exc:
    detail = str(exc) if isinstance(exc, RuntimeError) else type(exc).__name__
    Path(os.environ["VALYSTRIA_RESULT"]).write_text("No se pudo iniciar Minecraft: " + detail, encoding="utf-8")
    sys.exit(1)
"@
$play.Font = New-Object Drawing.Font('Segoe UI Semibold',13)
$play.FlatAppearance.BorderSize = 1
$play.FlatAppearance.BorderColor = [Drawing.ColorTranslator]::FromHtml('#ff6677')
$play.BackColor = [Drawing.Color]::FromArgb(90,148,13,39)
$play.Cursor = [Windows.Forms.Cursors]::Hand
$motion = @{ level=0; target=0 }
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 16
$timer.Add_Tick({
    $motion.level += ($motion.target-$motion.level)*0.26
    if ([Math]::Abs($motion.level-$motion.target) -lt 0.02) { $motion.level=$motion.target }
    $c = [Drawing.Color]::FromArgb(94,[int](148+66*$motion.level),[int](13+17*$motion.level),[int](39+24*$motion.level))
    $play.BackColor=$c
    $play.FlatAppearance.MouseOverBackColor=$c
    $play.FlatAppearance.MouseDownBackColor=$c
    $play.Top=426-[int](2*$motion.level)
    if ($motion.level -eq $motion.target) { $timer.Stop() }
})
$play.Add_MouseEnter({ $motion.target=1; $timer.Start() })
$play.Add_MouseLeave({ $motion.target=0; $timer.Start() })
$play.Add_MouseDown({ $motion.target=-0.6; $timer.Start() })
$play.Add_MouseUp({ $motion.target=1; $timer.Start() })
$play.Add_GotFocus({ $motion.target=1; $timer.Start() })
$play.Add_LostFocus({ $motion.target=0; $timer.Start() })
$clock = [Diagnostics.Stopwatch]::StartNew()
$play.Add_Paint({
    param($sender,$eventArgs)
    $width = $sender.ClientSize.Width
    $height = $sender.ClientSize.Height
    $phase = ($clock.Elapsed.TotalSeconds % 3.2)/3.2
    $left = [int](($width+125)*$phase)-107
    $band = New-Object Drawing.Rectangle($left,0,104,$height)
    $wave = New-Object Drawing.Drawing2D.LinearGradientBrush($band,[Drawing.Color]::Transparent,[Drawing.Color]::Transparent,12.0)
    try {
        $blend = New-Object Drawing.Drawing2D.ColorBlend
        $blend.Positions = [single[]](0,.35,.58,1)
        $blend.Colors = [Drawing.Color[]]@([Drawing.Color]::Transparent,[Drawing.Color]::FromArgb(48,230,32,66),[Drawing.Color]::FromArgb(102,255,115,94),[Drawing.Color]::Transparent)
        $wave.InterpolationColors = $blend
        $eventArgs.Graphics.FillRectangle($wave,$band)
        [Windows.Forms.TextRenderer]::DrawText($eventArgs.Graphics,$sender.Text,$sender.Font,$sender.ClientRectangle,$sender.ForeColor,([Windows.Forms.TextFormatFlags]::HorizontalCenter -bor [Windows.Forms.TextFormatFlags]::VerticalCenter))
    } finally { $wave.Dispose() }
})
$rain = New-Object Windows.Forms.PictureBox
$rain.SetBounds(0,0,936,548)
$rain.Image = $canvas
$form.Controls.Add($rain)
$rain.SendToBack()
$rain.Add_Paint({
    param($sender,$eventArgs)
    $seconds = $clock.Elapsed.TotalSeconds
    $g=$eventArgs.Graphics
    $g.SmoothingMode='AntiAlias'
    foreach ($i in 0..23) {
        $duration = 2.3 + (7*$i % 13)/10
        $phase = ($seconds/$duration + $i*0.618034) % 1
        $size = 3 + ($i % 4)
        $x = [single](10 + (347*$i % ($sender.Width-20)))
        $y = [single](-20 + ($sender.Height+44)*$phase*(0.45+0.55*$phase))
        $length = [single]($size*(1.2+1.2*$phase))
        $g.FillEllipse([Drawing.Brushes]::DarkRed,$x,$y,[single]$size,$length)
        $g.FillEllipse([Drawing.Brushes]::Firebrick,($x+1),($y+$length*0.4),[single]($size/2),[single]($size*0.7))
    }
})
$ambient = New-Object Windows.Forms.Timer
$ambient.Interval = 50
$ambient.Add_Tick({
    if ($form.WindowState -eq 'Minimized') { return }
    $brand.Top = 12 + [int](4*[Math]::Sin(2*$clock.Elapsed.TotalSeconds))
    $play.Invalidate();$network.Invalidate();$accountTitle.Invalidate();$rain.Invalidate()
})
$form.Add_Shown({ $ambient.Start() })
$watcher = New-Object IO.FileSystemWatcher $config.carpeta
$watcher.IncludeSubdirectories = $true
$null = $form.Handle
$watcher.SynchronizingObject = $form
$onChange = {
    if ($play.Enabled) { $status.Text = "Cambio detectado. " + (Get-PackStatus) }
}
$watcher.add_Created($onChange)
$watcher.add_Changed($onChange)
$watcher.add_Deleted($onChange)
$watcher.add_Renamed($onChange)
if ($splash) { $loading.Text = 'Abriendo Valystria Outbreak…'; $splash.Refresh() }
$form.Opacity = 0
Start-WebInterface
if (!$script:webTimer) { Complete-LauncherStartup }
$watcher.EnableRaisingEvents = $true
try { [void]$form.ShowDialog() } finally { $watcher.Dispose() }
$skinDelay.Dispose();$fonts.Dispose();$ambient.Dispose()
$rain.Image = $null

if ($script:webTimer) { $webTimer.Dispose() }
$launchTimer.Dispose()
$timer.Dispose()
$form.Dispose()
$canvas.Dispose()










