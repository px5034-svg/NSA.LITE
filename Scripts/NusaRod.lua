-- NusaRod Core — mobile World tools (XiaWorld / ACS)
local M = GameMain:NewMod("NusaRod")

local CFG = {
    FONT_LABEL = 22,   -- same as NusaMobileUI (touch-friendly)
    FONT_BTN   = 22,
    LABEL_H    = 36,
    BTN_H      = 56,
    GAP        = 12,
    PAD        = 24,
}
local OFFY = 36
local FIELD_URL = "ui://0xrxw6g7hdhl1c"
local COP_URL, COP_ITEM_URL = "ui://0xrxw6g7m8j0ovnz", "ui://0xrxw6g77xrwaf"
local LIST_ITEM_H, LIST_FONT = 48, 20
local listFont = {}

local function log(...) print("[NusaRod]", ...) end

local function screenSize()
    local w, h = 1280, 720
    pcall(function()
        local r = CS.FairyGUI.GRoot.inst
        w, h = r.width, r.height
    end)
    if not w or w <= 0 then w = 1280 end
    if not h or h <= 0 then h = 720 end
    return w, h
end

local function fitWindow(obj, w, h)
    local sw, sh = screenSize()
    local TOP, BOT, SIDE = 56, 12, 12
    local mw, mh = sw - SIDE * 2, sh - TOP - BOT
    local s = math.min(1, mw / w, mh / h)
    if s < 0.6 then s = 0.6 end
    pcall(function()
        if s < 1 then obj:SetScale(s, s) else obj:SetScale(1, 1) end
    end)
    local ww, hh = w * s, h * s
    local x = math.floor((sw - ww) / 2)
    local y = TOP + math.floor(math.max(0, mh - hh) / 2)
    if x < SIDE then x = SIDE end
    if y < TOP then y = TOP end
    pcall(function()
        if obj.SetXY then obj:SetXY(x, y) end
    end)
end

local function setFont(o, size)
    size = size or CFG.FONT_LABEL
    pcall(function()
        local tf = o.textFormat
        if tf then
            tf.size = size
            o.textFormat = tf
        end
    end)
    pcall(function()
        if o.m_title ~= nil then
            local tf = o.m_title.textFormat
            if tf then
                tf.size = size
                o.m_title.textFormat = tf
            end
        end
    end)
    pcall(function()
        if o.titleColor ~= nil then end
        if o.GetTextField then
            local tf = o:GetTextField()
            if tf and tf.textFormat then
                local f = tf.textFormat
                f.size = size
                tf.textFormat = f
            end
        end
    end)
end

local function Kit(win)
    local k = { reg = {} }
    function k.label(name, text, x, y, w, h)
        local o = win:AddLable(name, text, x, y + OFFY, w or 300, h or CFG.LABEL_H)
        setFont(o, CFG.FONT_LABEL)
        k.reg[name] = o
        return o
    end
    function k.button(name, text, x, y, w, h, fs)
        local o = win:AddButton(name, text, x, y + OFFY)
        pcall(function() o:SetSize(w or 220, h or CFG.BTN_H, false) end)
        setFont(o, fs or CFG.FONT_BTN)
        k.reg[name] = o
        return o
    end
    function k.input(name, text, x, y, w, restrict, maxlen)
        local o = win:AddObjectFromUrl(FIELD_URL, x, y + OFFY)
        o.name = name
        pcall(function() o.m_title.text = tostring(text or "") end)
        pcall(function() o:SetSize(w or 300, CFG.BTN_H - 8, false) end)
        setFont(o, CFG.FONT_LABEL)
        if restrict then pcall(function() o.m_title.restrict = restrict end) end
        if maxlen then pcall(function() o.m_title.maxLength = maxlen end) end
        k.reg[name] = o
        return o
    end
    function k.list(name, x, y, w, h, onclick)
        local o = win:AddObjectFromUrl(COP_URL, x, y + OFFY)
        o.name = name
        pcall(function() o:SetSize(w or 320, h or 300, false) end)
        pcall(function() o.m_list:SetSize((w or 320) - 10, (h or 300) - 70, false) end)
        pcall(function() o.m_list:RemoveChildrenToPool() end)
        if onclick then pcall(function() o.m_list.onClickItem:Add(onclick) end) end
        listFont[o] = LIST_FONT
        k.reg[name] = o
        return o
    end
    return k
end

local function listClear(o)
    if o == nil then return end
    pcall(function() o.m_list:RemoveChildrenToPool() end)
end

local function listAdd(o, id, text, w)
    if o == nil then return end
    local it = nil
    pcall(function()
        it = o.m_list:AddItemFromPool(COP_ITEM_URL)
        it.name = tostring(id)
        it:SetSize(w or 300, LIST_ITEM_H, false)
        it.m_title.text = text
        setFont(it, listFont[o] or LIST_FONT)
    end)
    return it
end


local function num(inp, def)
    local v = def or 0
    pcall(function() v = tonumber(inp.m_title.text) or def end)
    return v
end

local function txt(inp, def)
    local v = def or ""
    pcall(function() v = tostring(inp.m_title.text or def) end)
    return v
end


-------------------------------------------------------------------------------
-- World panel (landscape 2-column, ACS APIs from working NusaMobileUI)
-------------------------------------------------------------------------------
local WorldWin = CS.Wnd_Simple.CreateWindow("NusaRodWorld")
local WORLD_W = 800
local ROW = CFG.BTN_H + CFG.GAP

local WEATHER = {
    { "SunnyDay", "Sunny" }, { "Overcast", "Overcast" },
    { "LightRain", "Light rain" }, { "HeavyRain", "Heavy rain" },
    { "LightSnow", "Light snow" }, { "HeavySnow", "Heavy snow" },
    { "DenseFog", "Dense fog" }, { "LingUpWave", "Ling wave" },
}
local SEASONS = { "Spring", "Summer", "Autumn", "Winter" }

local function wnum(o, default)
    local v = default
    pcall(function() v = tonumber(o.m_title.text) or default end)
    return v
end

local function try(report, what, fn)
    local ok, res = pcall(fn)
    if not ok then
        report(what .. " failed: " .. tostring(res))
        return nil, false
    end
    return res, true
end

local function worldStatus(text)
    text = tostring(text or "")
    pcall(function() if WorldWin.lblStatus then WorldWin.lblStatus.text = text end end)
    log(text)
end

local function setSeason(s)
    local d = math.floor(wnum(WorldWin.inSDay, 1)) - 1
    if d < 0 then d = 0 end
    try(worldStatus, "season", function()
        local ylen = World.Weather.YearLength
        d = d % (ylen / 4)
        World:SetDay(((s - 1) / 4 * ylen) + d, World.DaySecond * 24 / 600, -1)
    end)
    worldStatus("Season " .. s .. ", day " .. (d + 1))
end

local function flagQuery()
    local id = math.floor(wnum(WorldWin.inFlag, 0))
    local v = try(worldStatus, "flag", function() return World:GetFlag(id) end)
    worldStatus("Flag " .. id .. " = " .. tostring(v))
    if v ~= nil then pcall(function() WorldWin.inFlagV.m_title.text = tostring(v) end) end
end

local function startWeather(w)
    w = tostring(w or "")
    if w == "" then worldStatus("Type a weather id first.") return end
    try(worldStatus, "weather", function() World.Weather:BeginWeather(w, true, 0, true) end)
    worldStatus("Weather: " .. w)
end

local function stopWeather(w)
    w = tostring(w or "")
    if w == "" then worldStatus("Type a weather id first.") return end
    pcall(function() World.Weather:StopWeatherImmediate(w) end)
    pcall(function() World.Weather:StopWeather(w) end)
    worldStatus("Stopped weather: " .. w)
end

