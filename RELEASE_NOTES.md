# ⛽ FuelSwitch AI 1.2.24 — Claude usage no longer gets stuck on the request limit

Build 35 · macOS 13+ · Apple Silicon and Intel

## Fixes

- When Claude's usage service asks FuelSwitch to wait, it now waits exactly that long. Before, it asked again after two minutes, was refused again and could stay blocked. Manual checks and restarting the app respect the wait too.
- Claude accounts are checked at most every 5 minutes on schedule, even with a shorter refresh interval, so the limit is reached less often.

# ⛽ FuelSwitch AI 1.2.23 — Google account switching works with current Antigravity

Build 34 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Switching Google accounts targets the sign-in that current Antigravity versions use. Antigravity moved it to a new Keychain entry, so FuelSwitch was changing one the app no longer read.
- The active Google account is recognized again. Newer Antigravity versions stopped exposing the local server token FuelSwitch relied on.
- The active Google account no longer briefly disappears on every refresh.

## Good to know

- Antigravity asks you to sign in once more for each Google account the first time you switch to it. FuelSwitch remembers that sign-in for later switches.
- Google limits still come from the sign-ins saved by earlier versions. The quota service rejects the new type of sign-in, so an account without an older saved session shows no limits.

## Updates

- Sparkle 2.11.1.

# ⛽ FuelSwitch AI 1.2.22 — Codex usage updates again

Build 33 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Codex usage updates again after Codex CLI renews its sign-in. Newer Codex CLI versions save extra sign-in details in `auth.json`, and FuelSwitch stopped picking up the renewed token from that file. It kept the old one, which OpenAI had already revoked.
- When FuelSwitch renews a Codex token itself, it again writes the new token back to Codex CLI in the newer `auth.json` format.

## Updates

- Sparkle 2.10.1.

# ⛽ FuelSwitch AI 1.2.21 — Usage refreshes as soon as a limit resets

Build 32 · macOS 13+ · Apple Silicon and Intel

## Fixes

- When a 5-hour or weekly window resets, FuelSwitch checks the account a few seconds later instead of waiting for the next refresh cycle.
- A window whose reset time has passed shows as empty, even while the provider is rate limiting usage checks. It no longer stays stuck at 100% after the reset.
- An account whose window has just reset is checked right away, without waiting out the regular interval or the slower pace for Claude accounts Claude Code is not using. Backoff after real errors still applies.
- An account blocked by its weekly limit shows the 5-hour window as empty once that window resets.
- The wait between refreshes follows the wall clock, so a refresh that came due while the Mac was asleep runs right after it wakes.

## Verification

- New regression tests cover the empty window after a reset under rate limiting, the immediate check after a reset and the 5-hour window of a weekly-blocked account. All 356 tests pass.

---

# ⛽ FuelSwitch AI 1.2.20 — Honest limits when Claude rate-limits usage checks

Build 31 · macOS 13+ · Apple Silicon and Intel

## Fixes

- A Claude account no longer shows a stale 100% when Anthropic answers the usage check with a rate limit. The account now says it is rate limited and shows how old the figures are. For the account Claude Code is using, FuelSwitch takes Claude Code's own newer figures from `~/.claude.json` when they are fresher.
- Usage refreshes right after switching accounts, and the statusline is updated with the result instead of waiting for the next cycle.
- Accounts whose 5-hour or weekly window is used up are not queried until that window resets, so the reset countdown keeps running without spending requests.
- Claude accounts Claude Code is not using are checked at a third of the normal pace, which keeps the shared usage endpoint under its rate limit.

## Verification

- Regression tests cover the reset-gated polling, the Claude Code fallback, slower polling for inactive accounts and the new rate-limited state. All 378 tests pass.
- The new message is translated in all 12 interface languages.

---

# ⛽ FuelSwitch AI 1.2.19 — Switch Claude accounts with MCP sign-ins

