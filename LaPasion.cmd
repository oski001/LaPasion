
@echo off
setlocal EnableExtensions DisableDelayedExpansion
title La Pasion - File Organizer
color 0A

set "LP_ROOT=%~dp0"
set "LP_SELF=%~f0"

call :FindPowerShell
if defined PS7 goto Launch

cls
echo ==========================================
echo          LA PASION - AUTO SETUP
echo ==========================================
echo.
echo PowerShell 7 is required.
echo.

where winget.exe >nul 2>&1
if errorlevel 1 goto SetupFailed

choice /C YN /M "Install PowerShell 7 automatically"
if errorlevel 2 exit /b 0

echo Installing PowerShell 7...

winget install --id Microsoft.PowerShell --exact --source winget --accept-package-agreements --accept-source-agreements

call :FindPowerShell
if not defined PS7 goto SetupFailed

goto Launch

:FindPowerShell
set "PS7="

for /f "delims=" %%P in ('where pwsh.exe 2^>nul') do (
    if not defined PS7 set "PS7=%%P"
)

if defined PS7 exit /b 0

if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" (
    set "PS7=%ProgramFiles%\PowerShell\7\pwsh.exe"
    exit /b 0
)

if exist "%ProgramW6432%\PowerShell\7\pwsh.exe" (
    set "PS7=%ProgramW6432%\PowerShell\7\pwsh.exe"
    exit /b 0
)

if exist "%LocalAppData%\Microsoft\WindowsApps\pwsh.exe" (
    set "PS7=%LocalAppData%\Microsoft\WindowsApps\pwsh.exe"
    exit /b 0
)

exit /b 1

:SetupFailed
color 0C
echo.
echo Automatic PowerShell 7 setup failed.
echo Install PowerShell manually from:
echo https://github.com/PowerShell/PowerShell/releases
echo.
pause
exit /b 1

:Launch
color 0A

"%PS7%" -NoLogo -NoProfile -Command "$ErrorActionPreference='Stop'; $s=[IO.File]::ReadAllText($env:LP_SELF); & ([scriptblock]::Create(($s -split '(?m)^:POWERSHELL\r?$',2)[1]))"

set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" echo Processing encountered an error.
pause
exit /b %RESULT%

:POWERSHELL

# ==========================================
# LA PASION - CONFIGURATION
# ==========================================

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

$root = $env:LP_ROOT
$self = $env:LP_SELF

$rename = $true
$pattern = '{x}'
$roman = $false
$start = 1
$checkDuplicates = $true
$automaticThreads = $true

try {
    $threads = [Environment]::ProcessorCount
} catch {
    $threads = 0
}

while ($threads -lt 1) {
    $automaticThreads = $false
    $value = Read-Host 'Enter number of worker threads'
    $threads = 0
    [void][int]::TryParse($value, [ref]$threads)
}

# ==========================================
# ASCII ART
# ==========================================

function Show-Logo {
    Clear-Host

    Write-Host @'
 _          ____           _
| |    __ _|  _ \ __ _ ___(_) ___  _ __
| |   / _` | |_) / _` / __| |/ _ \| '_ \
| |__| (_| |  __/ (_| \__ \ | (_) | | | |
|_____\__,_|_|   \__,_|___/_|\___/|_| |_|

         L A   P A S I O N
'@ -ForegroundColor Green

    Write-Host '========================================'
    Write-Host '     MULTITHREADED FILE ORGANIZER'
    Write-Host '========================================'
    Write-Host ''
}

# ==========================================
# ROMAN NUMERAL CONVERTER
# ==========================================

function ConvertTo-Roman {
    param([long]$Number)

    if ($Number -lt 1 -or $Number -gt 3999) {
        throw 'Roman numbers must be between 1 and 3999.'
    }

    $values = @(
        1000,900,500,400,100,90,50,
        40,10,9,5,4,1
    )

    $symbols = @(
        'M','CM','D','CD','C','XC','L',
        'XL','X','IX','V','IV','I'
    )

    $result = [Text.StringBuilder]::new()

    for ($i = 0; $i -lt $values.Count; $i++) {
        while ($Number -ge $values[$i]) {
            [void]$result.Append($symbols[$i])
            $Number -= $values[$i]
        }
    }

    return $result.ToString()
}

# ==========================================
# CUSTOM FILENAME GENERATOR
# ==========================================

