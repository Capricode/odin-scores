# App Store listing: Open Game Scores

Values to enter in App Store Connect (app 6852871506, bundle ID
`ch.capricode.gamescores`). Language: English (U.S.). Limits in brackets.

## App information

| Field | Value |
|---|---|
| Name [30] | Open Game Scores |
| Subtitle [30] | Score keeper for card games |
| Primary category | Entertainment |
| Secondary category | Utilities |
| Content rights | "Yes, it contains third-party content" and "I have the necessary rights" only once the publishers allowed the box images in `assets/boxes/`; open-source code and the RF-DETR model are licensed (see the in-app licences). Without that permission, remove the box images and answer "No" |
| Age rating | Answer "None" / "No" to every question → 4+ |
| Price | Free, all territories |

## Version 0.1.0

**Promotional text** [170]

> Keep score for Odin, Forest Shuffle, Sen or any game you set up yourself. Snap a photo of your forest and every card is counted.

**Description** [4000]

```
Open Game Scores keeps score at the table, so nobody needs pen and paper. Built in: Odin, Forest Shuffle and Sen. Any other game: set it up yourself in a minute.

ODIN
• Tap a player, tap their points: totals add up by themselves.
• The game ends when someone reaches 15 points, and the lowest total wins.
• Up to six players fit on one screen.
• Undo a round, or let a player leave in the middle of a game.
• End-of-game awards: Ice Cold, Disaster Round, Comeback and Close Call.

FOREST SHUFFLE
• Take a photo of each forest. The app recognises the cards and counts the points: trees and shrubs, the cards on top, below and beside them, and the cave.
• A card missed or misread? Fix it by hand in a few taps.
• Points stay hidden until every forest is entered. Then the winner is revealed, with the points of every card.

SEN
• Count the ravens round by round; the game ends at 100 and the fewest ravens win.
• Mark who said "Wake up!" and the 0 or the 5-point penalty is applied for you.
• Awards at the end: Early Bird, Rude Awakening, Nightmare and Comeback.

YOUR OWN GAMES
• Score round by round, or count points per category at the end.
• End by hand, at a target score or after a number of rounds.
• Highest or lowest wins; ties shared or broken by a category or an extra number.

STATISTICS
• Leaderboard with wins, games played and win rate
• Win streaks, records and everyone's nemesis
• Export and import your statistics

PRIVATE BY DESIGN
• No account, no ads, no tracking.
• Photos are analysed on your device and never uploaded.
• Games and statistics stay on your phone, and work offline.
• A game in progress survives closing the app.

Open Game Scores is an independent app. It is not affiliated with or endorsed by Helvetiq (Odin), Lookout Games (Forest Shuffle) or Nasza Księgarnia (Sen).
```

**Keywords** [100, comma-separated, no trademarks]

```
score,scorekeeper,score pad,scoreboard,points,tally,counter,card game,board game,leaderboard,stats
```

| Field | Value |
|---|---|
| Support URL | https://open-game-scores.apps2.livemotion.ch/support.html |
| Marketing URL (optional) | https://open-game-scores.apps2.livemotion.ch/ |
| Privacy policy URL | https://open-game-scores.apps2.livemotion.ch/privacy.html |
| Copyright | 2026 Livemotion GmbH |
| Version | 0.1.0 |
| Build | 3 |

## App privacy

Data collection: **"No, we do not collect data from this app."** The only
network request is a one-time HTTPS download of the card recognition model
(a static file from models.apps2.livemotion.ch, which doesn't log requests);
nothing is sent with it. Photos are analysed on the device; names, scores and
statistics stay in local storage.

## Export compliance

The app uses no encryption of its own; its only network request (the model
download) uses standard HTTPS, which is exempt. `ITSAppUsesNonExemptEncryption = NO` is in
`Info.plist` from build 3 on; for builds 1 and 2 answer "None of the
algorithms mentioned above".

## App Review information

Sign-in required: **No**.

Notes:

```
Open Game Scores is a score keeper for the card games Odin, Forest Shuffle and Sen, and for games the user sets up. No account is needed. The only network access is a one-time download of the card recognition model (37 MB) the first time a Forest Shuffle photo is analysed; everything else works offline.

To try it: add two or more players on the start screen, pick a game and tap Start.
• Odin: tap a player and choose their round score.
• Forest Shuffle: tap a player. "Take photo" / "Choose photo" recognises the cards in a photo of the forest on the device (camera and photo access are only requested for this). Without the physical cards you can enter a forest by hand with "Add tree or shrub". Tap "Finish game" when every forest is entered to see the scores.

The card recognition model runs entirely on the device; nothing is uploaded.
```

## Screenshots

Taken with `tool/app_store_screenshots.sh` (integration test on the iOS
simulator with sample games). Upload in this order:

| # | File | Shows |
|---|---|---|
| 1 | 01_odin_round | Odin round in progress, win streak 🔥 |
| 2 | 04_forest_results | Forest Shuffle results |
| 3 | 06_forest_editor | Forest recognised from a photo, editable |
| 4 | 05_forest_breakdown | Points per card |
| 5 | 03_odin_game_over | Odin winner and awards |
| 6 | 07_odin_stats | Statistics: leaderboard, streaks, records |
| 7 | 02_odin_score_entry | Entering a score |

- iPhone with Dynamic Island (1206 × 2622): `iPhone_17_Pro/`. App Store Connect asks for 6.1"/6.3" sizes there (1179 × 2556 or 1206 × 2622); 6.9" screenshots are rejected as "File dimensions are invalid"
- iPad 13" (2064 × 2752): `iPad_Pro_13_inch_M5/` (required because the app runs on iPad)
- `framed/`: the same screens with a caption above, as an alternative

App icon: taken from the build (`ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png`), nothing to upload.

## Header images

Made with `tool/header_images.py` from the iPhone screenshots, in `headers/`:

- `feature_graphic_1024x500.png`: Google Play feature graphic (required for a Play listing)
- `social_1200x630.png`: link preview; also `web/social.png`, referenced by the Open Graph tags in `web/index.html`

The App Store has no header image. The app still has Flutter's default icon:
it needs its own before submission, and then belongs in the header images too.