Build 30 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Switching Claude accounts no longer fails with "The operation could not be completed" when Claude Code also keeps MCP server sign-ins. Those tokens are stored in the same Keychain item and pushed it past the 4096-byte line limit of `security -i`, so every write was rejected before it started.
- Claude Code no longer loses its login every day. When FuelSwitch renewed the active Claude account's token, Anthropic retired the previous refresh token, but the renewed one could not be written back to Claude Code's Keychain item for the same size reason. Claude Code was left with a revoked token and asked to sign in again.
- Keychain values that fit the interactive buffer are still written through stdin. Larger ones are passed as a `security` argument, the same way Claude Code writes them. Every write is still verified by reading back the exact stored value.

## Verification

- The failure was reproduced against a 4.5 KB Claude Code credentials item. A full-size value round-tripped through the argument path in a temporary Keychain item; the prompt-based path was rejected because it truncates input to 128 characters.
- Regression tests cover stdin writes for small values, whole writes of oversized Claude credentials and hex fallback for non-ASCII data.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.18 — Add Claude accounts in a private browser window

Build 29 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Adding a Claude account now opens its authorization address in an isolated private browser window. An existing Claude session in a normal browser window can no longer be silently selected instead of the account being added.
- Google Chrome, Microsoft Edge, Brave, Chromium, Vivaldi and Firefox are supported. When the default browser cannot reliably open a private window, FuelSwitch uses an installed supported browser instead.
- Safari and a normal browser session are deliberately never used as a fallback. If no supported private browser is available, or it cannot be launched, sign-in stops immediately and no account is saved.

## Verification

- Regression coverage checks Chrome and Firefox private-window arguments, private-browser launch errors, absence of normal-browser fallback, preservation of the full OAuth URL, and unchanged Codex and Gemini browser paths.
- Automated tests do not complete a live Claude login; the final account selection still takes place in the private browser window.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.17 — Reopen app windows after switching accounts

Build 28 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Antigravity and Codex synchronization now waits for the restarted application to finish launching, then sends a normal reopen request and activates its windows. A process starting in the background no longer completes the restart without the reopen request that previously required another click on the app icon.
- Restarting uses a fresh process after shutdown, while opening an already running app reuses that instance.
- A process that exits during startup or never finishes launching reports a restart failure.

## Verification

- Regression coverage checks startup ordering, reopening an already started background app, timeouts, early process exit and reopen failures.
- A local AppKit fixture passed through the actual macOS Launch Services path and confirmed startup, receipt of the reopen event and creation of a visible window. Live account switching in Antigravity and Codex was not exercised.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.16 — Switching to an account without a saved Antigravity sign-in

Build 27 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Antigravity keeps a plain copy of its sign-in in `~/.gemini/jetski-standalone-oauth-token` and uses it when the Keychain entry is gone. FuelSwitch signed the previous account out of the Keychain only, so Antigravity restarted on the old account instead of asking for the new one. The copy is now removed and kept in sync together with the Keychain entry.

---

# ⛽ FuelSwitch AI 1.2.15 — Keep saved Antigravity sign-ins intact

Build 26 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Switching Gemini accounts no longer overwrites an account's saved Antigravity sign-in with a signed-out placeholder. After signing out of an account in Antigravity, its saved sign-in used to be replaced by an empty one, so the next switch to it could not restore the account.
- A stored sign-in is saved only under the email it actually belongs to.

## Note

- An account whose saved sign-in was already replaced needs one fresh sign-in inside Antigravity; FuelSwitch saves it from then on.

---

# ⛽ FuelSwitch AI 1.2.14 — Add a Gemini account without signing out

Build 25 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Gemini sign-in now shows Google's account chooser (`prompt=select_account consent`). You can pick or add another Google account without signing out of the one already active in the browser.

## Maintenance

- Source split into smaller files (views, settings, poller, CLI switchers, preferences) with additional tests. No behaviour change.

---

# ⛽ FuelSwitch AI 1.2.13 — Refresh inactive Antigravity accounts

