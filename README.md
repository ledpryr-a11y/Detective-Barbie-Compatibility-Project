# Detective Barbie Compatibility Project
**0.1.4-beta — December 2026 — issue #1 hotfix / Windows test candidate**

An unofficial compatibility installer for the English Windows release of Detective Barbie in The Mystery of the Carnival Caper (1998). This project does not include the game or third-party graphics binaries. Supply your own legally obtained original game disc/image.

## Required files

| Dependency | Where to find it |
| --- | --- |
| Original English Windows game disc or ISO | [My Abandonware — game listing](https://www.myabandonware.com/game/detective-barbie-in-the-mystery-of-the-carnival-caper-mog) (reference for the edition used in testing; supply media you are authorized to use) |
| dgVoodoo2 2.87.6 | [Official GitHub release](https://github.com/dege-diosg/dgVoodoo2/releases/tag/2.87.6), regular-use `dgVoodoo2_87_6.zip` |
| Compatibility installer | [Download v0.1.4-beta](https://github.com/ledpryr-a11y/Detective-Barbie-Compatibility-Project/raw/refs/heads/main/Detective-Barbie-Compatibility-v0.1.4-beta.zip) |

Leave the game ZIP/ISO and dgVoodoo2 ZIP in Downloads. The compatibility installer ZIP itself must be extracted before running. Neither original game files nor dgVoodoo2 binaries are included.

## Quick start
1. Leave your original English game ZIP or ISO in Downloads. The installer can also use an already-mounted CD. No manual extraction or mounting is required for a supported ZIP containing exactly one ISO.
2. Download the regular-use [dgVoodoo2 2.87.6 ZIP](https://github.com/dege-diosg/dgVoodoo2/releases/tag/2.87.6). The expected name is dgVoodoo2_87_6.zip. Leave it zipped in Downloads, or place it in this installer folder. An extracted wrapper folder is also supported. Use trusted upstream files. Only the regular MS/x86 pair from 2.87.6 is accepted (DDraw.dll: 256,000 bytes; D3DImm.dll: 208,384 bytes). Do not use the MS/arm64_chpe_x86 hybrid pair.
3. Extract this entire compatibility ZIP. Right-click Install.cmd and select Run as administrator (or double-click and approve elevation).
4. The installer looks for the original game ZIP/ISO in Downloads and its own folder, or a mounted CD. It extracts a single ISO from a matching game ZIP, mounts the image, and verifies the original executable checksum. If not automatically found, enter the ZIP, ISO or disc folder path.
5. Select an installation folder (default: your LocalAppData folder, Detective Barbie). If a recognized installation exists, choose Repair / Update, Fresh Install or Cancel. Windowed mode and disabled mouse capture are recommended. Choose whether to show the wrapper watermark.
6. Confirm the installation. Click the resulting desktop shortcut to play.

No InstallShield 5 launcher, old DirectX installer, or product registration form is needed. No modem, mail, or FTP registration is initiated. The installer does not download dependencies or execute the old setup. It uses your local disc and local graphics wrapper. The original disc and original ZIP are unchanged. When the installer extracts an ISO it retains it in Downloads/Detective-Barbie-Media-<id> and leaves the image mounted after success. Keep it available for testing; disc-free gameplay has not been established by this project. If Windows unmounts it after a restart, remount the saved ISO. The installer recognizes its own extracted ISO on subsequent runs.

## What is included
- Automatic discovery of supported game ZIP/ISO files in Downloads (including duplicates with ordinary download suffixes), safe single-ISO extraction, mounting and executable hash verification; already-mounted media remains supported.
- A writable local copy of the CD, excluding the obsolete DIRECTX folder. Legacy setup files may remain in the copy but are never invoked.
- Three byte-level compatibility patches, backed up and SHA-256 verified:
  - Skip a legacy CMOS/BIOS timing path and use the game's fallback.
  - Skip problematic obsolete CPU flag-detection instructions.
  - Return through the game's normal canceled-print path instead of opening a Windows printer dialog.
- Separate, user-supplied 32-bit dgVoodoo2 DDraw.dll and D3DImm.dll, with graphics profile and optional control panel. Architecture checks are not cryptographic verification of third-party provenance.
- Skip optional product registration by not running the old installer.
- Remove only exact 30-byte CD placeholders from current-game files, save slots and game history; the game creates real save data when needed.
- Configure the original 32-bit App Paths registration and create a shortcut with the correct working directory.

## Verification
Original English BDETECT.EXE SHA-256:
B56D1981369DC3166A710927E5673C807D25858BD33CCD0C6F04D7A329548BF3

Patched BDETECT.EXE SHA-256:
743484903C2B129F28269F7E53FBD0923FF50956EA91BA3B7F76D64F9CF5D530

No original binaries, save data, or diagnostic dumps are part of this distribution.

## Test status
The three patches, graphics wrapper, registry redirect, placeholder cleanup, gameplay launch and save loading have been tested on Windows 11 using a previous installation as a starting point. The v0.1.2 clean install and initial launch were reported successful. The v0.1.3 reinstall branches have not yet been tested on Windows. The game has not been independently tested on a second machine. The 0.1.4-beta executable-copy and patch helpers passed synthetic-file tests under PowerShell 7.4.13 on Linux. The full installer, Windows PowerShell 5.1, ISO mounting, registry changes, repair/fresh installation and actual gameplay have not been retested for 0.1.4-beta. This build is intended for community testing. No complete campaign or all hardware configurations have been verified.

## Version 0.1.4-beta (issue #1)
- Fixed a late copy of the original BDETECT.EXE that could restore its CD read-only attribute after the installer made the installation writable. The fixed installer clears ReadOnly on the destination after the final copy; original media is untouched.
- Opens the installed executable exclusively for patching with an informative error if access is denied or the file is locked.
- Verifies the pristine backup and proposed patched bytes, rechecks the original on the exclusive handle, and verifies the on-disk patched SHA-256. The three patch offsets and both published executable hashes are unchanged.
- Applies the same destination attribute handling to the graphics wrapper copies. Existing repair/fresh folder backups, registry rollback, save preservation and graphics checks remain in place.
- If 0.1.3 failed with WriteAllBytes access denied, extract this complete new installer ZIP and rerun Install.cmd. Select Repair / Update if the existing folder is recognized and you want to preserve its files. If it is not recognized, use a new empty destination and keep the failed folder for inspection.
- Do not disable security software or modify the original CD/ISO. If the new build fails, report the exact new message and Windows version; redact any private paths as needed.

Windows validation is still pending. See AUDIT.md for the source audit, synthetic reproduction, regression checks and full Windows checklist. The included tests use only disposable synthetic files and never run the installer itself.

## Version 0.1.3-beta
The v0.1.2 clean installation was reported successful on Windows 11. Fullscreen had a brief rendering/focus glitch on first launch; one Alt+Tab restored the display on the test machine. Windowed remains recommended, since Alt+Tab has caused mouse problems in earlier tests.
- Repair / Update: backs up the entire old folder, preserves existing files and graphics settings, restores missing disc files, and reapplies verified compatibility binaries. It does not replace existing assets other than compatibility binaries.
- Fresh Install: moves the existing recognized installation into a dated sibling backup folder before copying the original files and setting up a clean game.
- Cancel: leaves the previous installation untouched. If source discovery extracted an ISO, that file remains available.
- A failed replacement attempts to restore the previous folder and registry; backup copies are retained. A recognized original or patched executable or its verified original backup is required before replacing a folder.
- Final graphics DLL size checks and reuse of shortcuts pointing to the same executable.
These new reinstall/repair branches still need Windows testing. Backups take extra disk space and can be removed manually after confirming the new install is satisfactory.

## Version 0.1.2-beta
The first clean installation exposed incorrect selection of ARM64 hybrid wrapper files (Windows startup error 0xc0000142). This version restricts selection to the regular x86 folder, confirms the two observed DLL sizes, and retains the x86 executable-header checks. The clean install was subsequently reported successful on the original test PC. Existing installations can be repaired without reinstalling or changing saves: extract the regular upstream ZIP and replace only DDraw.dll and D3DImm.dll from MS/x86 while the game is closed.

## Known issues
- The original executable silently crashes on modern Windows without compatibility patches.
- The original CD contains 19 dummy files reading "Testing testing testing bc....". Loading the dummy history as binary data causes an enormous allocation request and a crash. Our installer quarantines the exact placeholders.
- Printer icons are still visible, but printing is intentionally disabled to avoid the observed hard freeze. Actual printing is not available.
- Fullscreen Alt+Tab previously caused desktop mouse problems, requiring sign-out. Windowed mode and disabled capture are preferred, but system-wide focus issues have not been exhaustively retested.
- The project does not modify gameplay speed, collision, art, scripts, or difficulty.
- This is an experimental compatibility release, not a guarantee of flawless gameplay.

## Clean test checklist
- Old Mattel installation removed; original game ZIP in Downloads, no mounted disc or previous compatibility folder reused (unless testing the mounted-disc fallback).
- Run Install.cmd, confirm successful hash verification and 19 placeholders removed.
- Launch from the new shortcut without any registration window.
- Check intro, sign-in, dialogue, background music, movement and gameplay.
- Click a printer icon and confirm that it does not freeze the game.
- Save, quit completely, relaunch and load the save.
- Report the Windows version, graphics wrapper version, which step fails, and any Windows Application event or crash dump. Do not post full memory dumps publicly: they may contain private data.

## Rollback
The CompatibilityBackup folder contains a copy of the unmodified BDETECT.EXE, quarantined CD placeholders, and registry-before.json with prior App Paths values, if any. Preserve it before changing the installation. The installer refuses to overwrite unrecognized existing folders. For recognized installations, repair and fresh install preserve the entire prior folder under a dated sibling backup. It attempts to restore the two original registry values if a later installation step fails. It does not modify other games or system DirectX files.

To remove a successful installation, close the game, delete its shortcut, and remove the new game folder when you no longer need its saves. If you have a previous installation, restore its original App Paths Path and default values from registry-before.json using Registry Editor's 32-bit view (HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\bdetect.exe). If the key was newly created, remove only that key after confirming it still points at this installation. Administrative permission is required. The package does not provide an automated uninstaller yet.

## Project scope
Preservation and compatibility only. Detective Barbie, its artwork, music and original game are owned by their respective rights holders. dgVoodoo2 is separately distributed by its developer.