function Get-CustomName {
    param(
        [long]$Number,
        [string]$Extension
    )

    $name = [regex]::Replace(
        $pattern,
        '\{x([+-]\d+)?\}',
        {
            param($match)

            $value = $Number

            if ($match.Groups[1].Success) {
                $value += [long]$match.Groups[1].Value
            }

            if ($roman) {
                return ConvertTo-Roman $value
            }

            return $value.ToString()
        }
    )

    if (
        $Extension -and
        $name.EndsWith(
            $Extension,
            [StringComparison]::OrdinalIgnoreCase
        )
    ) {
        $filename = $name
    } else {
        $filename = $name + $Extension
    }

    if (
        [string]::IsNullOrWhiteSpace($filename) -or
        $filename.IndexOfAny(
            [IO.Path]::GetInvalidFileNameChars()
        ) -ge 0 -or
        $filename.EndsWith('.') -or
        $filename.EndsWith(' ') -or
        $filename.Length -gt 255 -or
        $filename -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)'
    ) {
        throw "Invalid filename: $filename"
    }

    return $filename
}

# ==========================================
# INTERACTIVE MENU
# ==========================================

:Menu while ($true) {

    Show-Logo

    $renameStatus = if ($rename) { 'ON' } else { 'OFF' }
    $dupStatus = if ($checkDuplicates) { 'ON' } else { 'OFF' }
    $format = if ($roman) { 'Roman' } else { 'Arabic' }

    $threadStatus = if ($automaticThreads) {
        "AUTO ($threads)"
    } else {
        "$threads (MANUAL)"
    }

    Write-Host "[1] Rename files       : $renameStatus"
    Write-Host "[2] Custom name        : $pattern"
    Write-Host "[3] Number format      : $format"
    Write-Host "[4] Starting number    : $start"
    Write-Host "[5] Duplicate checking : $dupStatus"
    Write-Host "[6] Worker threads     : $threadStatus"
    Write-Host ''
    Write-Host '[S] Start processing' -ForegroundColor Green
    Write-Host '[Q] Exit' -ForegroundColor Red
    Write-Host ''

    if ($rename) {
        try {
            Write-Host 'Filename preview:' -ForegroundColor Cyan

            for ($i = 0; $i -lt 3; $i++) {
                $preview = Get-CustomName ($start + $i) '.mp3'
                Write-Host "  $preview"
            }
        } catch {
            Write-Host $_.Exception.Message -ForegroundColor Red
        }
    } else {
        Write-Host 'Original filenames will be preserved.'
    }

    Write-Host ''

    $choice = Read-Host 'Select an option'

    switch ($choice.ToUpperInvariant()) {

        '1' {
            $rename = -not $rename
        }

        '2' {
            Write-Host ''
            Write-Host 'Examples:'
            Write-Host '  {x}'
            Write-Host '  Music_{x}'
            Write-Host '  File_{x+1}'
            Write-Host '  Track_{x+100}'
            Write-Host ''

            $newPattern = Read-Host 'Enter custom name'

            if ($newPattern -match '\{x([+-]\d+)?\}') {
                $pattern = $newPattern
            } else {
                Write-Host 'Pattern must contain {x} or an offset.' -ForegroundColor Red
                Start-Sleep -Seconds 2
            }
        }

        '3' {
            $roman = -not $roman
        }

        '4' {
            $value = Read-Host 'Enter starting number'
            $parsed = 0

            if (
                [int]::TryParse($value, [ref]$parsed) -and
                $parsed -ge 1
            ) {
                $start = $parsed
            }
        }

        '5' {
            $checkDuplicates = -not $checkDuplicates
        }

        '6' {
            $value = Read-Host 'Enter thread count or AUTO'

            if ($value -eq 'AUTO') {
                try {
                    $detected = [Environment]::ProcessorCount

                    if ($detected -lt 1) {
                        throw 'Detection failed'
                    }

                    $threads = $detected
                    $automaticThreads = $true

                } catch {
                    Write-Host 'Detection failed. Enter threads manually.'
                    Start-Sleep -Seconds 2
                }
            } else {
                $parsed = 0

                if (
                    [int]::TryParse($value, [ref]$parsed) -and
                    $parsed -gt 0
                ) {
                    $threads = $parsed
                    $automaticThreads = $false
                }
            }
        }

        'S' {
            if ($rename) {
                try {
                    $null = Get-CustomName $start '.mp3'
                } catch {
                    Write-Host $_.Exception.Message -ForegroundColor Red
                    Start-Sleep -Seconds 2
                    continue Menu
                }
            }

            break Menu
        }

        'Q' {
            exit 0
        }
    }
}

# ==========================================
# SCAN DIRECTORY
# ==========================================

Show-Logo

$timer = [Diagnostics.Stopwatch]::StartNew()

$files = @(
    Get-ChildItem -LiteralPath $root -File -Force |
    Where-Object {
        $_.FullName -ne $self -and
        -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    }
)

Write-Host "Files found : $($files.Count)"
Write-Host "CPU workers : $threads"
Write-Host ''

if ($files.Count -eq 0) {
    Write-Host 'No files to process.'
    exit 0
}

$groups = @($files | Group-Object Extension)
$records = [Collections.Generic.List[object]]::new()
$categories = [Collections.Generic.List[object]]::new()

