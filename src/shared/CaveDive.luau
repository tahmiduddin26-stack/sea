--!strict
local Dive = {}

Dive.OXYGEN = 150
Dive.REFILL = 300
Dive.ENTRY = 1
Dive.COUNTDOWN = 3
Dive.REVEAL = 6
Dive.RADIUS = 15
Dive.STEER_SPEED = 23
Dive.SWIM_SPEED = 22
Dive.SECTION_LENGTH = 200
Dive.SECTIONS = 12
Dive.LENGTH = Dive.SECTION_LENGTH * Dive.SECTIONS
Dive.SPRINT_AT = Dive.LENGTH * 0.8
Dive.HIT_COST = 5
Dive.HIT_STALL = 0.36
Dive.GAP_RADIUS = 6
Dive.PERFECT_RADIUS = 2.1
Dive.WALL_BUFFER = 3.4
Dive.BOOST_SPEED = 1.8
Dive.BOOST_TIME = 3
Dive.RING_TIME = 1.5
Dive.AIR_SECONDS = 4
Dive.THEMES = { "KELP FOREST", "CORAL CAVES", "CRYSTAL DEPTHS", "WRECK GRAVEYARD" }
Dive.REWARDS = {
	{ sp = "Wavecrest", weight = 12 }, { sp = "Shellguard", weight = 12 },
	{ sp = "Voltfin", weight = 12 }, { sp = "Inkling", weight = 12 },
	{ sp = "Bonereef", weight = 11 }, { sp = "Voidray", weight = 11 },
	{ sp = "Tsunamaw", weight = 8 }, { sp = "Coralord", weight = 8 },
	{ sp = "Thunderjaw", weight = 8 }, { sp = "Nightray", weight = 6 },
}

export type Pickup = { kind: string, at: number, offset: Vector2, radius: number }
export type Section = { gap: Vector2, at: number, theme: number, hazard: number, phase: number, pickups: { Pickup } }
export type Run = {
	along: number, offset: Vector2, steering: Vector2, section: number, deadline: number, goAt: number,
	hits: number, boostUses: number, boostUntil: number, stallUntil: number, blocked: boolean, nextWall: number?,
	meter: number, chain: number, gems: number, points: number, speed: number, collected: { [number]: boolean },
}

function Dive.course(seed: number): { Section }
	local rng = Random.new(seed)
	local route: { Section } = {}
	local prior = -1
	for i = 1, Dive.SECTIONS do
		local side = (prior + rng:NextInteger(1, 7)) % 8
		prior = side
		local angle = side * math.pi / 4
		local gap = Vector2.new(math.cos(angle), math.sin(angle)) * (if i < 4 then 6.5 else 8)
		local theme = (i - 1) // 3 + 1
		local hazard = if i == 2 then 1 elseif i % 3 == 1 then 1 elseif (i + theme + seed % 2) % 2 == 0 then 2 else 3
		local base = (i - 1) * Dive.SECTION_LENGTH
		local pickups: { Pickup } = {}
		local arc = Vector2.new(-gap.Y, gap.X) * 0.65
		for j = 1, 4 do
			local u = j / 4
			table.insert(pickups, { kind = "gem", at = base + 32 + 17 * j, offset = gap * u + arc * math.sin(u * math.pi), radius = 3.15 })
		end
		if i % 2 == 0 then
			table.insert(pickups, { kind = "air", at = base + 119, offset = Vector2.new(gap.X * 0.55, -7), radius = 3.6 })
		end
		if i % 3 == 1 and i < Dive.SECTIONS then
			table.insert(pickups, { kind = "ring", at = base + 174, offset = gap * 0.62, radius = 5 })
		end
		route[i] = { gap = gap, at = base + 148, theme = theme, hazard = hazard, phase = rng:NextNumber(0, 4), pickups = pickups }
	end
	return route
end

function Dive.move(offset: Vector2, input: Vector2, dt: number): Vector2
	local nextOffset = offset + input * Dive.STEER_SPEED * dt
	return if nextOffset.Magnitude > Dive.RADIUS - 2 then nextOffset.Unit * (Dive.RADIUS - 2) else nextOffset
end

function Dive.safe(offset: Vector2, gap: Vector2): boolean
	return (offset - gap).Magnitude <= Dive.GAP_RADIUS - 0.85
end

function Dive.hazard(section: Section, elapsed: number): (Vector2, boolean, number)
	if section.hazard == 2 then
		local cycle = (elapsed + section.phase) % 4
		return Vector2.new(11 * math.cos(cycle * math.pi / 2), section.gap.Y * 0.55), cycle >= 0.65 and cycle < 3.5, cycle
	end
	local cycle = (elapsed + section.phase) % 2.6
	local lane = math.floor((elapsed + section.phase) / 2.6 + section.phase) % 3 - 1
	return Vector2.new(lane * 8.5, 15 - math.clamp((cycle - 0.8) / 0.85, 0, 1) * 30), cycle >= 0.8 and cycle < 1.65, cycle
end

