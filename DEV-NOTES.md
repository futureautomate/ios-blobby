# Blobby — dev notes

Animated cartoon habit tracker (SwiftUI, iPhone). Built from Windows with the playbook in `../WINDOWS-IOS-DEV-SETUP.md`.

- Repo: `futureautomate/ios-blobby` (public) · bundle ID `com.futureautomate.blobby`
- Data: JSON file in the app's Documents folder (App Group path unused, see widget below); profile in UserDefaults
- Tests: `BlobbyTests/HabitLogicTests.swift` (streaks, rest days, pause, levels, old-data decoding)

## Demo launch arguments (CI screenshots)

`-demo sample|empty` · `-open <i>` · `-celebrate` · `-autolog` · `-add` · `-edit` · `-editHabit <i>` · `-confirm <i>` ·
`-settings` · `-history` · `-levelup` · `-recap` · `-month` · `-onboarding` · `-page <n>` · `-toast` · `-share` ·
`-menu <i>` · `-more` · `-night` · `-askName` · `-widgets`

## Store and website

- Website: https://futureautomate.github.io/ios-blobby/ (`docs/`), privacy: `/privacy.html`, support: `/support.html`
- Store screenshots: Actions → "App Store screenshots" (manual) → `store-screenshots` branch (6.9")
- Pricing (changed 2026-12-01, replaces paid-upfront): **free download, 3 habits free with every feature; one-time
  non-consumable "Blobby Unlimited" `com.futureautomate.blobby.unlimited` at $4.99 (≈ ₹449–499 tier)** unlocks unlimited
  habits forever. Family Sharing on. No subscription, no ads. Why: App Store search ranking runs on downloads + ratings
  (HabitKit playbook); free download gets far more of both. A yearly plan can be *added* later if data says so (adding is
  easy, removing isn't). Existing habits over the limit are kept; only adding is gated.
- Design language (genre method, see playbook §7b):
  - Genre: **Character** (like Finch, Duolingo, Tolan). The buddy is the product; the habit list serves it.
  - Gap: rivals use soft gradients and soft greens/teals. Blobby owns **sticker style: thick ink outlines on cream
    paper (#FFFAF0 / ink #212133), cartoon pop colours**; at night a purple sky (#1B1733) with stars.
  - Brand pair: **Grape #9E75F5 = identity** (your buddy, app icon, paywall headings, night sky, website) and
    **Sunny #FFC233 = action + reward** (+ button, Unlock, stars, streak flame, celebrations). The five habit colours
    are each habit's personality. Psychology: yellow = optimism/attention (anxious if overused), purple = calm, care,
    a bit of magic; complementary pair, playful, distinct for red-green colour blindness; both positive in India.
  - Colour rules: **one yellow element per screen**; yellow only as a fill with ink text (never yellow text on cream);
    **never red for failure** (missed = plain white circle + sad/worried buddy, never an error colour); coral only for
    "over limit" and destructive actions (Reset). A streak at risk shows a *concerned* buddy, not an angry one.
  - Character rules: real emotions (happy / worried / sad / party), grows with progress (fill, levels, accessories),
    big celebrations on completion, rounded shapes everywhere.
  - Voice: short, warm, playful, never guilt-tripping. Notifications specific + well-timed + human
    (e.g. "Droplet is thirsty: 750 ml to go").
- Competitors (Sensor Tower free tier, US page, worldwide last-month estimates, checked 2026-12-02):
  | App | Model / prices | Downloads/mo | Revenue/mo | Category |
  |---|---|---|---|---|
  | Finch: Self-Care Pet | free + sub $5.99–9.99/mo, $34.99–69.99/yr | 100K–500K | $1M–10M | Health & Fitness (#31 downloads) |
  | Streaks | paid upfront $5.99, no sub | 5K–50K | $5K–50K | Health & Fitness (#1 Paid) |
  | HabitKit | free (few habits) + Pro $0.99–4.99/mo, $5.99–24.99/yr, lifetime $14.99–59.99 | 5K–50K | $5K–50K | Productivity |
  | Habitica | free + $4.99/mo, $47.99/yr, gems | 5K–50K | $5K–50K | Productivity |
  | Habitify | free + $8.99/mo, $49.99/yr, lifetime $59.99–119.99 | <5K | $5K–50K | Productivity |
  | Strides | free + $4.99–9.99/mo, $19.99–39.99/yr, lifetime ≤$149.99 | <5K | <$5K | Productivity |
  | (Not Boring) Habits | — | <5K | <$5K | Health & Fitness |
  Takeaways: cute characters work at scale (Finch); pay-once can lead a category (Streaks); everyone A/B tests prices;
  big apps localise (Streaks 27 languages, HabitKit 17, both incl. Hindi); all run ads. HabitKit's top reviews ask for
  iCloud sync, Siri/Shortcuts, Health auto-logging, per-day reminder times, sub-habits/routines, Mac app.
- Decisions from that: launch unlock at **$4.99**, raise to ~$6.99 once reviews come in; category **Health & Fitness**
  (most plain trackers crowd Productivity); positioning **"cute like Finch, pay once like Streaks"**. Post-launch order:
  widget → Health steps → Siri/Shortcuts → iCloud sync; later: localise the store listing (Hindi, Spanish, German, Japanese).
- Rating prompt: native `requestReview` 2 s after the first ever completion (once per install, never in demo runs).
- Listing (to research in Astro before naming): name leads with the search term, e.g. "Blobby: Cute Habit Tracker";
  subtitle with different words ("Streaks, Routines & Goals"); keyword field 100 chars, no repeats, no competitor names.
  Health & Fitness · 4+ · promo codes for reviewers. Privacy label: Data Not Collected.
- Account: individual Apple Developer account (seller = legal name). Steps in `../APP-STORE-PUBLISHING-INDIA.md`.

## Launch checklist (Apple account approved 16 Dec 2026)
Individual membership, renews 16 Dec 2027. Team ID `97KG976L34` (not secret: it's inside every signed app).
Generic how-to and the agreement summary: `APP-STORE-PUBLISHING-INDIA.md` §2–2c on the laptop.
- [x] Paid Apps Agreement: legal entity (Entered Address) → bank (INR) → W-8BEN (Art. 7(1), 0%). Status "Processing" ~24 h
- [x] Small Business Program applied (approval ~2 weeks)
- [x] API key (team, Admin) + 4 GitHub secrets
- [x] Identifiers: App Group, App IDs `com.futureautomate.blobby` + `.widget`, both linked to the group
- [x] App record: "Blobby: Habit Tracker", Apple ID 6847789313, SKU `blobby`
- [x] IAP "Blobby Unlimited" `com.futureautomate.blobby.unlimited`: non-consumable, US $4.99, **India fixed at ₹299** (no auto FX/tax adjust there), Family Sharing ON (paywall promises it), review screenshot + notes. Status "Prepare for Submission": goes in with the 1.0 submission (Add for Review on the IAP, then on the version)
- [x] TestFlight: builds 2–5 uploaded by `release.yml`; **build 5 = 1.0 (submission build)**. Internal group "Me" (auto-distribute). External group "Friends": build 5 submitted to Beta App Review 16 Dec 10:54 IST (first review 12–48 h; later builds near-instant). Then Invite Testers → Create Public Link (limit ~50). Test Information filled (description, feedback email, privacy URL, review notes, no sign-in)
- [x] Version page 1.0: promo text, description, keywords (96/100), support/marketing URLs, © 2026 Tejas Shah, 8 screenshots (6.3" slot, 1206×2622, from store-screenshots.yml resized; Apple scales to other iPhones), build 5, review notes + contact, sign-in off, **Manually release**
- [x] App Information: subtitle "Cute buddies for daily habits", Health & Fitness / Productivity, Content Rights "no third-party content", **age rating 9+** (only "Health or Wellness Topics: Yes"; everything else none/no)
- [x] App Privacy: policy URL, "Data Not Collected" published
- [x] Pricing: Free. Availability 147 countries: **EU 27 off** (no DSA trader status) and **China mainland off** (needs security assessment + AIGC filing). Mac and Vision Pro availability **off** for v1 (untested). Public distribution
- [x] Beta App Review approved build 5 (17 Dec 2026, ~23 h). Next: Friends → Testers → Create Public Link (limit 50) → test the link on own iPhone → share
- [ ] Friends test via public link → fix anything → submit: Add for Review on IAP, then on 1.0 → Submit
- Analytics: no SDK in 1.0 (label "Data Not Collected"). Use App Store Connect Analytics (downloads, conversion, opted-in retention/crash counts), Sales and Trends, TestFlight → Crashes/Feedback, Xcode Organizer → Crashes on the Mac. Revisit TelemetryDeck for funnels in 1.1+ (would change the label)
- Known: ITMS-90725 warning (built with iOS 26.5 SDK; Xcode 27 SDK required from April 2027 → switch the workflow when the runner image has it). Support email futureautomate@gmail.com added to support + privacy pages (22 Dec).
- 22 Dec pre-submit check: agreements, bank, tax Active; medical-device declaration = No; headline screenshots uploaded (tools/store-shots/build.py); TestFlight 0 crashes/feedback; Small Business Program: enrolment submitted (confirmation pending).
- 23 Dec 00:28 IST: 1.0 (build 5) + Blobby Unlimited IAP submitted to App Review together (Waiting for Review). Manual release.
- 24 Dec: v1.0.1 (build 6) uploaded to TestFlight — fix: reminder still fired after a habit was done (widget logs now cancel today's reminder; reminder rebuilds serialised so quick taps can't race; late check-ins silence the reminder; ids are per date `habit-<uuid>-<yyyy-MM-dd>`). Ship as the first update right after 1.0 is approved.
- 25 Dec: 1.0 approved (Pending Developer Release), IAP Approved. Decision: hold the 1.0 release until 1.0.1 is tested. 1.0.1 build 7 adds the sticker strip: one horizontal scroll, 3 rows, 96 habit emoji (Apple's own), no keyboard picker.
- 25 Dec: build 8 (stickers clipped inside card outline) in Friends beta review. Rating prompt changed for build 9: was the first-ever completion (day 1, too early); now the first 3-day streak, once more at 14 days, also checked on app open so widget wins count. Build 9 upload blocked twice by no macOS runner (cancelled) — retry in the morning IST.
- TestFlight after launch: keep it for future betas. Testers' TestFlight build expires 90 days after upload; installing the App Store version replaces it and keeps habit data, but the sandbox Unlimited unlock does not carry over (use promo/offer codes for testers).
- Next versions: 1.1 Apple Health steps → Siri/Shortcuts → 1.2 iCloud sync (conflict handling, test on 2 devices)
- Agreement note: Blobby looks child-friendly, so per Schedule 2 §5.4 the paywall stays calm (no "Buy now"/"Upgrade now", no countdowns).

## Fix list from TestFlight build 2 (16 Dec 2026) — all fixed in v0.16.0 (re-test on build 3)

Purchase test passed: sandbox sheet showed ₹299 + "Beta testers are not charged", then "You've got Blobby Unlimited"; Settings shows Unlimited.

1. Onboarding "Your buddy" row: buddies are cut at the screen edges (row scrolls, half avatars show). Make it fit or wrap (2 rows), no clipping.
2. Onboarding "Pick your first habit": the mascot at the top is clipped (top half off-screen).
3. Paywall button says "Unlock for $4.99" but Apple's sheet charged ₹299. Check `Product.displayPrice` storefront in TestFlight (may be a sandbox quirk); the button must match the sheet.
4. Reports (Week/Month): with habits logged today it still says "— of all habits done" and "Add a habit to start your first week", rows say "Nothing due". Today/new habits should count.
5. Add habit: a reminder can be set after the check-in deadline (Wake up early: reminder 07:00, deadline 6:45 AM). Warn or snap the reminder before the deadline.
6. Home card title wraps ("Wake / up early") when the reminder chip is shown. Keep the title on one line (shrink/hide chip).
7. Paused row text "streak kept at 0" reads oddly; say "streak kept" or hide when 0.
8. Background brown circles look like stains on the dark theme; make them a soft glow.
9. "Deadline passed today" after midnight for bedtime habits; say "Missed last night".
10. Greeting "Hello, night owl, Tejas" has a double comma.
11. Brown circle behind avatar/"Today" title muddies the header.

12. Widget text nearly invisible in dark mode: `WidgetViews.swift` uses `Ink.color` (the outline ink, near-black at night) for names/values. Use `Ink.text` (moon-cream at night). Widget works otherwise: shows habits, + logs (water 1,250 → 1,500), ✓ shows done.
13. Medium widget shows 3 of 4 habits with no hint that more exist; show "+1 more" or fit 4.
14. Large widget: 4 rows leave the bottom half empty; use bigger rows or show a small summary/buddy.
15. Small widget shows a single habit; check it picks the most useful one (next not-done).

16. Reminder notification works (arrived on time, tapping opens the habit), but the title is cut: "Droplet is thirsty! Time for drink…". Keep titles short (~30 chars), detail in the body.
17. Habit detail: the "+250 ml · Drink water / Undo" toast sits on top of the "This week" dots, hiding them. Move it above the card or to the bottom edge.

## Parked

- **Home-screen widget** (v0.15.0, re-enabled): `BlobbyWidget/` + `Blobby/Shared/`. Small/medium/large; + logs a step, ✓ checks in (same rules as the app: never too early, late noted), 🕒 while a check-in window is closed; shows only today's scheduled habits; refreshes hourly + at midnight + on every log. Works in the Xcode Simulator and with real signing (TestFlight). Sideloadly strips App Groups, so on a sideloaded phone the widget installs but can't see habits. `AppAppearance` moved to its own app-only file (UIApplication.shared isn't allowed in extensions).
  Re-enable with a Mac or the paid account (see the comment in `project.yml`, git history v0.6.1).
- **Apple Health, iCloud sync**: need the paid account.
- **iPad layout**: next after the iPhone version settles.

## Decisions

- No login/accounts. Local "About you" (required nickname + buddy) instead; backup via export/import file.
- Night theme designed separately (indigo sky, plum cards, ink outlines stay dark); share images always light.

## Version log

- v0.1–v0.3 (2026-11-23): characters per habit, cartoon add sheet, cartoon delete, settings reset, app icon.
- v0.4: local reminders (work on free Apple ID), deep link to habit, edit habit, sample habits.
- v0.5–v0.6: levels + accessories, history calendar, sounds, widget attempt (parked: App Groups stripped).
- v0.7–v0.8: rest days, pause/resume, reorder, share cards, weekly recap, onboarding, undo toast, long-press menu.
- v0.8.2 (2026-11-24): cartoon header on habit screen; swipe-back kept.
- v0.9.0: Night theme (Auto/Light/Night) + accessibility (Dynamic Type, VoiceOver, Reduce Motion).
- v0.9.1: theme switch applies instantly (window style).
- v0.9.2–v0.9.3: Reports (week/month, browse back), About you, backup export/import. ✅ Verified on iPhone.
- v0.9.4: privacy manifest, no-encryption flag, privacy/support links in Settings; website + store-screenshot workflow.
- v0.10.5 (2026-11-27): simpler Reports + clearer week share card (%, habit-days, weekday letters, done/missed/not-due legend, mascot no longer covers the date, days before a habit started no longer count) — big % + bar, perfect days, vs last period, top habit; rows show done/due days with weekday letters; month calendar uses 3 shades (all/some/missed) + 'nothing due'.
- v0.10.6: share card leads with wins (% only when ≥60%), best streak line, includes today (done only), "Started <day>" label, footer spacing.
- v0.10.6 (cont.): share-card border drawn as overlay (never clipped); CI moved to macos-26 (Xcode 26, needed for App Store uploads); release.yml added (manual "Release to TestFlight", needs TEAM_ID / ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 secrets). Widget stays parked until the first TestFlight build works.
- v0.10.7: Reports/share card show the user's own buddy next to the overall number (not the top habit, which read as "Read = 25%"); "of all habits done"; week = last 7 days incl. today; today only counts once done (Habit.stats). Website: new report/share copy.
- v0.10.8: report rows — day letters no longer squeezed out (fixedSize + layoutPriority), names stay on one line. Website report/share images refreshed.
- v0.10.9: week share card redesigned — your buddy + one big good number, streak/perfect-day pills, "squad" row of habit characters filled by their week, one 7-day strip for all habits (★ = perfect day). No more dot grid.
- v0.11.0: design pass 1 — sample-data row only in hidden dev tools; Reset moved to bottom as a coral danger card; Today header stacks for large text; check-in cards show "⏰ 2h 10m left" instead of an empty bar; level-up copy rewritten.
- v0.11.1: report summary line has no trailing emoji (the 🌱 wrapped onto its own line and looked like a stray logo); smoothness — mascots animate at 30 fps (was 120), live blurs replaced by gradients, Add-habit picker characters static, Reports numbers cached (were recomputed every redraw); check-in card full width again; reset card readable at night; share card spaced out, names same size (wrap to 2 lines).
- v0.11.2: check-in window — bedtime habits open 5 h before the deadline, others 4 h; tapping earlier asks "Bit early for …? Check in anyway / Not yet" (EarlyCheckIn alert at app root). Unit test added.
- v0.12.0: freemium — Purchases (StoreKit 2) with 3 free habits, PaywallView (buddies + dashed spot, perks, Unlock/Restore, Privacy/Terms), Settings row, hidden dev toggle "Pretend Unlimited is bought"; review prompt after the first completion.
- v0.12.1: backup restore respects the free limit — free users restoring a backup with more than 3 habits get "Restore 3" (first 3) or "Unlock to restore all" (opens paywall, then re-offers the full restore); the backup file is never changed.
- v0.13.0: design round 2 build 1 — staggered card entrance; header buddy reacts (fills with the day, worried after 8 pm, parties when all done; "All done today! 🎉"); once-a-day all-done confetti + fanfare; "Up next" tag in the habit colour; Today shows only the newest accessory; mascot wobble follow-through after a tap; onboarding Next shakes + error haptic instead of greying out; friendlier reminder text; night done-ticks use the habit colour (one yellow per screen).
- v0.13.1: fix "Up next" tag never showing when first-time hints are off (demo, and hints already dismissed paths).
- v0.13.2: reminder/deadline quick-time chips set the wheel straight to that time (an animated wheel was scrolling and saving in-between times, ending at e.g. 4:56 AM).
- v0.13.3: "Pretend Unlimited is bought" + sample-data tools compile only into sideload test builds (CI flag BLOBBY_DEV); TestFlight/App Store builds can't unlock for free.
- v0.14.0 ("premium states" pass, from Tim Gabe's Psychology of Premium Apps): kind "Missed a day? No stress." popup once a day after a missed day ends a 2+ day run (accessories + best run kept, "Start again today" opens the habit); one free-limit wording everywhere ("X of 3 free buddy spots used" badge on paywall + Settings, "buddy spots" in restore); onboarding explains when notifications are refused; clearer bad-backup message.
- v0.15.0: widget back on (see Home-screen widget above) for Simulator testing on the Mac and for TestFlight.
- v1.0 (build 5): sticker emoji drawn into a cached bitmap (`EmojiImage`) and shown as an image; scaled text (v0.16.1) still let 🧘 blink in the widget.
- v1.0: version number for the App Store (the build must match the version page, 1.0). Same code as v0.16.1.
- v0.16.1: widget sticker emoji drawn at 24 pt and scaled down (🧘 on Meditate blinked in/out on every widget refresh at ~7 pt). Build 3 re-test passed: onboarding grid, picker, Reports Day 1, unlock restore, night glow.
- v0.16.0: TestFlight build-2 fix list (all 17): widget text colour + 4-up medium + filled large + actionable-first small; Reports "Day 1" state and "Due today" rows; onboarding buddy grid 3×2 and scrolling habit picker; paywall re-fetches price per storefront; reminder-after-deadline warning + auto 30 min before; one-line card titles; "Missed last night"; "Up late, Tejas?"; glow bubbles at night; short notification title + cheer subtitle; no Undo bar on the habit screen for step logs; paused text. CI shots o2/o3 onboarding, w1/w2 widgets (`-widgets`).
- v0.14.1: Sunny's rays no longer spin wildly for seconds after a check-in/undo (spin speed switched with "done", so the angle jumped by t*0.65 rad and the spring animated it). Steady speed now; checked every other character: none have a state-dependent rate.

## App Review pre-flight (reviewer spends ~90 s)
- Every button does something; no "coming soon". Widget: confirm on TestFlight that it shows real habits (App Group registered for both bundle IDs) before submitting.
- No login, so no demo account, Sign in with Apple or account deletion needed. Say so in Review Notes.
- IAP: product created + attached to the version, price loads on the paywall, Restore works. Review Notes: "Free plan has 3 habits; tap + for a 4th to see the one-time unlock."
- Permissions: only notifications, asked when the user turns a reminder on (never at launch).
- Dev tools absent from release builds (BLOBBY_DEV flag only in CI sideload builds).
- Store screenshots regenerated from the exact build being submitted.

- 29 Dec 22:20 IST: **1.0 RELEASED** to the App Store (147 countries). 1.0.1 (build 10: reminder fix, sticker strip, rating at 3-day streak) submitted to App Review, set to release automatically after approval, to all users at once. App Store link: https://apps.apple.com/app/id6847789313
- 29 Dec: iPhone Duo check: GitHub macos-26 runner has Xcode 26.6 / iOS 26.5 only, no Duo simulator (latest: iPhone 17 family, Air, 17e). Duo testing + Duo screenshots wait for an Xcode 27 runner (also needed for the April 2027 SDK rule) or the Mac. Re-check with the "Simulator check" workflow.
- 29 Dec: Name check. Another app "Blobby: Cute Habit Tracker" ($2.99) exists. USPTO "Blobby": no live mark for software/apps (BLOBBY pending = animated videos, class 35; software marks MR. BLOBBY/BLOBBYFISH dead). India not checked (CAPTCHA). Decision: keep the name Blobby; always share the direct link apps.apple.com/app/id6847789313.
- 30 Dec 08:50 IST: **1.0.1 (build 10) live** (auto-released after review).

## Launch and marketing (generic method: `../LAUNCH-AND-MARKETING-PLAYBOOK.md` on the laptop)
- Store: promo text (on 1.0 and 1.0.1) "Start 2027 with a buddy for every habit. Free to start, one-time unlock, no subscription. No ads, no account. Miss a day? Your buddy keeps everything it earned." Description opens with the hook "Your habits deserve a buddy." (no emoji: ASC rejects 🫧 and ✓).
- Apple nomination "Blobby launch - New Year 2027" submitted (App Launch, iPhone).
- Offer codes: campaign "Launch free Unlimited (testers + early users)", 500 one-time codes for Blobby Unlimited, expire 31 Mar 2027. For testers (thank-you) and creators who say yes; shared privately only, never in public posts (yet). Redeem: `https://apps.apple.com/redeem?ctx=offercodes&id=6847789313&code=CODE`.
- Posts: never mention how the app is built; no public TestFlight link; always the direct link apps.apple.com/app/id6847789313 (a same-named app exists).
- Schedule: 30 Dec LinkedIn + X text (morning), Reel 7:30 PM, r/iosapps 8:30 PM · 1 Jan Reel #2, r/getdisciplined, launch video "Start 2027 with a buddy" · Tue 5 Jan Product Hunt 1:31 PM IST.
- Creator outreach: Instagram cold DMs from @futureautomate (process in the playbook §3). Handles and replies: laptop `blobby/research/launch-log.md` (not in the public repo).
- After launch: turn off the TestFlight public link; testers get offer codes privately.
- Launch video: `tools/launch-ad/` — `ad.py` (flat 2D, pycairo → ffmpeg, 15.5 s) and `ad3d.html` + `cap3d.py` (cartoon 3D, three.js filmed with Playwright, 19 s, 1080×1080; `python3 cap3d.py preview 4.2 12.6` for frames, `render` for the mp4). Needs three.min.js (r160) and Nunito 800/900 TTFs next to it. Decision 30 Dec: 3D version is final for launch; no AI video tools (credits, off-model characters). Possible later: 9:16 cut for Reels.
- Store headline screenshots: `tools/store-shots/build.py` (Playwright canvas sliced into 1206×2622 panels).
- 31 Dec: 1.0.2 (build 11) to TestFlight. Friend's report: widget at 6 AM showed yesterday's 1,750 ml / 10,000 steps while the reminder said "3,000 ml to go". Cause 1: the widget timeline had one entry and waited for iOS to reload it (.after), and views used Date() at render time, so after midnight it kept yesterday's progress. Fix: 25 hourly entries (.atEnd), every widget value computed for the entry's date (good/finished/checked/barProgress/widgetStatus(at:)). Cause 2: logging from the widget never updated today's reminder text. Fix: the widget's Log button rewrites today's pending reminder with what's left (shared Habit.reminderBody). 2 new tests (28 total).
- 1 Jan 2027 9:35 IST: 1.0.2 (build 11) submitted to App Review without TestFlight testing (Tejas's call), automatic release to all users. Same morning: 3D launch video + New Year post on LinkedIn and X.
