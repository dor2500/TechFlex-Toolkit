# Code signing policy

Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

> Status: the application to SignPath Foundation is pending. Until it is approved, the EXE
> files in the releases are not signed. The PowerShell command `irm dor2500.github.io/tf | iex`
> runs the same code and works on every PC.

## What gets signed

Only files built from this repository by the [Build and sign](.github/workflows/build-and-sign.yml)
GitHub Actions workflow, on GitHub's own runners:

| File | Built from |
| --- | --- |
| `TechFlex-Toolkit.exe` | `launcher/TechFlexLocalLauncher.cs`, compiled with the C# compiler that ships with Windows; it runs `TechFlex-Toolkit.ps1`, which ships next to it as plain text |
| `TechFlex-Online.exe` | `launcher/TechFlexLauncher.cs`, compiled with the C# compiler that ships with Windows |

Both files carry the product name `TechFlex Toolkit` and the release version. Nothing from
outside this repository is signed, and no file is signed without a person approving the
request in SignPath.

## Team roles

| Role | Who |
| --- | --- |
| Authors (may commit without extra review) | [dor2500](https://github.com/dor2500) |
| Reviewers (review every change from anyone else, such as a pull request) | [dor2500](https://github.com/dor2500) |
| Approvers (approve every signing request) | [dor2500](https://github.com/dor2500) |

Every team member uses multi-factor authentication on GitHub and on SignPath.

## Privacy policy

This program will not transfer any information to other networked systems unless
specifically requested by the user or the person installing or operating it.

In detail: TechFlex Toolkit has no telemetry, no analytics and no account. It contacts a
service only when you use a feature that needs it, for example:

- winget, the Microsoft Store and api.winstall.app when you search for or install software;
- Microsoft download servers when you download Office or a Windows ISO;
- rufus.ie / pbatard GitHub releases when downloading signed Fido.ps1, Rufus portable engine, or UEFI:NTFS boot image;
- OpenRouter, Google Gemini or another AI provider you chose, with the API key you entered,
  when you ask the Pi agent something (your question and the results of the checks it runs
  are sent to that provider);
- connectivity and speed checks (for example Cloudflare, ipinfo.io) when you run a network test;
- a webhook address you entered yourself, for the optional crash alert;
- dor2500.github.io and GitHub when you start the online version or check for updates.

Settings and history are kept only on your PC, in `%LOCALAPPDATA%\TechFlex-Toolkit`.
