local _, NS = ...
-- Colors, fonts and rounded shapes of the window.
local Theme = {}
NS.Theme = Theme

-- Colors --------------------------------------------------------------------------------------------------------------

local function hex(text)
    local color = {}
    for i = 1, 3 do
        color[i] = tonumber(text:sub(i * 2 - 1, i * 2), 16) / 255
    end
    return color
end

Theme.colors = {
    window = hex("18171b"),
    line = hex("37333c"),
    doll = hex("211f25"),
    slot = hex("2b2930"),
    row = hex("232127"),
    input = hex("121115"),
    white = hex("f1ece3"),
    soft = hex("cfc8bd"),
    muted = hex("aaa39a"),
    dim = hex("6f6974"),
    glow = hex("5a4f6b"),
    orange = hex("ff8a1f"),
    score = hex("ffb25e"),
    sum = hex("ff9a3d"),
    ink = hex("1a1206"),
    green = hex("6fdc6a"),
    darkGreen = hex("1e3a1f"),
    red = hex("ff6b5e"),
    black = { 0, 0, 0 },
    pureWhite = { 1, 1, 1 },
    -- Buttons and highlights take the class color of the shown profile.
    accent = hex("ff8a1f"),
}
local colors = Theme.colors

function Theme.classColor(class)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return color and { color.r, color.g, color.b } or colors.orange
end

function Theme.setAccent(class)
    local color = Theme.classColor(class)
    for i = 1, 3 do
        colors.accent[i] = color[i]
    end
end

-- A color between two others; share 0 is the first one.
function Theme.mix(from, to, share)
    local color = {}
    for i = 1, 3 do
        color[i] = from[i] + (to[i] - from[i]) * share
    end
    return color
end

-- Green, white or red for a gain, nothing and a loss.
function Theme.changeColor(points)
    return points > 0.05 and colors.green or points < -0.05 and colors.red or colors.muted
end

-- Green close to the best, then orange and red. share goes from 0 to 1.
function Theme.shareColor(share) return share >= 0.9 and colors.green or share >= 0.6 and colors.orange or colors.red end

-- Textures ------------------------------------------------------------------------------------------------------------

Theme.media = "Interface\\AddOns\\ForeverBiSPlanner\\Media\\"
-- The corners of a texture that are never stretched.
local MARGINS = { Fill18 = 20, Line18 = 20, Fill12 = 13, Line12 = 13, Ring12 = 13, Fill4 = 5, Shadow = 30 }

function Theme.tint(texture, color, alpha) texture:SetVertexColor(color[1], color[2], color[3], alpha or 1) end

-- A rounded texture from Media that fills its frame and keeps its corners at any size.
function Theme.shape(frame, name, color, layer, alpha)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints()
    texture:SetTexture(Theme.media .. name)
    if texture.SetTextureSliceMargins then
        local margin = MARGINS[name]
        texture:SetTextureSliceMargins(margin, margin, margin, margin)
        texture:SetTextureSliceMode(0)
    end
    Theme.tint(texture, color, alpha)
    return texture
end

-- The sign next to points.
function Theme.diamond(frame, size)
    local texture = frame:CreateTexture(nil, "OVERLAY")
    texture:SetTexture(Theme.media .. "Points")
    texture:SetSize(size, size)
    return texture
end

-- Text ----------------------------------------------------------------------------------------------------------------

function Theme.setFont(target, size, bold)
    target:SetFont(Theme.media .. (bold and "Manrope-ExtraBold.ttf" or "Manrope-SemiBold.ttf"), size, "")
end

-- look: {color=, width=, justify=, bold=, oneLine=}
function Theme.text(frame, size, look)
    look = look or {}
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Theme.setFont(text, size, look.bold)
    text:SetShadowOffset(0, 0)
    text:SetTextColor(unpack(look.color or colors.white))
    if look.width then text:SetWidth(look.width) end
    text:SetJustifyH(look.justify or "LEFT")
    if look.oneLine then text:SetWordWrap(false) end
    return text
end