function Dive.combo(run: Run): number
	return math.min(4, 1 + run.chain // 4)
end

function Dive.stars(run: Run, now: number): number
	local air = run.deadline - now
	return if run.hits <= 1 and air >= 34 then 3 elseif run.hits <= 4 and air >= 16 then 2 else 1
end

function Dive.run(goAt: number): Run
	return {
		along = 0, offset = Vector2.zero, steering = Vector2.zero, section = 1, goAt = goAt, deadline = goAt + Dive.OXYGEN,
		hits = 0, boostUses = 0, boostUntil = 0, stallUntil = 0, blocked = false, nextWall = nil,
		meter = 0, chain = 0, gems = 0, points = 0, speed = 0, collected = {},
	}
end

function Dive.boost(run: Run, now: number): boolean
	if now < run.goAt or now >= run.deadline or now < run.boostUntil or now < run.stallUntil or run.blocked
		or run.along >= Dive.SPRINT_AT or run.meter < 100 then return false end
	run.meter = 0
	run.boostUntil = now + Dive.BOOST_TIME
	run.boostUses += 1
	return true
end

function Dive.advance(run: Run, route: { Section }, now: number, dt: number, input: Vector2, notify: (string, number?, number?) -> ())
	if now < run.goAt or now >= run.deadline then return end
	local prior, priorOffset = run.along, run.offset
	run.steering = run.steering:Lerp(input, math.min(dt * 12, 1))
	run.offset = Dive.move(priorOffset, run.steering, dt)
	local section = route[run.section]
	if section and section.hazard == 1 and prior > section.at - Dive.WALL_BUFFER + 0.001 then
		local edge = run.offset - section.gap
		if edge.Magnitude > Dive.GAP_RADIUS - 0.86 then
			run.offset = section.gap + edge.Unit * (Dive.GAP_RADIUS - 0.86)
		end
	end
	if run.blocked and section and Dive.safe(run.offset, section.gap) then run.blocked = false end
	local boosting = now < run.boostUntil or prior >= Dive.SPRINT_AT
	run.speed = if run.blocked or now < run.stallUntil then 0 else Dive.SWIM_SPEED * (if boosting then Dive.BOOST_SPEED else 1)
	local target = math.min(Dive.LENGTH, prior + run.speed * dt)
	local function bonk()
		run.hits += 1
		run.deadline -= Dive.HIT_COST
		run.stallUntil = now + Dive.HIT_STALL
		run.chain = 0
		run.speed = 0
		notify("hit")
	end
	if section and section.hazard == 1 and target >= section.at - Dive.WALL_BUFFER then
		if not Dive.safe(run.offset, section.gap) then
			target = math.max(prior, section.at - Dive.WALL_BUFFER)
			if not run.blocked and now >= run.stallUntil then bonk() end
			run.blocked, run.speed = true, 0
		elseif target >= section.at + 1.7 then
			local perfect = (run.offset - section.gap).Magnitude <= Dive.PERFECT_RADIUS
			local combo = Dive.combo(run)
			run.chain += if perfect then 2 else 1
			run.meter = math.min(100, run.meter + (if perfect then 18 else 11))
			notify(if perfect then "perfect" else "clean")
			if Dive.combo(run) > combo then notify("combo", Dive.combo(run)) end
			run.section += 1
		end
	elseif section and section.hazard ~= 1 and target >= section.at - 2.8 then
		local center, live = Dive.hazard(section, now - run.goAt)
		local difference = run.offset - center
		local hit = live and (if section.hazard == 2 then difference.Magnitude < 4.3 else math.abs(difference.X) < 3.5 and math.abs(difference.Y) < 5.5)
		if hit then
			target = math.max(prior, section.at - 2.8)
			bonk()
			run.section += 1
		elseif target >= section.at + 2.8 then
			run.section += 1
		end
	end
	run.along = target
	run.nextWall = nil
	for index = run.section, #route do
		local candidate = route[index]
		if candidate.hazard == 1 then
			run.nextWall = candidate.at - Dive.WALL_BUFFER
			break
		end
	end
	local room = math.floor(prior / Dive.SECTION_LENGTH) + 1
	local span = target - prior
	for index = room, math.min(#route, math.floor(target / Dive.SECTION_LENGTH) + 1) do
		for j, pick in route[index].pickups do
			local id = (index - 1) * 8 + j
			if not run.collected[id] and pick.at >= prior - 2.6 and pick.at <= target + 2.6 then
				local u = if span > 0 then math.clamp((pick.at - prior) / span, 0, 1) else 1
				if (priorOffset:Lerp(run.offset, u) - pick.offset).Magnitude <= pick.radius then
					run.collected[id] = true
					if pick.kind == "gem" then
						local combo = Dive.combo(run)
						run.gems += 1
						run.chain += 1
						run.points += Dive.combo(run)
						run.meter = math.min(100, run.meter + 8)
						notify("gem", id, run.chain)
						if Dive.combo(run) > combo then notify("combo", Dive.combo(run)) end
					elseif pick.kind == "air" then
						run.deadline = math.min(run.goAt + Dive.OXYGEN, run.deadline + Dive.AIR_SECONDS)
						notify("air", id)
					else
						run.boostUntil = math.max(run.boostUntil, now + Dive.RING_TIME)
						notify("ring", id)
					end
				end
			end
		end
	end
end

function Dive.pos(origin: Vector3, along: number, offset: Vector2): Vector3
	return origin + Vector3.new(offset.X, offset.Y, -along)
end

function Dive.entryPosition(origin: Vector3, elapsed: number): Vector3
	local u = math.clamp(elapsed / Dive.ENTRY, 0, 1)
	return origin + Vector3.new(0, 3.5 * (1 - u * u), 11 * (1 - u))
end

function Dive.diverFrame(position: Vector3, elapsed: number, steering: Vector2, reveal: number?): CFrame
	local entry = math.clamp(elapsed / Dive.ENTRY, 0, 1)
	local pitch = -18 - 65 * entry + steering.Y * 8 * entry
	local yaw = -steering.X * 10 * entry
	local roll = -steering.X * 14 * entry
	if reveal then
		local lift = math.clamp(reveal / 0.9, 0, 1)
		pitch = -83 + 64 * lift * lift * (3 - 2 * lift)
		yaw, roll = 0, 0
	end
	return CFrame.new(position) * CFrame.Angles(0, math.rad(yaw), 0)
		* CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
end

return Dive
