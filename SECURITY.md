# Security Policy

TechFlex Toolkit runs with administrator rights on Windows PCs, so security reports are taken seriously.

## Reporting a vulnerability

Please do **not** open a public issue for a security vulnerability.

Instead, report it privately through GitHub's private vulnerability reporting for this repository (Security tab → "Report a vulnerability"), or contact the maintainer through the email address on their GitHub profile.

Please include:

- The TechFlex version and Windows version affected
- Steps to reproduce
- The impact you believe it has

You can expect an acknowledgement within a few days. Please give us reasonable time to fix the issue before disclosing it publicly.

## Scope

In scope: privilege escalation, unintended system changes by read-only tools, exposure of secrets (passwords, keys), and unsafe download/execution paths.

Out of scope: issues that require the user to deliberately run untrusted code outside TechFlex, and social-engineering scenarios.


## Unsigned builds, hashes and scanner detections

TechFlex Toolkit is open source (AGPL-3.0). Release EXE files are currently
**unsigned** (no code-signing certificate yet), so SmartScreen and some
antivirus/anti-malware scanners may warn about or heuristically flag them.
Inspect the source before running if in doubt, and verify downloads:

- Every release from v1.19.2 includes a `SHA256SUMS.txt` asset. Compare
  `Get-FileHash .\TechFlex-Toolkit.exe -Algorithm SHA256` with the matching
  line in that file; they must match exactly.
- The launcher one-liners use `-ExecutionPolicy Bypass` for that single
  PowerShell process only. It does not change machine/user policy and ends
  when the window closes. Never permanently lower the system-wide execution
  policy to run TechFlex.
- AnyDesk/RustDesk integration was removed in v1.21.2; TechFlex does not download, install or launch them.
  A missing remote-support tool is fetched from its official source only
  after an explicit Install/connect click. TeamViewer is not bundled or
  installed by TechFlex.

### Reporting a false positive

Open an issue including: the exact detection name, TechFlex version, flagged
file, scanner name/version, and a screenshot or log. With the exact detection
name a false-positive report can be submitted to the vendor.

## Defender exclusion opt-out

`run.ps1` adds a Microsoft Defender exclusion for the toolkit's own folder only (never a drive or user root), so its scripts are not flagged as false positives. To prevent this, launch with `run.ps1 -NoDefenderExclusion` or set `TECHFLEX_NO_DEFENDER_EXCLUSION=1` before launching (the environment variable also works with the `irm | iex` one-liner). An exclusion added by an earlier run can be removed in Windows Security > Virus & threat protection > Exclusions.
