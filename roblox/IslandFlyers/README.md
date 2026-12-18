# Island Flyers (Roblox)

A plane and helicopter flying game for Roblox. It is separate from the
Tidebreaker app in the rest of this repository and shares no code with it.

You start on an airfield island. Red kiosks spawn a plane, blue kiosks spawn a
helicopter, and you are put straight into the pilot seat.

- **Rings**: fly through the yellow rings for 10 coins each. Three easy ones sit
  off the end of the runway, and a loop of 24 circles the airfield.
- **Deliveries**: one helipad at a time has a green beacon. Land a helicopter on
  it for 50 coins, and the beacon moves to another island.
- Coins, rings and deliveries show on the leaderboard and are saved between visits.

## Controls

| | Plane | Helicopter |
|---|---|---|
| W / S | Throttle up / down | Forward / back |
| A / D | Turn | Turn |
| E | Climb | Up |
| Q | Dive | Down |
| Space | Get out | Get out |

A plane needs about a third throttle before it will leave the ground. On phones
the thumbstick replaces WASD and two on-screen buttons replace E and Q. Gamepads
use the left stick and the bumpers.

## Open it

1. Install [Roblox Studio](https://create.roblox.com/docs/studio/setup).
2. Open `IslandFlyers.rbxlx` in Studio and press **Play** (F5).
3. To put it on Roblox, use **File > Publish to Roblox** in Studio
   ([publishing guide](https://create.roblox.com/docs/production/publishing/publish-experiences-and-places)).

Saving only works in a published game. To test saving inside Studio, turn on
**Enable Studio Access to API Services** under **Game Settings > Security**.

## Layout

The place file holds only scripts. The map and the aircraft are built from code
when the server starts.

- `src/server/Main.server.luau`: spawning, scoring, deliveries, saved stats
- `src/server/WorldBuilder.luau`: ocean, islands, airfield, rings
- `src/server/VehicleBuilder.luau`: the plane and helicopter models
- `src/client/FlightController.client.luau`: flight controls and HUD

Tuning numbers (speeds, turn rates, rewards) are at the top of
`FlightController.client.luau` and `Main.server.luau`.

## Rebuild the place file

After editing the scripts, rebuild with [Rojo](https://rojo.space/docs/v7/getting-started/installation/):

```sh
rojo build default.project.json -o IslandFlyers.rbxlx
```
