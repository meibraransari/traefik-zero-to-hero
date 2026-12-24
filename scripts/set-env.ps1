# ==============================================================================
# set-env.ps1 — Sync replaceable values from .env into non-interpolated YAML files
#
# Why this script exists:
#   Docker Compose reads .env automatically for Compose files, but Traefik static
#   configs (traefik.yml), File Provider rules (dynamic*.yml), and Authelia configs
#   do NOT expand $VAR placeholders on their own.
#   Edit ONLY your .env file, then run this script from any chapter folder:
#     ..\..\scripts\set-env.ps1
#   (Or run .\scripts\set-env.ps1 from the repo root to update every chapter with .env.)
# ==============================================================================
$ErrorActionPreference = "Stop"

function Read-EnvMap([string]$EnvPath) {
  $map = @{}
  if (-not (Test-Path $EnvPath)) { return $map }
  foreach ($rawLine in Get-Content $EnvPath -Encoding UTF8) {
    $line = $rawLine.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { continue }
    if ($line.StartsWith("export ")) { $line = $line.Substring(7).TrimStart() }
    $eq = $line.IndexOf("=")
    if ($eq -le 0) { continue }
    $k = $line.Substring(0, $eq).Trim()
    $v = $line.Substring($eq + 1).Trim()
    if (($v.StartsWith('"') -and $v.EndsWith('"')) -or ($v.StartsWith("'") -and $v.EndsWith("'"))) {
      $v = $v.Substring(1, $v.Length - 2)
    }
    $map[$k] = $v
  }
  return $map
}

function Escape-RegexRepl([string]$Value) {
  # Escape '$' as '$$' so .NET [regex]::Replace never treats hashes ($argon2id$v=19...) as group backreferences
  return $Value.Replace('$', '$$')
}

