# VATRA: descarca ultimul build reusit in folderul "JocDungeon" de pe Desktop si il deschide.
# Ruleaza in PowerShell:
#   irm https://raw.githubusercontent.com/seba212021-max/joc-dungeon/main/install.ps1 | iex
# Nu cere parola sau Apple ID si nu instaleaza nimic pe PC. Textele sunt fara diacritice ca sa arate bine in orice consola.
# Pentru teste: JOC_FARA_DESCHIDERE=1 nu deschide Explorer, JOC_FOLDER schimba destinatia, JOC_SURSA schimba adresa de descarcare.

function Install-JocDungeon {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'   # altfel descarcarea e foarte lenta in PowerShell 5.1
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $repo = 'seba212021-max/joc-dungeon'
    $sursa = if ($env:JOC_SURSA) { $env:JOC_SURSA } else { "https://github.com/$repo/releases/latest/download" }
    $folder = if ($env:JOC_FOLDER) { $env:JOC_FOLDER } else { Join-Path ([Environment]::GetFolderPath('Desktop')) 'JocDungeon' }
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('joc-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $temp | Out-Null
    try {
        Write-Host ''
        Write-Host '  VATRA: Jarul din Adanc' -ForegroundColor DarkYellow
        Write-Host '  1/3 Descarc ultimul build...'
        $ipa = Join-Path $temp 'JocDungeon.ipa'
        $suma = Join-Path $temp 'JocDungeon.ipa.sha256'
        try {
            Invoke-WebRequest -UseBasicParsing -Uri "$sursa/JocDungeon.ipa" -OutFile $ipa
            Invoke-WebRequest -UseBasicParsing -Uri "$sursa/JocDungeon.ipa.sha256" -OutFile $suma
        } catch {
            throw "Nu am putut descarca jocul. Verifica internetul si incearca din nou. Detalii: $($_.Exception.Message)"
        }

        Write-Host '  2/3 Verific fisierul...'
        $asteptat = ((Get-Content -Raw $suma).Trim() -split '\s+')[0]
        $gasit = (Get-FileHash -Algorithm SHA256 -Path $ipa).Hash
        if ($asteptat -ne $gasit) { throw 'Fisierul descarcat este incomplet sau modificat. Ruleaza comanda din nou.' }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($ipa)
        try { $areCeas = @($zip.Entries | Where-Object { $_.FullName -like 'Payload/*.app/Watch/*.app/Info.plist' }).Count -gt 0 } finally { $zip.Dispose() }
        if (-not $areCeas) { throw 'Fisierul descarcat nu contine aplicatia de ceas.' }

        Write-Host '  3/3 Copiez in folderul JocDungeon...'
        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        Copy-Item -Force $ipa (Join-Path $folder 'JocDungeon.ipa')
        $link = "https://github.com/$repo/blob/main/INSTALARE.md"
        Set-Content -Encoding ASCII -Path (Join-Path $folder 'Pasii urmatori.url') -Value "[InternetShortcut]`r`nURL=$link"

        Write-Host ''
        Write-Host "  Gata. Jocul (iPhone + Apple Watch) este in: $folder" -ForegroundColor Green
        Write-Host '  Mai departe: deschide "Pasii urmatori" din acel folder.'
        Write-Host ''
        if (-not $env:JOC_FARA_DESCHIDERE) { Invoke-Item $folder }
    } finally {
        Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue
    }
}

try { Install-JocDungeon } catch {
    Write-Host ''
    Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ''
    if ($env:JOC_FARA_DESCHIDERE) { throw }   # in teste, eroarea trebuie sa se vada
}
