# Bounty

Location-based competition game. Players share a game code, complete quests for coins and XP,
buy gear in the shop, and capture each other during set hours.

    bounty/
      server/    Node API (express, one JSON file for storage)
      ios/       SwiftUI client (iOS 17+)
      scripts/   dev.sh runs the server and a Cloudflare tunnel
      marketing/ landing page and App Store copy

## Server

    cd server && npm install && npm start      # listens on localhost:8787

## Tunnel (no domain yet)

    ./scripts/dev.sh

Prints an https://xxxx.trycloudflare.com address. It changes each run. Paste it into the
Server field on the app's sign-in screen (or Profile, Game section).

## Tunnel (your own domain)

    cloudflared tunnel login
    cloudflared tunnel create bounty
    cloudflared tunnel route dns bounty api.yourdomain.com
    # edit server/config.yml with the tunnel id and hostname
    cloudflared tunnel --config server/config.yml run bounty

Then set `defaultServer` in `ios/Sources/Support.swift` to https://api.yourdomain.com.

## iOS app

    brew install xcodegen
    cd ios && xcodegen && open Bounty.xcodeproj

Set your team under Signing, then run on a real device (location and multiplayer need one).
Without XcodeGen: create an iOS App project, delete its generated files, drag in `ios/Sources`,
and add NSLocationWhenInUseUsageDescription to Info.plist.

## Rules enforced by the server

- Captures only inside the daily capture window, within range, on active players.
- A player inside the privacy radius around their home is never sent to other phones and cannot be captured.
- Shield and Ward block captures, Armor plate absorbs one attempt, Cloak hides you from the map, Radar reveals everyone.
- Bounties placed on a player are paid to whoever captures them.
- Winner is the player with the most total XP when the game ends.

## Game modes

- **Assassin ring:** the host starts the game and every player is assigned one target. A capture passes the victim's target to you. Last player alive wins. Needs at least two players.
- **Free for all:** starts immediately. Anyone in range during a capture window can be captured. Highest XP wins at the end.

## Zones

The host taps the zone button on the map, moves the crosshair, and places a safe zone (no captures by or against anyone inside) or a hot zone (captures pay 50 percent more). Captures must also happen inside the main play area.

## Marketing page

`marketing/index.html` is a single static file. To host it free on GitHub Pages, rename `marketing` to `docs`, then enable Pages from the `/docs` folder in the repo settings. Replace the mailto address in the last section.

## Perks, Plus and friend codes

Every perk unlocks at a career level, and career XP is earned from quests and captures in every game. Plus ($4.99, one time) and friend codes unlock everything at once.

| Perk | Career level |
|---|---|
| Extra avatar icons | 4 |
| Up to 20 zones per game (5 free) | 7 |
| Games of up to 100 players (12 free) | 10 |
| Gold star beside your name | 14 |

Friend codes are permanent and work once. Mint them on the Pi itself:

    ./scripts/mint-codes.sh 5

Friends type the code under Profile, Perks, Friend code. The admin route refuses anything that arrives through the tunnel, so it can only be used from the Pi.

## Server on the Raspberry Pi

    cd ~/Bounty/server && cp .env.example .env && nano .env     # set ADMIN_KEY
    sudo cp bounty.service /etc/systemd/system/
    sudo systemctl enable --now bounty

Install cloudflared as a service too (`sudo cloudflared service install`), so both start on boot. Back up `data.json` now and then.

## Purchases

1. Create a non-consumable in App Store Connect with the ID `com.example.bounty.plus` (change `com.example.bounty` everywhere to your own bundle ID: `ios/project.yml`, `ios/Sources/Store.swift`, `server/.env`).
2. Download Apple Root CA - G3 (`AppleRootCA-G3.cer`) from apple.com/certificateauthority and put it in `server/`. The server checks every purchase against it.
3. For local testing in Xcode, choose Products.storekit under Edit Scheme, Run, Options, StoreKit Configuration, and start the server with `IAP_DEV=1`. Never use that on the live server.

## TestFlight from GitHub (no Mac)

Add these repo secrets: `ASC_KEY` (contents of the .p8 key), `ASC_KEY_ID`, `ASC_ISSUER_ID`, `TEAM_ID`. Create the app record in App Store Connect, then run the testflight workflow from the Actions tab. Friends install through the TestFlight app.
