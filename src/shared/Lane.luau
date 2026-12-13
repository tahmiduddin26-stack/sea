--!strict
-- The redo's lane maths, shared so the server (LaneService) and every client (LaneView, NetCannon)
-- agree exactly where a leaping monster is at any server time and where a net lands.
--
-- A leap record: { id, sea, sp, stars, x, d, hx, hd, h, t0, T, s }
--   x, d   where it breaks the surface: x across the lane, d studs out from the bow line
--   hx, hd how far it travels across / outward during the leap
--   h      the apex above the water, t0 the server time it leaves the water, T the airtime
--   s      model scale (MonsterModels.build)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Lane = {}

export type Leap = {
	id: number,
	sea: number,
	sp: string,
	stars: number,
	x: number,
	d: number,
	hx: number,
	hd: number,
	h: number,
	t0: number,
	T: number,
	s: number,
	claimed: number?, -- the userId whose net got it
}

local SINK = 4 -- studs under the surface a leap starts and ends

-- 0..1 through the leap (can be outside that range before / after)
function Lane.progress(leap: Leap, t: number): number
	return (t - leap.t0) / leap.T
end

-- World position of the leaper at server time t (an arc: up out of the water and back in)
function Lane.position(leap: Leap, t: number): Vector3
	local u = math.clamp(Lane.progress(leap, t), 0, 1)
	local y = -SINK + (leap.h + SINK) * 4 * u * (1 - u)
	return Config.lanePoint(leap.x + leap.hx * u, leap.d + leap.hd * u, y)
end

-- Is the leaper out of the water (catchable) at server time t?
function Lane.airborne(leap: Leap, t: number): boolean
	local u = Lane.progress(leap, t)
	if u <= 0 or u >= 1 then
		return false
	end
	return Lane.position(leap, t).Y > 0.5
end

-- The model's radius for the net's hit test (a scale-1 monster is about 3 studs tall)
function Lane.radius(leap: Leap): number
	return 1.6 * leap.s
end

-- Model scale of a leaper in sea i (further seas are bigger so they read from the bows)
function Lane.scale(sea: number): number
	local L = Config.LANE
	return L.baseScale * (1 + L.sizeGrowth * (sea - 1))
end

-- Ship i's net cannon: where the net leaves the muzzle
function Lane.muzzle(shipIndex: number): Vector3
	local cf = Config.redoShipCf(shipIndex)
	local c = Config.REDO.cannon
	return (cf * CFrame.new(c.X, Config.REDO.deckY + c.Y, c.Z - 4)).Position
end

-- The cannon's pivot on the deck (its barrel turns about this)
function Lane.cannonCf(shipIndex: number): CFrame
	local cf = Config.redoShipCf(shipIndex)
	local c = Config.REDO.cannon
	return cf * CFrame.new(c.X, Config.REDO.deckY, c.Z)
end

-- How far out a world point is, measured from the bow line
function Lane.distOut(p: Vector3): number
	return Config.REDO.bowZ - p.Z
end

-- Seconds a net takes from `from` to `to`
function Lane.flightTime(from: Vector3, to: Vector3): number
	return (to - from).Magnitude / Config.CANNON.netSpeed
end

-- Lead a moving leaper: the time tl (>= fireTime) at which a net fired from `from` at fireTime meets
-- it, or nil if it is back under water first. Fixed-point iteration (converges fast: the net is
-- several times faster than any leaper).
function Lane.intercept(leap: Leap, from: Vector3, fireTime: number): number?
	local tl = fireTime + Lane.flightTime(from, Lane.position(leap, fireTime))
	for _ = 1, 8 do
		tl = fireTime + Lane.flightTime(from, Lane.position(leap, tl))
	end
	if not Lane.airborne(leap, tl) then
		return nil
	end
	return tl
end

-- The net's arc from `from` to `to` (u = 0..1): a gentle lob so it reads as thrown, not a laser
function Lane.netPoint(from: Vector3, to: Vector3, u: number): Vector3
	local lift = math.min(40, (to - from).Magnitude * 0.12)
	return from:Lerp(to, u) + Vector3.new(0, lift * 4 * u * (1 - u), 0)
end

return Lane
