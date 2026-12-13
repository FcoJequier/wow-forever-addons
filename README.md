# WoW Forever Addons

Open-source monorepo of lightweight, ToS-compliant addons for **World of Warcraft: Forever** (`Interface 16001`), packaged for **CurseForge**.

## Addons

| Addon | Folder | CurseForge Project ID | Version | Description |
| :--- | :--- | :--- | :--- | :--- |
| **BagCheck** (`PrepCheck`) | `addons/PrepCheck` | `1873404` | `0.3.4` | Out-of-combat preparation checklist with live WoW: Forever search (265 curated items + AH indexer), Blizzard native UI, conflict-free level/role class presets, auto-repair/sell junk, alerts, weapon buff check, options panel, and 1-click vendor/bank/AH restocking. |
| **EnchantQueue** | `addons/EnchantQueue` | Pending | `0.1.0` | ToS-compliant batch enchanting queue integrated with `ProfessionsFrame`. |

## Repository Structure

```text
wow-forever-addons/
├── .github/
│   ├── ISSUE_TEMPLATE/          # Bug report & WoW Forever item request templates
│   └── workflows/               # Automated CurseForge / GitHub release workflows
├── addons/
│   ├── PrepCheck/               # BagCheck (PrepCheck) addon source
│   └── EnchantQueue/            # EnchantQueue addon source
├── scripts/
│   ├── Deploy-Addon.ps1         # Deploy an addon locally via Junction (or Copy fallback)
│   └── Package-Addon.ps1        # Build a clean CurseForge-ready .zip into dist/
├── CONTRIBUTING.md              # Contribution & local development guide
├── AGENTS.md                    # Workspace coding conventions
└── BRIEF.md                     # Project catalog & release checklist
```

## Local Development & Packaging

Deploy to your WoW: Forever `Interface\AddOns` folder:
```powershell
powershell -ExecutionPolicy Bypass -File scripts/Deploy-Addon.ps1 -AddonName PrepCheck
```

Create a clean CurseForge `.zip` package under `dist/`:
```powershell
powershell -ExecutionPolicy Bypass -File scripts/Package-Addon.ps1 -AddonName PrepCheck
```

## Automated Releases
Each addon has its own GitHub Actions workflow using `BigWigsMods/packager@v2`:
- **BagCheck (`PrepCheck`):** push tag `prepcheck-vX.Y.Z` (or run `workflow_dispatch`)
- **EnchantQueue:** push tag `enchantqueue-vX.Y.Z` (or run `workflow_dispatch`)

Configure `CF_API_KEY` under *GitHub → Settings → Secrets and variables → Actions* to publish automatically to CurseForge.

## Contributing & License
Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md). All addons in this repository are released under the **MIT License**.