Build 24 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Every Gemini account reads Antigravity quota with its own saved sign-in. Inactive accounts renew their saved session and update in the background without changing the active account or its Keychain entry.
- The Google profile must match the requested email before any quota is accepted. Local fallback reads only the standalone app and checks its identity before and after the quota request; stale IDE servers are excluded.
- Gemini CLI daily model quotas no longer substitute for Antigravity's 5-hour and weekly windows.
- An expired Gemini CLI token does not block quota polling when a saved Antigravity session exists.

## Verification and limits

- Live Google requests confirmed different quota values for the active account and an inactive saved account, including renewal of the inactive session.
- Background session renewal needs the installed Antigravity app's native OAuth configuration. A missing, revoked or unidentified session cannot produce fresh quota; existing readings remain marked as cached.
- Claude's OAuth usage response was inspected and exposes no reset-credit count. The existing Claude action opens Settings → Usage, the official web/Desktop reset flow. Direct reset redemption with the FuelSwitch OAuth session is not confirmed.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.12 — Restore widget position and expose sign-in recovery

Build 23 · macOS 13+ · Apple Silicon and Intel

## Fixes

- The floating widget restores its saved window frame after installing its content. Old compact sizes are clamped while preserving the saved top-left position, including Native layouts.
- Expired accounts in widget menus now offer sign-in instead of trying to switch an expired session.
- Gemini accounts without a usable Antigravity session show a dedicated Antigravity sign-in action. A failed Antigravity switch offers a button to open Antigravity and a retry action, also in the Classic widget.
- Invalid historical Antigravity snapshots no longer block the sign-in recovery flow. Selecting an already signed-in account saves its session for later switches. Snapshots belonging to a different account remain rejected.

## Verification and limits

- Tests cover saved widget frames, session backup, damaged snapshot recovery and account identity checks.
- The running Antigravity app currently reports the previous account; the app's live identity remains the source of truth. Switching to a specific target and restarting both apps has not yet been exercised in this release.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.11 — Keep Antigravity signed in when switching

Build 22 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Saved Antigravity sessions are written as the ASCII password expected by go-keyring. The previous hex write doubled the command size and exceeded the 4096-byte interactive input limit for full sessions, leaving truncated credentials and forcing another sign-in.
- Keychain writes are checked by reading back the exact stored value. Commands that exceed the input limit are rejected before they can damage the existing login. Credentials are still passed through stdin, without appearing in process arguments.

## Verification and limits

- The truncation was reproduced with a full-size synthetic session in a temporary Keychain item. The corrected write round-tripped the full value through the same security command used by go-keyring.
- Regression tests cover full session size, argument quoting and rejection before oversized writes. Live switching between two real accounts was not exercised.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.10 — Switch the actual Antigravity account

Build 21 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Gemini switching now restores the standalone Antigravity app's actual Keychain sign-in instead of changing an obsolete token file. Older saved JSON sessions are converted to the format Antigravity expects; snapshots for a different account are rejected.
- Antigravity's application path is captured before quitting, with an installed-app fallback, so it is reopened after switching or a failed credential update.
- FuelSwitch reports success and updates the Gemini CLI account only after the restarted Antigravity language server confirms the selected email. If the account has no saved Antigravity session, FuelSwitch asks for a one-time sign-in inside Antigravity.
- With Antigravity synchronization enabled, the active Gemini account displayed in FuelSwitch comes from the running Antigravity app, rather than an outdated Gemini CLI marker. Antigravity IDE retains its separate sign-in.
- Application packaging resolves SwiftPM's current output directory, preventing local Xcode builds from copying an older executable.

## Verification and limits

- Regression tests cover Keychain session swapping, legacy session encoding, snapshot identity, relaunch paths and account verification after startup.
- The running Antigravity identity API and a synthetic Keychain write/read were checked locally. Switching between two real user accounts was not exercised.
- Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.9 — Follow Claude Code token rotation

Build 20 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Claude limit polling now adopts the tokens renewed by Claude Code even when its Keychain record has no email address. Claude Code stores the account identity in `.claude.json` and removes FuelSwitch's extra email field when renewing tokens. FuelSwitch previously ignored that record and could keep using an invalidated refresh token.
- FuelSwitch no longer replaces a newer stored session with an older Keychain session. It rejects empty credentials and credentials belonging to another active Claude account.
- A token renewed by FuelSwitch is copied back to Claude Code when the previous tokens match exactly, including records without email metadata. A session switched or renewed elsewhere is preserved.

