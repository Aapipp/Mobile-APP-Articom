<#
.SYNOPSIS
  Menjalankan backend FastAPI dan Flutter Web Articomm untuk pengembangan lokal.

.DESCRIPTION
  1. Memeriksa konfigurasi (backend_fastapi/.env, flutter_app/dart_defines.json), tanpa pernah mencetak nilai rahasia.
  2. Memeriksa kesesuaian CLERK_ISSUER dengan CLERK_PUBLISHABLE_KEY, CORS, dan port.
  3. Menjalankan uvicorn (port 8793) dan flutter run -d chrome (port 8794), masing-masing di jendela sendiri.

.PARAMETER Configure
  Meminta nilai yang belum ada (Supabase, OpenAlex, Semantic Scholar) lewat input tersembunyi dan menyimpannya ke backend_fastapi/.env.
.PARAMETER CheckOnly
  Hanya memeriksa konfigurasi dan port, tidak menjalankan server.
.PARAMETER RestartExisting
  Menghentikan proses python/dart yang sudah memakai port 8793 atau 8794.
.PARAMETER AllowMissingSupabase
  Tetap menjalankan tanpa Supabase. Library akan menjawab 503 sampai SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY diisi.
.PARAMETER BackendOnly / FlutterOnly
  Menjalankan salah satu saja.

.EXAMPLE
  .\start-dev.ps1 -Configure
  .\start-dev.ps1 -RestartExisting
  .\start-dev.ps1 -CheckOnly
#>
[CmdletBinding()]
param(
    [switch]$Configure,
    [switch]$CheckOnly,
    [switch]$RestartExisting,
    [switch]$AllowMissingSupabase,
    [switch]$BackendOnly,
    [switch]$FlutterOnly,
    [int]$BackendPort = 8793,
    [int]$WebPort = 8794
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$backendDir = Join-Path $root 'backend_fastapi'
$flutterDir = Join-Path $root 'flutter_app'
$envFile = Join-Path $backendDir '.env'
$definesFile = Join-Path $flutterDir 'dart_defines.json'
$python = Join-Path $backendDir 'venv\Scripts\python.exe'

$errors = [System.Collections.Generic.List[string]]::new()
$warnings = [System.Collections.Generic.List[string]]::new()
function Fail($m) { $errors.Add($m) }
function Warn($m) { $warnings.Add($m) }

function Read-EnvFile([string]$path) {
    $map = [ordered]@{}
    if (Test-Path -LiteralPath $path) {
        foreach ($line in Get-Content -LiteralPath $path) {
            if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=(.*)$') { $map[$Matches[1]] = $Matches[2].Trim() }
        }
    }
    return $map
}

function Set-EnvValue([string]$path, [string]$name, [string]$value) {
    $lines = if (Test-Path -LiteralPath $path) { [System.Collections.Generic.List[string]](Get-Content -LiteralPath $path) } else { [System.Collections.Generic.List[string]]::new() }
    $index = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "^\s*$name\s*=") { $index = $i; break } }
    if ($index -ge 0) { $lines[$index] = "$name=$value" } else { $lines.Add("$name=$value") }
    [System.IO.File]::WriteAllLines($path, $lines, (New-Object System.Text.UTF8Encoding($false)))
}

