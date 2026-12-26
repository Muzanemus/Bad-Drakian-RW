/mob/living/carbon/human
	var/tmp/turf/npc_last_seen
	var/tmp/npc_search_until = 0
	var/tmp/npc_next_path = 0
	var/tmp/npc_next_alert = 0
	var/tmp/datum/weakref/npc_recent_attacker
	var/tmp/npc_hit_until = 0
	var/tmp/npc_hit_zone
	var/tmp/npc_repeated_hit = FALSE

/mob/living/carbon/human/proc/npc_record_hit(mob/living/attacker, hit_zone)
	if(!npc_ai_active() || !isliving(attacker) || attacker == src || stat == DEAD)
		return
	npc_repeated_hit = world.time < npc_hit_until && npc_recent_attacker?.resolve() == attacker && npc_hit_zone == hit_zone
	npc_recent_attacker = WEAKREF(attacker)
	npc_hit_zone = hit_zone
	npc_hit_until = world.time + 5 SECONDS

/mob/living/carbon/human/proc/npc_can_see(mob/living/enemy)
	if(QDELETED(enemy) || !isturf(loc) || !isturf(enemy.loc) || is_blind(src))
		return FALSE
	if(enemy.invisibility > see_invisible || (enemy.rogue_sneaking && !enemy.alpha))
		return FALSE
	var/turf/origin = loc
	if(enemy.z != z)
		if(!find_targets_above)
			return FALSE
		origin = GET_TURF_ABOVE(origin)
		if(!istransparentturf(origin) || origin.z != enemy.z)
			return FALSE
	var/distance = get_dist(origin, enemy)
	return distance <= 7 && (enemy.loc in view(max(1, distance), origin))

/// Drop the live path on loss of sight. Search only the last observed turf, once.
/mob/living/carbon/human/proc/npc_update_pursuit()
	if(mode != NPC_AI_HUNT)
		return FALSE
	if(QDELETED(target))
		back_to_idle()
		return FALSE
	if(!npc_search_until && target.rogue_sneaking && !target.alpha && z == target.z && (target.loc in view(7, src)) && !is_blind(src))
		npc_detect_sneak(target)
	if(npc_can_see(target))
		if(!should_target(target))
			back_to_idle()
			return FALSE
		if(npc_search_until)
			clear_path()
			npc_search_until = 0
		npc_last_seen = target.loc
		return TRUE
	if(!npc_last_seen || (npc_search_until && world.time >= npc_search_until))
		back_to_idle()
		return FALSE
	if(!npc_search_until)
		clear_path()
		npc_search_until = world.time + 4 SECONDS
		if(!Adjacent(npc_last_seen))
			start_pathing_to(npc_last_seen)
	return FALSE

/mob/living/carbon/human/proc/npc_is_ally(mob/living/ally)
	if(!isliving(ally) || ally == src || (ally in enemies))
		return FALSE
	if(ally.name in friends)
		return TRUE
	for(var/team in faction)
		if(team != "station" && team != "quest" && (team in ally.faction))
			return TRUE
	return FALSE

/mob/living/carbon/human/proc/npc_threat(mob/living/enemy)
	var/distance = get_dist(src, enemy)
	var/score = 14 - distance * 2
	if(enemy.z == z && distance <= 1)
		score += 12
	if(world.time < npc_hit_until && npc_recent_attacker?.resolve() == enemy)
		score += 8
	if(enemy.stamina >= enemy.max_stamina * 0.8 || enemy.IsOffBalanced())
		score += 3
	if(isliving(enemy.pulling) && npc_is_ally(enemy.pulling))
		score += 10
	return score

/// A helper must independently see and be hostile to the enemy. No relay from retaliate().
/mob/living/carbon/human/proc/npc_alert_allies(mob/living/enemy)
	if(world.time < npc_next_alert || !aggressive || !npc_can_see(enemy) || istype(src, /mob/living/carbon/human/species/skeleton/npc/summoned))
		return
	npc_next_alert = world.time + 8 SECONDS
	var/helpers = 0
	for(var/mob/living/carbon/human/ally in view(5, src))
		if(ally.mode != NPC_AI_IDLE || ally.client || !ally.aggressive || !npc_is_ally(ally) || ally.IsDeadOrIncap())
			continue
		if(istype(ally, /mob/living/carbon/human/species/skeleton/npc/summoned) || !ally.npc_ai_active() || !ally.npc_can_see(enemy) || !ally.should_target(enemy))
			continue
		ally.npc_next_alert = world.time + 8 SECONDS
		ally.retaliate(enemy)
		if(++helpers >= 3)
			break

/mob/living/carbon/human/proc/npc_seek_enemy()
	if(is_blind(src) || !isturf(loc))
		return
	var/mob/living/carbon/human/species/skeleton/npc/summoned/minion = src
	if(istype(minion) && minion.command_mode != "idle")
		return
	var/mob/living/best = mode == NPC_AI_HUNT ? target : null
	var/best_score = best ? npc_threat(best) + 3 : -INFINITY
	for(var/check_above in FALSE to find_targets_above)
		var/turf/origin = loc
		if(check_above)
			origin = GET_TURF_ABOVE(origin)
			if(!istransparentturf(origin))
				break
		for(var/mob/living/candidate in view(7, origin))
			if(candidate == src || candidate == best || !isturf(candidate.loc) || candidate.invisibility > see_invisible)
				continue
			if(!check_above && world.time >= next_passive_detect && !candidate.alpha && candidate.rogue_sneaking && prob(STAPER / 2))
				if(!npc_detect_sneak(candidate, -20))
					next_passive_detect = world.time + STAPER SECONDS
			if(!should_target(candidate))
				continue
			var/score = npc_threat(candidate)
			if(score > best_score)
				best_score = score
				best = candidate
	if(best && best != target)
		retaliate(best)
		if(target == best)
			npc_alert_allies(best)

/// Reposition by a single legal step. Spread out without another pathfinding job.
/mob/living/carbon/human/proc/npc_reposition(mob/living/enemy, retreat = FALSE)
	if(steps_moved_this_turn >= maxStepsTick || !(mobility_flags & MOBILITY_MOVE) || pulling || pulledby || IsStandingStill() || IsDeadOrIncap())
		return FALSE
	var/mob/living/carbon/human/partner
	if(!retreat)
		for(var/mob/living/carbon/human/ally in range(1, src))
			if(ally.target == enemy && npc_is_ally(ally) && (ally.mode == NPC_AI_FLEE || ally.mode == NPC_AI_HUNT))
				partner = ally
				break
		if(!partner)
			return FALSE
	var/turf/best
	var/best_distance = get_dist(src, retreat ? enemy : partner)
	// A diagonal step resolves to just one of its two cardinal directions.
	for(var/direction in GLOB.cardinals)
		var/turf/destination = get_step(src, direction)
		if(!destination)
			continue
		var/distance = get_dist(destination, retreat ? enemy : partner)
		if(distance <= best_distance || (!retreat && !destination.Adjacent(enemy)))
			continue
		if(destination.density || !destination.can_traverse_safely(src) || !Adjacent(destination) || (locate(/mob/living) in destination))
			continue
		best_distance = distance
		best = destination
	if(!best || !step(src, get_dir(src, best), cached_multiplicative_slowdown))
		return FALSE
	steps_moved_this_turn++
	face_atom(enemy)
	return TRUE
