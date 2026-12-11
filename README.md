# Hide and Seek: Prop Hunt

A Roblox hide and seek game. Hiders use a Prop Gun to turn into objects around town; a seeker picked by a spinning
wheel hunts them with a blaster. Players vote each round for Normal or Infection mode.

## What is in this repo

A **snapshot of the game's scripts** (Roblox Studio is the source of truth) plus the icon and thumbnail in `assets/`.
`.server.luau` is a `Script`, `.client.luau` is a `LocalScript`; folders mirror the Studio hierarchy.

The town map, parts, remote events (`Toast`, `LockEvent`, `ShootEvent`, `TagEvent`, `VoteEvent`, `SpinEvent`) and the
`HiderInput` input context live in the Roblox place and are not exported.

The admin panel is deliberately not part of this repo. `RoundManager` still listens on the
`ServerStorage.AdminCommand` BindableEvent for it, so keep that object.
