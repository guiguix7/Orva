param([switch]$NoOpen)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$webRoot = Join-Path $root 'build\web'
$index = Join-Path $webRoot 'index.html'

if (-not (Test-Path $index)) {
    $flutter = Get-Command flutter -ErrorAction SilentlyContinue
    if (-not $flutter) {
        throw 'Build web do Orva não encontrado. Execute "flutter build web --release" na pasta do projeto.'
    }
    Push-Location $root
    try {
        & flutter build web --release
    } finally {
        Pop-Location
    }
}

$port = 8080

function Test-OrvaPort {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $client.Connect('127.0.0.1', $port)
        return $true
    } catch {
        return $false
    } finally {
        $client.Dispose()
    }
}

if (-not (Test-OrvaPort)) {
    $python = Get-Command python -ErrorAction SilentlyContinue
    if (-not $python) {
        throw 'Python não encontrado. Instale o Python ou rode "flutter run -d chrome" na pasta do projeto.'
    }
    Start-Process -FilePath $python.Source -ArgumentList @('-m', 'http.server', "$port", '--bind', '127.0.0.1', '--directory', $webRoot) -WorkingDirectory $root -WindowStyle Hidden
    for ($i = 0; $i -lt 24 -and -not (Test-OrvaPort); $i++) {
        Start-Sleep -Milliseconds 250
    }
}

if (-not (Test-OrvaPort)) {
    throw 'Não foi possível iniciar o servidor local do Orva.'
}

if (-not $NoOpen) {
    Start-Process "http://127.0.0.1:$port/"
}