function ConvertTo-PlainText([securestring]$secure) {
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Test-Placeholder([string]$value) { return [string]::IsNullOrWhiteSpace($value) -or $value -match '^(replace|your_|<)' }

# --- Mode konfigurasi interaktif -------------------------------------------------
if ($Configure) {
    if (-not (Test-Path -LiteralPath $envFile)) {
        Copy-Item -LiteralPath (Join-Path $backendDir '.env.example') -Destination $envFile
        Write-Host 'backend_fastapi/.env dibuat dari .env.example.'
    }
    $current = Read-EnvFile $envFile
    $prompts = @(
        @{ Name = 'GEMINI_API_KEY'; Secret = $true; Required = $true; Hint = 'Kunci Gemini (Google AI Studio)' },
        @{ Name = 'SUPABASE_URL'; Secret = $false; Required = $true; Hint = 'https://<project-ref>.supabase.co' },
        @{ Name = 'SUPABASE_PUBLISHABLE_KEY'; Secret = $true; Required = $true; Hint = 'diawali sb_publishable_' },
        @{ Name = 'OPENALEX_API_KEY'; Secret = $true; Required = $false; Hint = 'opsional' },
        @{ Name = 'SEMANTIC_SCHOLAR_API_KEY'; Secret = $true; Required = $false; Hint = 'opsional' }
    )
    foreach ($p in $prompts) {
        $has = $current.Contains($p.Name) -and -not [string]::IsNullOrWhiteSpace($current[$p.Name])
        if ($has) { Write-Host "$($p.Name): sudah terisi (Enter untuk mempertahankan)." }
        $label = "$($p.Name) [$($p.Hint)]" + $(if ($p.Required) { '' } else { ' (Enter untuk lewati)' })
        $value = if ($p.Secret) { ConvertTo-PlainText (Read-Host -Prompt $label -AsSecureString) } else { Read-Host -Prompt $label }
        $value = $value.Trim()
        if ($value) { Set-EnvValue $envFile $p.Name $value; Write-Host "  tersimpan: $($p.Name)" }
    }
    Write-Host 'Selesai. Nilai rahasia tidak ditampilkan.'
}

# --- Pemeriksaan konfigurasi -----------------------------------------------------
if (-not $FlutterOnly) {
    if (-not (Test-Path -LiteralPath $python)) { Fail "venv tidak ditemukan: $python. Buat venv dan pasang requirements.txt terlebih dahulu." }
    if (-not (Test-Path -LiteralPath $envFile)) { Fail 'backend_fastapi/.env belum ada. Jalankan: .\start-dev.ps1 -Configure' }
}

$cfg = Read-EnvFile $envFile
$defines = $null
if (Test-Path -LiteralPath $definesFile) {
    try { $defines = Get-Content -LiteralPath $definesFile -Raw | ConvertFrom-Json } catch { Fail 'flutter_app/dart_defines.json bukan JSON yang valid.' }
} elseif (-not $BackendOnly) {
    Fail 'flutter_app/dart_defines.json belum ada. Salin dari dart_defines.example.json lalu isi CLERK_PUBLISHABLE_KEY.'
}

if (-not $FlutterOnly -and (Test-Path -LiteralPath $envFile)) {
    foreach ($name in 'GEMINI_API_KEY', 'CLERK_ISSUER', 'CLERK_AUTHORIZED_PARTIES', 'ARTICOMM_CORS_ORIGINS') {
        if (-not $cfg.Contains($name) -or [string]::IsNullOrWhiteSpace($cfg[$name])) { Fail "$name kosong di backend_fastapi/.env" }
    }
    foreach ($name in 'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY') {
        if (-not $cfg.Contains($name) -or [string]::IsNullOrWhiteSpace($cfg[$name])) {
            $msg = "$name kosong. Library (simpan, bookmark, hapus) akan menjawab 503."
            if ($AllowMissingSupabase) { Warn $msg } else { Fail "$msg Isi lewat .\start-dev.ps1 -Configure, atau tambahkan -AllowMissingSupabase." }
        }
    }
    if ($cfg.Contains('SUPABASE_URL') -and $cfg['SUPABASE_URL'] -and $cfg['SUPABASE_URL'] -notmatch '^https://[^/]+$') { Fail 'SUPABASE_URL harus berupa https://<host> tanpa path.' }
    if ($cfg.Contains('SUPABASE_PUBLISHABLE_KEY') -and $cfg['SUPABASE_PUBLISHABLE_KEY'] -and -not $cfg['SUPABASE_PUBLISHABLE_KEY'].StartsWith('sb_publishable_')) { Fail 'SUPABASE_PUBLISHABLE_KEY harus diawali sb_publishable_ (jangan memakai secret/service_role key).' }
    if ($cfg.Contains('CLERK_ISSUER') -and $cfg['CLERK_ISSUER'] -and $cfg['CLERK_ISSUER'] -notmatch '^https://[^/\s]+$') { Fail 'CLERK_ISSUER harus berupa https://<host> tanpa path atau garis miring akhir.' }
    foreach ($name in 'ARTICOMM_CORS_ORIGINS', 'CLERK_AUTHORIZED_PARTIES') {
        if ($cfg.Contains($name) -and $cfg[$name]) {
            foreach ($origin in $cfg[$name].Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }) {
                if ($origin -notmatch '^https?://[^/\s*]+$') { Fail "$name memuat origin tidak valid: $origin" }
            }
        }
    }
    foreach ($name in 'ARTICOMM_CORS_ORIGINS', 'CLERK_AUTHORIZED_PARTIES') {
        $list = if ($cfg.Contains($name)) { $cfg[$name].Split(',') | ForEach-Object { $_.Trim() } } else { @() }
        if (($list -notcontains "http://127.0.0.1:$WebPort") -and ($list -notcontains "http://localhost:$WebPort")) {
            Warn "$name tidak memuat http://127.0.0.1:$WebPort atau http://localhost:$WebPort. Login dari Chrome akan ditolak."
        }
    }
    if (-not $cfg.Contains('OPENALEX_API_KEY') -or -not $cfg['OPENALEX_API_KEY']) { Warn 'OPENALEX_API_KEY kosong (opsional).' }
    if (-not $cfg.Contains('SEMANTIC_SCHOLAR_API_KEY') -or -not $cfg['SEMANTIC_SCHOLAR_API_KEY']) { Warn 'SEMANTIC_SCHOLAR_API_KEY kosong (opsional). Semantic Scholar bisa membalas HTTP 429.' }
}

