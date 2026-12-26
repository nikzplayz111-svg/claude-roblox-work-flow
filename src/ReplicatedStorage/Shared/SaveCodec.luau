--!strict
--[[
	Packs the two parts of a profile that can grow without limit, so there is no need for a
	cap on heroes: a fresh hero is stored as "id" or "id|Gold" instead of nine fields, and a
	book entry seen only in its Normal look as just its count.
	Used for the DataStore and for sending the profile to the client. unpack() also accepts
	profiles that were never packed.
]]
local SaveCodec = {}

local FRESH = { lv = 1, xp = 0, st = 0, ev = 0, sk = 1 }

function SaveCodec.pack(p: any): any
	local out = table.clone(p)
	local chars, book = {}, {}
	for uid, c in p.chars do
		local plain = next(c.eq) == nil
		for key, v in c do
			if key ~= "id" and key ~= "v" and key ~= "eq" and FRESH[key] ~= v then
				plain = false
				break
			end
		end
		chars[uid] = plain and (c.v == "Normal" and c.id or c.id .. "|" .. c.v) or c
	end
	for id, e in p.book do
		local first = next(e.v)
		book[id] = first == "Normal" and next(e.v, first) == nil and e.n or e
	end
	out.chars, out.book = chars, book
	return out
end

function SaveCodec.unpack(p: any): any
	for uid, c in p.chars or {} do
		if type(c) == "string" then
			local id, v = c:match("^([^|]+)|?(.*)$")
			p.chars[uid] = { id = id, v = v ~= "" and v or "Normal", lv = 1, xp = 0, st = 0, ev = 0, sk = 1, eq = {} }
		elseif type(c.eq) ~= "table" then
			c.eq = {}
		end
	end
	for id, e in p.book or {} do
		if type(e) == "number" then
			p.book[id] = { n = e, v = { Normal = true } }
		end
	end
	return p
end

return SaveCodec
