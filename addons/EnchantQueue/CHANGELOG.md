# Changelog

All notable changes to **EnchantQueue** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-11-30

### Added
- Initial MVP release of **EnchantQueue** for **World of Warcraft: Forever** (Build `1.60.1 (71139)`, `Interface: 16001`).
- Queue panel docked to `ProfessionsFrame` (`Blizzard_Professions`) for batch enchanting workflows without Vellums.
- Strictly ToS-compliant step-by-step execution model (**1 hardware event = 1 action**) driving `C_TradeSkillUI.CraftEnchant` and `C_Item.ReplaceEnchant`.
- Item allocation handling compatible with `transaction:GetEnchantAllocation()` (`ItemMixin`).
- Slash commands `/eq` and `/enchantqueue` for toggling and managing the queue UI.
- Combat lockdown safety checks (`InCombatLockdown()`) and `ADDON_LOADED`-scoped SavedVariables initialization.
- Interactive keybind selector in the panel (defaults to `SPACE`, no mouse wheel required) plus `/eq macro` command to create `/click EnchantQueueActionButton`.
- Auto-chaining attempt after each completed enchant with automatic safe fallback to 1-press-per-cast (`ADDON_ACTION_BLOCKED` detection) if the client enforces hardware events.
- Packaging and release metadata (`.pkgmeta`, `README.md`, `LICENSE`, `CHANGELOG.md`).