## Verification and limits

- Regression tests cover the current Claude Code credential shape, account identity, older sessions and synchronization after token rotation.
- Live signed-in Claude quota requests were not exercised. Distribution remains ad-hoc code-signed; Sparkle update archives are separately signed by the release workflow.

---

# ⛽ FuelSwitch AI 1.2.8 — Show Gemini usage for every Antigravity account

Build 19 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Gemini usage is read from the Antigravity language server that is signed in with that account. Each Antigravity window and the standalone app run their own server, so FuelSwitch now asks each one which account it uses before reading its quota. Before, 1.2.7 picked the account from a stale token file, and the IDE's account showed no usage.
- A Gemini account no longer drops back to "sign in again" after a successful sign-in. Google's quota endpoint answers 403 to Gemini CLI tokens even when they are valid. FuelSwitch now shows that usage is available only while Antigravity is open with that account, and clears the stale re-auth flag.
- The Gemini switch now restarts only the standalone Antigravity app. Antigravity IDE keeps its own login, so restarting it did not change its account. Change the IDE account inside the IDE.

## Verification and limits

- The language server lookup was checked against running Antigravity and Antigravity IDE servers on a real machine. Automated tests cover the response parsing and the re-auth handling.
- Release artifacts are built and signed by the release workflow after tag `v1.2.8` is pushed.

---

# ⛽ FuelSwitch AI 1.2.7 — Switch Antigravity together with Gemini

Build 18 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Switching a Gemini account now quits Antigravity, swaps its sign-in and reopens it, the same way the Codex app is restarted. Antigravity keeps its login in memory, so before this fix it stayed on the previous account after a switch.
- Each account's Antigravity sign-in is saved under its email in FuelSwitch's Application Support folder and restored on later switches. Antigravity issues its tokens for its own OAuth client, so FuelSwitch does not write its Gemini CLI tokens into Antigravity. When an account has no saved sign-in yet, Antigravity asks you to sign in once.
- Gemini accounts no longer all show the same usage. Quota from the local Antigravity language server is now used only for the account Antigravity is signed in with; other accounts are read from the Gemini API.
- A new setting, "Sync account with Antigravity", controls the restart. It is on by default.

## Verification and limits

- Automated tests cover the sign-in swap, the restart order and the setting. They do not drive a real Antigravity install.
- Release artifacts are built and signed by the release workflow after tag `v1.2.7` is pushed.

---

# ⛽ FuelSwitch AI 1.2.6 — Stop repeated Keychain and quota prompts

Build 17 · macOS 13+ · Apple Silicon and Intel

## Fixes

- FuelSwitch now reads and writes the `Claude Code-credentials` Keychain item through `/usr/bin/security`, the same tool Claude Code uses. macOS no longer asks every few hours for permission to use that item after Claude Code refreshes its token.
- Usage threshold notifications are sent only for the account the CLI currently uses. An inactive account at its weekly cap no longer repeats the weekly quota alert on every refresh.

## Verification and limits

- The full automated test suite passes. The Keychain change was not checked against a live macOS prompt in CI.
- Release artifacts are built and signed by the release workflow after tag `v1.2.6` is pushed.

---

# ⛽ FuelSwitch AI 1.2.5 — Keep Claude usage requests current

Build 16 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Claude usage requests now identify the locally installed Claude Code version instead of sending a version frozen in FuelSwitch. This avoids using an outdated CLI identity after Claude Code updates; systems without the CLI use the current verified fallback.

## Verification and limits

- Automated tests cover CLI version discovery, fallback behavior, and the Anthropic request headers. They do not verify live quota values for a signed-in account.
- Release artifacts are built and signed by the release workflow after tag `v1.2.5` is pushed.

---

# ⛽ FuelSwitch AI 1.2.4 — Move widgets from their passive surface

