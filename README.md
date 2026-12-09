# CUM-EX & CAPITAL

High-Frequency Finance, Crypto & Tax-Arbitrage Simulator built with **Godot 4.3+ (GDScript)** for **HTML5 / WebGL** (GitHub Pages) with a **Mobile-First Portrait Touch UI** (`540x960`).

## Architecture & Highlights
- **WebGL & GitHub Pages Ready:**
  - `gl_compatibility` renderer in `project.godot` for iOS Safari & Android Chrome stability.
  - Single-threaded Web export preset in `export_presets.cfg` (`variant/thread_support=false`) requiring zero custom COOP/COEP headers.
  - Automated `.github/workflows/deploy.yml` exporting and deploying to GitHub Pages on push to `main`.
- **Financial Engine (`scripts/autoload/MarketEngine.gd`):**
  - 20 equities across 9 WHT jurisdictions (`DE`, `CH`, `FR`, `DK`, `BE`, `NL`, `AT`, `US`, `UK`) + 8 crypto/DeFi assets (`BTC`, `ETH`, `SOL`, `AVAX`, `AAVE`, `UNI`, `PEPEFI`, `RUGX`).
  - Regime-switching GBM + Limit Order Book slippage + 1x–10x leverage with real-time Margin Calls & Forced Liquidation.
  - 24/7 Crypto Perpetual Futures funding rates (every 8 ticks), fat-tail liquidation cascades, and `x * y = k` AMM Liquidity Pools with Impermanent Loss and audit-score-based rug-pull risk.
- **Cum-Ex & Clearinghouse Engine (`scripts/autoload/SettlementEngine.gd`):**
  - Models T+2 settlement lag (48 ticks), Dividend Compensation Payments, and duplicate Withholding Tax (WHT) certificates.
  - Supports **Cum-Cum** (gray-area cross-border share lending) and **Cum-Ex** (short-selling carousels), plus **Tax Lawyers**, **Offshore Custodians**, **EU Lobbyists**, **Offshore Stash**, and **Dawn Raid** investigations at 100% Audit Heat.
- **Mobile-First Touch UI (`scenes/`):**
  - 80px+ bottom thumb-zone navigation (`Markets`, `Trade/Chart`, `Desk`, `Portfolio & Risk`).
  - Custom `_draw()` `CandlestickChart` with 1-finger pan/crosshair, 2-finger pinch-to-zoom, EMA12, volume histogram, and Ex-Div markers.
  - `HoldButton` (Hold-to-Execute) preventing fat-finger trades on touchscreens.
  - `SaveManager` (`user://cumex_capital_save.json`, backed by IndexedDB on HTML5).
