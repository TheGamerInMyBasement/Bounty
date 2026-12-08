# Bounty

Location-based competition game. Players share a game code, complete quests for coins and XP,
buy gear in the shop, and capture each other during set hours.

    bounty/
      server/    Node API (express, one JSON file for storage)
      ios/       SwiftUI client (iOS 17+)
      scripts/   dev.sh runs the server and a Cloudflare tunnel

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
