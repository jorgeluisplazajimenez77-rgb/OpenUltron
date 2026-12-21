# Instalador de Ultron en un solo paso (Windows 10/11).
# Uso, en PowerShell:
#   irm https://raw.githubusercontent.com/jorgeluisplazajimenez77-rgb/OpenUltron/instalador/instalar-ultron.ps1 | iex
#
# Instala Git, Node.js y uv si faltan, descarga Ultron en tu carpeta de usuario,
# instala sus dependencias, te pide tu clave de Gemini (se guarda solo en tu PC,
# en ~\.openjarvis\cloud-keys.env), crea un acceso directo en el escritorio y lo abre.

$ErrorActionPreference = 'Stop'

function Paso($texto) { Write-Host ""; Write-Host "==> $texto" -ForegroundColor Cyan }
function Tiene($cmd) { [bool](Get-Command $cmd -ErrorAction SilentlyContinue) }
function RecargarPath {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
        [Environment]::GetEnvironmentVariable('Path', 'User') + ";$HOME\.local\bin"
}
function Revisar($que) {
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $que (codigo $LASTEXITCODE). Copia este mensaje y pidele ayuda a Claude." }
}

Paso "Comprobando programas necesarios"
if (-not (Tiene 'winget')) {
    throw "Falta 'winget'. Instala 'App Installer' desde Microsoft Store y vuelve a ejecutar este comando."
}
$acepta = @('--accept-source-agreements', '--accept-package-agreements', '-e')
if (-not (Tiene 'git')) {
    Paso "Instalando Git (puede pedir permiso de administrador)"
    winget install --id Git.Git @acepta
}
if (-not (Tiene 'node')) {
    Paso "Instalando Node.js (puede pedir permiso de administrador)"
    winget install --id OpenJS.NodeJS.LTS @acepta
}
RecargarPath
if (-not (Tiene 'uv')) {
    Paso "Instalando uv"
    Invoke-RestMethod https://astral.sh/uv/install.ps1 | Invoke-Expression
    RecargarPath
}
foreach ($cmd in 'git', 'node', 'npm.cmd', 'uv') {
    if (-not (Tiene $cmd)) { throw "No encuentro '$cmd'. Cierra PowerShell, abrelo de nuevo y repite el comando." }
}

$dir = Join-Path $HOME 'OpenUltron'
$rama = 'fix/pilot-enter-confirm'
if (-not (Test-Path (Join-Path $dir '.git'))) {
    Paso "Descargando Ultron en $dir"
    git clone --no-checkout -b $rama https://github.com/jorgeluisplazajimenez77-rgb/OpenUltron.git $dir
    Revisar "descargar Ultron"
} else {
    Paso "Reparando y actualizando Ultron en $dir"
}
# El antivirus de Windows puede borrar deploy/windows/install.ps1 (un instalador que
# Ultron no necesita para funcionar) justo al guardarlo, y eso hace fallar la descarga.
# Esa carpeta se deja fuera; el resto se descarga entero (tambien repara una descarga
# que quedo a medias).
git -C $dir sparse-checkout set --no-cone '/*' '!/deploy/windows/'
Revisar "preparar la descarga"
git -C $dir checkout -f $rama
Revisar "descargar los archivos de Ultron"
git -C $dir pull --ff-only
Revisar "actualizar Ultron"
Set-Location $dir

Paso "Instalando lo que Ultron necesita (tarda varios minutos la primera vez)"
uv sync --extra desktop --extra voice --extra ultron-desktop --extra browser
Revisar "instalar las dependencias de Python"
Push-Location frontend
# npm.cmd, not npm: PowerShell blocks npm.ps1 where running scripts is turned off.
npm.cmd install
Revisar "instalar la pantalla del asistente"
Pop-Location

$cfg = Join-Path $HOME '.openjarvis'
New-Item -ItemType Directory -Force $cfg | Out-Null
$claves = Join-Path $cfg 'cloud-keys.env'
$yaHay = (Test-Path $claves) -and (Select-String -Path $claves -Pattern '^\s*GEMINI_API_KEY=\S' -Quiet)
if (-not $yaHay) {
    Paso "Clave de Gemini"
    Write-Host "Se abrira la pagina de Google AI Studio. Pulsa 'Create API key' y copia la clave."
    Start-Process 'https://aistudio.google.com/apikey'
    $seguro = Read-Host "Pega aqui tu clave y pulsa Enter (no se vera en pantalla)" -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($seguro)
    try { $clave = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr).Trim() }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    if (-not $clave) { throw "No se pego ninguna clave. Repite el comando cuando la tengas." }
    Add-Content -Path $claves -Value @('', 'ULTRON_PROVIDER=gemini', "GEMINI_API_KEY=$clave")
    Remove-Variable clave
    Write-Host "Clave guardada solo en tu PC: $claves" -ForegroundColor Green
}

Paso "Creando el acceso directo 'Ultron' en el escritorio"
$shell = New-Object -ComObject WScript.Shell
$acceso = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Ultron.lnk'))
$acceso.TargetPath = Join-Path $dir 'Start Ultron.cmd'
$acceso.WorkingDirectory = $dir
$acceso.Save()

Paso "Abriendo Ultron"
Start-Process (Join-Path $dir 'Start Ultron.cmd') -WorkingDirectory $dir
Write-Host ""
Write-Host "Listo. Di en voz alta: 'Ultron, what's the weather?'" -ForegroundColor Green
Write-Host "La proxima vez, abrelo con el icono 'Ultron' del escritorio."
