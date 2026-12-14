extends SceneTree
## Headless balance simulation (GDD §22). Uses the real game code.
##
##   godot --headless -s res://scripts_dev/simulate.gd -- --runs 2000 --bots hasty,careful
##   godot --headless -s res://scripts_dev/simulate.gd -- --campaign 5 --players 300
##
## Options: --runs N (default 1000), --bots a,b (default all), --run flea_run,
## --campaign K (careers of K runs with upgrades), --players P, --policy spread|focus:<tool>,
## --set field=value,... (market overrides), --perk <id> (pick this perk whenever offered; add --force to always get it), --targets a,b,c, --cumulative / --per-stage (flea_run uses milestones, D14), --price min,max

func _init() -> void:
	var args := _parse(OS.get_cmdline_user_args())
	var reg := ContentRegistry.new()
	reg.load_from(ContentRegistry.DEFAULT_ROOT)
	var errors := reg.validate()
	if not errors.is_empty():
		printerr("Content invalid:\n" + "\n".join(errors))
		quit(1)
		return
	var plan := reg.get_run(StringName(args.get("run", "flea_run")))
	if args.has("targets") or args.has("cumulative") or args.has("per-stage") or args.has("price") or args.has("set"):
		plan = plan.duplicate(true)
		if args.has("targets"):
			var t: PackedStringArray = String(args["targets"]).split(",")
			for i in plan.stages.size():
				plan.stages[i].profit_target = int(t[i])
		if args.has("cumulative"):
			plan.cumulative_targets = true
		if args.has("per-stage"):
			plan.cumulative_targets = false
		if args.has("set"):
			# --set allowance=30,free_sample_limit=12 : override market fields on every stage.
			for st in plan.stages:
				st.market = st.market.duplicate()
				for pair in String(args["set"]).split(","):
					var kv := pair.split("=")
					var cur: Variant = st.market.get(kv[0])
					st.market.set(kv[0], float(kv[1]) if typeof(cur) == TYPE_FLOAT else int(kv[1]))
		if args.has("price"):
			var f: PackedStringArray = String(args["price"]).split(",")
			for st in plan.stages:
				st.market = st.market.duplicate()
				st.market.auction_price_min_factor = float(f[0])
				st.market.auction_price_max_factor = float(f[1])
	var runner := SimRunner.new(reg, plan)
	var roster := SimBot.roster()
	if args.has("perk"):
		for b: SimBot in roster.values():
			b.perk_preference = [StringName(args["perk"])] as Array[StringName]
			b.force_perk = args.has("force")
	var names: PackedStringArray = String(args.get("bots", ",".join(roster.keys()))).split(",", false)
	var started := Time.get_ticks_msec()
	if args.has("campaign"):
		var k := int(args["campaign"])
		var players := int(args.get("players", 300))
		var policy := String(args.get("policy", "spread"))
		for n in names:
			print("\n### Campaign: %s, %d players x %d runs, upgrades: %s\n" % [n, players, k, policy])
			print(SimStats.header().replace("| Bot |", "| Run # |"))
			var per := runner.campaign(roster[n], players, k, policy)
			for i in per.size():
				print(per[i].row("run %d" % (i + 1)))
	else:
		var runs := int(args.get("runs", 1000))
		print("\n### %s: %d runs per bot, fresh profile (no upgrades)\n" % [plan.display_name, runs])
		print(SimStats.header())
		for n in names:
			if not roster.has(n):
				printerr("unknown bot " + n)
				continue
			print(runner.batch(roster[n], runs).row(n))
	print("\n(%.1f s)" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit()


func _parse(raw: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < raw.size():
		var key := raw[i].trim_prefix("--")
		if i + 1 < raw.size() and not raw[i + 1].begins_with("--"):
			out[key] = raw[i + 1]
			i += 2
		else:
			out[key] = "1"
			i += 1
	return out
