## What's New in v1.27.0

- **Full Microsoft Office Workbench (`PageOffice`)**:
  - **Microsoft Project & Visio Support**: Install **Project Pro / Standard** & **Visio Pro / Standard** (M365, 2024, 2021, 2019, 2016, 2013) alongside core Office or **standalone ("Project / Visio only")**, plus **Proofing Tools**.
  - **10 Interactive Clickable Official Icon Tiles**: Click **Word**, **Excel**, **PowerPoint**, **Outlook**, **OneNote**, **Access**, **Publisher**, or **Teams** to include/exclude apps individually, or click **Project** / **Visio** to toggle them directly.
  - **Live `configuration.xml` Preview & Copy**: Updates in real time on the right card alongside Deployment Behavior toggles (`Silent Level=None`, `RemoveMSI`, `Updates`) and **Quick Repair / Online Full Repair** buttons.
  - **Interactive "Switch Version" Target Picker**: Clicking **Switch Version** now opens a clean modal dialog asking which target Office version, edition, language, architecture, optional Project/Visio add-ons, and licensing cache cleanup option to switch to before scrubbing and deploying.
- **Direct Microsoft Store Package Installer (`store.rg-adguard.net` integration)**:
  - Built directly inside **Software & Store** (`Store Link (.msix)` button, or paste any `apps.microsoft.com` / Microsoft Store link right into the main search bar).
  - Resolves official Microsoft Delivery CDN links, auto-selects the matching `x64`/`neutral` main `.msixbundle`/`.appxbundle` and framework dependencies, verifies **SHA-1** hashes, and installs natively via `Add-AppxPackage` (or saves to `OfflineApps`).
- Updated website changelog in `docs/index.html` through **v1.27.0**.