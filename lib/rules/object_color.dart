/// Fish species colors. A round opens with the first three and the
/// difficulty schedule adds the rest one at a time.
enum ObjectColor { red, blue, yellow, green, purple }

/// What a fish asks of the player, on top of its size.
///
/// - [normal]: eat it if it is smaller than you, dodge it if it is bigger.
/// - [wild]: a golden fish. Always edible, scores double.
/// - [bomb]: a jellyfish. Never touch it; letting it pass is the right play.
/// - [chameleon]: a pufferfish. Small and edible until it puffs up halfway
///   down the screen, then too big to eat.
/// - [coin]: a small fish carrying a pearl that drops one coin when eaten.
enum ObjectKind { normal, wild, bomb, chameleon, coin }
