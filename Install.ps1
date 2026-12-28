param([switch]$ElevatedChild)
# Detective Barbie Compatibility Project - original English Windows CD
# No game files or third-party binaries are distributed with this script.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2
$original = 'B56D1981369DC3166A710927E5673C807D25858BD33CCD0C6F04D7A329548BF3'
$patched = '743484903C2B129F28269F7E53FBD0923FF50956EA91BA3B7F76D64F9CF5D530'
$root = $PSScriptRoot
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    try {
        $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -ElevatedChild') -Wait -PassThru
        exit $p.ExitCode
    } catch { Write-Host "Administrator approval is needed to configure the game installation registry."; exit 1 }
}
# Copy-Item preserves source attributes on Windows, including CD ReadOnly.
# Always normalize the destination AFTER the final copy; never change the media.
function Set-InstalledFileWritable([string]$path) {
    $file = Get-Item -LiteralPath $path -Force
    if ($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Expected an ordinary installed file: $path"
    }
    if ($file.IsReadOnly) {
        $file.IsReadOnly = $false
        if ((Get-Item -LiteralPath $path -Force).IsReadOnly) {
            throw "Could not clear the read-only attribute: $path"
        }
    }
}
function Copy-WritableInstalledFile([string]$source, [string]$destination) {
    try {
        if (Test-Path -LiteralPath $destination) { Set-InstalledFileWritable $destination }
        Copy-Item -LiteralPath $source -Destination $destination -Force
        Set-InstalledFileWritable $destination
    } catch {
        throw "Could not copy or make the installed file writable: $destination. Check folder permissions and close programs using the file. Original error: $($_.Exception.Message)"
    }
}
function Install-VerifiedExecutable([string]$source, [string]$exe, [string]$backupFile, [string]$originalHash, [string]$patchedHash, [hashtable[]]$edits) {
    # Do not overwrite an earlier pristine backup.
    if (Test-Path -LiteralPath $backupFile) { throw "Original executable backup already exists: $backupFile" }
    Copy-WritableInstalledFile $source $exe
    if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $originalHash) { throw 'Copied executable failed verification.' }
    Copy-Item -LiteralPath $exe -Destination $backupFile
    if ((Get-FileHash -LiteralPath $backupFile -Algorithm SHA256).Hash -ne $originalHash) { throw 'Original executable backup failed verification.' }
    Write-Host "Pristine executable backup verified: $backupFile"
    $bytes = [IO.File]::ReadAllBytes($exe)
    foreach ($edit in $edits) {
        if ($edit.Offset -lt 0 -or $edit.Before.Length -ne $edit.After.Length -or $edit.Offset + $edit.Before.Length -gt $bytes.Length) {
            throw 'Patch instruction range is invalid.'
        }
        for ($i=0; $i -lt $edit.Before.Length; $i++) {
            if ($bytes[$edit.Offset+$i] -ne $edit.Before[$i]) { throw 'Original instruction verification failed.' }
            $bytes[$edit.Offset+$i] = $edit.After[$i]
        }
    }
    Write-VerifiedExecutableBytes $exe $backupFile $bytes $originalHash $patchedHash
}
function Write-VerifiedExecutableBytes([string]$exe, [string]$backupFile, [byte[]]$bytes, [string]$originalHash, [string]$patchedHash) {
    # Verify the complete proposed result before modifying the installed file.
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $resultHash = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','') }
    finally { $sha.Dispose() }
    if ($resultHash -ne $patchedHash) { throw 'Proposed patched executable failed verification; disk file left pristine.' }


    $stream = $null
    try {
        Set-InstalledFileWritable $exe
        # Open exclusively: detects denied access/locks without truncating the file.
        # Keep the same handle for the write, avoiding a separate check/write race.
        $stream = [IO.File]::Open($exe,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        # Recheck the original on this handle before writing.
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $currentHash = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
        finally { $sha.Dispose() }
        if ($currentHash -ne $originalHash) { throw 'Installed executable changed before patching; no patch written.' }
        $stream.Position = 0
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush()
    } catch {
        $cause = $_.Exception
        while ($cause.InnerException) { $cause = $cause.InnerException }
        $code = '0x{0:X8}' -f $cause.HResult
        throw "Could not patch installed executable: $exe. Close the game and other programs using the file, check destination permissions and security software protection history. Verified original backup: $backupFile. Error ($code): $($cause.Message)"
    } finally {
        if ($stream) { $stream.Dispose() }
    }
    if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $patchedHash) { throw 'Patched executable failed verification.' }
    Write-Host 'Patched executable SHA-256 verified.'
}
function Is-OriginalDisc([string]$path) {
    $exe = Join-Path $path 'BDETECT.EXE'
    if (!(Test-Path -LiteralPath $exe -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $path 'DATA') -PathType Container) -or !(Test-Path -LiteralPath (Join-Path $path 'AUDIO') -PathType Container)) { return $false }
    return (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -eq $original
}
function Is-X86([string]$path) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    $b = [IO.File]::ReadAllBytes($path)
    if ($b.Length -lt 64 -or $b[0] -ne 77 -or $b[1] -ne 90) { return $false }
    $o = [BitConverter]::ToInt32($b,60)
    return ($o -ge 0 -and $o -le ($b.Length-6) -and [BitConverter]::ToUInt32($b,$o) -eq 0x4550 -and [BitConverter]::ToUInt16($b,$o+4) -eq 0x14c)
}
function Find-Wrapper([string]$path) {
    if (!(Test-Path -LiteralPath $path -PathType Container)) { return }
    $draw = @(Get-ChildItem -LiteralPath $path -Recurse -File -Filter 'DDraw.dll' -ErrorAction SilentlyContinue)
    foreach ($f in $draw) {
        $imm = Join-Path $f.DirectoryName 'D3DImm.dll'
        # CHPE ARM64 hybrid DLLs can advertise IMAGE_FILE_MACHINE_I386 too.
        # Require the ordinary MS/x86 folder and observed 2.87.6 sizes.
        if ($f.Directory.Name -ine 'x86') { continue }
        if ($f.Length -ne 256000) { continue }
        if (!(Test-Path -LiteralPath $imm -PathType Leaf)) { continue }
        if ((Get-Item -LiteralPath $imm).Length -ne 208384) { continue }
        if ((Is-X86 $f.FullName) -and (Is-X86 $imm)) {
            $cpl = @(Get-ChildItem -LiteralPath $path -Recurse -File -Filter 'dgVoodooCpl.exe' -ErrorAction SilentlyContinue | Select-Object -First 1)
            return [pscustomobject]@{ DDraw=$f.FullName; D3DImm=$imm; Cpl=$(if ($cpl.Count) {$cpl[0].FullName} else {$null}) }
        }
    }
}
# Extract only a single ISO from a user-supplied ZIP, to a fixed filename.
# Keep it on disk for future use; do not remove the original ZIP.
$download = Join-Path $env:USERPROFILE 'Downloads'
$script:mountedByInstaller = $null
$script:importedIso = $null
function Resolve-GameMedia([string]$path) {
    $path = (Resolve-Path -LiteralPath $path).Path
    if (Test-Path -LiteralPath $path -PathType Container) {
        if (Is-OriginalDisc $path) { return $path }
        throw 'The folder is not the supported original disc.'
    }
    if ([IO.Path]::GetExtension($path) -ieq '.zip') {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($path)
        try {
            $isos = @($zip.Entries | Where-Object { $_.Name -and [IO.Path]::GetExtension($_.Name) -ieq '.iso' })
            if ($isos.Count -ne 1) { throw 'Expected exactly one ISO inside the game ZIP. Extract your original media manually if it uses a different format.' }
            $media = Join-Path $download ('Detective-Barbie-Media-' + [guid]::NewGuid().ToString('N').Substring(0,8))
            New-Item -ItemType Directory -Path $media -Force | Out-Null
            $iso = Join-Path $media 'Detective-Barbie.iso'
            Write-Host "Extracting original ISO to $iso (the ZIP will be retained)..."
            [IO.Compression.ZipFileExtensions]::ExtractToFile($isos[0],$iso,$false)
            $script:importedIso = $iso
        } finally { $zip.Dispose() }
        $path = $iso
    }
    if ([IO.Path]::GetExtension($path) -ine '.iso') { throw 'Choose the original ISO, a ZIP containing one ISO, or a disc folder.' }
    Write-Host "Mounting $path..."
    $image = Get-DiskImage -ImagePath $path -ErrorAction SilentlyContinue
    if (!$image -or !$image.Attached) {
        $image = Mount-DiskImage -ImagePath $path -PassThru
        $script:mountedByInstaller = $path
    }
    for ($attempt=0; $attempt -lt 20; $attempt++) {
        $volumes = @($image | Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })
        foreach ($volume in $volumes) {
            $candidate = [string]$volume.DriveLetter + ':\'
            if (Is-OriginalDisc $candidate) { return $candidate }
        }
        Start-Sleep -Milliseconds 500
    }
    if ($script:mountedByInstaller -eq $path) {
        Dismount-DiskImage -ImagePath $path -ErrorAction SilentlyContinue | Out-Null
        $script:mountedByInstaller = $null
    }
    throw 'The mounted image does not contain the supported English original executable and game folders.'
}
function Find-GameMedia {
    $found = @()
    foreach ($folder in @($download,$root)) {
        if (Test-Path -LiteralPath $folder -PathType Container) {
            $found += @(Get-ChildItem -LiteralPath $folder -File | Where-Object {
                ($_.Extension -in @('.iso','.zip')) -and
                ($_.BaseName -match '(?i)detective[-_ .]*barbie.*carnival.*caper|^detectv1[_-]1$') -and
                ($_.BaseName -notmatch '(?i)compatibility')
            })
            $found += @(Get-ChildItem -LiteralPath $folder -Directory -Filter 'Detective-Barbie-Media-*' | ForEach-Object {
                Get-ChildItem -LiteralPath $_.FullName -File -Filter 'Detective-Barbie.iso'
            })
        }
    }
    return @($found | Sort-Object @{Expression={if ($_.Extension -ieq '.iso') {0} else {1}}}, @{Expression='LastWriteTime';Descending=$true} | Select-Object -Unique)
}
$work = $null
$dest = $null
$previousFolder = $null
$mode = "Fresh"
$destinationCreated = $false
$reg = $null
$key = $null
$registryChanged = $false
$keyCreated = $false
$oldValues = @()
$subkey = 'SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\bdetect.exe'
try {
    Write-Host 'Detective Barbie Compatibility Project - 0.1.4-beta' -ForegroundColor Cyan
    $discs = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'CDRom' -and $_.IsReady } | ForEach-Object { if (Is-OriginalDisc $_.RootDirectory.FullName) { $_.RootDirectory.FullName } })
    $disc = $null
    if ($discs.Count -eq 1) { $disc = $discs[0] }
    elseif ($discs.Count -gt 1) { $disc = $discs[0]; Write-Host "Multiple verified discs mounted; using $disc" }
    else {
        $mediaFiles = @(Find-GameMedia)
        foreach ($mediaFile in $mediaFiles) {
            Write-Host "Found original-media candidate: $($mediaFile.FullName)"
            try { $disc = Resolve-GameMedia $mediaFile.FullName }
            catch { Write-Warning $_.Exception.Message }
            if ($disc) { break }
        }
        while (!$disc) {
            Write-Host 'No supported mounted game CD was found. You can leave your original game ZIP or ISO in Downloads.'
            $manual = (Read-Host 'Enter an original game ZIP, ISO, or disc folder (blank cancels)').Trim().Trim('"')
            if (!$manual) { throw 'Original media not supplied.' }
            if ($manual -match '^[A-Za-z]:$') { $manual += '\' }
            try { $disc = Resolve-GameMedia $manual }
            catch { Write-Warning $_.Exception.Message }
        }
    }
    Write-Host "Original game verified: $disc"
    $work = Join-Path ([IO.Path]::GetTempPath()) ('Barbie-Compatibility-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work | Out-Null
    $wrapper = $null
    $candidates = @()
    foreach ($folder in @($root,$download)) {
        if (Test-Path -LiteralPath $folder -PathType Container) {
            $candidates += @(Get-ChildItem -LiteralPath $folder -Force | Where-Object { $_.Name -match '(?i)^dgVoodoo2[_ -]?87[_ .-]?6(?:\b|_|\.|\s)' -and ($_.PSIsContainer -or $_.Extension -eq '.zip') })
        }
    }
    # Standard upstream filename has a 2 followed by an underscore and 87_6.
    foreach ($item in $candidates) {
        if ($item.PSIsContainer) { $wrapper = Find-Wrapper $item.FullName }
        else {
            $unzip = Join-Path $work ([guid]::NewGuid().ToString('N'))
            Expand-Archive -LiteralPath $item.FullName -DestinationPath $unzip
            $wrapper = Find-Wrapper $unzip
        }
        if ($wrapper) { Write-Host "Graphics wrapper found: $($item.FullName)"; break }
    }
    while (!$wrapper) {
        Write-Host 'Download the regular-use dgVoodoo2 2.87.6 ZIP from https://github.com/dege-diosg/dgVoodoo2/releases/tag/2.87.6'
        $inputPath = (Read-Host 'Enter the downloaded ZIP or extracted dgVoodoo folder (blank cancels)').Trim().Trim('"')
        if (!$inputPath) { throw 'Graphics dependency not supplied.' }
        if (Test-Path -LiteralPath $inputPath -PathType Leaf) {
            if ([IO.Path]::GetExtension($inputPath) -ne '.zip') { Write-Host 'Select a ZIP or extracted folder.'; continue }
            $unzip = Join-Path $work ([guid]::NewGuid().ToString('N'))
            Expand-Archive -LiteralPath $inputPath -DestinationPath $unzip
            $wrapper = Find-Wrapper $unzip
        } else { $wrapper = Find-Wrapper $inputPath }
        if (!$wrapper) { Write-Host 'Expected regular MS/x86 dgVoodoo2 2.87.6 DLLs not found (DDraw 256000 bytes, D3DImm 208384 bytes). Do not use arm64_chpe_x86.' }
    }
    $default = Join-Path $env:LOCALAPPDATA 'Detective Barbie'
    $answer = (Read-Host "Installation folder (Enter for $default)").Trim().Trim('"')
    if (!$answer) { $answer = $default }
    if (![IO.Path]::IsPathRooted($answer)) { throw 'Specify an absolute game folder.' }
    $dest = [IO.Path]::GetFullPath($answer).TrimEnd('\')
    if ($dest -eq [IO.Path]::GetPathRoot($dest).TrimEnd('\')) { throw 'Choose a game subfolder, not a drive root.' }
    $sourceFull = [IO.Path]::GetFullPath($disc).TrimEnd('\') + '\'
    $destinationFull = $dest + '\'
    $installerFull = [IO.Path]::GetFullPath($root).TrimEnd('\') + '\'
    if ($destinationFull.StartsWith($sourceFull,[StringComparison]::OrdinalIgnoreCase) -or $sourceFull.StartsWith($destinationFull,[StringComparison]::OrdinalIgnoreCase) -or $installerFull.StartsWith($destinationFull,[StringComparison]::OrdinalIgnoreCase)) { throw 'Destination cannot overlap the game source or installer folder.' }
    if ($dest.Length -gt 150) { throw 'Choose a shorter path for this legacy game.' }
    if (Test-Path -LiteralPath $dest) {
        if (!(Test-Path -LiteralPath $dest -PathType Container)) { throw 'Destination is not a folder.' }
        $installed = Get-Item -LiteralPath $dest -Force
        if ($installed.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Destination must not be a junction or symbolic link.' }
        $recognized = $false
        foreach ($check in @((Join-Path $dest 'BDETECT.EXE'),(Join-Path $dest 'CompatibilityBackup\BDETECT.EXE.original'))) {
            if (Test-Path -LiteralPath $check -PathType Leaf) {
                if ((Get-FileHash -LiteralPath $check).Hash -in @($original,$patched)) { $recognized = $true }
            }
        }
        if (!$recognized) { throw 'Existing folder is not a recognized game installation. Choose a different folder; nothing has been changed.' }
        Write-Host "Existing game installation: $dest" -ForegroundColor Cyan
        Write-Host '  1. Repair / Update (keep saves and graphics settings)'
        Write-Host '  2. Fresh Install (move the entire old folder to a backup)'
        Write-Host '  3. Cancel'
        $selection = Read-Host 'Choose 1, 2 or 3 [1]'
        switch ($selection) {
            '' { $mode = 'Repair' }
            '1' { $mode = 'Repair' }
            '2' { $mode = 'Fresh' }
            '3' { throw 'Cancelled. Existing installation unchanged.' }
            default { throw 'Invalid selection. Existing installation unchanged.' }
        }
    }
    $full = $false; $mark = $false
    if ($mode -ne 'Repair' -or !(Test-Path -LiteralPath (Join-Path $dest 'dgVoodoo.conf') -PathType Leaf)) {
        $full = ((Read-Host 'Display mode: W for windowed (recommended), F for fullscreen [W]') -eq 'F')
        $mark = ((Read-Host 'Show dgVoodoo watermark? Y or N [N]') -eq 'Y')
    }
    Write-Host "$mode installation: $dest"
    if ($mode -eq 'Repair') { Write-Host 'Keep existing files, restore missing original files, replace compatibility binaries, preserve saves and graphics settings.' }
    else { Write-Host 'Copy original files and initialize empty save slots. Any existing installation will be moved intact to a dated backup.' }
    if ((Read-Host 'Proceed? Type YES') -ne 'YES') { throw 'Cancelled.' }
    if (Get-Process -Name 'BDETECT' -ErrorAction SilentlyContinue) { throw 'Close the game before installing or repairing.' }
    if (Test-Path -LiteralPath $dest) {
        $candidateBackup = $dest + '-Backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0,6)
        [IO.Directory]::Move($dest,$candidateBackup)
        $previousFolder = $candidateBackup
        Write-Host "Previous installation preserved: $previousFolder"
    }
    New-Item -ItemType Directory -Path $dest | Out-Null
    $destinationCreated = $true
    if ($mode -eq 'Repair') {
        & robocopy.exe $previousFolder $dest /E /R:1 /W:1 /XJ /NFL /NDL /NJH /NP
        if ($LASTEXITCODE -ge 8) { throw "Existing installation copy failed (robocopy exit $LASTEXITCODE)." }
        # Restore missing original files only, preserving all existing user data.
        & robocopy.exe $disc $dest /E /R:1 /W:1 /XD DIRECTX /XJ /XC /XN /XO /NFL /NDL /NJH /NP
    } else {
        & robocopy.exe $disc $dest /E /R:1 /W:1 /XD DIRECTX /XJ /NFL /NDL /NJH /NP
    }
    if ($LASTEXITCODE -ge 8) { throw "Disc copy failed (robocopy exit $LASTEXITCODE)." }
    Get-ChildItem -LiteralPath $dest -Recurse -File -Force | ForEach-Object { if ($_.IsReadOnly) { Set-InstalledFileWritable $_.FullName } }
    $exe = Join-Path $dest 'BDETECT.EXE'
    $backup = Join-Path $dest 'CompatibilityBackup'
    if ($mode -eq 'Repair' -and (Test-Path -LiteralPath $backup)) {
        $backup = Join-Path $backup ('Repair-' + [guid]::NewGuid().ToString('N').Substring(0,8))
    }
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    $edits = @(
        @{ Offset=0x529B1; Before=[byte[]](0x53,0x53); After=[byte[]](0xEB,0x25) },
        @{ Offset=0x27DFF; Before=[byte[]](0x66,0x9C,0x66,0x58,0x66,0x8B,0xC8); After=[byte[]](0xE9,0x85,0,0,0,0x90,0x90) },
        @{ Offset=0x373F0; Before=[byte[]](0x83,0xEC,0x44); After=[byte[]](0x33,0xC0,0xC3) }
    )
    # Use pristine media even if repair found an already-patched executable.
    Install-VerifiedExecutable (Join-Path $disc 'BDETECT.EXE') $exe (Join-Path $backup 'BDETECT.EXE.original') $original $patched $edits
    $count = 0
    Get-ChildItem -LiteralPath $dest -File | Where-Object {
        $_.Name -match '^(GAMEHIST\.ORY|CURRENT\.AR[123]|SAVGAME\d+\.AR[123])$' -and $_.Length -eq 30 -and
        [IO.File]::ReadAllText($_.FullName) -ceq 'Testing testing testing bc....'
    } | ForEach-Object { Move-Item -LiteralPath $_.FullName -Destination (Join-Path $backup ($_.Name+'.placeholder')); $count++ }
    Write-Host "Removed $count exact CD placeholders from active use."
    Write-Host "Using regular x86 wrapper: $($wrapper.DDraw)"
    Copy-WritableInstalledFile $wrapper.DDraw (Join-Path $dest 'DDraw.dll')
    Copy-WritableInstalledFile $wrapper.D3DImm (Join-Path $dest 'D3DImm.dll')
    if ($wrapper.Cpl) { Copy-WritableInstalledFile $wrapper.Cpl (Join-Path $dest 'dgVoodooCpl.exe') }
    if ((Get-Item -LiteralPath (Join-Path $dest 'DDraw.dll')).Length -ne 256000 -or (Get-Item -LiteralPath (Join-Path $dest 'D3DImm.dll')).Length -ne 208384) { throw 'Installed graphics libraries failed the final size check.' }
    if ($mode -ne 'Repair' -or !(Test-Path -LiteralPath (Join-Path $dest 'dgVoodoo.conf') -PathType Leaf)) {
        $config = Get-Content -LiteralPath (Join-Path $root 'dgVoodoo.conf.template') -Raw
        $config = $config.Replace('@FULLSCREEN@', $full.ToString().ToLowerInvariant()).Replace('@WATERMARK@', $mark.ToString().ToLowerInvariant())
        [IO.File]::WriteAllText((Join-Path $dest 'dgVoodoo.conf'),$config,[Text.Encoding]::ASCII)
    } else { Write-Host 'Existing graphics configuration preserved.' }
    $reg = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine,[Microsoft.Win32.RegistryView]::Registry32)
    $key = $reg.OpenSubKey($subkey,$true)
    if (!$key) { $key = $reg.CreateSubKey($subkey); $keyCreated = $true }
    foreach ($name in @('Path','')) {
        if ($key.GetValueNames() -contains $name) { $oldValues += [pscustomobject]@{Name=$name; Value=$key.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); Kind=$key.GetValueKind($name).ToString()} }
    }
    [pscustomobject]@{Key=$subkey; Created=$keyCreated; Values=$oldValues} | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $backup 'registry-before.json') -Encoding UTF8
    $registryChanged = $true
    $key.SetValue('Path',$dest,[Microsoft.Win32.RegistryValueKind]::String)
    $key.SetValue('',$exe,[Microsoft.Win32.RegistryValueKind]::String)
    $desktop = [Environment]::GetFolderPath('Desktop')
    $shortcut = Join-Path $desktop 'Detective Barbie - Compatibility.lnk'
    $shell = New-Object -ComObject WScript.Shell
    if (Test-Path -LiteralPath $shortcut) {
        $oldLink = $shell.CreateShortcut($shortcut)
        if ($oldLink.TargetPath -ine $exe) {
            $shortcut = Join-Path $desktop ('Detective Barbie - Compatibility ' + [guid]::NewGuid().ToString('N').Substring(0,6) + '.lnk')
        }
    }
    $lnk = $shell.CreateShortcut($shortcut)
    $lnk.TargetPath = $exe; $lnk.WorkingDirectory = $dest; $lnk.IconLocation = "$exe,0"; $lnk.Save()
    Write-Host "Installed and verified: $dest" -ForegroundColor Green
    Write-Host "Shortcut: $shortcut"
    if ($previousFolder) { Write-Host "Previous files retained at: $previousFolder" }
    Write-Host 'Launch the desktop shortcut. Keep your original disc available for testing.'
    if ($script:mountedByInstaller) { Write-Host "Original ISO remains mounted for play: $script:mountedByInstaller" }
    if ($script:importedIso) { Write-Host "Extracted ISO is retained at: $script:importedIso" }
    if ($ElevatedChild) { Read-Host 'Press Enter to close this window' | Out-Null }
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    if ($registryChanged -and $key) {
        try {
            foreach ($name in @('Path','')) { $key.DeleteValue($name,$false) }
            foreach ($v in $oldValues) { $key.SetValue($v.Name,$v.Value,[Microsoft.Win32.RegistryValueKind]$v.Kind) }
            if ($keyCreated) { $key.Close(); $key=$null; $reg.DeleteSubKey($subkey,$false) }
            Write-Host 'Registry rolled back.'
        } catch { Write-Warning 'Automatic registry rollback failed; consult the backup JSON before retrying.' }
    }
    if ($script:mountedByInstaller) {
        Dismount-DiskImage -ImagePath $script:mountedByInstaller -ErrorAction SilentlyContinue | Out-Null
    }
    if ($previousFolder) {
        try {
            if ($destinationCreated -and (Test-Path -LiteralPath $dest)) {
                $failed = $dest + '-Failed-' + [guid]::NewGuid().ToString('N').Substring(0,8)
                [IO.Directory]::Move($dest,$failed)
                Write-Host "Partial replacement retained: $failed"
            }
            [IO.Directory]::Move($previousFolder,$dest)
            Write-Host 'Previous installation restored.'
        } catch { Write-Warning "Automatic folder rollback failed. Your original files remain at $previousFolder." }
    } elseif ($destinationCreated -and $dest -and (Test-Path -LiteralPath $dest)) { Write-Host "Partial folder retained for inspection: $dest" }
    if ($ElevatedChild) { Read-Host 'Press Enter to close this window' | Out-Null }
    exit 1
} finally {
    if ($key) { $key.Close() }
    if ($reg) { $reg.Close() }
    if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
