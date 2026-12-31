local _, NS = ...
-- Whole outfits for a profile, out of every item the character can get:
--   best  the highest total, set bonuses included: what the addon measures your gear against
--   tier  the highest total with the complete T1 bonus
--   raw   the best item of every slot, whatever sets they are from
local Background, BuildStore, CapSearch, Caps, Choices = NS.Background, NS.BuildStore, NS.CapSearch, NS.Caps, NS.Choices
local ItemDatabase, Outfit, Profiles, QuickSearch = NS.ItemDatabase, NS.Outfit, NS.Profiles, NS.QuickSearch
local SetCandidates, Slots, Util = NS.SetCandidates, NS.Slots, NS.Util
local Builds = { kinds = { "best", "tier", "raw" } }
NS.Builds = Builds

local BETTER = 0.001
-- How often the share that hit or expertise count with is halved, to end at the cap.
local HALVINGS = 4

local buildsOf, helpersOf = NS.Cache.perProfile(), NS.Cache.perProfile()

-- One for all searches, so that they share its rankings.
local function plainOf(profile)
    local helpers = helpersOf(profile)
    helpers.plain = helpers.plain or Profiles.withoutPrices(profile)
    return helpers.plain
end

-- {plan=, items=} and the fields of Outfit.total.
local function measure(profile, plan)
    local gear = Outfit.wear(profile, plan)
    local build = Outfit.total(gear)
    build.plan, build.items = plan, gear.items
    return build
end

local function availableItems()
    local out = {}
    for _, slot in ipairs(Slots.list) do
        for _, item in ipairs(ItemDatabase.pool(slot.name)) do
            out[item.id] = item
        end
    end
    return out
end

-- Searching -----------------------------------------------------------------------------------------------------------

local function namesOf(sets)
    local names = {}
    for i, set in ipairs(sets) do
        names[i] = set.name
    end
    return names
end

-- Sets that were all tried together with others need no search of their own.
local function isPartOfAnother(tried, name)
    local own = namesOf(tried[name].sets)
    for _, other in pairs(tried) do
        if #other.sets > #own then
            local names, all = namesOf(other.sets), true
            for _, set in ipairs(own) do
                all = all and Util.contains(names, set)
            end
            if all then return true end
        end
    end
    return false
end

local Finder = {}
Finder.__index = Finder

function Finder:keep(plan, tier)
    if not plan then return nil end
    local build = measure(self.profile, plan)
    if tier then
        build.set, build.need = tier.name, tier.most
    end
    if not self.best or build.total > self.best.total + BETTER then self.best = build end
    return build
end

