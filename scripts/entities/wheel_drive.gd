class_name WheelDrive
extends RefCounted
## La conduite « au volant » (étape 42, lot 3) : gauche et droite tournent le volant, les gâchettes accélèrent et
## freinent, comme dans un GTA. Le volant est celui de la voiture : quand elle roule vers la caméra, sa droite est à
## gauche de l'écran. Pour que ça reste facile avec une vue fixe, le volant aide un peu, sans jamais décider :
##   · stick à peu près lâché, la voiture se remet dans l'axe de la rue et suit ses courbes douces ;
##   · petit mouvement = petite correction, et le volant est plus calme quand on va vite ;
##   · au pas, à fond de volant, elle tourne très court (toujours en roulant).
## Comme PointDrive, cette classe ne fait que tourner le volant : la physique reste celle du véhicule.

## Course du stick : au-dessus de 1, le début est plus doux que la fin.
const CURVE := 1.45
## Part du volant gardée à grande vitesse (au-delà de FAST, m/s).
const CALM := 0.74
const SLOW := 12.0
const FAST := 29.0
## La rue tient la voiture quand le stick est au repos : écart qu'elle rattrape (rad), force, coup de volant au plus.
const HOLD := 0.44
const HOLD_GAIN := 1.9
const HOLD_MAX := 0.42
## Au-delà de cette poussée du stick, le joueur mène seul.
const FREE := 0.42
## Au clavier, une touche ne dose pas : le volant met ce temps à aller au bout (par seconde), et à revenir.
const KEY_OUT := 2.6
const KEY_BACK := 11.0
const KEY_CALM := 0.5

var _hand := 0.0


## side : stick, -1 (gauche) … 1 (droite). pedals : -1 frein … 1 accélérateur. heading, speed : du véhicule.
## road : direction de la rue là où il va être (Vector2.ZERO : hors d'une rue). keys : on joue au clavier.
## sliding : frein à main ou dérapage, on laisse faire. Rend {throttle, steer, pivot}.
func steer(delta: float, side: float, pedals: float, heading: float, speed: float, road := Vector2.ZERO, keys := false, sliding := false) -> Dictionary:
	var want := signf(side) * pow(clampf(absf(side), 0.0, 1.0), CURVE)
	if keys:
		_hand = move_toward(_hand, want, delta * (KEY_BACK if absf(want) < absf(_hand) or want * _hand < 0.0 else KEY_OUT * lerpf(1.0, 0.65, smoothstep(6.0, SLOW * 1.6, absf(speed)))))
	else:
		_hand = want
	var out := _hand * lerpf(1.0, KEY_CALM if keys else CALM, smoothstep(SLOW * (0.5 if keys else 1.0), FAST, absf(speed)))
	if not sliding and speed > 3.0 and road != Vector2.ZERO:
		var dir := road if road.dot(Vector2.from_angle(heading)) >= 0.0 else -road
		var off := angle_difference(heading, dir.angle())
		var ease_in := 1.0 - smoothstep(FREE * 0.3, FREE, absf(side))
		# (Presque en travers de la rue : il en sort exprès, on ne le retient pas.)
		out += clampf(off * HOLD_GAIN, -HOLD_MAX, HOLD_MAX) * ease_in * (1.0 - smoothstep(HOLD * 0.7, HOLD, absf(off)))
	return {"throttle": pedals, "steer": clampf(out, -1.0, 1.0), "pivot": _hand * smoothstep(0.35, 0.95, absf(_hand))}