function WorldWin:OnInit()
    self:SetSize(WORLD_W, 10)
    self:SetTitle("World")
    local k = Kit(self)

    local L, R = 24, 424
    local CW = 352
    local bwHalf = math.floor((CW - CFG.GAP) / 2)

    -- LEFT: time / season / speed
    local y = 28
    k.label("l_day", "Day", L, y + 6, 90)
    self.inDay = k.input("inDay", "1", L + 90, y, 100, "[0-9]", 5)
    k.button("bSetDay", "Set day", L + 200, y, CW - 200)

    y = y + ROW
    k.label("l_hour", "Hour", L, y + 6, 90)
    self.inHour = k.input("inHour", "8", L + 90, y, 100, "[0-9]", 2)
    k.button("bSetHour", "Set hour", L + 200, y, CW - 200)

    y = y + ROW
    k.button("bDayP1", "Day +1", L, y, bwHalf)
    k.button("bDayP10", "Day +10", L + bwHalf + CFG.GAP, y, bwHalf)

    y = y + ROW
    k.label("l_sday", "Season day", L, y + 6, 150)
    self.inSDay = k.input("inSDay", "1", L + 150, y, 80, "[0-9]", 2)

    y = y + ROW
    for i, nm in ipairs(SEASONS) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        k.button("bSeason" .. i, nm, L + col * (bwHalf + CFG.GAP), y + row * ROW, bwHalf)
    end
    y = y + ROW * 2

    k.label("l_speed", "Speed", L, y + 6, 200)
    y = y + ROW
    local bwSpd = math.floor((CW - 4 * CFG.GAP) / 5)
    for i, v in ipairs({ 1, 2, 3, 5, 10 }) do
        k.button("bSpeed" .. v, "x" .. v, L + (i - 1) * (bwSpd + CFG.GAP), y, bwSpd)
    end
    local leftEnd = y + ROW

    -- RIGHT: weather / flags / fog
    y = 28
    k.label("l_w", "Weather", R, y + 6, 110)
    self.inWeather = k.input("inWeather", "SunnyDay", R + 110, y, CW - 110, nil, 24)

    y = y + ROW
    local tw = math.floor((CW - CFG.GAP * 2) / 3)
    k.button("bWeather", "Start", R, y, tw)
    k.button("bWeatherStop", "Stop this", R + tw + CFG.GAP, y, tw)
    k.button("bWeatherClear", "Clear all", R + 2 * (tw + CFG.GAP), y, tw)

    y = y + ROW
    for i, w in ipairs(WEATHER) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        k.button("bW_" .. w[1], w[2], R + col * (bwHalf + CFG.GAP), y + row * ROW, bwHalf)
    end
    y = y + ROW * 4

    k.label("l_f", "Flag id", R, y + 6, 90)
    self.inFlag = k.input("inFlag", "1", R + 90, y, 80, "[0-9]", 6)
    k.label("l_fv", "=", R + 178, y + 6, 24)
    self.inFlagV = k.input("inFlagV", "0", R + 208, y, 80, "[0-9\\-]", 6)

    y = y + ROW
    k.button("bFlagGet", "Check flag", R, y, bwHalf)
    k.button("bFlagSet", "Set flag", R + bwHalf + CFG.GAP, y, bwHalf)

    y = y + ROW
    k.button("bNoFog", "Clear map fog", R, y, CW)
    local rightEnd = y + ROW

    local statusY = math.max(leftEnd, rightEnd) + 6
    self.lblStatus = k.label("status", "World ready.", L, statusY, CW * 2 + 48, 50)

    local H = statusY + 50 + OFFY + 16
    self:SetSize(WORLD_W, H)
    fitWindow(self.window, WORLD_W, H)
end

function WorldWin:OnShown() WorldWin.isShowing = true end
function WorldWin:OnHide() WorldWin.isShowing = false end

function WorldWin:OnObjectEvent(t, obj, context)
    if t ~= "onClick" or not obj then return end
    local n = obj.name or ""

    local w = string.match(n, "^bW_(.+)$")
    if w then
        pcall(function() WorldWin.inWeather.m_title.text = w end)
        startWeather(w)
        return
    end

    local sp = string.match(n, "^bSpeed(%d+)$")
    if sp then
        try(worldStatus, "speed", function() CS.UnityEngine.Time.timeScale = tonumber(sp) end)
        worldStatus("Speed x" .. sp)
        return
    end

    local sn = string.match(n, "^bSeason(%d)$")
    if sn then setSeason(tonumber(sn)) return end

    if n == "bSetDay" then
        local d = math.floor(wnum(self.inDay, 1)) - 1
        if d < 0 then d = 0 end
        try(worldStatus, "set day", function() World:SetDay(d, World.DayHour, d) end)
        worldStatus("Day set to " .. (d + 1))
    elseif n == "bSetHour" then
        local h = math.max(0, math.min(23, math.floor(wnum(self.inHour, 8))))
        try(worldStatus, "set hour", function() World:SetDay(World.YearDayCount, h, World.DayCount) end)
        worldStatus("Hour set to " .. h)
    elseif n == "bDayP1" or n == "bDayP10" then
        local add = (n == "bDayP10") and 10 or 1
        try(worldStatus, "day step", function()
            local cur = World.DayCount or 0
            local h = World.DayHour or 8
            World:SetDay(cur + add, h, cur + add)
        end)
        worldStatus("Day +" .. add)
    elseif n == "bWeather" then
        startWeather(WorldWin.inWeather.m_title.text)
    elseif n == "bWeatherStop" then
        stopWeather(WorldWin.inWeather.m_title.text)
    elseif n == "bWeatherClear" then
        try(worldStatus, "weather", function() World.Weather:ClearAllWeather() end)
        worldStatus("All weather cleared.")
    elseif n == "bFlagGet" then
        flagQuery()
    elseif n == "bFlagSet" then
        local id = math.floor(wnum(self.inFlag, 0))
        local v = math.floor(wnum(self.inFlagV, 0))
        try(worldStatus, "flag", function() World:SetFlag(id, v) end)
        flagQuery()
    elseif n == "bNoFog" then
        try(worldStatus, "fog", function()
            if Map and Map.SetNoFog then Map:SetNoFog(true) end
            pcall(function() World.Weather:BeginWeather("SunnyDay", true, 0, true) end)
        end)
        worldStatus("Tried clear map fog.")
    end
end

local function toggleWorld()
    pcall(function()
        if WorldWin.isShowing then WorldWin:Hide() else WorldWin:Show() end
    end)
end

-------------------------------------------------------------------------------
-- NPC Manager (Rodroid / XiaWorld APIs — ThingMgr map lists + Npc methods)
-------------------------------------------------------------------------------
local NpcWin = CS.Wnd_Simple.CreateWindow("NusaRodNpc")
local NPC_W = 920
local NS = { npc = nil, filter = "all", list = {} }

local NEEDS = { "Food", "Water", "Rest", "Fun", "Clean", "Practice" }

local function npcStatus(msg)
    msg = tostring(msg or "")
    pcall(function() if NpcWin.lblStatus then NpcWin.lblStatus.text = msg end end)
    log("[NPC] " .. msg)
end

local function npcName(n)
    if n == nil then return "?" end
    local s = nil
    pcall(function() s = tostring(n:GetName()) end)
    if s == nil or s == "" or s == "nil" then
        pcall(function() s = tostring(n.Name or n.DisplayName or ("NPC#" .. tostring(n.ID))) end)
    end
    return s or "?"
end

local function npcRace(n)
    local s = "?"
    pcall(function() s = tostring(n.Race.DisplayName) end)
    return s
end