# ==========================================
# BUILD FILE INDEX
# ==========================================

foreach ($group in $groups) {

    $ext = ([string]$group.Name).ToLowerInvariant()
    $folder = $ext.TrimStart('.')

    if (-not $folder) {
        $folder = 'no_extension'
    } elseif ($folder -in @('_duplicates','no_extension')) {
        throw "Reserved extension folder: $folder"
    }

    $destination = Join-Path $root $folder

    $categoryRecords = [Collections.Generic.List[object]]::new()

    $categories.Add([PSCustomObject]@{
        Extension = $ext
        Folder = $folder
        Destination = $destination
        Records = $categoryRecords
    })

    foreach ($file in $group.Group) {

        $record = [PSCustomObject]@{
            Path = $file.FullName
            Name = $file.Name
            Extension = $ext
            Size = $file.Length
            Existing = $false
        }

        $records.Add($record)
        $categoryRecords.Add($record)
    }

    if ($checkDuplicates -and
        [IO.Directory]::Exists($destination)) {

        foreach ($file in (
            Get-ChildItem -LiteralPath $destination -File -Force
        )) {

            if ($file.Extension -ne $ext) {
                continue
            }

            if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                continue
            }

            $record = [PSCustomObject]@{
                Path = $file.FullName
                Name = $file.Name
                Extension = $ext
                Size = $file.Length
                Existing = $true
            }

            $records.Add($record)
            $categoryRecords.Add($record)
        }
    }
}

# ==========================================
# OPTIMIZED DUPLICATE FILTERING
# ==========================================

$hashIndex = @{}
$activeWorkers = 0

if ($checkDuplicates) {

    Write-Host 'Filtering files by size...' -ForegroundColor Cyan

    $sizeGroups = @(
        $records | Group-Object -Property Extension, Size
    )

    $candidates = @(
        $sizeGroups |
        Where-Object { $_.Count -gt 1 } |
        ForEach-Object { $_.Group }
    )

    Write-Host "Files requiring hashing: $($candidates.Count)"
    Write-Host "Skipped hash operations: $($records.Count - $candidates.Count)"

    if ($candidates.Count -gt 0) {

        $activeWorkers = [Math]::Min(
            $threads,
            $candidates.Count
        )

        Write-Host "Active hashing workers: $activeWorkers"

        # Avoid parallel startup overhead for small jobs.

        if ($candidates.Count -le 4 -or $activeWorkers -eq 1) {

            Write-Host 'Calculating SHA-256 directly...'
            $activeWorkers = 1

            $hashResults = @(
                foreach ($candidate in $candidates) {

                    try {
                        $result = Get-FileHash `
                            -LiteralPath $candidate.Path `
                            -Algorithm SHA256 `
                            -ErrorAction Stop

                        [PSCustomObject]@{
                            Path = $candidate.Path
                            Hash = $result.Hash
                            Success = $true
                            Error = $null
                        }

                    } catch {

                        [PSCustomObject]@{
                            Path = $candidate.Path
                            Hash = $null
                            Success = $false
                            Error = $_.Exception.Message
                        }
                    }
                }
            )

        } else {

            Write-Host 'Calculating SHA-256 in parallel...'

            # FIX:
            # ErrorAction belongs inside the parallel worker.
            # Do not add it after ThrottleLimit.

            $hashResults = @(
                $candidates | ForEach-Object -Parallel {

                    $ErrorActionPreference = 'Stop'
                    $candidate = $_

                    try {

                        $result = Get-FileHash `
                            -LiteralPath $candidate.Path `
                            -Algorithm SHA256 `
                            -ErrorAction Stop

                        [PSCustomObject]@{
                            Path = $candidate.Path
                            Hash = $result.Hash
                            Success = $true
                            Error = $null
                        }

                    } catch {

                        [PSCustomObject]@{
                            Path = $candidate.Path
                            Hash = $null
                            Success = $false
                            Error = $_.Exception.Message
                        }
                    }

                } -ThrottleLimit $activeWorkers
            )
        }

        # Validate hashing results before moving files.

        $failed = @(
            $hashResults |
            Where-Object { -not $_.Success }
        )

        if ($failed.Count -gt 0) {

            foreach ($failure in $failed) {
                Write-Host "ERROR: $($failure.Path)" -ForegroundColor Red
                Write-Host $failure.Error
            }

            throw 'Hashing failed. No files have been moved.'
        }

        if ($hashResults.Count -ne $candidates.Count) {
            throw 'Hashing incomplete. No files have been moved.'
        }

        foreach ($result in $hashResults) {
            $hashIndex[$result.Path] = $result.Hash
        }
    }
}

# ==========================================
# SORTING AND EXACT DUPLICATE VERIFICATION
# ==========================================

