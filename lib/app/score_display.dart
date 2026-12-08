/// The game design shows points ten times the raw rule score, so a word is
/// worth dozens rather than a handful. The rules keep the raw score.
const scoreDisplayFactor = 10;

int shownPoints(int rawScore) => rawScore * scoreDisplayFactor;
