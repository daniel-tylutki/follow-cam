class_name Tuning
extends RefCounted
## Every number that shapes how riding feels. Units: metres, seconds, radians.

const STEP := 1.0 / 120.0          ## fixed simulation step

# --- forces -------------------------------------------------------------------------------------------------
const GRAVITY := 13.0              ## on snow: a little heavier than life, so slopes pull
const GRAVITY_AIR := 11.4          ## in the air: floatier, more time for tricks
const STICK := 5.5                 ## extra downward hold before a bump throws the rider off the snow
const STICK_ABSORB := 13.0         ## same while crouching (jump held): legs soak up bumps
const MAX_SPEED := 44.0

# --- jumping ------------------------------------------------------------------------------------------------
const POP_MIN := 3.6
const POP_MAX := 5.7
const CHARGE_TIME := 0.42
const RISE_SOFT := 13.5              ## launch speed off the slope above which extra speed adds less height
const COYOTE := 0.15               ## seconds after leaving a lip in which a jump still counts
const LIP_WINDOW := 0.14           ## popping this close to a lip is a "perfect pop"
const PERFECT_POP := 1.18

# --- rotation in the air --------------------------------------------------------------------------------------
const SPIN_RATE := 8.4
const SPIN_ACCEL := 34.0
const FLIP_RATE := 6.7
const FLIP_ACCEL := 30.0

# --- landing (angles in degrees: yaw error, tilt error) --------------------------------------------------------
const LAND_PERFECT := [17.0, 15.0]
const LAND_CLEAN := [36.0, 34.0]
const LAND_SKETCHY := [62.0, 66.0]
const IMPACT_BAIL := 19.0          ## vertical slam speed that always bails
const IMPACT_HEAVY := 12.5
const TREE_BAIL := 8.0             ## head-on speed into a tree that bails

# --- rails ---------------------------------------------------------------------------------------------------
const RAIL_CATCH := 0.95           ## how far to the side a rail still catches the rider
const RAIL_MAGNET := 1.7           ## how far out the air assist starts pulling toward it
const RAIL_POP := 4.9
const RAIL_HOP := 7.0              ## fastest sideways hop from a pop beside a rail
const RAIL_PRESS := 22.0           ## how hard the air assist pushes down (m/s2) to make a flight end on the rail below

# --- boost ("stoke") -------------------------------------------------------------------------------------------
const BOOST_ACCEL := 7.5
const BOOST_CAP := 38.0
const BOOST_DRAIN := 0.30          ## meter per second

## Per discipline.
const SKI := {
	"drag": 0.0043, "drag_tuck": 0.0026, "friction": 0.028, "powder_drag": 0.0056, "powder_friction": 0.050,
	"grip": 9.5, "grip_powder": 6.2, "grip_ice": 2.3, "turn_slow": 2.7, "turn_fast": 1.22, "pop": 1.0, "push": 4.6, "butter_spin": 5.0,
}
const BOARD := {
	"drag": 0.0045, "drag_tuck": 0.0030, "friction": 0.026, "powder_drag": 0.0050, "powder_friction": 0.038,
	"grip": 8.6, "grip_powder": 6.6, "grip_ice": 2.1, "turn_slow": 2.5, "turn_fast": 1.16, "pop": 1.09, "push": 3.8, "butter_spin": 6.0,
}
