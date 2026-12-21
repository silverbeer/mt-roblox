# mt-roblox

Kick prototype for a MissingTable Roblox game. One question to answer: **is
bending a ball around the wall fun?** No clubs, saving or MT API yet.

- **Open goal**: learn aim and power. Slight aim help.
- **The wall**: every straight path to goal is blocked. Curl it.

Swipe up to shoot. Direction = aim, speed = power, bend in the swipe = curl.
A mouse drag works too.

## Run it

1. Create a Roblox account and install Studio from <https://create.roblox.com>.
2. `brew install rojo luau stylua selene`
3. `./build.sh`, then `open build/mt-roblox.rbxlx`
4. Press Play (F5) in Studio.

Judge the feel on a real phone, not a mouse: see Publishing.

## Publishing

Every merge to `main` that passes CI is published to the private test game
(place `103338913293171`). On your phone, leave the game fully and rejoin to get
the new version.

CI needs one secret, `ROBLOX_API_KEY`: a Creator Dashboard API key owned by your
user, with **universe** access to this game only and the **publish** operation.
Set it from your own terminal so it never lands in a transcript:

```bash
gh secret set ROBLOX_API_KEY --repo silverbeer/mt-roblox
```

Publishing from Studio still works, but CI will overwrite it on the next merge.

## Tune it

All the feel numbers are in `src/shared/Config.luau`. Change one, run
`./build.sh`, reopen the file. Edits made inside Studio do not come back to
this repo.

| Feels like | Change |
|---|---|
| Too floaty / too heavy | `Kick.Gravity` up / down |
| Always over the bar | `Swipe.FastSpeed` up |
| Can't get enough power | `Swipe.FastSpeed` down |
| Not bendy enough | `Kick.MaxCurl` up, or `Swipe.BendFull` down |
| Straight shots curl by accident | `Swipe.BendDeadzone` up |

The tests fail if a change lets a straight shot beat the wall, or makes any
target impossible.

## Layout

- `src/shared`: `Swipe` (path to aim, power, curl) and `Flight` (path of the
  ball). Plain Luau, tested outside Roblox.
- `src/client`: pitch, HUD and round logic.
- `tests/run.luau`: `luau tests/run.luau`

Scores are worked out on the player's device, so they can be faked. The server
must replay shots through `Flight` before any score is saved or shared.
