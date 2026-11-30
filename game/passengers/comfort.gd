class_name Comfort
extends RefCounted
## What the bus's comfort upgrades give everyone on board: a bonus on the happiness they
## settle at, whether and how long they sleep, with how fast their ride's clock runs then,
## and whether and how long they watch shows, with how fast the clock runs while they do,
## and how fast it runs on board at all ([member cabin_clock]). A bare bus gives nothing:
## nobody sleeps or watches. [method from_traits] reads it off the bus's traits, which the
## upgrades give, and adds the bus's quality, which every upgrade raises. It also carries
## what the bus's temperature takes off, [member discomfort], which the [Cabin] sets.

## The entertainment system: fun, and shows to watch now and then, in seconds, with the
## clock speed while watching.
const ENTERTAINMENT_BONUS := 8.0
const SHOW_MIN := 8.0
const SHOW_MAX := 12.0
const WATCH_CLOCK := 0.7
## The gaming system: more fun on top, and with the entertainment system, longer shows.
const GAMING_BONUS := 8.0
const BINGE_MIN := 15.0
const BINGE_MAX := 25.0
## Pillows: short naps, in seconds, and the clock speed while napping.
const PILLOW_NAP_MIN := 4.0
const PILLOW_NAP_MAX := 8.0
const PILLOW_CLOCK := 0.6
## Sleeping pods: long sleeps, and a slower clock while asleep. They beat pillows.
const POD_SLEEP_MIN := 15.0
const POD_SLEEP_MAX := 25.0
const POD_CLOCK := 0.4
## The Time dilation cabin: the clock speed on board, whatever the passenger is doing.
const DILATION_CLOCK := 0.8

## Added to the happiness every passenger settles at.
var bonus := 0.0
## What gives the bonus, a word or two each, for the panel that says what lifts a
## passenger's happiness ([HappinessCause]).
var perks: Array[String] = []
## Taken off the most every passenger can reach, after comfort's bonus, while the bus is
## past its comfortable temperature. It wears off once it is back in the band. Negative for
## someone who loves the heat ([method warmed]): it adds.
var discomfort := 0.0
## How long each sleep lasts, a random while between these, in seconds. Nobody sleeps
## while the longest is 0.
var sleep_min := 0.0
var sleep_max := 0.0
## How fast a passenger's ride clock runs while asleep, as a multiple of real time.
var sleep_clock := 1.0
## How long each show lasts, a random while between these, in seconds. Nobody watches
## while the longest is 0.
var watch_min := 0.0
var watch_max := 0.0
## How fast a passenger's ride clock runs while they watch a show.
var watch_clock := 1.0
## How fast every passenger's ride clock runs on board, times [member sleep_clock] while
## asleep and [member watch_clock] while watching.
var cabin_clock := 1.0


## The same comfort as felt by someone who loves the heat: [member discomfort] adds to the
## most they can reach rather than taking it off.
func warmed() -> Comfort:
	var warm := Comfort.new()
	warm.bonus = bonus
	warm.perks = perks
	warm.discomfort = -discomfort
	warm.sleep_min = sleep_min
	warm.sleep_max = sleep_max
	warm.sleep_clock = sleep_clock
	warm.watch_min = watch_min
	warm.watch_max = watch_max
	warm.watch_clock = watch_clock
	warm.cabin_clock = cabin_clock
	return warm


## The comfort the bus's [param traits] give, with [param quality] more on the bonus for a
## bus that is better to ride.
static func from_traits(traits: BusTraits, quality := 0.0) -> Comfort:
	var comfort := Comfort.new()
	if quality > 0.0:
		comfort.bonus += quality
		comfort.perks.append("Bus quality")
	if traits.has(BusTraits.Type.ENTERTAINMENT_SYSTEM):
		comfort.bonus += ENTERTAINMENT_BONUS
		comfort.perks.append("Movies")
		comfort.watch_clock = WATCH_CLOCK
		comfort.watch_min = SHOW_MIN
		comfort.watch_max = SHOW_MAX
	if traits.has(BusTraits.Type.GAMING_SYSTEM):
		comfort.bonus += GAMING_BONUS
		comfort.perks.append("Games")
		if comfort.can_watch():
			comfort.watch_min = BINGE_MIN
			comfort.watch_max = BINGE_MAX
	if traits.has(BusTraits.Type.SLEEPING_PODS):
		comfort.sleep_min = POD_SLEEP_MIN
		comfort.sleep_max = POD_SLEEP_MAX
		comfort.sleep_clock = POD_CLOCK
	elif traits.has(BusTraits.Type.PILLOWS):
		comfort.sleep_min = PILLOW_NAP_MIN
		comfort.sleep_max = PILLOW_NAP_MAX
		comfort.sleep_clock = PILLOW_CLOCK
	if traits.has(BusTraits.Type.TIME_DILATION):
		comfort.cabin_clock = DILATION_CLOCK
	return comfort


## Whether passengers sleep at all.
func can_sleep() -> bool:
	return sleep_max > 0.0


## Whether passengers watch shows at all.
func can_watch() -> bool:
	return watch_max > 0.0