if ($defines) {
    $pk = [string]$defines.CLERK_PUBLISHABLE_KEY
    if ($pk -notmatch '^pk_(test|live)_[A-Za-z0-9+/=]+$' -or (Test-Placeholder $pk)) {
        Fail 'CLERK_PUBLISHABLE_KEY di dart_defines.json tidak valid.'
    } else {
        $b64 = $pk -replace '^pk_(test|live)_', ''
        try {
            $host64 = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64.PadRight([int][math]::Ceiling($b64.Length / 4) * 4, '='))).TrimEnd('$')
            if ($cfg.Contains('CLERK_ISSUER') -and $cfg['CLERK_ISSUER'] -and $cfg['CLERK_ISSUER'] -ne "https://$host64") {
                Fail "CLERK_ISSUER ($($cfg['CLERK_ISSUER'])) tidak sama dengan domain pada CLERK_PUBLISHABLE_KEY (https://$host64)."
            }
        } catch { Fail 'CLERK_PUBLISHABLE_KEY tidak dapat didekode.' }
    }
    $expectedApi = "http://127.0.0.1:$BackendPort"
    if ([string]$defines.API_BASE_URL -ne $expectedApi) { Warn "API_BASE_URL di dart_defines.json adalah '$($defines.API_BASE_URL)', bukan $expectedApi." }
}

# --- Pemeriksaan port ------------------------------------------------------------
function Get-PortOwners([int]$port) {
    Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue |
        ForEach-Object { Get-CimInstance Win32_Process -Filter "ProcessId=$($_.OwningProcess)" } | Where-Object { $_ }
}
$ports = @()
if (-not $FlutterOnly) { $ports += $BackendPort }
if (-not $BackendOnly) { $ports += $WebPort }
foreach ($port in $ports) {
    $owners = @(Get-PortOwners $port)
    if ($owners.Count -eq 0) { continue }
    $names = ($owners | ForEach-Object { "$($_.Name)#$($_.ProcessId)" }) -join ', '
    if ($RestartExisting -and -not $CheckOnly) {
        foreach ($o in $owners) {
            if ($o.Name -match '^(python|pythonw|dart|flutter|chrome)\.exe$') {
                $parent = if ($o.ParentProcessId) { Get-CimInstance Win32_Process -Filter "ProcessId=$($o.ParentProcessId)" -ErrorAction SilentlyContinue } else { $null }
                Stop-Process -Id $o.ProcessId -Force -ErrorAction SilentlyContinue
                if ($parent -and $parent.Name -match '^pythonw?\.exe$') {
                    Stop-Process -Id $parent.ProcessId -Force -ErrorAction SilentlyContinue
                }
            } else {
                Fail "Port $port dipakai $($o.Name)#$($o.ProcessId) yang bukan python/dart. Hentikan manual."
            }
        }
        $remaining = @()
        for ($i = 0; $i -lt 10; $i++) {
            Start-Sleep -Milliseconds 500
            $remaining = @(Get-PortOwners $port)
            if ($remaining.Count -eq 0) { break }
        }
        if ($remaining.Count -gt 0) {
            $remNames = ($remaining | ForEach-Object { "$($_.Name)#$($_.ProcessId)" }) -join ', '
            Fail "Port $port masih dipakai ($remNames) setelah mencoba menghentikan proses."
        }
    } else {
        Fail "Port $port sudah dipakai ($names). Gunakan -RestartExisting atau hentikan prosesnya."
    }
}

