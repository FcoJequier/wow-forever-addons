# Contributing to WoW Forever Addons

Thank you for your interest in contributing! This repository hosts open-source addons for **World of Warcraft: Forever** (`Interface 16001`) licensed under the **MIT License**.

## Ways to Contribute
- **Report bugs** using the [Bug Report](.github/ISSUE_TEMPLATE/bug_report.md) template (include Lua error traces from `/console scriptErrors 1` or BugSack).
- **Submit new WoW: Forever item IDs** (consumables, reagents, oils, flasks, ammo) using the [Forever Item Request](.github/ISSUE_TEMPLATE/forever_item_request.md) template.
- **Suggest preset improvements** (class/role/level adjustments and buff-stacking rules).
- **Open Pull Requests** with bug fixes, translations, or well-scoped improvements.

## Local Development & Testing
1. Fork and clone the repository.
2. Deploy an addon (for example `addons/BagCheck`) to your local WoW: Forever client using a Junction (falls back to clean copy):
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/Deploy-Addon.ps1 -AddonName BagCheck
   ```
3. Inside WoW: Forever, enable Lua errors and reload:
   ```text
   /console scriptErrors 1
   /reload
   ```
4. To build a clean CurseForge-ready `.zip` locally under `dist/`:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/Package-Addon.ps1 -AddonName BagCheck
   ```

## Coding Guidelines
- **Lua 5.1 compatible** (World of Warcraft runtime).
- **No global leaks (`_G`):** share state across files inside an addon using `local addonName, ns = ...`.
- **Combat safety:** respect `InCombatLockdown()` and avoid tainting protected Blizzard frames.
- **ToS compliance:** no unattended automation; purchases, crafting, and bank moves must always be explicitly triggered by the user.
- **CurseForge compatibility:** keep `.toc` metadata, `CHANGELOG.md`, and `.pkgmeta` accurate (release tags follow `bagcheck-v*` for `addons/BagCheck`).

## Pull Request Process
- Keep PRs focused and small (one fix or feature per PR).
- Explain what you changed and how you tested it in **WoW: Forever**.
- All PRs are reviewed and merged by the maintainer (`FcoJequier`). By contributing, you agree that your contributions will be licensed under the repository's **MIT License**.