Build 15 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Floating widgets can now be dragged from passive background areas in Classic and Native templates, in compact and expanded layouts—not only from the fuel icon. The AppKit drag layer sits between the decorative background and interactive controls, so buttons and menus retain their normal actions.
- The native drag target accepts the first click in a non-activating panel, avoiding a dropped initial click when the widget is not focused.

## Verification and limits

- 253 Swift tests and 13 Python release-feed/brand tests passed. The universal arm64/x86_64 app built and passed strict signature verification.
- Automated tests do not replace a manual pointer-drag check on macOS 27. The app installed on this machine remains 1.2.3 until the new build is installed or the signed update is applied.

---

# ⛽ FuelSwitch AI 1.2.3 — Restore widget dragging on macOS 27

Build 14 · macOS 13+ · Apple Silicon and Intel

## Fixes

- Floating widgets now have a native AppKit drag handle on the fuel icon in Classic and Native, compact and expanded layouts. This restores reliable moving on macOS 27 when the SwiftUI-hosted panel background no longer starts a window drag. The menu-bar popover does not expose this handle.
- Keychain access remains best-effort, but account-store write failures are no longer swallowed while adopting Claude Code credentials.
- The Classic compact widget no longer presents the first saved account as active when no active account can be matched.
- Native views distinguish missing/error data from an empty tank and show cached-data status.
- Template-aware widget geometry keeps Native compact mode a horizontal bar with room for numbers.

## Features carried forward

- OAuth sessions renew before expiry, and an early unauthorized response gets one refresh-and-retry before the account is marked as signed out.
- FuelSwitch adopts newer Claude Code credentials from Keychain when that app has already rotated the shared refresh token, and copies successful FuelSwitch token rotations back to Claude Code when it is still using the same account.
- Expired accounts show a **Sign in again** action on their account card, in both widget styles, and in Native account details and widget views. The compact widget keeps the saved account visible after the CLI logs out.

- Claude accounts now include a reset action in the main panel, Classic and Native widgets, and the Native account details view. It opens Claude's official Settings → Usage page, where eligible plans can use the one-time limit reset described in [Anthropic's instructions](https://support.claude.com/en/articles/17007452-what-is-a-limit-reset).
- Codex reset credits now call the provider's consume endpoint, send the selected credit and a unique redemption request ID, refresh the account immediately, and report success or failure in the panel. The action is hidden when no reset credit is available.
- Reset labels and status messages are translated across all 12 supported languages.

## Interface carried forward

- Settings → Appearance → Interface template offers **Classic (default)** and **Native macOS**. Selection persists and applies immediately, independently of light/dark mode and widget size. Existing installations keep Classic.
- Native macOS adds a resizable account workspace, provider navigation, account search, active-account filtering, remaining-limit table and account details/actions. Open it from the menu bar; closing the window keeps monitoring running.
- Native expanded widgets and horizontal compact bars share the existing account and quota model. Numeric remaining limits stay visible. Low-fuel indicators turn orange below 20%.
- The approved orange fuel-tank artwork is the shared app icon and in-app brand mark in both templates. OAuth callback pages use a matching embedded favicon.
- All new labels are translated into the 12 supported languages. Settings, account switching, Codex desktop synchronization and update preferences remain shared.

## Verification and limits

- 253 offline Swift tests passed, covering session refresh/retry, account persistence, reset requests, localization completeness and widget behavior; opt-in live checks were skipped.
- 13 Python release-feed and brand-asset tests passed; the universal arm64/x86_64 app built successfully and passed strict signature verification.
- Documentation previews render production views with synthetic .example accounts, without loading credentials or starting polling.
- Core provider quota reads remain unchanged; reset actions use the documented Claude web flow or the Codex reset-credit endpoint. The render checks do not verify live account quotas.
- Distribution remains ad-hoc code-signed, not Apple-notarized. Sparkle archives are separately signed. Automated checks are not a full interactive OAuth/install or accessibility audit.

## Update

Use Settings → Check for Updates → Download, or enable automatic checking and downloading in Settings. Classic remains selected until you explicitly choose Native macOS.
