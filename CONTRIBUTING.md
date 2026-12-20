# Contributing to TechFlex Toolkit

Thanks for your interest in TechFlex Toolkit — a bilingual (Hebrew RTL / English LTR) IT technician and system deployment toolkit for Windows, built with PowerShell and WPF.

## Ways to contribute

- **Report a bug** using the bug report template. Include your Windows version, the TechFlex version, what you did, and what happened.
- **Suggest a tool or feature** using the feature request template. Technician workflows from the field are especially welcome.
- **Improve translations.** Language packs live in `languages\<code>.json` and are picked up automatically.
- **Fix a `good first issue`.** These are scoped to be approachable for new contributors.
- **Improve documentation** in the README files or `docs\`.

## Ground rules

- TechFlex runs with administrator rights on real customer PCs. Safety comes first:
  - Read-only tools must never change the system.
  - Tools that change something must show exactly what will change and ask first, and support dry-run/preview where practical.
  - Never log, display, or transmit secrets (passwords, BitLocker keys, Wi-Fi keys, license keys) without an explicit warning and user confirmation.
- Keep the bilingual experience intact: user-facing text needs both Hebrew and English, with correct RTL/LTR layout.
- Match the existing PowerShell style in the file you are editing. Avoid adding external dependencies unless discussed in an issue first.

## Pull requests

1. Open an issue first for anything larger than a small fix, so we can agree on the approach.
2. Keep each PR focused on one change.
3. Describe what you tested and on which Windows version.
4. Update the README / docs if behavior changes.

## Code of conduct

Be respectful and constructive. See [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Security

Please do not open public issues for security vulnerabilities. See [SECURITY.md](SECURITY.md).
