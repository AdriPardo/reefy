/// Colors a round can sort.
///
/// Declaration order is the left-to-right order of the containers. A round
/// starts with the first three and unlocks the rest through its difficulty
/// schedule, so a new color always adds a container on the right.
enum ObjectColor { red, blue, yellow, green, purple }

/// What an object asks of the player, on top of its color.
///
/// - [normal]: tap the container of its color.
/// - [wild]: any container is correct and scores double.
/// - [bomb]: do not tap. Letting it leave the belt is the correct play.
/// - [chameleon]: switches to another color halfway down the belt.
/// - [coin]: a normal object that also drops one coin when sorted.
enum ObjectKind { normal, wild, bomb, chameleon, coin }
