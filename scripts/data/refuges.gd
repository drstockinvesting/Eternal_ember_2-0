class_name Refuges
extends RefCounted
## The places of rest on the climb, on floors 11, 21 ... 91: who is there, what is said, and how the light is. How each is built is in scripts/world/refuge.gd.
## Each belongs to the ten floors above it. What King Edric left behind in them tells what became of him; nobody ever says it outright, and nobody may:
## not who waits at the top, not what broke the ember, not how Maren died. That she is dead is told once, in her garden on floor 61.

const FIRST := 11
const LAST := 91
const EVERY := 10
const GUARDS := 11            ## whose armour lies in the chapel; the captain sent twelve, and the twelfth is on floor 81

const R := Story.PRINCE

## look = what differs from Looks.DEFAULTS.   sound = what one hears there.   rest = what the place of rest is called.
## said = the first meeting, [who, what].     after = what they say when spoken to again: who -> line.
const ALL := {
	11: {"id": "quench", "name": "The Quenching Room", "sound": "forge", "rest": "Rest at the forge",
		"look": {"wall": "brick", "moss": Color(0.12, 0.13, 0.13, 0.6), "wet": 1.0, "fog": Color(0.012, 0.02, 0.026), "ambient": Color(0.44, 0.5, 0.55), "sun": Color(0.7, 0.84, 0.95), "torch": Color(1.0, 0.5, 0.16), "tint": Color(0.94, 0.97, 1.0)},
		"said": [
			["A smith", "Shut that behind you! ...Prince Rowan? We took you for one of them."],
			[R, "You've been up here since the explosion?"],
			["A smith", "The halls above caught fire and never went out. So we hold this door, and what's up there stays up there."],
			[R, "Did my father come this way?"],
			["A smith", "King Edric? At a dead run. I shouted after him. He never said a word."],
			["Her brother", "He went into that fire like it wasn't there."],
			[R, "Then open it. I'm going after him."],
			["A smith", "Watch the vents. When they glow, be somewhere else."]],
		"after": {"A smith": "Sit by the forge a while. That fire's one of ours.", "Her brother": "We bar it again once you're through. No offense, my prince."}},
	21: {"id": "warm", "name": "The Warm Room", "sound": "kettle", "rest": "Rest by the kettle",
		"look": {"wall": "ashlar", "floor": "floor_planks", "path": "floor_planks", "grates": false, "moss": Color(0.4, 0.46, 0.54, 0.35), "dirt": 0.4, "fog": Color(0.03, 0.016, 0.009), "ambient": Color(0.56, 0.48, 0.42), "sun": Color(1.0, 0.86, 0.7), "torch": Color(1.0, 0.6, 0.24), "tint": Color(1.0, 0.95, 0.88)},
		"said": [
			["A child", "It's the prince! I told you somebody would come!"],
			["The cook", "Sit, sit. There's soup. It's mostly water by now, but it's hot."],
			[R, "That cloak. That's my father's."],
			["A child", "He put it on me. He said he didn't feel the cold anymore."],
			["The cook", "There's ice on those stairs as thick as my arm, and he walked up them in his shirt. That's not like him."],
			[R, "Did he say anything else?"],
			["A child", "He said to stay by the fire."],
			["The cook", "Keep moving up there, my prince. It's the ones who stop that freeze."]],
		"after": {"The cook": "There's always a bowl for you. Don't let it go cold.", "A child": "It's too big. But it's really warm."}},
	31: {"id": "dock", "name": "The Lantern Dock", "sound": "water", "rest": "Rest by the lamps",
		"look": {"wall": "rock", "grates": false, "moss": Color(0.13, 0.18, 0.15, 0.9), "wet": 1.0, "fog": Color(0.004, 0.014, 0.02), "ambient": Color(0.38, 0.46, 0.52), "sun": Color(0.55, 0.78, 0.9), "torch": Color(1.0, 0.72, 0.34), "tint": Color(0.9, 0.97, 1.0)},
		"said": [
			["The ferryman", "Mind the edge. It's deeper than it looks, and it isn't empty."],
			[R, "There was never a lake in this tower."],
			["The ferryman", "The cisterns burst when the light went out. Drowned the halls above, and the watch along with them. Some of them still walk their rounds."],
			[R, "And the king? Did you take him across?"],
			["The ferryman", "I told him to wait for the boat. He never did wait, that one. He walked straight in, up to his chest."],
			["The ferryman", "And the water moved out of his way. Thirty years I've rowed, and I never saw it do that for anybody."],
			[R, "I don't have time to wait for a boat either."],
			["The ferryman", "No. You wouldn't. When a wave comes at you, jump it. Don't argue with it."]],
		"after": {"The ferryman": "I keep the lamps lit. Somebody might still come back this way."}},
	41: {"id": "candle", "name": "The Last Candle", "sound": "quill", "rest": "Rest by the candle",
		"look": {"wall": "shelf", "floor": "floor_planks", "path": "floor_planks", "grates": false, "unlit": true, "moss": Color(0.08, 0.08, 0.09, 0.4), "dirt": 0.3, "fog": Color(0.004, 0.005, 0.014), "ambient": Color(0.3, 0.33, 0.5), "sun": Color(0.4, 0.48, 0.8), "torch": Color(1.0, 0.68, 0.32), "sconce": "sconce_candles", "flame": 0.0, "tint": Color(0.92, 0.92, 1.0)},
		"said": [
			["The scribe", "Close the door, please. This is my last candle, and there is a great deal left to write."],
			[R, "What are you writing?"],
			["The scribe", "All of it. How the kingdom began, with a boy, a girl and a light in a cave. The shelves above have started to forget. This book will not."],
			[R, "There's a page missing."],
			["The scribe", "King Edric took it. It was the page about the ember."],
			[R, "What did it say?"],
			["The scribe", "That the boy should have died on that mountain, and did not. He read it twice. Then he tore it out, and he would not tell me why."],
			["The scribe", "If the lights go out up there, look for the one who carries a candle. The others are only copies."]],
		"after": {"The scribe": "I have left room for you in it, Prince Rowan. Try to make it a long chapter."}},
	51: {"id": "chapel", "name": "The Empty Chapel", "sound": "empty", "music": "", "rest": "Rest before the altar",
		"look": {"wall": "ashlar", "moss": Color(0.2, 0.19, 0.23, 0.4), "wet": 0.35, "fog": Color(0.034, 0.03, 0.048), "ambient": Color(0.52, 0.5, 0.62), "sun": Color(0.88, 0.84, 1.0), "torch": Color(0.95, 0.86, 0.78), "cold": 0.6, "tint": Color(0.95, 0.93, 1.0)},
		"said": [
			[R, "Hello?"],
			[R, "This is the guards' armor. The ones the captain sent."],
			[R, "Somebody laid it all out. Every strap done up, every sword straight."],
			[R, "Father does that. He taught me to put a sword down that way."],
			[R, "...Then where are the men who wore it?"]],
		"after": {"": "Eleven of them. The captain said nobody came back."}},
	61: {"id": "garden", "name": "The Queen's Garden", "sound": "garden", "rest": "Rest on the queen's bench",
		"look": {"wall": "ashlar", "floor": "floor_dirt", "path": "floor_flag", "grates": false, "moss": Color(0.085, 0.12, 0.05, 0.55), "wet": 0.0, "fog": Color(0.42, 0.58, 0.72), "ambient": Color(0.74, 0.78, 0.8), "sun": Color(1.0, 0.92, 0.74), "torch": Color(1.0, 0.7, 0.36), "tint": Color(1.0, 1.0, 0.96), "day": true},
		"said": [
			["The gardener", "Prince Rowan. Come in, come in. Mind the mushrooms."],
			[R, "It's still green here. Everything below is dying."],
			["The gardener", "Your mother planted all of this. Mushrooms, in a royal garden! She said they made her think of the day your father came up the mountain to find her."],
			[R, "He was here, wasn't he?"],
			["The gardener", "He sat on her bench a long time. I brought him water. He didn't touch it."],
			["The gardener", "He told me she's gone, my prince. Queen Maren is dead. That's all he said, and then he said her name again."],
			[R, "No. They're digging. They're going to reach her."],
			["The gardener", "I'm so sorry."],
			[R, "...Then I have to find him. He shouldn't be alone."],
			["The gardener", "The roots have the stairs from here. If anything up there blooms, cut the flowers first. They feed the rest."]],
		"after": {"The gardener": "I'll keep it growing. She'd never forgive me if I didn't."}},
	71: {"id": "servants", "name": "The Servants' Passage", "sound": "whisper", "rest": "Rest by the stove",
		"look": {"wall": "brick", "floor": "floor_planks", "path": "floor_planks", "grates": false, "moss": Color(0.14, 0.12, 0.09, 0.6), "dirt": 0.7, "fog": Color(0.022, 0.014, 0.007), "ambient": Color(0.44, 0.39, 0.34), "sun": Color(1.0, 0.82, 0.5), "torch": Color(1.0, 0.68, 0.3), "sconce": "sconce_candles", "flame": 0.0, "tint": Color(0.95, 0.88, 0.78)},
		"said": [
			["A maid", "Shh! Not so loud. They'll hear you through the wall."],
			[R, "Who will?"],
			["A maid", "The ones in gold. One of them wears a crown and says he's the king. He never was. He just likes it when people bow."],
			["A footman", "So we stay in here. Nobody ever looks for the servants."],
			[R, "My father came through. You could have helped him."],
			["A maid", "We hid from him, my prince."],
			[R, "From my father?"],
			["A maid", "I've brought him his breakfast for twenty years. He walked past, on the other side of these boards, and I was afraid to breathe."],
			["A footman", "The one with the crown, when he lifts his sword and waits, don't swing. That's what he wants."]],
		"after": {"A maid": "Quietly, please. Quietly.", "A footman": "Follow the wall up. It comes out behind the curtains."}},
	81: {"id": "balcony", "name": "The Broken Balcony", "sound": "wind", "rest": "Rest by the fire",
		"look": {"wall": "storm", "grates": false, "moss": Color(0.17, 0.2, 0.2, 0.5), "wet": 0.25, "fog": Color(0.115, 0.135, 0.17), "ambient": Color(0.58, 0.62, 0.72), "sun": Color(1.0, 0.86, 0.7), "torch": Color(1.0, 0.62, 0.28), "tint": Color(0.92, 0.95, 1.0), "day": true},
		"said": [
			["The last guard", "That's far enough! ...My prince? You climbed all this way?"],
			[R, "You went up after the king. All twelve of you."],
			["The last guard", "I'm what's left."],
			[R, "Did you find him?"],
			["The last guard", "I found somebody. He had the king's walk. He had his voice. I got down on my knees."],
			["The last guard", "That wasn't the king anymore."],
			[R, "You're wrong."],
			["The last guard", "I hope I am. Look out there, my prince. That's everything he ever built. He went right past it and never turned his head."],
			["The last guard", "When the floor lights up under you, move. That's where the lightning comes down."]],
		"after": {"The last guard": "I'll hold this stair. It's the only thing left I know how to do."}},
	91: {"id": "keeper", "name": "The Ember Keeper's Room", "sound": "embers", "music": "", "rest": "Rest by the last fire",
		"look": {"wall": "ashlar", "floor": "floor_planks", "path": "floor_planks", "grates": false, "moss": Color(0.12, 0.09, 0.08, 0.6), "dirt": 0.4, "fog": Color(0.026, 0.01, 0.007), "ambient": Color(0.5, 0.42, 0.44), "sun": Color(1.0, 0.76, 0.66), "torch": Color(1.0, 0.44, 0.14), "tint": Color(0.96, 0.9, 0.88)},
		"said": [
			[R, "The keeper's room. The fire's still going."],
			[R, "...That's his walking stick."],
			[R, "The one from the mountain. He's had it by his bed my whole life. Nobody was allowed to touch it."],
			[R, "He left it at the door."]],
		"after": {"": "He left it at the door."}},
}


static func has(level: int) -> bool: return ALL.has(level)


## The refuge a hero who falls on this floor wakes in, or climbs back down to: the last one on the way. 0 = the Hearth.
static func below(level: int) -> int:
	if level <= FIRST: return 0
	return mini(FIRST + (level - 1 - FIRST) / EVERY * EVERY, LAST)


static func title(level: int) -> String: return ALL[level].name


## "Floor 11, a place of rest"; any other floor as in Looks.floor_line.
static func floor_line(level: int) -> String:
	return "Floor %d, a place of rest" % level if has(level) else Looks.floor_line(level)


## What the ten floors above it are called.
static func leads_to(level: int) -> String: return Looks.theme(level).name
