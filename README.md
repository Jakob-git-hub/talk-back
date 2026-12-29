# Talk Back — work in progress

Talk Back is a Godot 4.4.1 third-person street-interaction prototype. Open
`project.godot` in Godot and press F5, or run the Windows executable.

## Controls

Start from the menu, then use WASD to move, the mouse to look, Shift to sprint,
Space to jump and Ctrl to dodge. Left-click to punch; hold and release for a
charged punch. Right-click blocks. Aim toward someone and press Q to insult or
E to talk. G sits or stands near a seat; F leaves the seat. H changes shirt
when police cannot see you. Escape opens the pause menu; F3 toggles NPC debug
labels; F12 saves a screenshot and briefly displays its path.

## Try it

- Approach a pedestrian and stay close, walk away, or try E before a fight.
- Bump someone while walking or sprinting, then punch to trigger retaliation.
- Sit next to someone and watch their reaction. G or F gets up.
- Let a witness complete a call. Talk to an officer at heat 1, or escape sight
  and change shirts while being searched.
- Explore past the initial block to see the seeded streamed chunks.

The initial block spawns 60 pedestrians; neighboring chunks add more. Police,
seating, reactions, procedural chunks and the melee combo are integrated
prototypes, not complete implementations of the full design.

## Known limitations

Characters are stylized rather than adult-proportioned. Pedestrian knockouts
use skeletal physics, but poses and recovery still need tuning; officers use a
simple animated fall. Melee contact is approximate and combat animation and
sound still need tuning. Navigation avoids obstacles on a coarse grid, but
crowd routines and behavior are incomplete. Café, bus-stop and barber seating
are outdoor placeholders rather than fully realized locations. Police have
basic batons and tasers, but heat responses, vehicles, tactical units and
search remain simplified. The city still has basic geometry and visible
streaming limitations. More testing is needed for long-distance travel, 1440p
scaling and sustained performance during combat.

The `preview.tscn` scene is an in-project single-dummy combat test. Asset
sources and licenses are listed in `CREDITS.md`.