$sortedCount = 0
$duplicateCount = 0
$errorCount = 0

Write-Host ''
Write-Host 'Organizing files...' -ForegroundColor Cyan
Write-Host ''

foreach ($category in $categories) {

    $ext = $category.Extension
    $destination = $category.Destination

    [void][IO.Directory]::CreateDirectory($destination)

    $duplicateFolder = Join-Path `
        (Join-Path $root '_duplicates') `
        $category.Folder

    $seen = @{}
    $number = [long]$start
    $duplicateNumber = 1

    $categoryRecords = $category.Records

    # Index previously categorized files.

    foreach ($file in (
        $categoryRecords |
        Where-Object Existing
    )) {

        if ($hashIndex.ContainsKey($file.Path)) {

            $hash = $hashIndex[$file.Path]

            if (-not $seen.ContainsKey($hash)) {
                $seen[$hash] = [Collections.Generic.List[string]]::new()
            }

            $seen[$hash].Add($file.Path)
        }
    }

    $incoming = @(
        $categoryRecords |
        Where-Object { -not $_.Existing } |
        Sort-Object Name
    )

    foreach ($file in $incoming) {

        try {

            $duplicate = $false
            $hash = $null

            if (
                $checkDuplicates -and
                $hashIndex.ContainsKey($file.Path)
            ) {

                $hash = $hashIndex[$file.Path]

                if ($seen.ContainsKey($hash)) {

                    foreach ($candidate in $seen[$hash]) {

                        # Verify actual binary contents.

                        & fc.exe /b $file.Path $candidate *> $null

                        if ($LASTEXITCODE -eq 0) {
                            $duplicate = $true
                            break
                        }

                        if ($LASTEXITCODE -ne 1) {
                            throw 'Binary comparison failed.'
                        }
                    }
                }
            }

            # ==================================
            # HANDLE DUPLICATES
            # ==================================

            if ($duplicate) {

                [void][IO.Directory]::CreateDirectory(
                    $duplicateFolder
                )

                do {
                    $target = Join-Path $duplicateFolder `
                        ($duplicateNumber.ToString() + $ext)

                    $duplicateNumber++

                } while (Test-Path -LiteralPath $target)

                [IO.File]::Move($file.Path, $target)

                $duplicateCount++

                Write-Host "DUPLICATE: $($file.Name)" `
                    -ForegroundColor Yellow

                continue
            }

            # ==================================
            # GENERATE FILENAME
            # ==================================

            if ($rename) {

                do {

                    $newName = Get-CustomName $number $ext
                    $target = Join-Path $destination $newName
                    $number++

                } while (Test-Path -LiteralPath $target)

            } else {

                $target = Join-Path $destination $file.Name
                $suffix = 1

                $base = [IO.Path]::GetFileNameWithoutExtension(
                    $file.Name
                )

                while (Test-Path -LiteralPath $target) {

                    $newName = "${base}_${suffix}${ext}"
                    $target = Join-Path $destination $newName
                    $suffix++
                }
            }

            # ==================================
            # MOVE FILE WITHOUT OVERWRITING
            # ==================================

            [IO.File]::Move($file.Path, $target)

            if ($hash) {

                if (-not $seen.ContainsKey($hash)) {
                    $seen[$hash] = [Collections.Generic.List[string]]::new()
                }

                $seen[$hash].Add($target)
            }

            $sortedCount++

            $finalName = [IO.Path]::GetFileName($target)

            Write-Host "SORTED: $($file.Name) -> $finalName" `
                -ForegroundColor Green

        } catch {

            $errorCount++

            Write-Host "ERROR: $($file.Name)" -ForegroundColor Red
            Write-Host $_.Exception.Message
        }
    }
}

# ==========================================
# FINAL STATISTICS
# ==========================================

$timer.Stop()

$elapsed = $timer.Elapsed.TotalSeconds

$processed = $sortedCount + $duplicateCount

$rate = if ($elapsed -gt 0) {
    $processed / $elapsed
} else {
    0
}

Write-Host ''
Write-Host '========================================'
Write-Host '         LA PASION - COMPLETE' -ForegroundColor Green
Write-Host '========================================'
Write-Host "Files scanned    : $($files.Count)"
Write-Host "Files indexed    : $($records.Count)"
Write-Host "Files sorted     : $sortedCount"
Write-Host "Duplicates found : $duplicateCount"
Write-Host "Errors           : $errorCount"
Write-Host "CPU threads      : $threads"
Write-Host "Hashing workers  : $activeWorkers"
Write-Host "Time elapsed     : $($elapsed.ToString('F3')) seconds"
Write-Host "Processing speed : $($rate.ToString('F2')) files/sec"
Write-Host '========================================'

if ($errorCount -gt 0) {
    exit 1
}

exit 0
