# Execute par lancer.bat : chemins avec espaces transmis comme arguments uniques.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$root = (Get-Location).Path
$python = Join-Path $root 'SpeechLab\.venv\Scripts\python.exe'
$lock = $null
try {
    if (-not (Test-Path $python)) {
        if (Test-Path 'SpeechLab\.venv') {
            throw 'SpeechLab\.venv est incompatible ou incomplet. Le renommer puis relancer ; il est conserve.'
        }
        New-Item -ItemType Directory -Force '.runtime' | Out-Null
        try {
            $lock = [IO.File]::Open((Join-Path $root '.runtime\bootstrap-windows.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
        } catch { throw 'La premiere installation est deja en cours. Attendre sa fin.' }
        $uv = Get-Command uv -ErrorAction SilentlyContinue
        if ($uv) { $uvPath = $uv.Source } else {
            $uvPath = Join-Path $root '.runtime\bin\uv.exe'
            if (-not (Test-Path $uvPath)) {
                Write-Host 'Premier lancement : telechargement du preparateur Python local...'
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                $manifest = Get-Content -Raw 'installation\downloads.json' | ConvertFrom-Json
                $asset = $manifest.uv.'uv-x86_64-pc-windows-msvc.zip'
                $archive = Join-Path $root '.runtime\uv-windows.zip'
                Invoke-WebRequest -UseBasicParsing -Uri $asset.url -OutFile $archive
                if ((Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant() -ne $asset.sha256) {
                    throw 'Empreinte uv incorrecte : installation arretee.'
                }
                Expand-Archive -LiteralPath $archive -DestinationPath '.runtime\bin' -Force
                if (-not (Test-Path $uvPath)) { throw 'uv.exe introuvable apres extraction.' }
                Remove-Item -LiteralPath $archive
            }
        }
        $env:UV_PYTHON_INSTALL_DIR = Join-Path $root 'SpeechLab\.python'
        $env:UV_CACHE_DIR = Join-Path $root 'SpeechLab\.uv-cache'
        & $uvPath python install 3.11 --no-bin
        if ($LASTEXITCODE -ne 0) { throw 'Installation de Python 3.11 echouee.' }
        $managedPython = & $uvPath python find --managed-python 3.11
        if ($LASTEXITCODE -ne 0) { throw 'Python 3.11 local introuvable.' }
        & $uvPath venv --seed --python $managedPython 'SpeechLab\.venv'
        if ($LASTEXITCODE -ne 0) { throw 'Creation de lenvironnement Python echouee.' }
        $lock.Dispose(); $lock = $null
    }
    $env:PYTHONUTF8 = '1'
    $env:PIP_DISABLE_PIP_VERSION_CHECK = '1'
    $env:PIP_CACHE_DIR = Join-Path $root 'SpeechLab\.uv-cache\pip'
    & $python -u 'installation\prepare.py' @args
    exit $LASTEXITCODE
} catch {
    Write-Host ('Preparation interrompue : ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
} finally {
    if ($lock) { $lock.Dispose() }
}
