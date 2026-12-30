class_name Story
extends RefCounted
## The opening: its chapters, every word spoken in it, and the animals of the mountain. How it plays is in scripts/story/opening.gd.
## Edric and Maren are the boy and the girl; Rowan is their son. Nobody is called king, queen or prince before Rowan is home again: that is where the
## player is to put the names together. Three things must not be given away here: who Edric becomes, what broke the ember, and what became of Maren.
## Many of these lines are the author's own (commit edcc365). Do not reword those.

const DONE := "done"
## Chapters in order. The save remembers the one being played.
const CHAPTERS: Array[String] = ["village", "mountain", "cave", "hunt", "prince"]
const PLACES := {"village": "The village", "mountain": "The mountain path", "cave": "The cave", "hunt": "The hunting camp", "prince": "The road home"}

## Lines are [who, what]. "" = no name shown.
const BOY := "Edric"
const GIRL := "Maren"
const PRINCE := "Rowan"
const MOTHER := "Maren's mother"
const CAPTAIN := "Captain of the guard"

const OVERHEARD: Array[String] = ["Maren should have been back by now...", "It's only mushrooms. She knows the way."]
const VILLAGE: Array[Array] = [
	[MOTHER, "My daughter went up the mountain at first light, for mushrooms. She should have been back a long time ago."],
	["The woodcutter", "There are wolves up there. Bold ones. I've stopped cutting past the second bend to stay clear of them."],
	[BOY, "Which way did Maren go?"],
	[MOTHER, "The high path, to the old cave. She says the best ones grow there."],
	["The woodcutter", "The men are out working in the fields until dark. What can we do until then?"],
	[BOY, "Dark is a long way off. I'll go now."],
	[MOTHER, "Bless you, Edric. Bring my Maren home."],
	["The woodcutter", "...Then take my walking stick, at least. The mountain can get pretty steep."]]
## Said once by whoever the boy stops to talk to on his way round.
const GOSSIP := {
	"smith": ["The farmer", "Lost, Edric? You've lived here all your life. If it's news you want, they're all at the well."],
	"child": ["A child", "Maren said she'd bring me the biggest mushroom on the mountain!"],
	"after": ["The farmer", "Up the mountain, with a stick? You've more heart than sense, Edric."]}

const BASKET := "Maren's basket. She's close."
const CORNERED: Array[String] = ["Get away! Get away from me!", "Edric! The light in the rock... it's getting brighter!"]
const DOWN: Array[String] = ["Get up, Edric! Please, get up!", "How is he still standing...?"]
const RESCUE: Array[Array] = [
	[BOY, "It's over. Are you okay, Maren?"],
	[GIRL, "Edric... I think so. You came all the way up here with a stick?"],
	[GIRL, "Edric, behind you!"]]
const AFTER: Array[Array] = [
	[GIRL, "There was blood everywhere. Nobody gets up from that."],
	[BOY, "I don't know."],
	[GIRL, "That...ember...it's following you."]]

## Three pictures, a few seconds each.
const RISE: Array[String] = ["The ember followed Edric and Maren home.", "Around its light, the village became a small kingdom.", "The kingdom became a mighty fortress, and its tallest tower held the ember."]

const HUNT := "Three weeks out. I should start for home tomorrow."
const BLAST := "That was home..."
const HOMEWARD: Array[String] = ["Nobody on the walls. Nobody at the gate.", "Smoke... That's coming from inside."]
const HEADING := "They aren't even looking at me. They're all going to the castle."
const RESISTANCE: Array[Array] = [
	[CAPTAIN, "Hold! Hold, it's the prince! My prince, I'm glad you're here!"],
	[PRINCE, "I saw the explosion. What happened?"],
	[CAPTAIN, "We don't know. We heard the blast and then the fiends just started showing up everywhere!"],
	["A hunter", "Most of them walk straight past us. Whatever they want, it's in the castle."],
	[PRINCE, "My mother and father. Where are they?"],
	[CAPTAIN, "The queen has been resting in the royal quarters. We're trying to clear the path there now. It's all come down. Big, heavy stones, right across the way."],
	["A hunter", "I will stay here and help remove the rubble. I hope she's ok!"],
	[CAPTAIN, "The last we saw the king, he was racing up the tower. We sent guards, but none have returned."],
	["A hunter", "That's King Edric for you. He once went up a mountain with nothing but a stick, to find Queen Maren. He never did wait for help."],
	[PRINCE, "I'm going to look for my father. Get to my mother."],
	[CAPTAIN, "We won't stop digging till we reach her. Go!"]]
const DIGGING := "Go on, Prince Rowan! We'll get through to Queen Maren."

## Animals. Same fields as Foes.MOBS; "shy" ones never attack.
const BEASTS := {
	"rat": {"name": "Rock Rat", "model": "Rat", "hp": 7.0, "dmg": 0.0, "speed": 4.4, "poise": 4.0, "embers": 0, "scale": 0.5, "shy": true, "attacks": []},
	"wolf": {"name": "Wolf", "model": "Wolf", "hp": 26.0, "dmg": 2.5, "speed": 5.6, "poise": 14.0, "embers": 0, "scale": 1.0, "tint": Color(1.7, 1.62, 1.55),
		"attacks": [
			{"id": "bite", "anim": "Bite", "hit": [0.4], "wind": 0.62, "reach": 2.3, "lunge": 1.8},
			{"id": "pounce", "anim": "Pounce", "hit": [0.72], "wind": 0.85, "max": 7.0, "min": 3.2, "lunge": 5.5, "dmg": 1.2}]},
	"alpha": {"name": "The Great Wolf", "model": "Wolf", "hp": 520.0, "dmg": 17.0, "speed": 5.4, "poise": 90.0, "embers": 0, "scale": 2.15, "tint": Color(1.15, 1.1, 1.2),
		"attacks": [
			{"id": "maul", "anim": "Bite", "hit": [0.4], "wind": 0.7, "reach": 4.0, "lunge": 2.4, "max": 4.4, "arc": 120.0, "cd": 0.9},
			{"id": "crush", "kind": "leap", "anim": "Pounce", "hit": [0.72], "wind": 1.0, "max": 16.0, "min": 3.5, "reach": 3.6, "red": true, "dmg": 1.3, "cd": 1.3, "end": 0.7}]},
}


## Is the opening still to be played, or finished?
static func pending(p: Dictionary) -> bool: return p.get("story", DONE) != DONE


## What the title screen calls the place a hero has got to in it.
static func place(p: Dictionary) -> String: return PLACES.get(p.get("story", ""), "")
