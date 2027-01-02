# VATRA: pune tot jocul si tot codul intr-un folder gol de pe PC, ales de tine.
# Ruleaza in PowerShell:
#   irm https://raw.githubusercontent.com/seba212021-max/joc-dungeon/main/pc.ps1 | iex
# Nu cere parola sau Apple ID, nu instaleaza nimic si nu scrie peste fisiere existente. Textele sunt fara diacritice ca sa arate bine in orice consola.
# Pentru teste: JOC_FARA_DESCHIDERE=1 nu deschide Explorer, JOC_FOLDER alege folderul fara intrebare, JOC_SURSA schimba adresa de descarcare.

function Copy-JocDungeon {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'   # altfel descarcarea e foarte lenta in PowerShell 5.1
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $repo = 'seba212021-max/joc-dungeon'

    Write-Host ''
    Write-Host '  VATRA: tot jocul si tot codul, intr-un folder' -ForegroundColor DarkYellow
    $folder = $env:JOC_FOLDER
    if (-not $folder) {
        Write-Host '  Trage aici, cu mouse-ul, folderul gol in care vrei jocul, apoi apasa Enter.'
        $folder = Read-Host '  Folder'
    }
    $folder = "$folder".Trim().Trim('"', "'").Trim()
    if (-not $folder) { throw 'Nu ai ales niciun folder. Ruleaza comanda din nou.' }
    if (-not [IO.Path]::IsPathRooted($folder)) { throw "Nu inteleg folderul: $folder" }
    if (Test-Path -LiteralPath $folder -PathType Leaf) { throw 'Ai ales un fisier, nu un folder.' }
    $folder = [IO.Path]::GetFullPath($folder)
    $exista = Test-Path -LiteralPath $folder
    if ($exista -and @(Get-ChildItem -LiteralPath $folder -Force | Where-Object { $_.Name -ne 'desktop.ini' }).Count -gt 0) { throw "Folderul nu e gol: $folder. Alege unul gol, ca sa nu scriu peste fisierele tale." }
    if ($folder.Length -gt 150) { throw 'Calea folderului e prea lunga pentru Windows. Alege un folder mai aproape de radacina, de exemplu C:\Jocuri\Vatra.' }
    try { $liber = ([IO.DriveInfo]([IO.Path]::GetPathRoot($folder))).AvailableFreeSpace } catch { $liber = $null }   # un folder din retea nu spune cat loc are
    if ($null -ne $liber -and $liber -lt 2GB) { throw 'Nu este destul loc pe disc. Elibereaza cel putin 2 GB.' }

    # Totul se pregateste intr-un folder ascuns vecin si se muta la final: daca ceva pica, folderul tau ramane gol.
    $parinte = Split-Path -Parent $folder
    if (-not $parinte) { throw 'Alege un folder, nu un disc intreg.' }
    New-Item -ItemType Directory -Force -Path $parinte | Out-Null
    $lucru = Join-Path $parinte ('.vatra-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    (New-Item -ItemType Directory -Path $lucru).Attributes = 'Directory, Hidden'
    try {
        try {
            Write-Host '  1/4 Caut ultima versiune...'
            $versiune = 'proba'; $sursa = $env:JOC_SURSA; $cod = "$sursa/cod.zip"
            if (-not $sursa) {
                $cerere = [Net.WebRequest]::Create("https://github.com/$repo/releases/latest"); $cerere.AllowAutoRedirect = $false; $cerere.UserAgent = 'vatra'
                $raspuns = $cerere.GetResponse(); $versiune = ($raspuns.Headers['Location'] -split '/')[-1]; $raspuns.Close()
                if ($versiune -notlike 'build-*') { throw 'nu gasesc ultima versiune' }
                $sursa = "https://github.com/$repo/releases/download/$versiune"
                $cod = "https://codeload.github.com/$repo/zip/refs/tags/$versiune"   # exact codul din care s-a facut jocul
            }
            Write-Host "  2/4 Descarc jocul ($versiune, cam 650 MB)..."
            New-Item -ItemType Directory -Path "$lucru\Joc" | Out-Null
            $ipa = "$lucru\Joc\JocDungeon.ipa"
            Invoke-WebRequest -UseBasicParsing -Uri "$sursa/JocDungeon.ipa.sha256" -OutFile "$ipa.sha256"
            Invoke-WebRequest -UseBasicParsing -Uri "$sursa/JocDungeon.ipa" -OutFile $ipa
            Write-Host '  3/4 Descarc codul...'
            Invoke-WebRequest -UseBasicParsing -Uri $cod -OutFile "$lucru\cod.zip"
        } catch {
            throw "Nu am putut descarca jocul. Verifica internetul si incearca din nou. Detalii: $($_.Exception.Message)"
        }

        Write-Host '  4/4 Verific si asez fisierele...'
        $asteptat = ((Get-Content -Raw -LiteralPath "$ipa.sha256").Trim() -split '\s+')[0]
        if ($asteptat -ne (Get-FileHash -Algorithm SHA256 -LiteralPath $ipa).Hash) { throw 'Fisierul descarcat este incomplet sau modificat. Ruleaza comanda din nou.' }
        # codul: arhiva GitHub are totul intr-un folder cu numele proiectului, pe care il redenumim
        [IO.Compression.ZipFile]::ExtractToDirectory("$lucru\cod.zip", "$lucru\cod")
        Move-Item -LiteralPath (Get-ChildItem -LiteralPath "$lucru\cod" -Directory | Select-Object -First 1).FullName -Destination "$lucru\Proiect"
        Remove-Item -Recurse -Force "$lucru\cod", "$lucru\cod.zip"
        # imaginile gata desenate ale ceasului nu stau in cod; sunt in joc, asa ca proiectul le primeste de acolo
        $atlas = "$lucru\Proiect\App\Shared\Ceas\Atlas"; New-Item -ItemType Directory -Force -Path $atlas | Out-Null
        $zip = [IO.Compression.ZipFile]::OpenRead($ipa); $imagini = 0; $ceas = $false
        try {
            foreach ($f in $zip.Entries) {
                if ($f.FullName -like 'Payload/*.app/Watch/*.app/Info.plist') { $ceas = $true }
                if ($f.FullName -match '^Payload/[^/]+\.app/([A-Za-z0-9_-]+\.vatra)$') { [IO.Compression.ZipFileExtensions]::ExtractToFile($f, "$atlas\$($Matches[1])"); $imagini++ }
            }
        } finally { $zip.Dispose() }
        foreach ($c in 'App\Vatra.xcodeproj\project.pbxproj', 'Packages\VatraKit\Package.swift', 'INSTALARE.md') { if (-not (Test-Path -LiteralPath "$lucru\Proiect\$c")) { throw "Codul descarcat nu este complet: lipseste $c." } }
        if (-not $ceas -or $imagini -lt 60) { throw 'Jocul descarcat nu este complet.' }
        Set-Content -Encoding ASCII -LiteralPath "$lucru\Pasii urmatori.url" -Value "[InternetShortcut]`r`nURL=https://github.com/$repo/blob/main/INSTALARE.md"
        Set-Content -Encoding ASCII -LiteralPath "$lucru\CITESTE.txt" -Value @(
            "VATRA, $versiune", '',
            'Joc\JocDungeon.ipa   jocul pentru iPhone, cu aplicatia de Apple Watch inauntru',
            'Proiect\             tot codul din care e facut, cu imaginile ceasului',
            'Proiect\INTEGRARE.md cum il pui intr-o aplicatie cu mai multe jocuri',
            'Pasii urmatori       ghidul intreg de instalare, pe internet (si in Proiect\INSTALARE.md)', '',
            'INSTALAREA PE IPHONE SI PE CEAS, PE SCURT',
            '1. Instaleaza Apple Devices din Microsoft Store.',
            '2. Descarca watchbridge-windows.zip de la https://github.com/AdminZachary/WatchBridge/releases/latest si porneste WatchBridge.exe.',
            '   Este un program neoficial, facut de altcineva. Cu ceasul nostru nu a putut fi incercat.',
            '3. Leaga iPhone-ul prin cablu. Porneste Wi-Fi pe iPhone si pe ceas. Pune ceasul pe incarcator, deblocat, langa iPhone.',
            '4. In program: alege iPhone-ul, asociaza ceasul, cere Developer Mode. Pe ceas: Settings > Privacy & Security > Developer Mode, apoi repornire.',
            '5. In program: Check again, conecteaza-te cu Apple ID-ul tau, alege Joc\JocDungeon.ipa si instaleaza.',
            '   Pe ceas se copiaza 334 MB: cateva minute prin Wi-Fi, cam 25 de minute prin Bluetooth.',
            '6. Pe iPhone: Settings > General > VPN & Device Management > Apple ID-ul tau > Trust, apoi porneste Developer Mode si acolo.',
            'Cu un Apple ID gratuit, jocul merge 7 zile; apoi repeti pasul 5 peste cel vechi, fara sa-l stergi.', '',
            'Jocul ruleaza pe iPhone si pe Apple Watch, nu pe Windows.')

        New-Item -ItemType Directory -Force -Path $folder | Out-Null
        Get-ChildItem -LiteralPath $lucru -Force | ForEach-Object { Move-Item -LiteralPath $_.FullName -Destination $folder }
        Write-Host ''
        Write-Host "  Gata. Tot jocul si tot codul sunt in: $folder" -ForegroundColor Green
        Write-Host ''
        if (-not $env:JOC_FARA_DESCHIDERE) { Invoke-Item -LiteralPath $folder }
    } finally {
        Remove-Item -Recurse -Force -LiteralPath $lucru -ErrorAction SilentlyContinue
    }
}

try { Copy-JocDungeon } catch {
    Write-Host ''
    Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ''
    if ($env:JOC_FARA_DESCHIDERE) { throw }   # in teste, eroarea trebuie sa se vada
}
