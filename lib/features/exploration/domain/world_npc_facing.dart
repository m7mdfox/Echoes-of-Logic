/// Direction an NPC faces in the authored world.
///
/// This is deliberately separate from the character feature's `CharacterFacing`
/// so the exploration domain stays independent of character rendering types.
/// The engine maps it to a `CharacterFacing` when it builds an `NpcComponent`.
enum WorldNpcFacing { down, left, right, up }