-- The best outfit if hit and expertise count with these shares of their weights, without minding the caps.
function Finder:tryShares(shares)
    Background.rest()
    local profile = Util.isEmpty(shares) and self.plain or Profiles.withShares(self.plain, shares)
    local sets, tier = SetCandidates.find(profile, self.available)
    if not self.wantsTier then
        tier = nil
    elseif not tier then
        return nil
    end
    local wanted = { unpack(sets) }
    if tier and not Util.contains(sets, tier) then wanted[#wanted + 1] = tier end
    local plan, used = QuickSearch.run(QuickSearch.places(profile, wanted), sets, tier)
    local build = self:keep(plan, tier)
    if build then self.tried[table.concat(namesOf(used), "|")] = { sets = used, tier = tier } end
    return build
end

-- Lowers the share of each stat that ends up over its cap, until the outfit is just below it.
function Finder:findShares()
    local shares, build = {}, self:tryShares({})
    if not build then return nil end
    for _, stat in ipairs(Caps.stats) do
        if build.over[stat] then
            local low, high = 0, 1
            for _ = 1, HALVINGS do
                shares[stat] = (low + high) / 2
                build = self:tryShares(shares) or build
                if build.over[stat] then
                    high = shares[stat]
                else
                    low = shares[stat]
                end
            end
            shares[stat] = low
            build = self:tryShares(shares) or build
        end
    end
    return shares
end

-- The best outfit with the caps in mind, for the sets that were worth wearing above.
function Finder:searchWithCaps(shares)
    local fullValue = {}
    for _, set in ipairs((SetCandidates.find(self.profile, self.available))) do
        fullValue[set.name] = set
    end
    for _, name in ipairs(Util.sortedKeys(self.tried)) do
        if not isPartOfAnother(self.tried, name) then
            local tier, sets = self.tried[name].tier, {}
            for i, set in ipairs(self.tried[name].sets) do
                sets[i] = fullValue[set.name] or set
            end
            self:keep(CapSearch.run(self.plain, sets, tier and tier.most, self.best.total, shares), tier)
        end
    end
end

local function find(profile, wantsTier)
    local finder = setmetatable({
        profile = profile,
        plain = plainOf(profile),
        wantsTier = wantsTier,
        available = availableItems(),
        tried = {},
    }, Finder)
    local shares = finder:findShares()
    if not shares then return nil end
    if not Util.isEmpty(shares) then finder:searchWithCaps(shares) end
    finder.best.shares = shares
    return finder.best
end

local function findRaw(profile)
    local places = QuickSearch.places(plainOf(profile), {})
    return measure(profile, Choices.planOf((QuickSearch.solve(places, {}))))
end

-- Asking --------------------------------------------------------------------------------------------------------------

local function setPercent(build, best)
    build.percent = best.total > 0 and math.min(100, build.total / best.total * 100) or 100
end

local COPIED = { "plan", "items", "total", "raw", "bonus", "active", "counts", "have", "over" }

-- The outfits that are known, by kind. false stands for one that the character cannot have.
local function knownBuilds(profile)
    local builds = buildsOf(profile)
    if builds.isLoaded then return builds end
    builds.isLoaded = true
    local saved = BuildStore.load(profile)
    for _, kind in ipairs(saved and Builds.kinds or {}) do
        local build = saved[kind] and measure(profile, Util.copy(saved[kind].plan))
        if build then
            build.set, build.need = saved[kind].set, saved[kind].need
            setPercent(build, builds.best or build)
        end
        builds[kind] = build or false
    end
    return builds
end

-- An outfit: {plan=, items=, total=, raw=, bonus=, active=, have=, percent=of the best, set=T1 set, need=its pieces}, or
-- nil if the character cannot have it.
function Builds.get(profile, kind)
    local builds = knownBuilds(profile)
    if builds[kind] == nil then
        local build
        if kind == "raw" then
            build = findRaw(profile)
        else
            build = find(profile, kind == "tier")
        end
        builds[kind] = build or false
        local best = kind == "best" and build or Builds.get(profile, "best")
        if build then
            -- The search is not exhaustive near a cap, so another kind can turn out to be the best.
            if build.total > best.total then
                for _, field in ipairs(COPIED) do
                    best[field] = build[field]
                end
            end
            setPercent(build, best)
        end
        if Builds.allReady(profile) then BuildStore.save(profile, builds, Builds.kinds) end
    end
    return builds[kind] or nil
end

function Builds.isReady(profile, kind) return knownBuilds(profile)[kind] ~= nil end

function Builds.allReady(profile)
    for _, kind in ipairs(Builds.kinds) do
        if not Builds.isReady(profile, kind) then return false end
    end
    return true
end

-- One step of working out the outfits of a profile. Returns true when all are done.
function Builds.step(profile)
    if Builds.allReady(profile) then return true end
    Background.step(function()
        for _, kind in ipairs(Builds.kinds) do
            Builds.get(profile, kind)
        end
    end)
    return false
end

-- Whether an item is part of the best outfit, as soon as that is known.
function Builds.isInBest(profile, id)
    local best = Builds.isReady(profile, "best") and Builds.get(profile, "best")
    return best and Util.contains(best.plan, id) or false
end