foreach ($w in $warnings) { Write-Host "PERINGATAN: $w" -ForegroundColor Yellow }
if ($errors.Count -gt 0) {
    foreach ($e in $errors) { Write-Host "GAGAL: $e" -ForegroundColor Red }
    exit 1
}
Write-Host 'Konfigurasi dan port OK.' -ForegroundColor Green
if ($CheckOnly) { exit 0 }

# --- Menjalankan server ----------------------------------------------------------
if (-not $FlutterOnly) {
    $clearEnv = 'Remove-Item Env:GEMINI_API_KEY,Env:SUPABASE_URL,Env:SUPABASE_PUBLISHABLE_KEY,Env:CLERK_ISSUER,Env:CLERK_AUTHORIZED_PARTIES,Env:CLERK_AUDIENCE,Env:ARTICOMM_CORS_ORIGINS,Env:OPENALEX_API_KEY,Env:SEMANTIC_SCHOLAR_API_KEY -ErrorAction SilentlyContinue'
    $backendCmd = "Set-Location -LiteralPath '$backendDir'; `$Host.UI.RawUI.WindowTitle='Articomm backend :$BackendPort'; $clearEnv; & '$python' -m uvicorn app.main:app --host 127.0.0.1 --port $BackendPort"
    Start-Process powershell -ArgumentList '-NoExit', '-NoProfile', '-Command', $backendCmd | Out-Null
    $healthy = $false
    for ($i = 0; $i -lt 40 -and -not $healthy; $i++) {
        Start-Sleep -Milliseconds 500
        try { $healthy = (Invoke-RestMethod "http://127.0.0.1:$BackendPort/health" -TimeoutSec 2).status -eq 'ok' } catch { }
    }
    if (-not $healthy) { Write-Host "GAGAL: backend tidak merespons di /health. Lihat jendela backend." -ForegroundColor Red; exit 1 }
    Write-Host "Backend siap: http://127.0.0.1:$BackendPort/health" -ForegroundColor Green
    if (Get-Command adb -ErrorAction SilentlyContinue) {
        try {
            $adbOut = & adb devices 2>$null
            if ($adbOut -match '\tdevice$') {
                & adb reverse "tcp:$BackendPort" "tcp:$BackendPort" 2>$null | Out-Null
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "adb reverse aktif: tcp:$BackendPort -> tcp:$BackendPort" -ForegroundColor Green
                } else {
                    Write-Host "PERINGATAN: gagal memasang adb reverse tcp:$BackendPort." -ForegroundColor Yellow
                }
            }
        } catch {
            Write-Host "PERINGATAN: pemeriksaan adb reverse gagal." -ForegroundColor Yellow
        }
    }
}

if (-not $BackendOnly) {
    $flutterCmd = "Set-Location -LiteralPath '$flutterDir'; `$Host.UI.RawUI.WindowTitle='Articomm Flutter Web :$WebPort'; flutter run -d chrome --web-hostname 127.0.0.1 --web-port $WebPort --dart-define-from-file=dart_defines.json"
    Start-Process powershell -ArgumentList '-NoExit', '-NoProfile', '-Command', $flutterCmd | Out-Null
    Write-Host "Flutter Web dimulai (kompilasi pertama beberapa menit): http://127.0.0.1:$WebPort" -ForegroundColor Green
}