function Apply-ChapterEnv([string]$Dir) {
  $envPath = Join-Path $Dir ".env"
  if (-not (Test-Path $envPath)) { return }
  $envMap = Read-EnvMap $envPath

  # Action 1: Update `email:` inside traefik.yml / traefik-debug.yml / traefik-production-template.yml from ACME_EMAIL
  $acmeEmail = $envMap["ACME_EMAIL"]
  if ($acmeEmail) {
    $safeEmail = Escape-RegexRepl $acmeEmail
    foreach ($tf in @("traefik.yml", "traefik-debug.yml", "traefik-production-template.yml")) {
      $tp = Join-Path $Dir $tf
      if (Test-Path $tp) {
        $content = Get-Content $tp -Raw -Encoding UTF8
        $updated = [regex]::Replace($content, '(?m)^([ \t]*email:[ \t]*)[^\r\n]*', ('${1}' + $safeEmail))
        if ($updated -ne $content -or $content -match '(?m)^[ \t]*email:') {
          [System.IO.File]::WriteAllText($tp, $updated, [System.Text.UTF8Encoding]::new($false))
          Write-Host "  [Updated ACME email] $tf -> $acmeEmail"
          if ($acmeEmail -eq "your-email@example.com" -or $acmeEmail.EndsWith("@example.com")) {
            Write-Host "  [WARN] ACME_EMAIL in $envPath is still '$acmeEmail' (Let's Encrypt rejects @example.com!)" -ForegroundColor Yellow
          }
        }
      }
    }
  }

  # Action 2: Update Host(`sub.<domain>`) & CORS origins in dynamic File Provider YAMLs from MY_DOMAIN
  $myDomain = $envMap["MY_DOMAIN"]
  if ($myDomain) {
    $safeDomain = Escape-RegexRepl $myDomain
    $dynFiles = @()
    $dynFiles += Get-ChildItem -Path $Dir -Filter "dynamic*.yml" -File -ErrorAction SilentlyContinue
    $dynSub = Join-Path $Dir "dynamic_conf"
    if (Test-Path $dynSub) {
      $dynFiles += Get-ChildItem -Path $dynSub -Filter "*.yml" -File -ErrorAction SilentlyContinue
    }
    foreach ($df in $dynFiles) {
      $content = Get-Content $df.FullName -Raw -Encoding UTF8
      $updated = [regex]::Replace($content, 'Host\(`([a-zA-Z0-9_-]+)\.[^`]+`\)', ('Host(`${1}.' + $safeDomain + '`)'))
      $updated = [regex]::Replace($updated, 'https://app\.[^"\r\n]+', ('https://app.' + $safeDomain))
      if ($updated -ne $content) {
        [System.IO.File]::WriteAllText($df.FullName, $updated, [System.Text.UTF8Encoding]::new($false))
        Write-Host "  [Updated MY_DOMAIN] $($df.Name) -> *.$myDomain"
      }
    }
  }

  # Action 3: Update LAN backend URL in dynamic_conf/my-external-app.yml (Chapter 03) from EXTERNAL_BACKEND_URL
  $extUrl = $envMap["EXTERNAL_BACKEND_URL"]
  $extFile = Join-Path $Dir "dynamic_conf\my-external-app.yml"
  if ($extUrl -and (Test-Path $extFile)) {
    $content = Get-Content $extFile -Raw -Encoding UTF8
    $updated = [regex]::Replace($content, '(?m)^([ \t]*-[ \t]*url:[ \t]*)[^\r\n]*', ('${1}"' + (Escape-RegexRepl $extUrl) + '"'))
    [System.IO.File]::WriteAllText($extFile, $updated, [System.Text.UTF8Encoding]::new($false))
    Write-Host "  [Updated EXTERNAL_BACKEND_URL] dynamic_conf/my-external-app.yml -> $extUrl"
  }

  # Action 4: Update Authelia domain, URLs, random secrets, user email & Argon2 hash (Chapter 14) from .env
  $authCfg = Join-Path $Dir "authelia-configuration.yml"
  if (Test-Path $authCfg) {
    $content = Get-Content $authCfg -Raw -Encoding UTF8
    if ($myDomain) {
      $safeDomain = Escape-RegexRepl $myDomain
      $content = [regex]::Replace($content, '"whoami\.[^"]+"', ('"whoami.' + $safeDomain + '"'))
      $content = [regex]::Replace($content, "(?m)^([ \t]*-[ \t]*domain:[ \t]*)'[^']+'", ('${1}' + "'" + $safeDomain + "'"))
      $content = [regex]::Replace($content, "https://auth\.[^'\r\n]+", ('https://auth.' + $safeDomain))
      $content = [regex]::Replace($content, "https://whoami\.[^'\r\n]+", ('https://whoami.' + $safeDomain))
    }
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    foreach ($keyPat in @("jwt_secret", "secret", "encryption_key")) {
      $bytes = New-Object byte[] 24
      $rng.GetBytes($bytes)
      $hex = ($bytes | ForEach-Object { $_.ToString("x2") }) -join ""
      $content = [regex]::Replace($content, "(?m)([ \t]*${keyPat}:[ \t]*)'replace_with_[^']+'", ('${1}' + "'$hex'"))
    }
    [System.IO.File]::WriteAllText($authCfg, $content, [System.Text.UTF8Encoding]::new($false))
    Write-Host "  [Updated Authelia config] authelia-configuration.yml (domain + secrets)"
  }

  $usersCfg = Join-Path $Dir "users_database.yml"
  if (Test-Path $usersCfg) {
    $content = Get-Content $usersCfg -Raw -Encoding UTF8
    $uEmail = $envMap["AUTHELIA_USER_EMAIL"]
    $uHash = $envMap["AUTHELIA_PASSWORD_HASH"]
    if ($uEmail) { $content = [regex]::Replace($content, '(?m)^([ \t]*email:[ \t]*)[^\r\n]*', ('${1}' + (Escape-RegexRepl $uEmail))) }
    if ($uHash) { $content = [regex]::Replace($content, '(?m)^([ \t]*password:[ \t]*)[^\r\n]*', ('${1}"' + (Escape-RegexRepl $uHash) + '"')) }
    [System.IO.File]::WriteAllText($usersCfg, $content, [System.Text.UTF8Encoding]::new($false))
    Write-Host "  [Updated Authelia users] users_database.yml"
  }

  # Action 5: Update CrowdSec LAPI bouncer key in dynamic-crowdsec.yml (Chapter 16) from CROWDSEC_LAPI_KEY
  $csKey = $envMap["CROWDSEC_LAPI_KEY"]
  $csCfg = Join-Path $Dir "dynamic-crowdsec.yml"
  if ($csKey -and (Test-Path $csCfg)) {
    $content = Get-Content $csCfg -Raw -Encoding UTF8
    $updated = [regex]::Replace($content, '(?m)^([ \t]*crowdsecLapiKey:[ \t]*)[^\r\n]*', ('${1}"' + (Escape-RegexRepl $csKey) + '"'))
    [System.IO.File]::WriteAllText($csCfg, $updated, [System.Text.UTF8Encoding]::new($false))
    Write-Host "  [Updated CrowdSec key] dynamic-crowdsec.yml"
  }
}

$targetDir = (Get-Location).Path
$chaptersPath = Join-Path $targetDir "chapters"
if ((Test-Path $chaptersPath) -and (-not (Test-Path (Join-Path $targetDir ".env")))) {
  Write-Host "Applying .env settings across all prepared chapters..."
  Get-ChildItem -Path $chaptersPath -Directory | Sort-Object Name | ForEach-Object {
    if (Test-Path (Join-Path $_.FullName ".env")) {
      Write-Host "-> $($_.Name)"
      Apply-ChapterEnv $_.FullName
    }
  }
} else {
  $envPath = Join-Path $targetDir ".env"
  $exPath = Join-Path $targetDir ".env.example"
  if (-not (Test-Path $envPath)) {
    if (Test-Path $exPath) {
      Copy-Item $exPath $envPath
      Write-Host "Created .env from .env.example in $targetDir"
    } else {
      Write-Error "No .env or .env.example found in $targetDir."
      exit 1
    }
  }
  Write-Host "Applying .env settings in $(Split-Path -Leaf $targetDir)..."
  Apply-ChapterEnv $targetDir
}

Write-Host "Done! Your YAML configs are now synced with .env."
