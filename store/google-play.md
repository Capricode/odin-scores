# Google Play listing: Open Game Scores

Values to enter in Play Console (package `ch.capricode.gamescores`).
Default language: English (United States). Limits in brackets.

## Main store listing (Grow users → Store presence → Main store listing)

| Field | Value |
|---|---|
| App name [30] | Open Game Scores |
| Short description [80] | Score keeper for Odin, Forest Shuffle, Sen and your own card and board games |

**Full description** [4000]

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
• Games and statistics stay on your phone.
• Works offline. Only the card recognition (37 MB) is downloaded once, the first time you scan a forest.
• A game in progress survives closing the app.

Open Game Scores is an independent app. It is not affiliated with or endorsed by Helvetiq (Odin), Lookout Games (Forest Shuffle) or Nasza Księgarnia (Sen).
```

**Graphics**

| Asset | File |
|---|---|
| App icon (512 × 512) | `play/icon_512.png` |
| Feature graphic (1024 × 500) | `headers/feature_graphic_1024x500.png` |
| Phone screenshots (1312 × 2622), in this order | `play/phone/01_odin_round.png` … `07_odin_score_entry.png` |
| 7" and 10" tablet screenshots | `screenshots/framed/iPad_Pro_13_inch_M5/*.png` (same order) |

The phone screenshots are the framed iPhone ones, widened to the 2:1 maximum
Play allows; they show an iOS status bar.

## Store settings (Grow users → Store presence → Store settings)

| Field | Value |
|---|---|
| App or game | App |
| Category | Entertainment |
| Tags | Score keeper, Board games, Card games (pick what is offered) |
| Email | a support address you want to publish (required, shown publicly) |
| Website | https://open-game-scores.apps2.livemotion.ch/ |
| Phone | leave empty |
| External marketing | on |

## App content (Policy → App content)

| Form | Answer |
|---|---|
| Privacy policy | https://open-game-scores.apps2.livemotion.ch/privacy.html |
| App access | All functionality is available without any access restrictions |
| Ads | No, my app does not contain ads |
| Content rating | Category "All other app types"; answer No to every question (no violence, sexuality, language, drugs, gambling; no user interaction, no sharing of location, no digital purchases) → Everyone / PEGI 3 / USK 0 |
| Target audience | 13–15, 16–17 and 18+ (leaving out under-13 keeps the app out of the Families programme); "Could your app unintentionally appeal to children?" No |
| News app | No |
| COVID-19 contact tracing | My app is not a publicly available COVID-19 app |
| Data safety | "Does your app collect or share any of the required user data types?" **No**. Encryption in transit: Yes (the model download uses HTTPS). Account creation: none. Deletion request URL: not needed |
| Government app | No |
| Financial features | My app doesn't provide any financial features |
| Health | My app does not have any health features |
| Advertising ID | No (the app has no `AD_ID` permission) |

No photo, media or camera permission declarations are needed: the app
declares only `INTERNET` and uses the system photo picker and camera app.

## Pricing and countries

Free; all countries and regions.

## Release

Built with `tool/android_release.sh <version> <build>` (signs with the upload
key; Google re-signs with the app signing key). 0.1.0 (5) is on the internal
testing track.

Release notes (en-US) [500]:

```
First release: score keeping for Odin, Forest Shuffle and Sen, your own games, statistics and photo recognition of Forest Shuffle cards.
```
