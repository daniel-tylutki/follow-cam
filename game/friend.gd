class_name Friend
extends RefCounted
## The person behind the camera. Reacts to the riding with short captions, never two at once and never too often.

signal says(text: String)

const LINES := {
	"start": ["Rolling. Whenever you're ready.", "Okay, I'm right behind you.", "Got you in frame. Go!", "Battery's full. Let's use it.", "Follow you down?"],
	"small": ["Nice.", "Smooth!", "Clean.", "Yep, got it.", "Oh that's tidy.", "Steezy."],
	"good": ["YES! That's going in the edit!", "Okay okay okay!", "That looked so good from back here.", "Did you feel that? I felt that.", "Hahaha, sick!"],
	"huge": ["NO WAY. NO. WAY.", "THAT'S THE SHOT! THAT'S THE SHOT!", "I'm never deleting this clip.", "Are you KIDDING me?!", "My hands are shaking and it's not the cold."],
	"perfect": ["Stomped it!", "Butter. Pure butter.", "Not even a wobble.", "Bolts!"],
	"sketchy": ["Whoa whoa whoa... saved it!", "How did you ride that out?", "Sketchy! I love it.", "We'll crop the landing."],
	"bail": ["Ohhh! You good?", "Yard sale!", "...I'm keeping that one.", "Ooof. Snow angel.", "That's the blooper reel sorted.", "Walk it off!", "And we're still rolling."],
	"tree": ["TREE! ...found it.", "The tree was there first.", "Bark check passed.", "Hugging trees now, are we?"],
	"near": ["Careful, careful!", "That tree felt the breeze!", "Threading it!", "Way too close. Do it again."],
	"fast": ["Slow down, I can barely hold you in frame!", "We are MOVING.", "My eyes are watering!"],
	"grind": ["Locked in!", "Listen to that sound.", "Keep it, keep it, keep it..."],
	"reel": ["Oh nice, an old film can!", "Somebody lost their footage.", "That's one for the archive."],
	"gap": ["You cleared it! You actually cleared it!", "That's a named gap, you know.", "Put that on the poster."],
	"switch": ["Backwards? Show-off.", "Riding switch, okay!"],
	"idle": ["Snack break?", "I'll just film the mountains then.", "Take your time, light's perfect.", "Hot chocolate after this?"],
	"lost": ["Aw, that line was so good!", "So close to banking it.", "Again. You had that."],
	"lift": ["Best part of the day.", "Look at that view.", "Press %s to skip the ride." ],
	"take": ["Rolling. And we are NOT stopping.", "One take. Go go go!", "Do you hear that rumble?"],
	"slide": ["It's RIGHT behind us!", "Go go go go GO!", "Don't look back!", "Boost! Use the boost!"],
	"take_best": ["Longest take ever! Keep it going!", "New record and we're still rolling!"],
	"take_over": ["...is the camera still on?", "Okay. Okay. One more.", "We were SO close to something."],
	"zone_yard": ["The Yard! Send something."], "zone_woods": ["Whisperwood. Eyes up, tight trees."], "zone_lake": ["It's glare ice. Hands steady."],
	"zone_chutes": ["Big cliffs in here. Big ones."], "zone_gulch": ["Ride the walls!"], "zone_village": ["People ski these roofs, you know."], "zone_mine": ["The trestle goes all the way down."],
	"zone_plaza": ["Smell that? Waffles. Later!"], "zone_pipes": ["Two pipes, back to back. Pump it!"], "zone_jib": ["Jib Alley. Mind the bus."],
	"zone_prime": ["Whole park's watching. No pressure."], "zone_snake": ["Stay high in the banks!"], "zone_firefly": ["Lanterns only from here on. Cozy."],
	"zone_throat": ["We're INSIDE a glacier. Hello? Hello, hello..."], "zone_needle": ["Straight. Skinny. Don't blink."], "zone_spines": ["Pick a rib and commit!"],
	"zone_moraine": ["Wind lips! Pop off everything."], "zone_glacier": ["See the blue? Those are holes. Jump them."], "zone_trees": ["Trees! I missed trees."],
	"zone_refuge": ["I can smell the soup from here."],
}
const GAP := {"small": 5.0, "good": 2.5, "huge": 0.0, "perfect": 4.0, "bail": 0.0, "tree": 0.0, "idle": 14.0, "fast": 16.0}

var enabled := true
var _last := {}
var _quiet := 0.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func tick(dt: float) -> void:
	_quiet += dt


## Says something fitting. `chance` keeps small moments from being narrated every time.
func say(topic: String, chance := 1.0) -> void:
	if not enabled or not LINES.has(topic) or _quiet < GAP.get(topic, 3.0) or _rng.randf() > chance:
		return
	var list: Array = LINES[topic]
	var i := _rng.randi_range(0, list.size() - 1)
	if i == _last.get(topic, -1):
		i = (i + 1) % list.size()
	_last[topic] = i
	_quiet = 0.0
	var line: String = list[i]
	says.emit(line % Controls.label("interact") if line.contains("%s") else line)


func tell(line: String) -> void:
	if enabled:
		_quiet = 0.0
		says.emit(line)
