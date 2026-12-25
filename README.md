# Nyx Tank 🐋

A fish tank for the iPhone, where every container on a home server is a fish.

- **The more memory it uses, the bigger the fish.** Whoever eats at least twice as much as the next one is the whale.
- **One family, one color.** `shop-api` and `shop-web` match, and the small ones swim together.
- **Asleep on the sand:** stopped on purpose. **Belly-up:** crashed.
- **The light follows the clock.** The crab has the news.

**Fishing, on the widget.** Tap the water to drop the hook, tap again when someone's mouth is at it. Whoever you catch goes into the album, and a tap on the crab opens it. The whale only bites right at its mouth.

**Fresh fish on demand.** The Shortcuts app has an action, "Refresh the Tank", for example for an automation.

**Live.** `tank.json` can name a `feed`: an address, for example of the server at home, that answers with the same kind of file.

```json
{ "feed": "http://…/tank.json", "running": { "name": 12.5 }, "asleep": ["name"], "crashed": ["name"] }
```

`server/` has a small one for Docker, in two containers that can look but not touch. Running ones come with their memory in MB. While the app is open it asks every five seconds, and things happen: a container that stops sinks to the sand and sleeps, one that crashes turns belly-up and floats to the surface, a new one swims in. The widgets ask about every twenty minutes. Without an answer the tank stays as it was.

In the app, tap a fish to see who it is and tap the water to feed them. Tilt the phone and the water stays level.

## Whose Turn

A second widget in the same app (`Turn/`): one Claude project as a chess clock. The side that has to move runs, with the time and what it is about, and after an hour on your side the flag falls. Pick the project under Edit Widget. The projects are made up for now, and the round arrow plays the next move. Time and hands run without a refresh. For everything else there is a Shortcuts action, "Refresh Whose Turn".

**With real projects.** `Turn/turn.json` can name a `feed` and a `key`. `server/turn/` has the other side, one file for Node without packages: it keeps the newest state, tells the widget, and pokes the phone through Apple's widget push when a turn changes. iOS limits how many pokes get through, so the widget also looks by itself about every twenty minutes. A poke carries no content, the widget still has to reach the feed.

## How can a widget swim?

iOS doesn't let a widget play animations. The one thing it moves by itself is a clock hand: a turn at a constant speed. Everything here is made of such turns:

- Two turns against each other make an oval instead of a circle, and a third one keeps the fish upright (`Widget/Hand.swift`).
- A fish that turns around is two pictures, each seen through half a plane that turns far below the tank.
- Light and bubbles hang on wheels that are much bigger than the widget.

The turning itself is a private effect of WidgetKit, found through [ClockHandKit](https://github.com/giljihun/ClockHandKit) (MIT). If Apple ever takes it away, the tank becomes a still picture.

## Build

Actions → Build → Run workflow. It leaves an unsigned `NyxTank.ipa` in the `dev` release, with pictures and a film from a simulated iPhone. On a simulated Home Screen no widget moves, not even a plain timer, so look at the fish in the widget gallery there. The fish in `Shared/tank.json` are made up.

**On your own phone**, with a paid Apple Developer team: `tools/install.sh` builds, signs and installs on a Mac with Xcode, and `tools/install.sh --check` says what's missing. With a free team, `tools/install.sh --test` installs a separate "Tank test" app instead, with its own ids and without widget push, good for 7 days. Widget push needs this signature. Your own `tank.json` and `turn.json` go into `private/`, which git ignores.

YHirsh × Nyx
