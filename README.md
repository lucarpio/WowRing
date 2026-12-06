# WowRing (WoW Forever 1.60.1)

Customizable radial rings addon for **World of Warcraft: Forever** (`Interface 16001`).

## Features / Características

- **Multi-language (English / Español)**: English by default; switch live between **English** and **Español** under **Appearance & Animations** without `/reload`.
- **Automatic Font Detection (EllesmereUI / UI / LibSharedMedia-3.0)**: Automatically uses your **EllesmereUI** font (via its public Skinning API) or active game UI font, with an optional manual font selector in **Appearance & Animations**.
- **Multiple configurable rings**: Create as many rings as you need, each with its own keybind, up to 12 action slots, per-character or account-wide sharing, and global or per-ring visual theme.
- **Hold → Aim → Release (Combat-safe)**:
  - Hold the ring keybind to open at your cursor position.
  - Move the mouse toward any action and release the keybind to cast/use it.
  - Release inside the **center deadzone**, or press **Right-Click / ESC**, to cancel without casting.
- **Supported Actions & Common Actions Palette**:
  - Spells / abilities from your Spellbook (`+ Add Skill` / drag & drop).
  - Existing macros (`+ Add Macro` / drag & drop).
  - Specific bag items (drag & drop from bags).
  - **Auto-detected Consumables**: **Eat (Auto)**, **Drink (Auto)**, **Health Potion (Auto)**, **Mana Potion (Auto)**, and **Bandage (Auto)**.
  - **Travel & Utility**: **Smart / Random Mount** and quick **Hearthstone**.
  - **Leader & Markers**: **Ready Check**, **Pull Countdown (10s / 5s)**, and collapsible **Raid Markers** & **World Markers** groups with 1-click **`+ All`** (including clear-all).
- **12 Unique Illustrated Themes**:
  - `Auto by Class` (supports all 9 WoW Forever classes), `Classic Wood`, `Horde`, `Alliance`, or manual selection — each with its own bespoke ring frame, illustrated center medallion, matching icon borders, directional weapon/symbol pointer, ambient animation, and native WoW sound.
- **Smooth Animations**: Radial burst with subtle spiral spin, luminous center emblem glow pulse, hovered slice zoom/halo, live cooldowns/counts, confirmation flash, and optional native open sound.

## Installation / Instalación

Copy the `WowRing` folder into:

`World of Warcraft/_forever_/Interface/AddOns/WowRing`

Make sure `WowRing.toc` is located directly at `Interface/AddOns/WowRing/WowRing.toc`.

## Commands / Comandos

- `/wowring` or `/wr` — Open the configuration window.
- `/wowring test` — Preview the animation of the first ring.
- `/wowring reset` — Reset appearance settings to defaults.