local function allNpcs()
    local out, seen = {}, {}
    local function add(n)
        if n == nil then return end
        local id = nil
        pcall(function() id = n.ID end)
        if id ~= nil and not seen[id] then
            seen[id] = true
            out[#out + 1] = n
        end
    end
    pcall(function()
        local list = Map.Things:GetActiveNpcs()
        for i = 0, list.Count - 1 do add(list[i]) end
    end)
    pcall(function()
        local list = Map.Things:GetNpcsLua(function(n) return true end)
        for i = 0, list.Count - 1 do add(list[i]) end
    end)
    pcall(function()
        for _, th in pairs(ThingMgr.m_mapThingbyID) do
            local isNpc = false
            pcall(function() isNpc = (th.ThingType == CS.XiaWorld.g_emThingType.Npc) end)
            if isNpc then add(th) end
        end
    end)
    return out
end

local function needNpc()
    if NS.npc == nil then
        npcStatus("Pick an NPC in the list first.")
        return false
    end
    return true
end

local function prac(n)
    return n.PropertyMgr.Practice
end

local function healNpc(n)
    pcall(function() n:RestHp() end)
    for _, st in ipairs({ "Downed", "Coma", "Dying" }) do
        pcall(function()
            local e = CS.XiaWorld.g_emNpcHealthState[st]
            if e and n.CheckHealthState and n:CheckHealthState(e) and n.RemoveHealthState then
                n:RemoveHealthState(e)
            end
        end)
    end
    pcall(function()
        local bd = n.PropertyMgr.BodyData
        if bd then bd.WaitDead = false end
    end)
end

local function fillNeeds(n)
    for _, nm in ipairs(NEEDS) do
        pcall(function() n.Needs:AddNeedValue(CS.XiaWorld.g_emNeedType[nm], 1000) end)
    end
end

local function killNpc(n)
    local tries = {
        function() n:DoDeath(true) end,
        function() n.LuaHelper:Kill() end,
        function() n.PropertyMgr.BodyData:Kill("NusaRod", true, true) end,
    }
    for _, f in ipairs(tries) do
        if pcall(f) then return true end
    end
    return false
end

local function maxBaseStats(n)
    local done = 0
    local T = CS.XiaWorld.g_emNpcBasePropertyType
    for _, nm in ipairs({ "Charisma", "Intelligence", "Luck", "Perception", "Physique" }) do
        if pcall(function() n.PropertyMgr.BaseData:SetBaseValue(T[nm], 200) end) then
            done = done + 1
        end
    end
    pcall(function()
        n.PropertyMgr:CleanModifierProperty("AddPotential")
        n.PropertyMgr:AddModifierProperty("AddPotential", 10)
    end)
    return done
end

local function maxSkills(n)
    local c = 0
    pcall(function()
        local p = prac(n)
        -- raise skill levels via practice API variants
        if p.SkillData then
            for k, v in pairs(p.SkillData) do
                pcall(function() v.Level = 20 end)
                c = c + 1
            end
        end
    end)
    pcall(function()
        n.PropertyMgr:AddModifierProperty("SkillLevelAddV", 15)
    end)
    return c
end

local function clearObsessions(n)
    local p = prac(n)
    for id = 0, 9 do
        pcall(function()
            local arr = p:GetObsessionMindData(id)
            if arr ~= nil then arr[0] = 0 end
        end)
    end
end

local function npcPassesFilter(n, f)
    local dead = false
    pcall(function() dead = n.IsDeath == true end)
    if dead then return false end
    if f == "all" then return true end
    local isPlayer = false
    pcall(function() isPlayer = n.IsPlayerThing == true end)
    if f == "disciples" then return isPlayer end
    if f == "others" then return not isPlayer end
    return true
end

local function refreshNpcInfo()
    local n = NS.npc
    if n == nil then
        pcall(function() NpcWin.lblInfo.text = "No NPC selected." end)
        return
    end
    local age, hp, maxhp = "?", "?", "?"
    pcall(function() age = tostring(n.PropertyMgr.Age) end)
    pcall(function() hp = tostring(n.HealthValue) end)
    pcall(function() maxhp = tostring(n.MaxHp) end)
    pcall(function()
        NpcWin.lblInfo.text = npcName(n) .. "  [" .. npcRace(n) .. "]\nAge " .. age .. "  HP " .. hp .. "/" .. maxhp
    end)
end

local function refreshNpcList()
    listClear(NpcWin.npcList)
    NS.list = {}
    local q = ""
    pcall(function() q = string.lower(tostring(NpcWin.inFind.m_title.text or "")) end)
    local shown = 0
    for _, n in ipairs(allNpcs()) do
        if npcPassesFilter(n, NS.filter) then
            local label = npcName(n) .. "  [" .. npcRace(n) .. "]"
            if q == "" or string.find(string.lower(label), q, 1, true) then
                shown = shown + 1
                if shown <= 250 then
                    local id = 0
                    pcall(function() id = n.ID end)
                    NS.list[tostring(id)] = n
                    listAdd(NpcWin.npcList, id, shown .. ": " .. label, 360)
                end
            end
        end
    end
    npcStatus(shown .. " NPC(s) listed. Filter: " .. tostring(NS.filter))
end

local function selectNpc(id)
    local n = NS.list[tostring(id)]
    if n == nil then
        pcall(function()
            for _, th in pairs(ThingMgr.m_mapThingbyID) do
                local tid = nil
                pcall(function() tid = th.ID end)
                if tid == id or tostring(tid) == tostring(id) then n = th break end
            end
        end)
    end
    NS.npc = n
    refreshNpcInfo()
    if n then npcStatus("Selected: " .. npcName(n)) end
end

local ACTIONS = {
    { "bHeal", "Heal fully" },
    { "bNeeds", "Fill needs" },
    { "bAge10", "Age +10" },
    { "bLife", "Lifespan +100" },
    { "bStage", "Cultivation +5000" },
    { "bFaith", "Faith +100" },
    { "bBreakS", "Breakthrough" },
    { "bBreakF", "Advance stage" },
    { "bKillTrib", "Kill tribulation" },
    { "bFive", "Max base stats" },
    { "bSkills", "Max skills" },
    { "bClearObs", "Clear obsessions" },
    { "bFound", "Foundation +25000" },
    { "bRes", "Revive flags" },
    { "bKill", "Kill NPC" },
    { "bRemove", "Remove NPC" },
}

function NpcWin:OnInit()
    self:SetSize(NPC_W, 10)
    self:SetTitle("NPC manager")
    local k = Kit(self)
    local L, y = CFG.PAD, 28
    local leftW = 400
    local R = L + leftW + 16
    local rightW = NPC_W - R - CFG.PAD

    self.inFind = k.input("inFind", "", L, y, 220, nil, 40)
    k.button("bFind", "Search", L + 230, y, 80)
    k.button("bReload", "Reload", L + 318, y, 82)
    y = y + CFG.BTN_H + CFG.GAP

    k.button("f_all", "All", L, y, 120)
    k.button("f_disciples", "Disciples", L + 128, y, 130)
    k.button("f_others", "Others", L + 266, y, 120)
    y = y + CFG.BTN_H + CFG.GAP

    self.npcList = k.list("npcList", L, y, leftW, 360, function(ctx)
        local id = nil
        pcall(function() id = tonumber(ctx.data.name) or ctx.data.name end)
        if id ~= nil then selectNpc(id) end
    end)
    y = y + 372

    self.lblInfo = k.label("info", "Pick an NPC.", L, y, leftW, 56)
    pcall(function()
        local lo = self.npcList
        if lo then
            pcall(function() lo.m_title.text = "NPCs" end)
            pcall(function()
                for i = 0, lo.numChildren - 1 do
                    local c = lo:GetChildAt(i)
                    if c then
                        local title = ""
                        pcall(function() title = tostring(c.text or c.title or "") end)
                        if string.find(string.lower(title), "delete", 1, true) then
                            c.visible = false
                        end
                    end
                end
            end)
        end
    end)
    local leftEnd = y + 60

    -- right actions grid
    local ay = 28
    k.label("l_act", "Actions", R, ay, rightW, 30)
    ay = ay + 36
    local cols = 2
    local bw = math.floor((rightW - CFG.GAP) / cols)
    for i, a in ipairs(ACTIONS) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        k.button(a[1], a[2], R + col * (bw + CFG.GAP), ay + row * (CFG.BTN_H + CFG.GAP), bw)
    end
    local rows = math.ceil(#ACTIONS / cols)
    local rightEnd = ay + rows * (CFG.BTN_H + CFG.GAP)

    local statusY = math.max(leftEnd, rightEnd) + 8
    self.lblStatus = k.label("st", "NPC manager ready.", L, statusY, NPC_W - CFG.PAD * 2, 48)
    local H = statusY + 48 + OFFY + 16
    self:SetSize(NPC_W, H)
    fitWindow(self.window, NPC_W, H)
end

function NpcWin:OnShown()
    NpcWin.isShowing = true
    refreshNpcList()
end
function NpcWin:OnHide() NpcWin.isShowing = false end

function NpcWin:OnObjectEvent(t, obj, context)
    if t ~= "onClick" or not obj then return end
    local n = obj.name or ""
    if n == "bFind" or n == "bReload" then refreshNpcList() return end
    if n == "f_all" or n == "f_disciples" or n == "f_others" then
        NS.filter = string.sub(n, 3)
        refreshNpcList()
        return
    end

    local function go(label, fn)
        if not needNpc() then return end
        local ok, err = pcall(fn)
        refreshNpcInfo()
        if ok then npcStatus(label .. " — " .. npcName(NS.npc))
        else npcStatus(label .. " failed: " .. tostring(err)) end
    end

    if n == "bHeal" then go("Heal", function() healNpc(NS.npc) end)
    elseif n == "bNeeds" then go("Needs", function() fillNeeds(NS.npc) end)
    elseif n == "bAge10" then go("Age +10", function() NS.npc.PropertyMgr.Age = NS.npc.PropertyMgr.Age + 10 end)
    elseif n == "bLife" then go("Lifespan", function() NS.npc.PropertyMgr:AddMaxAge(100) end)
    elseif n == "bStage" then go("Cultivation", function() prac(NS.npc):AddPractice(5000, true) end)
    elseif n == "bFaith" then go("Faith", function() NS.npc:AddFaith(100) end)
    elseif n == "bBreakS" then
        go("Breakthrough", function()
            local np = prac(NS.npc)
            if np.CurNeck == nil and np.NextNeck ~= nil and np.NextNeck.Location ~= nil and np.CurStage ~= nil then
                np:AddPractice(tonumber(np.NextNeck.Location) * tonumber(np.CurStage.Value) - (np.StageValue or 0), true)
            end
            if np.CurNeck ~= nil then np:BrokenNeck(false) end
        end)
    elseif n == "bBreakF" then go("Advance", function() prac(NS.npc):UpgradeStage(false) end)
    elseif n == "bKillTrib" then go("Tribulation", function() if prac(NS.npc).HaveCloud and prac(NS.npc):HaveCloud() then prac(NS.npc):KillCloud() end end)
    elseif n == "bFive" then go("Max base", function() maxBaseStats(NS.npc) end)
    elseif n == "bSkills" then go("Max skills", function() maxSkills(NS.npc) end)
    elseif n == "bClearObs" then go("Obsessions", function() clearObsessions(NS.npc) end)
    elseif n == "bFound" then go("Foundation", function() prac(NS.npc):AddZhuJi(25000) end)
    elseif n == "bRes" then go("Revive flags", function()
        healNpc(NS.npc)
        pcall(function() NS.npc.PropertyMgr.BodyData.WaitDead = false end)
    end)
    elseif n == "bKill" then
        if not needNpc() then return end
        local nm = npcName(NS.npc)
        local ok = killNpc(NS.npc)
        NS.npc = nil
        refreshNpcList()
        refreshNpcInfo()
        npcStatus(ok and ("Killed: " .. nm) or ("Kill failed: " .. nm))
    elseif n == "bRemove" then
        if not needNpc() then return end
        local nm = npcName(NS.npc)
        local ok = pcall(function() ThingMgr:RemoveThing(NS.npc, true, true) end)
        NS.npc = nil
        refreshNpcList()
        refreshNpcInfo()
        npcStatus(ok and ("Removed: " .. nm) or ("Remove failed: " .. nm))
    end
end

local function toggleNpc()
    pcall(function()
        if NpcWin.isShowing then NpcWin:Hide() else NpcWin:Show() end
    end)
end

-------------------------------------------------------------------------------
-- Item Spawner (Rodroid / XiaWorld: ThingMgr names + Map:DropOriginalItems)
-------------------------------------------------------------------------------
local SpawnWin = CS.Wnd_Simple.CreateWindow("NusaRodItem")
local SP_W = 900
local SS = { key = nil, npc = nil, mode = "items" }
local ITEM_IDS, ITEM_NAME_CACHE = nil, {}

local function spawnStatus(msg)
    msg = tostring(msg or "")
    pcall(function() if SpawnWin.lblStatus then SpawnWin.lblStatus.text = msg end end)
    log("[Spawn] " .. msg)
end

local function snum(o, default)
    local v = default
    pcall(function() v = tonumber(o.m_title.text) or default end)
    return v
end

local function stxt(o, default)
    local v = default or ""
    pcall(function() v = tostring(o.m_title.text or default) end)
    return v
end

local function itemIds()
    if ITEM_IDS then return ITEM_IDS end
    local ids = {}
    pcall(function()
        local l = CS.XiaWorld.ThingMgr.s_AllItemNames
        for i = 0, l.Count - 1 do ids[#ids + 1] = tostring(l[i]) end
    end)
    table.sort(ids)
    ITEM_IDS = ids
    return ids
end

local function itemDisplay(id)
    local c = ITEM_NAME_CACHE[id]
    if c then return c end
    local nm = id
    pcall(function()
        local d = ThingMgr:GetDef(CS.XiaWorld.g_emThingType.Item, id, false)
        if d ~= nil and d.ThingName ~= nil then nm = tostring(d.ThingName) end
    end)
    ITEM_NAME_CACHE[id] = nm
    return nm
end


-- Built-in Law ids (game defaults; extra Laws still work if you paste the id)
local GONGS = {
    { "Gong_1_Shui", "Sixteen Supreme Steps Law", "Water" },
    { "Gong_2_Mu", "Myriad Artifact Law", "Wood" },
    { "Gong_3_Huo", "True Fire Law", "Fire" },
    { "Gong_4_Jin", "Grandmaster Law", "Metal" },
    { "Gong_5_Tu", "Earth Law", "Earth" },
    { "Gong_6_None", "Primordial None Law", "None" },
    { "Gong_7_LunHui", "Reincarnation Law", "Special" },
    { "Gong_8_Jian", "Sword Law", "Sword" },
    { "Gong_9_Dan", "Alchemy Law", "Dan" },
    { "Gong_10_Fu", "Talisman Law", "Fu" },
    { "Gong_11_Zhen", "Formation Law", "Zhen" },
    { "Gong_12_Qi", "Artifact Law", "Qi" },
}

local MANUALS = nil
local function lawName(gong)
    for _, g in ipairs(GONGS) do if g[1] == gong then return g[2] end end
    local nm = nil
    pcall(function()
        local d = ThingMgr:GetDef(CS.XiaWorld.g_emThingType.Item, gong, false)
        if d and d.ThingName then nm = tostring(d.ThingName) end
    end)
    return nm
end

local function buildManuals()
    if MANUALS ~= nil then return MANUALS end
    local list, seen = {}, {}
    pcall(function()
        local sys = CS.XiaWorld.EsotericaMgr.m_mapSysEsoterica
        local e = CS.XiaWorld.NpcSkillTree.m_mapNpcSkillTreeDefs:GetEnumerator()
        while e:MoveNext() do
            local def = e.Current.Value
            local ok, eso, gong = pcall(function() return def.Esoterica, def.Gong end)
            if ok and eso ~= nil and eso ~= "" and not seen[eso] then
                seen[eso] = true
                local nm = tostring(eso)
                pcall(function()
                    local d = CS.XiaWorld.EsotericaMgr.Instance:GetEsotericaDef(eso, true)
                    if d and d.DisplayName then nm = tostring(d.DisplayName) end
                end)
                local law = lawName(gong) or tostring(gong or "")
                list[#list + 1] = { id = tostring(eso), name = nm, law = law }
            end
        end
    end)
    -- also scan sys map keys if skill tree empty
    if #list == 0 then
        pcall(function()
            local sys = CS.XiaWorld.EsotericaMgr.m_mapSysEsoterica
            local e = sys:GetEnumerator()
            while e:MoveNext() do
                local key = tostring(e.Current.Key)
                if key ~= "" and not seen[key] then
                    seen[key] = true
                    local nm = key
                    pcall(function()
                        local d = e.Current.Value
                        if d and d.DisplayName then nm = tostring(d.DisplayName) end
                    end)
                    list[#list + 1] = { id = key, name = nm, law = "" }
                end
            end
        end)
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    MANUALS = list
    return list
end

local function scanGongs()
    local out, seen = {}, {}
    for _, g in ipairs(GONGS) do
        seen[g[1]] = true
        out[#out + 1] = { id = g[1], name = g[2], kind = g[3] }
    end
    pcall(function()
        local names = CS.XiaWorld.ThingMgr.s_AllItemNames
        for i = 0, names.Count - 1 do
            local id = tostring(names[i])
            if string.find(id, "Gong_", 1, true) and not seen[id] then
                seen[id] = true
                out[#out + 1] = { id = id, name = itemDisplay(id), kind = "" }
            end
        end
    end)
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function setListTitle(listObj, title)
    if listObj == nil then return end
    pcall(function() listObj.m_title.text = tostring(title or "") end)
    pcall(function()
        for i = 0, listObj.numChildren - 1 do
            local c = listObj:GetChildAt(i)
            if c ~= nil then
                local nm = tostring(c.name or "")
                local tx = ""
                pcall(function() tx = tostring(c.text or c.title or "") end)
                local low = string.lower(nm .. " " .. tx)
                if string.find(low, "delete", 1, true) then
                    c.visible = false
                    c.touchable = false
                end
            end
        end
    end)
    pcall(function() if listObj.m_btnDelete then listObj.m_btnDelete.visible = false end end)
end

local function hideListChrome(listObj)
    local title = "Items"
    if SS.mode == "manuals" then title = "Manuals"
    elseif SS.mode == "gongs" then title = "Laws" end
    setListTitle(listObj, title)
end

local function refreshItemList()
    listClear(SpawnWin.defList)
    hideListChrome(SpawnWin.defList)  -- title Items/Manuals/Laws + hide Delete
    local q = string.lower(stxt(SpawnWin.inSearch, ""))
    local shown = 0
    local mode = SS.mode

    if mode == "manuals" then
        for _, m in ipairs(buildManuals()) do
            if q == "" or string.find(string.lower(m.id), q, 1, true)
                or string.find(string.lower(m.name), q, 1, true)
                or string.find(string.lower(m.law or ""), q, 1, true) then
                shown = shown + 1
                if shown <= 300 then
                    listAdd(SpawnWin.defList, m.id, shown .. ": " .. m.name .. "  [" .. m.id .. "]", 380)
                end
            end
        end
        spawnStatus(shown .. " manual(s). Tap a row → set ID, then spawn.")
        return
    end

    if mode == "gongs" then
        for _, g in ipairs(scanGongs()) do
            if q == "" or string.find(string.lower(g.id), q, 1, true)
                or string.find(string.lower(g.name), q, 1, true) then
                shown = shown + 1
                if shown <= 300 then
                    listAdd(SpawnWin.defList, g.id, shown .. ": " .. g.name .. "  [" .. g.id .. "]", 380)
                end
            end
        end
        spawnStatus(shown .. " law(s). Tap a row → set ID, then spawn.")
        return
    end

    for _, id in ipairs(itemIds()) do
        local name = itemDisplay(id)
        if q == "" or string.find(string.lower(id), q, 1, true) or string.find(string.lower(name), q, 1, true) then
            shown = shown + 1
            if shown <= 300 then
                listAdd(SpawnWin.defList, id, shown .. ": " .. name .. "  [" .. id .. "]", 380)
            end
        end
    end
    spawnStatus(shown .. " item(s). Tap a row to fill the ID box.")
end


local function pickHere()
    local thing = nil
    pcall(function() thing = CS.WorldLuaHelper():GetSelectThing() end)
    if thing == nil then
        pcall(function() if WorldLua and WorldLua.GetSelectThing then thing = WorldLua:GetSelectThing() end end)
    end
    SS.npc, SS.key = nil, nil
    if thing ~= nil then
        local isNpc = false
        pcall(function() isNpc = (thing.ThingType == CS.XiaWorld.g_emThingType.Npc) or (thing.PropertyMgr ~= nil) end)
        if isNpc then
            SS.npc = thing
            pcall(function() SS.key = thing.Key end)
            local nm = "?"
            pcall(function() nm = tostring(thing:GetName()) end)
            pcall(function() SpawnWin.lblTile.text = "NPC: " .. nm end)
            spawnStatus("Picked NPC: " .. nm)
            return
        end
        pcall(function() SS.key = thing.Key end)
    end
    if SS.key == nil then
        pcall(function()
            local g = CS.WorldLuaHelper():GetSelectGrid()
            if g ~= nil then SS.key = g end
        end)
    end
    if SS.key ~= nil then
        pcall(function() SpawnWin.lblTile.text = "Tile key: " .. tostring(SS.key) end)
        spawnStatus("Picked tile: " .. tostring(SS.key))
    else
        pcall(function() SpawnWin.lblTile.text = "Tile: none — select on map, then Pick" end)
        spawnStatus("Nothing selected. Tap a tile/NPC on the map, then Pick.")
    end
end

local function applyItemStats(it)
    local grade = snum(SpawnWin.inGrade, nil)
    local tier = snum(SpawnWin.inTier, nil)
    local beauty = snum(SpawnWin.inBeauty, nil)
    local count = snum(SpawnWin.inCount, nil)
    if grade ~= nil then pcall(function() it.Rate = math.floor(grade) end) end
    if tier ~= nil then pcall(function() it.TempRate = math.floor(tier) end) end
    if beauty ~= nil then pcall(function() it:ChangeBeauty(math.floor(beauty - (it.Beauty or 0))) end) end
    if count ~= nil and count > 0 then pcall(function() it.Count = math.floor(count) end) end
    pcall(function() if not it.Actable then it:SetActable(true) end end)
end

-- Prefer free grid near key when tile is occupied (API name may be GetFreeGird or GetFreeGrid)
local function freeGridNear(key)
    local useKey = key
    pcall(function()
        if Map.Things:GetItemAtGrid(key) == nil then return end
        local g = nil
        local ok = pcall(function() g = Map.Things:GetFreeGird(key, 6, false) end)
        if (not ok or g == nil or g < 0) then
            pcall(function() g = Map.Things:GetFreeGrid(key, 6, false) end)
        end
        if g ~= nil and g >= 0 then useKey = g end
    end)
    return useKey
end

local function spawnAt(key, whereText)
    local id = stxt(SpawnWin.inItem, "")
    local cnt = math.floor(snum(SpawnWin.inCount, 1))
    if id == "" or cnt < 1 then spawnStatus("Need item ID and count >= 1.") return end
    if key == nil then spawnStatus("Pick a tile/NPC first.") return end

    local mode = SS.mode
    if mode == "manuals" then
        local made = 0
        for _ = 1, math.min(cnt, 20) do
            local ok, book = pcall(function()
                local useKey = freeGridNear(key)
                return ThingMgr:AddSysEsotericaItem(useKey, id, Map)
            end)
            if ok and book ~= nil then
                applyItemStats(book)
                pcall(function() if not book.Actable then book:SetActable(true) end end)
                made = made + 1
            end
        end
        spawnStatus(made > 0 and ("Spawned " .. made .. " manual(s) " .. whereText) or ("Manual failed: " .. id))
        return
    end
    if mode == "gongs" then
        local made = 0
        for _ = 1, math.min(cnt, 20) do
            local ok, gong = pcall(function()
                local useKey = freeGridNear(key)
                return ThingMgr:AddGongItem(useKey, id, Map)
            end)
            if ok and gong ~= nil then
                applyItemStats(gong)
                pcall(function() if not gong.Actable then gong:SetActable(true) end end)
                made = made + 1
            end
        end
        spawnStatus(made > 0 and ("Spawned " .. made .. " law item(s) " .. whereText) or ("Law spawn failed: " .. id))
        return
    end

    -- items: Map:DropOriginalItems (stable stack split)
    local maxStack = 1
    pcall(function() maxStack = ThingMgr:GetDef(CS.XiaWorld.g_emThingType.Item, id, false).MaxStack or 1 end)
    if (maxStack or 1) <= 1 and cnt > 50 then cnt = 50 end
    local ok, list = pcall(function()
        return Map:DropOriginalItems(id, cnt, key, true, false, 0, false, true)
    end)
    if not ok then
        -- fallback
        ok, list = pcall(function() return ThingMgr:AddItemThing(key, id, World.map, cnt) end)
    end
    if not ok then spawnStatus("Spawn failed: " .. tostring(list)) return end

    local total, n = 0, 0
    pcall(function()
        if list.Count then
            for i = 0, list.Count - 1 do
                local it = list[i]
                if it then
                    applyItemStats(it)
                    n = n + 1
                    total = total + (it.Count or 1)
                end
            end
        elseif list ~= nil then
            applyItemStats(list)
            n, total = 1, list.Count or cnt
        end
    end)
    if n == 0 then
        spawnStatus("No item created for " .. id .. " (bad id or no free tile).")
    else
        spawnStatus("Spawned " .. n .. " stack(s), total " .. total .. " " .. whereText)
    end
end

function SpawnWin:OnInit()
    self:SetSize(SP_W, 10)
    self:SetTitle("Item spawner")
    local k = Kit(self)
    local L, y = CFG.PAD, 28
    local leftW = 420
    local R = L + leftW + 12
    local RW = SP_W - R - CFG.PAD

    k.button("mItems", "Items", L, y, 130)
    k.button("mManuals", "Manuals", L + 140, y, 130)
    k.button("mGongs", "Laws", L + 280, y, 130)
    y = y + CFG.BTN_H + CFG.GAP

    self.inSearch = k.input("inSearch", "", L, y, 280, nil, 40)
    k.button("bSearch", "Search", L + 290, y, 110)
    y = y + CFG.BTN_H + CFG.GAP

    self.defList = k.list("defList", L, y, leftW, 380, function(ctx)
        local id = nil
        pcall(function() id = tostring(ctx.data.name) end)
        if id and id ~= "" then
            pcall(function() SpawnWin.inItem.m_title.text = id end)
            spawnStatus("Selected: " .. itemDisplay(id) .. " [" .. id .. "]")
        end
    end)
    hideListChrome(self.defList)
    local leftEnd = y + 392

    local ry = 28
    k.label("l_id", "Item ID", R, ry + 6, 120)
    self.inItem = k.input("inItem", "", R + 120, ry, RW - 120, nil, 48)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.label("l_c", "Count", R, ry + 6, 120)
    self.inCount = k.input("inCount", "1", R + 120, ry, 100, "[0-9]", 5)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.label("l_g", "Grade", R, ry + 6, 120)
    self.inGrade = k.input("inGrade", "", R + 120, ry, 100, "[0-9]", 2)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.label("l_t", "Tier", R, ry + 6, 120)
    self.inTier = k.input("inTier", "", R + 120, ry, 100, "[0-9]", 2)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.label("l_b", "Beauty", R, ry + 6, 120)
    self.inBeauty = k.input("inBeauty", "", R + 120, ry, 100, "[0-9\\-]", 5)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.button("bPick", "Pick tile / NPC", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP
    self.lblTile = k.label("tile", "Tile: none yet", R, ry, RW, 36)
    ry = ry + 40

    k.button("bSpawnTile", "Spawn on tile", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bSpawnNpc", "Spawn on NPC", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP

    local statusY = math.max(leftEnd, ry) + 8
    self.lblStatus = k.label("st", "Search, pick item, pick tile, spawn.", L, statusY, SP_W - CFG.PAD * 2, 48)
    local H = statusY + 48 + OFFY + 16
    self:SetSize(SP_W, H)
    fitWindow(self.window, SP_W, H)
end

function SpawnWin:OnShown()
    SpawnWin.isShowing = true
    refreshItemList()
end
function SpawnWin:OnHide() SpawnWin.isShowing = false end

function SpawnWin:OnObjectEvent(t, obj, context)
    if t ~= "onClick" or not obj then return end
    local n = obj.name or ""
    if n == "mItems" then
        SS.mode = "items"
        spawnStatus("Mode: items")
        refreshItemList()
    elseif n == "mManuals" then
        SS.mode = "manuals"
        spawnStatus("Mode: manuals")
        refreshItemList()
    elseif n == "mGongs" then
        SS.mode = "gongs"
        spawnStatus("Mode: laws")
        refreshItemList()
    elseif n == "bSearch" then
        refreshItemList()
    elseif n == "bPick" then pickHere()
    elseif n == "bSpawnTile" then
        if SS.key == nil then pickHere() end
        spawnAt(SS.key, "on tile")
    elseif n == "bSpawnNpc" then
        if SS.npc == nil then pickHere() end
        if SS.npc == nil then spawnStatus("Pick an NPC first.") return end
        local key = SS.key
        pcall(function() key = SS.npc.Key end)
        spawnAt(key, "near NPC")
    end
end

local function toggleSpawn()
    pcall(function()
        if SpawnWin.isShowing then SpawnWin:Hide() else SpawnWin:Show() end
    end)
end

-------------------------------------------------------------------------------
-- Item Manager — edit items already on the map (Rodroid / XiaWorld Thing APIs)
-------------------------------------------------------------------------------
local ManageWin = CS.Wnd_Simple.CreateWindow("NusaRodItemMgr")
local MN_W = 920
local MS = { inst = nil, map = {} }

local function manStatus(msg)
    msg = tostring(msg or "")
    pcall(function() if ManageWin.lblStatus then ManageWin.lblStatus.text = msg end end)
    log("[ItemMgr] " .. msg)
end

local function mnum(o, default)
    local v = default
    pcall(function() v = tonumber(o.m_title.text) or default end)
    return v
end

local function itemName(it)
    local s = "?"
    pcall(function()
        local d = it.def or ThingMgr:GetDef(CS.XiaWorld.g_emThingType.Item, it.name or it.ThingName, false)
        if d and d.ThingName then s = tostring(d.ThingName)
        else s = tostring(it.name or it.ID)
        end
    end)
    return s
end

local function allMapItems()
    local out, seen = {}, {}
    local function add(it)
        if it == nil then return end
        local id = nil
        pcall(function() id = it.ID end)
        if id ~= nil and not seen[id] then
            seen[id] = true
            out[#out + 1] = it
        end
    end
    pcall(function()
        local list = Map.Things:GetItemsLua(function(x) return true end)
        for i = 0, list.Count - 1 do add(list[i]) end
    end)
    pcall(function()
        for _, th in pairs(ThingMgr.m_mapThingbyID) do
            local isItem = false
            pcall(function() isItem = (th.ThingType == CS.XiaWorld.g_emThingType.Item) end)
            if isItem then add(th) end
        end
    end)
    return out
end

local function refreshManList()
    listClear(ManageWin.itemList)
    MS.map = {}
    -- Hide list "Delete" chrome + set title (setListTitle from ItemSpawner if present)
    if type(setListTitle) == "function" then
        pcall(function() setListTitle(ManageWin.itemList, "Map items") end)
    else
        pcall(function()
            local lo = ManageWin.itemList
            if lo then
                pcall(function() lo.m_title.text = "Map items" end)
                pcall(function()
                    for i = 0, lo.numChildren - 1 do
                        local c = lo:GetChildAt(i)
                        if c then
                            local tx = ""
                            pcall(function() tx = tostring(c.text or c.title or "") end)
                            if string.find(string.lower(tx), "delete", 1, true) then
                                c.visible = false
                                c.touchable = false
                            end
                        end
                    end
                end)
                pcall(function() if lo.m_btnDelete then lo.m_btnDelete.visible = false end end)
            end
        end)
    end
    local q = ""
    pcall(function() q = string.lower(tostring(ManageWin.inFind.m_title.text or "")) end)
    local shown = 0
    for _, it in ipairs(allMapItems()) do
        local label = itemName(it) .. " x" .. tostring(it.Count or 1)
        local id = 0
        pcall(function() id = it.ID end)
        if q == "" or string.find(string.lower(label), q, 1, true) or string.find(tostring(id), q, 1, true) then
            shown = shown + 1
            if shown <= 250 then
                MS.map[tostring(id)] = it
                listAdd(ManageWin.itemList, id, shown .. ": " .. label, 360)
            end
        end
    end
    manStatus(shown .. " item(s) on map.")
end

local function selectItem(id)
    local it = MS.map[tostring(id)]
    MS.inst = it
    if it == nil then
        pcall(function() ManageWin.lblInfo.text = "None selected." end)
        return
    end
    local rate, tier, cnt, beauty = "?", "?", "?", "?"
    pcall(function() rate = tostring(it.Rate) end)
    pcall(function() tier = tostring(it.TempRate) end)
    pcall(function() cnt = tostring(it.Count) end)
    pcall(function() beauty = tostring(it.Beauty) end)
    pcall(function()
        ManageWin.lblInfo.text = itemName(it) .. "\nGrade " .. rate .. "  Tier " .. tier .. "  Count " .. cnt .. "  Beauty " .. beauty
        ManageWin.inGrade.m_title.text = tostring(rate)
        ManageWin.inTier.m_title.text = tostring(tier)
        ManageWin.inCount.m_title.text = tostring(cnt)
        ManageWin.inBeauty.m_title.text = tostring(beauty)
    end)
    manStatus("Selected: " .. itemName(it))
end

local function needItem()
    if MS.inst == nil then manStatus("Pick an item from the list.") return false end
    return true
end

local function applyStats()
    if not needItem() then return end
    local it = MS.inst
    local g = mnum(ManageWin.inGrade, nil)
    local tr = mnum(ManageWin.inTier, nil)
    local c = mnum(ManageWin.inCount, nil)
    local b = mnum(ManageWin.inBeauty, nil)
    if g ~= nil then pcall(function() it.Rate = math.floor(g) end) end
    if tr ~= nil then pcall(function() it.TempRate = math.floor(tr) end) end
    if c ~= nil and c > 0 then pcall(function() it.Count = math.floor(c) end) end
    if b ~= nil then
        pcall(function()
            local cur = it.Beauty or 0
            it:ChangeBeauty(math.floor(b - cur))
        end)
    end
    pcall(function() if not it.Actable then it:SetActable(true) end end)
    selectItem(it.ID)
    manStatus("Applied stats to " .. itemName(it))
end

function ManageWin:OnInit()
    self:SetSize(MN_W, 10)
    self:SetTitle("Item manager")
    local k = Kit(self)
    local L, y = CFG.PAD, 28
    local leftW = 400
    local R = L + leftW + 16
    local RW = MN_W - R - CFG.PAD

    self.inFind = k.input("inFind", "", L, y, 250, nil, 40)
    k.button("bFind", "Search", L + 260, y, 100)
    y = y + CFG.BTN_H + CFG.GAP
    k.button("bReload", "Reload map items", L, y, leftW)
    y = y + CFG.BTN_H + CFG.GAP

    self.itemList = k.list("itemList", L, y, leftW, 360, function(ctx)
        local id = nil
        pcall(function() id = tonumber(ctx.data.name) or ctx.data.name end)
        if id ~= nil then selectItem(id) end
    end)
    y = y + 372
    self.lblInfo = k.label("info", "Pick an item on the map list.", L, y, leftW, 56)
    local leftEnd = y + 60

    local ry = 28
    k.label("l_g", "Grade", R, ry + 6, 100)
    self.inGrade = k.input("inGrade", "", R + 110, ry, 120, "[0-9]", 2)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.label("l_t", "Tier", R, ry + 6, 100)
    self.inTier = k.input("inTier", "", R + 110, ry, 120, "[0-9]", 2)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.label("l_c", "Count", R, ry + 6, 100)
    self.inCount = k.input("inCount", "1", R + 110, ry, 120, "[0-9]", 6)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.label("l_b", "Beauty", R, ry + 6, 100)
    self.inBeauty = k.input("inBeauty", "", R + 110, ry, 120, "[0-9\\-]", 6)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.button("bApply", "Apply stats", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bUnban", "Unban / Actable", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bMaxGrade", "Max grade 12", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bRemove", "Remove item", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP

    local statusY = math.max(leftEnd, ry) + 8
    self.lblStatus = k.label("st", "Item manager ready.", L, statusY, MN_W - CFG.PAD * 2, 48)
    local H = statusY + 48 + OFFY + 16
    self:SetSize(MN_W, H)
    fitWindow(self.window, MN_W, H)
end

function ManageWin:OnShown()
    ManageWin.isShowing = true
    refreshManList()
end
function ManageWin:OnHide() ManageWin.isShowing = false end

function ManageWin:OnObjectEvent(t, obj, context)
    if t ~= "onClick" or not obj then return end
    local n = obj.name or ""
    if n == "bFind" or n == "bReload" then refreshManList()
    elseif n == "bApply" then applyStats()
    elseif n == "bUnban" then
        if not needItem() then return end
        pcall(function() MS.inst:SetActable(true) end)
        manStatus("Unbanned: " .. itemName(MS.inst))
    elseif n == "bMaxGrade" then
        if not needItem() then return end
        pcall(function() MS.inst.Rate = 12 end)
        pcall(function() MS.inst.TempRate = 12 end)
        selectItem(MS.inst.ID)
        manStatus("Max grade on " .. itemName(MS.inst))
    elseif n == "bRemove" then
        if not needItem() then return end
        local nm = itemName(MS.inst)
        local ok = pcall(function() ThingMgr:RemoveThing(MS.inst, true, true) end)
        MS.inst = nil
        refreshManList()
        manStatus(ok and ("Removed: " .. nm) or ("Remove failed: " .. nm))
    end
end

local function toggleManage()
    pcall(function()
        if ManageWin.isShowing then ManageWin:Hide() else ManageWin:Show() end
    end)
end

-------------------------------------------------------------------------------
-- Events — trigger GameEventMgr + MapStoryMgr secrets (Rodroid / XiaWorld)
-------------------------------------------------------------------------------
local EventWin = CS.Wnd_Simple.CreateWindow("NusaRodEvents")
local EV_W = 900
local ES = { target = nil, cache = nil }
local EV_RANGES = { {1, 1500}, {10000, 10500}, {20000, 20500}, {29000, 29200}, {30000, 30500}, {40000, 40500}, {50000, 50500}, {60000, 60200} }

local function evStatus(msg)
    msg = tostring(msg or "")
    pcall(function() if EventWin.lblStatus then EventWin.lblStatus.text = msg end end)
    log("[Event] " .. msg)
end

local function enum_(o, default)
    local v = default
    pcall(function() v = tonumber(o.m_title.text) or default end)
    return v
end

local function GEM()
    return GameEventMgr or CS.XiaWorld.GameEventMgr.Instance
end

local function scanEvents()
    if ES.cache then return ES.cache end
    local out = {}
    for _, r in ipairs(EV_RANGES) do
        for id = r[1], r[2] do
            local ok, d = pcall(function() return GEM():GetEventData(id) end)
            if ok and d ~= nil then
                local nm, kd = "", ""
                pcall(function() nm = tostring(d.Name or "") kd = tostring(d.Kind or "") end)
                out[#out + 1] = { id = id, name = nm, kind = kd }
            end
        end
    end
    ES.cache = out
    return out
end

local function refreshEventList()
    listClear(EventWin.evList)
    pcall(function()
        local lo = EventWin.evList
        if lo then
            pcall(function() lo.m_title.text = "Events" end)
            pcall(function()
                for i = 0, lo.numChildren - 1 do
                    local c = lo:GetChildAt(i)
                    if c then
                        local tx = ""
                        pcall(function() tx = tostring(c.text or c.title or "") end)
                        if string.find(string.lower(tx), "delete", 1, true) then c.visible = false end
                    end
                end
            end)
        end
    end)
    local q = ""
    pcall(function() q = string.lower(tostring(EventWin.inSearch.m_title.text or "")) end)
    local shown = 0
    ES.shown = {}
    for _, e in ipairs(scanEvents()) do
        local label = tostring(e.id) .. ": " .. (e.name ~= "" and e.name or "?")
        if e.kind and e.kind ~= "" then label = label .. " [" .. e.kind .. "]" end
        if q == "" or string.find(string.lower(label), q, 1, true) then
            shown = shown + 1
            if shown <= 300 then
                ES.shown[tostring(e.id)] = e
                listAdd(EventWin.evList, e.id, label, 380)
            end
        end
    end
    evStatus(shown .. " event(s). Tap a row to fill Event ID.")
end

function EventWin:OnInit()
    self:SetSize(EV_W, 10)
    self:SetTitle("Events")
    local k = Kit(self)
    local L, y = CFG.PAD, 28
    local leftW = 420
    local R = L + leftW + 12
    local RW = EV_W - R - CFG.PAD

    self.inSearch = k.input("inSearch", "", L, y, 280, nil, 40)
    k.button("bSearch", "Search", L + 290, y, 110)
    y = y + CFG.BTN_H + CFG.GAP
    self.evList = k.list("evList", L, y, leftW, 380, function(ctx)
        local id = nil
        pcall(function() id = tostring(ctx.data.name) end)
        if id then
            pcall(function() EventWin.inId.m_title.text = id end)
            evStatus("Selected event " .. id)
        end
    end)
    local leftEnd = y + 392

    local ry = 28
    k.label("l_id", "Event ID", R, ry + 6, 120)
    self.inId = k.input("inId", "", R + 120, ry, RW - 120, "[0-9]", 8)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bTrigger", "Trigger event", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.label("l_sec", "Secret ID", R, ry + 6, 120)
    self.inSec = k.input("inSec", "", R + 120, ry, RW - 120, "[0-9]", 8)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bSecret", "Add secret to map", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP
    k.button("bClrSec", "Clear secret CD", R, ry, RW)
    ry = ry + CFG.BTN_H + CFG.GAP

    k.label("l_note", "Some events need an NPC target (select NPC in-game first).", R, ry, RW, 60)
    ry = ry + 64

    local statusY = math.max(leftEnd, ry) + 8
    self.lblStatus = k.label("st", "Events ready.", L, statusY, EV_W - CFG.PAD * 2, 48)
    local H = statusY + 48 + OFFY + 16
    self:SetSize(EV_W, H)
    fitWindow(self.window, EV_W, H)
end

function EventWin:OnShown()
    EventWin.isShowing = true
    refreshEventList()
end
function EventWin:OnHide() EventWin.isShowing = false end

function EventWin:OnObjectEvent(t, obj, context)
    if t ~= "onClick" or not obj then return end
    local n = obj.name or ""
    if n == "bSearch" then refreshEventList()
    elseif n == "bTrigger" then
        local id = math.floor(enum_(EventWin.inId, -1))
        if id < 0 then evStatus("Type or pick an event ID.") return end
        local npc = nil
        pcall(function()
            local th = CS.WorldLuaHelper():GetSelectThing()
            if th and th.PropertyMgr then npc = th end
        end)
        local ok, err = pcall(function() GEM():TriggerEvent(id, npc) end)
        evStatus(ok and ("Triggered event " .. id) or ("Trigger failed: " .. tostring(err)))
    elseif n == "bSecret" then
        local id = math.floor(enum_(EventWin.inSec, -1))
        if id < 0 then evStatus("Type a secret ID.") return end
        local ok, err = pcall(function()
            local mgr = CS.XiaWorld.MapStoryMgr.Instance
            pcall(function()
                xlua.private_accessible(CS.XiaWorld.MapStoryMgr)
                local last = mgr.m_mapSecretsLastTrigger
                if last and last.ContainsKey and last:ContainsKey(id) then last:Remove(id) end
            end)
            local res = mgr:AddSecret(id, true)
            if res == false then error("no open spot / rejected") end
        end)
        evStatus(ok and ("Secret " .. id .. " added — check world map.") or ("Secret failed: " .. tostring(err)))
    elseif n == "bClrSec" then
        local id = math.floor(enum_(EventWin.inSec, -1))
        if id < 0 then evStatus("Type a secret ID.") return end
        local ok = pcall(function()
            local mgr = CS.XiaWorld.MapStoryMgr.Instance
            xlua.private_accessible(CS.XiaWorld.MapStoryMgr)
            local last = mgr.m_mapSecretsLastTrigger
            if last and last.ContainsKey and last:ContainsKey(id) then last:Remove(id) end
        end)
        evStatus(ok and ("Cleared CD for secret " .. id) or "Clear CD failed.")
    end
end

local function toggleEvents()
    pcall(function()
        if EventWin.isShowing then EventWin:Hide() else EventWin:Show() end
    end)
end

-------------------------------------------------------------------------------
-- Launcher (World + NPC) + HUD button (mobile, no PC hotkeys)
-------------------------------------------------------------------------------
local Launcher = CS.Wnd_Simple.CreateWindow("NusaRodLauncher")

function Launcher:OnInit()
    local k = Kit(self)
    self:SetTitle("NusaRod")
    local W = 420
    local x0, y = CFG.PAD, 28
    local full = W - CFG.PAD * 2
    k.label("h", "Pick a panel:", x0, y, full, 32)
    y = y + 40
    k.button("open_world", "World", x0, y, full, CFG.BTN_H)
    y = y + CFG.BTN_H + CFG.GAP
    k.button("open_npc", "NPC manager", x0, y, full, CFG.BTN_H)
    y = y + CFG.BTN_H + CFG.GAP
    k.button("open_spawn", "Item spawner", x0, y, full, CFG.BTN_H)
    y = y + CFG.BTN_H + CFG.GAP
    k.button("open_manage", "Item manager", x0, y, full, CFG.BTN_H)
    y = y + CFG.BTN_H + CFG.GAP
    k.button("open_events", "Events", x0, y, full, CFG.BTN_H)
    y = y + CFG.BTN_H + CFG.GAP + 8
    self.lblStatus = k.label("st", "Rodroid-based tools.", x0, y, full, 40)
    local H = y + 40 + OFFY + 16
    self:SetSize(W, H)
    fitWindow(self.window, W, H)
end
function Launcher:OnShown() Launcher.isShowing = true end
function Launcher:OnHide() Launcher.isShowing = false end
function Launcher:OnObjectEvent(t, obj, context)
    if t ~= "onClick" or not obj then return end
    local n = obj.name or ""
    if n == "open_world" then
        pcall(function() if Launcher.isShowing then Launcher:Hide() end end)
        toggleWorld()
    elseif n == "open_npc" then
        pcall(function() if Launcher.isShowing then Launcher:Hide() end end)
        toggleNpc()
    elseif n == "open_spawn" then
        pcall(function() if Launcher.isShowing then Launcher:Hide() end end)
        toggleSpawn()
    elseif n == "open_manage" then
        pcall(function() if Launcher.isShowing then Launcher:Hide() end end)
        toggleManage()
    elseif n == "open_events" then
        pcall(function() if Launcher.isShowing then Launcher:Hide() end end)
        toggleEvents()
    end
end

local function toggleLauncher()
    pcall(function()
        if Launcher.isShowing then Launcher:Hide() else Launcher:Show() end
    end)
end

-------------------------------------------------------------------------------
-- HUD button
-------------------------------------------------------------------------------
local BTN_NAME = "NusaRodBtn"
local menuClock = 0
local menuLogged = false

local function color(r, g, b, a)
    local c = nil
    pcall(function() c = CS.UnityEngine.Color(r, g, b, a or 1) end)
    return c
end

local MOD_NAME = "NusaRod"
local cachedNTex, cachedTried = nil, false

local function loadMenuNTexture()
    if cachedTried then return cachedNTex end
    cachedTried = true
    local tex = nil
    pcall(function()
        local p = CS.ModsMgr.Instance:GetFilePath("Icons/nusarod_menu.png", MOD_NAME)
        if p then tex = CS.XiaWorld.GameUlt.LoadTexture2DByIO(p) end
    end)
    if tex == nil then pcall(function() tex = CS.ModsMgr.Instance:LoadTexture2D("Icons/nusarod_menu.png") end) end
    if tex then pcall(function() cachedNTex = CS.FairyGUI.NTexture(tex) end) end
    return cachedNTex
end

local function addMenuButton()
    local menu = nil
    pcall(function() menu = CS.Wnd_GameMain.Instance.UIInfo.m_MainMenu end)
    if menu == nil then return false end
    local have = nil
    pcall(function() have = menu:GetChild(BTN_NAME) end)
    if have ~= nil then return true end

    local bw, bh = 110, 110
    pcall(function()
        for i = 0, menu.numChildren - 1 do
            local c = menu:GetChildAt(i)
            if c and c.name ~= BTN_NAME then
                local cw, ch = c.width, c.height
                if cw and ch and cw >= 40 and cw <= 220 and ch >= 40 and ch <= 220 then
                    bw, bh = cw, ch
                    break
                end
            end
        end
    end)

    local btn, ok = nil, pcall(function()
        btn = CS.FairyGUI.GButton()
        btn.name = BTN_NAME
        btn:SetSize(bw, bh)
        pcall(function() btn.changeStateOnClick = false end)
        pcall(function() btn.opaque = true end)

        local bg = CS.FairyGUI.GGraph()
        bg:SetXY(4, 4)
        bg:SetSize(bw - 8, bh - 8)
        local fill = color(0.06, 0.09, 0.12, 0.92)
        if not pcall(function() bg:DrawRoundRect(bw - 8, bh - 8, fill, { 12, 12, 12, 12 }) end) then
            bg:DrawRect(bw - 8, bh - 8, 0, fill, fill)
        end
        bg.touchable = false
        btn:AddChild(bg)

        local gold = color(0.77, 0.55, 0.16, 1)
        local bar = CS.FairyGUI.GGraph()
        bar:SetXY(4, bh - 10)
        bar:SetSize(bw - 8, 3)
        bar:DrawRect(bw - 8, 3, 0, gold, gold)
        bar.touchable = false
        btn:AddChild(bar)

        local nt = loadMenuNTexture()
        if nt then
            local isz = math.floor(math.min(bw, bh) * 0.55)
            local loader = CS.FairyGUI.GLoader()
            loader:SetSize(isz, isz)
            loader:SetXY(math.floor((bw - isz) / 2), 8)
            pcall(function() loader.fill = CS.FairyGUI.FillType.Scale end)
            loader.touchable = false
            loader.texture = nt
            btn:AddChild(loader)
        end

        local tf = CS.FairyGUI.GTextField()
        tf.text = "NusaRod"
        tf.color = color(0.95, 0.85, 0.45)
        tf:SetXY(4, bh - 34)
        tf:SetSize(bw - 8, 24)
        tf.touchable = false
        pcall(function() tf.align = CS.FairyGUI.AlignType.Center end)
        pcall(function()
            local fmt = tf.textFormat
            fmt.size = 13
            fmt.bold = true
            tf.textFormat = fmt
        end)
        btn:AddChild(tf)
        pcall(function() btn.title = "" end)
        btn.onClick:Add(function() toggleLauncher() end)
        menu:AddChild(btn)
    end)
    if not ok and btn then pcall(function() btn:Dispose() end) end
    return ok
end

function M:OnEnter()
    menuClock = 3
    log("NusaRod loaded — World + NPC manager")
end

function M:OnStep(dt)
    menuClock = menuClock + (dt or 0)
    if menuClock >= 3 then
        menuClock = 0
        local ok = pcall(addMenuButton)
        if ok and not menuLogged then
            menuLogged = true
            log("NusaRod menu button ready")
        end
    end
end

function M:OnLeave() end
