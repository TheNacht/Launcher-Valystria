param(
    [string]$SigningCertificateThumbprint,
    [string]$TimestampServer = 'http://timestamp.digicert.com'
)

$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    $automation = (Get-ChildItem "$env:WINDIR/Microsoft.NET/assembly/GAC_MSIL/System.Management.Automation" -Recurse -Filter System.Management.Automation.dll | Select-Object -First 1).FullName
    $webResources = @('Muestra Valystria.html','OutbreakWebView.cs','outbreak-eclipse.png','outbreak-trailer.mp4',
        'WebView2/Microsoft.Web.WebView2.Core.dll','WebView2/Microsoft.Web.WebView2.WinForms.dll','WebView2/WebView2Loader.dll') |
        ForEach-Object { '/resource:{0},{1}' -f $_,[IO.Path]::GetFileName($_) }
    & $compiler /platform:x64 @webResources "/reference:$automation" /nologo /target:winexe /win32icon:outbreak.ico /resource:outbreak.ico '/out:Valystria Outbreak.exe' /reference:System.Windows.Forms.dll /resource:Iniciar.ps1 /resource:Valystria.ps1 /resource:actualizaciones.json /resource:logo-outbreak.png /resource:zombies.png /resource:nemo-regular.ttf /resource:SkinPreview.cs /resource:default-player.png Launcher.cs
    if ($LASTEXITCODE) { throw 'Error al compilar el launcher.' }
    if ($SigningCertificateThumbprint) {
        $certificate = Get-Item -LiteralPath ("Cert:\CurrentUser\My\" + $SigningCertificateThumbprint)
        if (!$certificate.HasPrivateKey) { throw 'El certificado de firma no tiene una clave privada disponible.' }
        $exe = Join-Path $PSScriptRoot 'Valystria Outbreak.exe'
        $signature = Set-AuthenticodeSignature -LiteralPath $exe -Certificate $certificate -HashAlgorithm SHA256 -TimestampServer $TimestampServer
        if ($signature.Status -ne 'Valid') { throw "Firma de Windows no verificada: $($signature.StatusMessage)" }
    }
} finally { Pop-Location }



