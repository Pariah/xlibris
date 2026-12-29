-- Xlibris: the host for Xpariah's addons. It owns the shared look (Kit/), the rail and the Shelf window (UI/), and this
-- registry. A module is a normal addon that says so in its TOC:
--   ## Title: |cff7ba7e6Xlibris|r Scrubline     the Shelf and the rail leave the prefix out
--   ## Group: Xlibris              sits under Xlibris in the game's addon list
--   ## Dependencies: Xlibris
--   ## X-Xlibris: module
--   ## X-Xlibris-Accent: 5FD3C8     its accent colour
--   ## X-Xlibris-Logo: Logo         Media\Textures\Logo64 and Logo256 (left out: the title's first letter)
--   ## X-Xlibris-Slash: /scrub      shown on the Shelf
-- and tells the host how to open it, once, from any file:
--   Xlibris.Register(ADDON, { open = function() ... end, accent = function() return r, g, b end })   (accent optional)
-- The tags are read from the TOC, so a module that is switched off is still listed.
local ADDON, X = ...
Xlibris = X

X.name = ADDON

local function Meta(addon, field)
    local v = C_AddOns.GetAddOnMetadata(addon, field)
    return v ~= "" and v or nil
end
X.Meta = Meta
X.version = Meta(ADDON, "Version") or "?"

function X.Print(text) DEFAULT_CHAT_FRAME:AddMessage("|cff7ba7e6Xlibris|r " .. text) end

--------------------------------------------------------------------------------
-- Modules
--------------------------------------------------------------------------------
local hooks = {} -- addon name -> what it passed to Register
local list

function X.Register(addon, spec)
    if type(spec) ~= "table" or type(spec.open) ~= "function" then
        error("Xlibris.Register: " .. tostring(addon) .. " needs an open function", 2)
    end
    hooks[addon] = spec
end

-- For everyone, or for this character when character is true.
local function EnabledFor(addon, character)
    if character then return C_AddOns.GetAddOnEnableState(addon, UnitGUID("player")) > 0 end
    return C_AddOns.GetAddOnEnableState(addon) > 0
end

local Module = {}
Module.__index = Module

function Module:Loaded() return (select(2, C_AddOns.IsAddOnLoaded(self.key))) and true or false end
function Module:Enabled() return EnabledFor(self.key, true) end
function Module:CanOpen() return hooks[self.key] ~= nil end

-- The switch and what is running disagree: a reload settles it. A module that was on at login and still isn't loaded
-- has failed, which a reload won't fix (see Problem).
function Module:Pending()
    if self:Problem() then return false end
    return self:Enabled() ~= self:Loaded()
end

function Module:Problem()
    if not self.wasOn or self:Loaded() or not self:Enabled() then return nil end
    local reason = select(5, C_AddOns.GetAddOnInfo(self.key))
    if not reason or reason == "" then return "it didn't load" end
    return _G["ADDON_" .. reason] or reason
end

-- Every character, like the game's own list with "All" picked. Takes effect on a reload.
function Module:SetEnabled(on)
    if on then C_AddOns.EnableAddOn(self.key) else C_AddOns.DisableAddOn(self.key) end
    C_AddOns.SaveAddOns()
end

function Module:Accent()
    local h = hooks[self.key]
    if h and h.accent then return h.accent() end
    return self.accent[1], self.accent[2], self.accent[3]
end

function Module:Open()
    local h = hooks[self.key]
    if not h then return false end
    h.open()
    return true
end

local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function ShortTitle(s) return (Plain(s):gsub("^Xlibris%s+", "")) end

function X.Hex(h, a)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255, a or 1 }
end

function X.AccentOf(addon)
    local hex = Meta(addon, "X-Xlibris-Accent")
    return X.Hex(hex and hex:match("^%x%x%x%x%x%x$") or "D9D2C3")
end

-- Texture path without its size: add "64" or "256". nil when the addon has no logo.
function X.LogoOf(addon)
    local logo = Meta(addon, "X-Xlibris-Logo")
    return logo and ("Interface\\AddOns\\" .. addon .. "\\Media\\Textures\\" .. logo) or nil
end

-- Every installed module, A to Z, switched on or not. Read once: the client can't gain addons while it runs.
function X.Modules()
    if list then return list end
    list = {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local key = C_AddOns.GetAddOnInfo(i)
        if Meta(key, "X-Xlibris") == "module" then
            list[#list + 1] = setmetatable({
                key = key, title = ShortTitle(Meta(key, "Title") or key), notes = Plain(Meta(key, "Notes") or ""),
                version = Meta(key, "Version"), slash = Meta(key, "X-Xlibris-Slash"), accent = X.AccentOf(key),
                logo = X.LogoOf(key), wasOn = EnabledFor(key, true),
            }, Module)
        end
    end
    table.sort(list, function(a, b) return a.title:lower() < b.title:lower() end)
    return list
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function() X.Modules() end) -- before any switch is touched, so wasOn is the truth

SLASH_XLIBRIS1, SLASH_XLIBRIS2 = "/xl", "/xlibris"
SlashCmdList.XLIBRIS = function() X.ToggleShelf() end
