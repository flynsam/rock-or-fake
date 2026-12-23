class_name DailyDig
extends RefCounted
## The Daily Dig: one market, the same rocks for everyone, one scored try a
## day. Played on a scratch profile with starter tools, so mastery gives no
## head start and nothing in it changes permanent progress except the daily
## records in best_stats. Days follow UTC, so everyone shares the same day.

const RUN_ID: StringName = &"daily_run"
const SECONDS_PER_DAY := 86400


## Days since 1970-01-01 (UTC).
static func today() -> int:
	return int(Time.get_unix_time_from_system()) / SECONDS_PER_DAY


static func date_text(day: int) -> String:
	return Time.get_date_string_from_unix_time(day * SECONDS_PER_DAY)


static func seed_for(day: int) -> int:
	return hash("rock-or-fake daily %d" % day)


static func played(p: PlayerProfile, day: int) -> bool:
	return int(p.best_stats.get("daily_day", 0)) == day


## Days in a row, counting today only once it has been played.
static func day_streak(p: PlayerProfile, day: int) -> int:
	var last := int(p.best_stats.get("daily_day", 0))
	return int(p.best_stats.get("daily_streak", 0)) if last == day or last == day - 1 else 0


## Uses up the day's scored try. False when it was already used: the run is
## then only practice. The try counts from the start, so quitting is no reroll.
static func begin(p: PlayerProfile, day: int) -> bool:
	if played(p, day):
		return false
	p.best_stats["daily_streak"] = day_streak(p, day) + 1
	p.best_stats["daily_day"] = day
	p.best_stats["daily_score"] = 0
	return true


static func finish(p: PlayerProfile, day: int, profit: int) -> void:
	if not played(p, day):
		return
	p.best_stats["daily_score"] = maxi(0, profit)
	p.best_stats["daily_best"] = maxi(int(p.best_stats.get("daily_best", 0)), profit)


## Spoiler-free result to paste anywhere.
static func share_text(r: RunSummary, day: int) -> String:
	var marks := ""
	for m in r.call_log:
		marks += mark_emoji(m)
	return "Rock or Fake · Daily Dig %s\n%s\n%s$%d profit%s" % [date_text(day), marks, "-" if r.total_profit < 0 else "",
		absi(r.total_profit), " · market cleared!" if r.completed else ""]


static func mark_emoji(m: CallMark) -> String:
	if m.doubled:
		return "💎" if m.outcome == GameEnums.Outcome.CORRECT_ROCK else "💥"
	match m.outcome:
		GameEnums.Outcome.CORRECT_ROCK, GameEnums.Outcome.CORRECT_FAKE:
			return "🟩"
		GameEnums.Outcome.FALSE_CERTIFY:
			return "🟥"
	return "🟨"
