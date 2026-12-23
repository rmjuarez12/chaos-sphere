class_name StageRank
extends RefCounted
## The grades a clear can get. A stage's rank averages the grade for its time and
## the one for the HP lost (see the Rank group in Level).

## Higher is better; NONE = not graded, or never cleared.
enum Grade { NONE = -1, C, B, A, S }

const LETTERS: Dictionary[Grade, String] = {Grade.C: "C", Grade.B: "B", Grade.A: "A", Grade.S: "S"}
const COLORS: Dictionary[Grade, Color] = {
	Grade.C: Color(0.72, 0.76, 0.82),
	Grade.B: Color(0.4, 0.75, 1.0),
	Grade.A: Color(0.45, 1.0, 0.5),
	Grade.S: Color(1.0, 0.82, 0.25),
}


## Grade for a figure where less is better, given the most each grade allows.
static func rate(value: float, s_limit: float, a_limit: float, b_limit: float) -> Grade:
	if value <= s_limit:
		return Grade.S
	if value <= a_limit:
		return Grade.A
	return Grade.B if value <= b_limit else Grade.C


## Halves round down, so an S takes an S in both. A missing grade doesn't count.
static func combine(first: Grade, second: Grade) -> Grade:
	if first == Grade.NONE or second == Grade.NONE:
		return maxi(first, second) as Grade
	return floori((first + second) / 2.0) as Grade


## Empty for NONE.
static func get_letter(grade: Grade) -> String:
	return LETTERS.get(grade, "")


## NONE for anything that isn't a grade's letter.
static func from_letter(letter: String) -> Grade:
	var grade: Variant = LETTERS.find_key(letter)
	return Grade.NONE if grade == null else grade as Grade


static func get_color(grade: Grade) -> Color:
	return COLORS.get(grade, Color.WHITE)
