# 0.1.4-beta — issue #1 hotfix audit

## Source inspected
- Repository: https://github.com/ledpryr-a11y/Detective-Barbie-Compatibility-Project
- Issue: https://github.com/ledpryr-a11y/Detective-Barbie-Compatibility-Project/issues/1
- Baseline commit: 28ca3a718a478aee7a48f404c88871db0bf29f75
- The v0.1.3-beta ZIP is checked into the repository; there was no separate GitHub Release asset as of the audit.
- All four files in the v0.1.3-beta ZIP matched the checkout byte-for-byte.

## Root cause
In v0.1.3-beta the robocopy stage is followed by a recursive IsReadOnly=false operation. The installer then uses Copy-Item -Force to copy the pristine BDETECT.EXE from the verified original disc again. This can restore the source's read-only attribute on the destination. Reading and hashing still work, but WriteAllBytes can fail with access denied. Administrator elevation does not remove the read-only file attribute.

Reproduced using disposable synthetic files under PowerShell 7.4.13 on Debian Linux:
1. Copy a read-only source to a destination.
2. Remove the destination read-only attribute (ReadOnly=False).
3. Repeat the final forced copy from the read-only source (ReadOnly=True).
4. Call WriteAllBytes on the destination: access denied, with the same PowerShell exception form as issue #1.

This proves the defect and a matching failure mechanism. The reporter's filesystem has not been examined, so other causes (permissions, file locks, security software) cannot be ruled out on their machine.

## Changes
- All required final executable and wrapper copies clear ReadOnly on the destination after copying; the source is never changed.
- Refuse to overwrite an existing original backup. Verify the copied executable's SHA-256 and the pristine backup SHA-256 before patching.
- Preserve the exact three existing offset/byte substitutions and both original/patched SHA-256 constants. Validate patch bounds and instruction bytes; verify the complete candidate hash before writing.
- Open the existing target exclusively for read/write, recheck its original hash on the open handle, write same-length verified bytes, flush and then verify the final on-disk hash. The exclusive open replaces WriteAllBytes and catches locks/permission failures without truncating the file on open.
- On write failure, print the affected path, verified backup location, underlying error code/message and guidance to check file locks/permissions/security history.
- Existing backup-folder, save/graphics preservation, registry/rollback and final wrapper size checks are unchanged. No alteration to gameplay or new dependencies. The installer still requires the user's own original media and dgVoodoo2.

A disk or process failure during the actual write can still leave a partial executable; the verified original backup and existing folder rollback behavior are retained. This is not a general security audit of the elevated installer or a redesign of its rollback mechanisms.

## Automated validation
PowerShell 7.4.13 on Debian Linux: installer parsed successfully; 11 production-helper regression checks passed with synthetic fixtures:
- Normalize destination ReadOnly.
- Patch a read-only source; verify source and backup hashes and destination writability.
- Repatch a read-only installed file with a new verified backup.
- Refuse an existing backup collision.
- Reject unexpected original SHA-256.
- Reject unexpected original instruction bytes.
- Reject out-of-range edits.
- Reject unexpected proposed patched SHA-256 before modifying disk.
- Reject an exclusively locked target without changing file or backup bytes.
- Reject a target changed before writing.
- Copy wrapper fixture without changing its contents or source attributes.

Run the included test on Windows from the extracted installer folder, no administrator access or game required:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-ExecutablePatch.ps1

The test parses and loads only the production helper functions; it does not invoke the installer, mount an ISO, or modify the registry.

## Windows validation still required
- Windows 10 and Windows 11 with Windows PowerShell 5.1: run the synthetic test.
- Fresh install from original mounted CD/ISO (read-only media): expect the verified pristine backup and patched SHA-256 messages; original media must remain unchanged.
- Repeat with original ZIP containing one ISO, including a path containing spaces.
- Repair a recognized v0.1.3 install and a partial failed install: retain actual save files, existing graphics configuration and the preceding full-folder backup.
- Fresh reinstall over a recognized installation: confirm dated sibling backup and clean save slots.
- Induce a destination lock or controlled permissions failure in a disposable test installation: confirm meaningful errors, installer failure and old-folder restoration when applicable.
- Test post-patch failure/registry rollback and shortcut creation. Confirm dgVoodoo2 files, actual game launch, placeholder cleanup, saving/loading and windowed/fullscreen behavior.
- Ask the original reporter to try the new package and confirm whether issue #1 is resolved.

No actual Windows install or game launch was performed during this audit; no game executable or graphics binaries are distributed. Keep beta designation and do not close issue #1 until a real Windows confirmation.
