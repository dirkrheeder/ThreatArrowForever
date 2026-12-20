local ADDON = "ThreatArrowForever"
local defaults = {width=30,height=42,offset=28,alpha=1,red=1,green=.08,blue=.08,enabled=true,showInRaid=false}
local cfg = {}
for k,v in pairs(defaults) do cfg[k]=v end
local driver=CreateFrame("Frame")
local overlay=CreateFrame("Frame",nil,UIParent)
overlay:EnableMouse(false)
overlay:SetFrameStrata("TOOLTIP")
overlay:Hide()
local arrow=overlay:CreateTexture(nil,"OVERLAY")
arrow:SetTexture("Interface\\AddOns\\ThreatArrowForever\\Arrow.tga")

-- Never compare, format, perform arithmetic on, or cache an opaque value.
local function read(fn,...)
    if type(fn)~="function" then return nil,"unavailable" end
    local ok,v=pcall(fn,...)
    if not ok then return nil,"error" end
    if issecretvalue and issecretvalue(v) then return nil,"secret" end
    return v
end
local function method(o,key,...)
    if not o then return nil end
    return read(o[key],o,...)
end
local function numeric(v,default)
    if type(v)=="number" and v==v and math.abs(v)<math.huge then return v end
    return default
end
local function visible(o)
    if not o or method(o,"IsVisible")~=true then return false end
    local a=method(o,"GetAlpha")
    return a==nil or a>0
end
local function validState(v)
    if type(v)=="number" and v>=0 and v<=3 and v%1==0 then return v end
end
local function threat(unit)
    local l,le=read(UnitThreatLeadSituation,"player",unit)
    local s,se=read(UnitThreatSituation,"player",unit)
    l,s=validState(l),validState(s)
    -- Blizzard's two scales run in opposite directions. Standard 0/1 is
    -- not tanking; 2 is insecurely tanking; 3 is securely tanking.
    -- Forever's lead warning 0 is no warning, 3 is not leading on threat.
    local priority
    if s==0 or s==1 then priority=4
    elseif l==3 then priority=3
    elseif s==2 then priority=math.max(2,l or 0)
    elseif l==1 or l==2 then priority=l
    elseif l==0 or s==3 then priority=0 end
    return priority,l,s,le,se
end
local function plateFor(unit)
    if not C_NamePlate then return nil end
    local p=read(C_NamePlate.GetNamePlateForUnit,unit)
    if visible(p) then return p end
end
local function eligible(unit,allowIdle)
    local plate=plateFor(unit)
    if not plate or read(UnitCanAttack,"player",unit)~=true then return nil end
    if read(UnitIsDeadOrGhost,unit)==true then return nil end
    if not allowIdle then
        -- A secret combat flag is not inspected; readable threat status is
        -- required later. A publicly idle unit must never be recommended.
        if read(UnitAffectingCombat,unit)==false then return nil end
    end
    return plate
end

-- Compatible with stock, legacy BTP and BTP 2.x Coherent nameplates.
-- Only inspect public visibility and types, never screen coordinates or sizes.
local function healthAnchor(plate)
    local u=plate.UnitFrame or plate.unitFrame
    local stock=u and (u.healthBar or u.HealthBar) or plate.healthBar or plate.HealthBar
    if visible(stock) then return stock,1,"native" end
    local hasBTP=type(ForeverNameplates)=="table" or (C_AddOns and read(C_AddOns.IsAddOnLoaded,"BlizzThreatPlates-Forever")==true)
    if hasBTP then
        local ok,b,root=pcall(function()
            local found,owner
            for _,r in ipairs({plate:GetChildren()}) do
                if r~=overlay and visible(r) then
                    for _,child in ipairs({r:GetChildren()}) do
                        if visible(child) and method(child,"IsObjectType","StatusBar")==true and not child.spell and not child.castShown then
                            local count=0
                            for _,region in ipairs({child:GetRegions()}) do
                                if method(region,"IsObjectType","FontString")==true then count=count+1 end
                            end
                            if count>=2 then
                                if found then return nil end
                                found,owner=child,r
                            end
                        end
                    end
                end
            end
            return found,owner
        end)
        if ok and b then return b,numeric(method(root,"GetScale"),1),"BTP Coherent" end
    end
    -- The actual nameplate is a safe approximate fallback if the renderer
    -- has not exposed a recognised visible health bar yet.
    return plate,1,"plate fallback"
end

-- Raid groups are suppressed even outside the raid instance. A raid instance
-- is also covered, including when visiting one solo.
local function inRaid()
    if read(IsInRaid)==true then return true end
    if type(IsInInstance)=="function" then
        local ok,_,kind=pcall(IsInInstance)
        if ok and not (issecretvalue and issecretvalue(kind)) and kind=="raid" then return true end
    end
    return false
end

local mode="normal" -- preview and demo are intentionally not saved.
local fighting=false
local currentUnit,currentPlate,currentAnchor,currentScale,currentOffset
local lastError,renderer
local function hide()
    if overlay:IsShown() then overlay:Hide() end
    currentUnit,currentPlate,currentAnchor,currentScale,currentOffset=nil,nil,nil,nil,nil
    renderer=nil
end
local function paint()
    arrow:SetSize(cfg.width,cfg.height)
    arrow:SetVertexColor(cfg.red,cfg.green,cfg.blue,cfg.alpha)
end
local function show(unit,plate)
    local ok,anchor,scale,kind=pcall(healthAnchor,plate)
    if not ok or not anchor then hide(); lastError="anchor unavailable"; return end
    if currentPlate~=plate or currentAnchor~=anchor or currentScale~=scale or currentOffset~=cfg.offset then
        local placed,err=pcall(function()
            overlay:Hide()
            overlay:SetParent(plate)
            overlay:SetScale(scale)
            overlay:ClearAllPoints()
            overlay:SetAllPoints(anchor)
            arrow:ClearAllPoints()
            arrow:SetPoint("BOTTOM",overlay,"TOP",0,cfg.offset)
            overlay:SetFrameStrata("TOOLTIP")
            overlay:Show()
        end)
        if not placed then
            hide()
            if not (issecretvalue and issecretvalue(err)) then lastError=tostring(err) else lastError="restricted layout" end
            return
        end
    elseif not overlay:IsShown() then overlay:Show() end
    currentUnit,currentPlate,currentAnchor,currentScale,currentOffset=unit,plate,anchor,scale,cfg.offset
    renderer=kind
    lastError=nil
end
local demoElapsed=0
local function refresh()
    if not cfg.enabled then hide(); return end
    if mode=="preview" then
        local p=eligible("target",true)
        if p then show("target",p) else hide() end
        return
    end
    if mode=="demo" then
        -- Synthetic rotation tests movement/anchors alone; never selects a target.
        local candidates={}
        local currentIndex
        for i=1,40 do
            local u="nameplate"..i
            local p=eligible(u,true)
            if p then
                candidates[#candidates+1]={u,p}
                if currentUnit==u and currentPlate==p then currentIndex=#candidates end
            end
        end
        if #candidates==0 then hide(); return end
        if not currentIndex or demoElapsed>=2 then
            local n=currentIndex and (currentIndex%#candidates+1) or 1
            demoElapsed=0
            show(candidates[n][1],candidates[n][2])
        else show(candidates[currentIndex][1],candidates[currentIndex][2]) end
        return
    end
    -- Live mode is explicitly opt-in via the assigned group role.
    -- NONE, DAMAGER, HEALER, unavailable and secret roles all fail closed.
    if not fighting or read(UnitGroupRolesAssigned,"player")~="TANK" or (not cfg.showInRaid and inRaid()) then hide(); return end
    local bestUnit,bestPlate,bestPriority=nil,nil,0
    for i=1,40 do
        local unit="nameplate"..i
        local plate=eligible(unit,false)
        if plate then
            local priority=threat(unit)
            -- Retain the current warning when equally urgent, avoiding jitter.
            if priority and priority>0 and (priority>bestPriority or (priority==bestPriority and unit==currentUnit and plate==currentPlate)) then
                bestUnit,bestPlate,bestPriority=unit,plate,priority
            end
        end
    end
    if bestUnit then show(bestUnit,bestPlate) else hide() end
end

local elapsed=0
local initialized=false
local function update(_,dt)
    if not initialized then return end
    elapsed=elapsed+dt
    if mode=="demo" then demoElapsed=demoElapsed+dt end
    if elapsed>=.2 then elapsed=0; refresh() end
end
local limits={width={8,100},height={8,120},offset={-30,150},alpha={.1,1},red={0,1},green={0,1},blue={0,1}}
local function clamp(key,v)
    local lim=limits[key]
    return math.max(lim[1],math.min(lim[2],numeric(v,defaults[key])))
end
local function loadSettings()
    if type(ThreatArrowForeverDB)~="table" then ThreatArrowForeverDB={} end
    cfg=ThreatArrowForeverDB
    for k,v in pairs(defaults) do
        if type(v)=="number" then cfg[k]=clamp(k,cfg[k])
        elseif type(cfg[k])~=type(v) then cfg[k]=v end
    end
    fighting=read(InCombatLockdown)==true
    paint()
    initialized=true
end
for _,e in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","GROUP_ROSTER_UPDATE","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED"}) do driver:RegisterEvent(e) end
driver:SetScript("OnEvent",function(self,event,unit)
    if event=="ADDON_LOADED" then
        if unit~=ADDON then return end
        loadSettings()
        self:UnregisterEvent("ADDON_LOADED")
    elseif not initialized then return
    elseif event=="PLAYER_ENTERING_WORLD" then fighting=read(InCombatLockdown)==true; hide()
    elseif event=="PLAYER_REGEN_DISABLED" then fighting=true
    elseif event=="PLAYER_REGEN_ENABLED" then fighting=false; if mode=="normal" then hide() end
    elseif event=="NAME_PLATE_UNIT_REMOVED" then
        if currentUnit==unit or mode=="preview" then hide() end
        return -- let WoW finish releasing the nameplate before the next scan
    elseif event=="NAME_PLATE_UNIT_ADDED" then return -- allow renderer to finish layout
    end
    refresh()
end)
driver:SetScript("OnUpdate",update)

local function msg(s) print("TAF: "..s) end
local panel
local function syncPanel()
    if panel and panel.sync then panel.sync() end
end
local function apply()
    paint()
    refresh()
    syncPanel()
end
local function setEnabled(enabled)
    cfg.enabled=enabled
    mode="normal"
    demoElapsed=0
    hide()
    refresh()
    syncPanel()
end
local function setMode(new)
    if mode==new then new="normal" end
    mode=new
    demoElapsed=0
    hide()
    msg(mode=="normal" and "Live threat mode." or mode=="preview" and "Preview: arrow follows your current enemy target (not real threat)." or "Demo: arrow cycles visible enemies every 2 seconds (not real threat).")
    refresh()
    syncPanel()
end
local function report()
    local role,reason=read(UnitGroupRolesAssigned,"player")
    msg("Mode="..mode.." role="..tostring(role or reason or "unknown").." enabled="..tostring(cfg.enabled).." raid="..tostring(inRaid()).." showInRaid="..tostring(cfg.showInRaid).." combat="..tostring(fighting).." arrow="..tostring(currentUnit or "none").." anchor="..tostring(renderer or "none"))
    for i=1,40 do
        local u="nameplate"..i
        if eligible(u,true) then
            local p,l,s,le,se=threat(u)
            msg(u.." lead="..tostring(l or le or "nil").." status="..tostring(s or se or "nil").." priority="..tostring(p or "unknown"))
        end
    end
    if lastError then msg("Last layout error: "..lastError) end
end
-- Standalone settings window. All frames belong to UIParent, never a nameplate;
-- the sample arrow is independent of the actual live/test indicator.
local function openConfig()
    if panel then
        if panel:IsShown() then panel:Hide() else panel.sync(); panel:Show() end
        return
    end
    panel=CreateFrame("Frame","ThreatArrowForeverOptions",UIParent,"BackdropTemplate")
    panel:SetSize(440,602)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart",panel.StartMoving)
    panel:SetScript("OnDragStop",panel.StopMovingOrSizing)
    if panel.SetBackdrop then
        panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=14})
        panel:SetBackdropColor(.055,.055,.065,.98)
    else
        local bg=panel:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.055,.055,.065,.98)
    end
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",0,-17); title:SetText("Threat Arrow Forever")
    local subtitle=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    subtitle:SetPoint("TOP",title,"BOTTOM",0,-6); subtitle:SetText("Live warnings appear only for assigned tanks.")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",-3,-3)

    local updating=false
    local function checkbox(key,label,x)
        local box=CreateFrame("CheckButton",key=="enabled" and "TAFEnabledCheck" or "TAFRaidCheck",panel,"UICheckButtonTemplate")
        box:SetPoint("TOPLEFT",x,-61); box:SetSize(26,26)
        local text=panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        text:SetPoint("LEFT",box,"RIGHT",2,0); text:SetText(label)
        box:SetScript("OnClick",function(self)
            if updating then return end
            local checked=not not self:GetChecked()
            if key=="enabled" then setEnabled(checked)
            else cfg[key]=checked; refresh(); syncPanel() end
        end)
        return box
    end
    local enabledBox=checkbox("enabled","Enable threat arrow",22)
    local raidBox=checkbox("showInRaid","Show in raid",243)

    local sample=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    sample:SetPoint("TOPLEFT",25,-99); sample:SetSize(390,170)
    if sample.SetBackdrop then
        sample:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        sample:SetBackdropColor(.022,.022,.028,1); sample:SetBackdropBorderColor(.19,.19,.22,1)
    else
        local bg=sample:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.022,.022,.028,1)
    end
    local sampleTitle=sample:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    sampleTitle:SetPoint("TOPLEFT",10,-8); sampleTitle:SetText("Appearance preview")
    local barBackground=sample:CreateTexture(nil,"ARTWORK")
    barBackground:SetSize(164,22); barBackground:SetPoint("BOTTOM",0,33); barBackground:SetColorTexture(.09,.09,.11,1)
    local bar=sample:CreateTexture(nil,"ARTWORK",nil,1)
    bar:SetSize(110,18); bar:SetPoint("LEFT",barBackground,"LEFT",2,0); bar:SetColorTexture(.50,.11,.16,1)
    local enemy=sample:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    enemy:SetPoint("CENTER",barBackground,"CENTER",0,0); enemy:SetText("Training Dummy   67%")
    local sampleArrow=sample:CreateTexture(nil,"OVERLAY",nil,2)
    sampleArrow:SetTexture("Interface\\AddOns\\ThreatArrowForever\\Arrow.tga")

    local sliders={}
    local specs={{key="width",label="Arrow width",lo=8,hi=100},
        {key="height",label="Arrow height",lo=8,hi=120},
        {key="offset",label="Vertical offset",lo=-30,hi=150},
        {key="alpha",label="Opacity",lo=10,hi=100,percent=true}}
    for i,spec in ipairs(specs) do
        local key=spec.key
        local x=(i%2==1) and 28 or 233
        local y=(i<=2) and -290 or -353
        local label=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
        label:SetPoint("TOPLEFT",x,y)
        local slider=CreateFrame("Slider","TAFOptionsSlider"..i,panel,"OptionsSliderTemplate")
        slider:SetPoint("TOPLEFT",x,y-24); slider:SetWidth(176)
        slider:SetMinMaxValues(spec.lo,spec.hi); slider:SetValueStep(1)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        local name=slider:GetName()
        if _G[name.."Low"] then _G[name.."Low"]:SetText(tostring(spec.lo)) end
        if _G[name.."High"] then _G[name.."High"]:SetText(tostring(spec.hi)) end
        if _G[name.."Text"] then _G[name.."Text"]:SetText("") end
        slider:SetScript("OnValueChanged",function(_,v)
            if updating then return end
            v=math.floor(v+.5)
            cfg[key]=clamp(key,spec.percent and v/100 or v)
            apply()
        end)
        sliders[#sliders+1]={slider=slider,label=label,spec=spec}
    end
    local colourLabel=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    colourLabel:SetPoint("TOPLEFT",28,-421); colourLabel:SetText("Arrow colour")
    local swatches={}
    local colours={{1,.08,.08},{1,.58,.08},{1,.85,.1},{1,1,1},{.25,1,.45},{.25,.8,1}}
    for i,c in ipairs(colours) do
        local r,g,b=c[1],c[2],c[3]
        local button=CreateFrame("Button",nil,panel)
        button:SetSize(28,28); button:SetPoint("TOPLEFT",28+(i-1)*36,-442)
        local border=button:CreateTexture(nil,"BACKGROUND");border:SetAllPoints();border:SetColorTexture(.32,.32,.32,1)
        local fill=button:CreateTexture(nil,"ARTWORK");fill:SetPoint("TOPLEFT",2,-2);fill:SetPoint("BOTTOMRIGHT",-2,2);fill:SetColorTexture(r,g,b,1)
        button:SetScript("OnClick",function() cfg.red,cfg.green,cfg.blue=r,g,b; apply() end)
        swatches[#swatches+1]={border=border,r=r,g=g,b=b}
    end
    local currentColour=panel:CreateTexture(nil,"ARTWORK")
    currentColour:SetSize(25,25); currentColour:SetPoint("TOPLEFT",267,-443)
    local custom=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    custom:SetPoint("LEFT",currentColour,"RIGHT",7,0); custom:SetText("Current")

    local function control(label,w,x,y,fn)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        b:SetSize(w,24); b:SetPoint("TOPLEFT",x,y); b:SetText(label); b:SetScript("OnClick",fn)
        return b
    end
    local previewButton=control("Test on target",122,26,-491,function() setMode("preview") end)
    local demoButton=control("Demo cycle",122,159,-491,function() setMode("demo") end)
    local liveButton=control("Live mode",122,292,-491,function() if mode~="normal" then setMode("normal") else refresh(); syncPanel() end end)
    local modeText=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    modeText:SetPoint("TOP",0,-527)
    control("Reset defaults",142,26,-557,function()
        for k,v in pairs(defaults) do cfg[k]=v end
        apply()
        msg("Defaults restored.")
    end)
    control("Close",142,272,-557,function() panel:Hide() end)

    panel.sync=function()
        updating=true
        enabledBox:SetChecked(cfg.enabled); raidBox:SetChecked(cfg.showInRaid)
        for _,entry in ipairs(sliders) do
            local spec=entry.spec
            local v=math.floor((spec.percent and cfg[spec.key]*100 or cfg[spec.key])+.5)
            entry.slider:SetValue(v)
            entry.label:SetText(spec.label..": "..v..(spec.percent and "%" or ""))
        end
        -- Keep extreme values inside the preview while retaining their ratio.
        local scale=math.min(1,92/math.max(92,cfg.height+cfg.offset))
        sampleTitle:SetText(scale<1 and "Appearance preview (scaled)" or "Appearance preview")
        sampleArrow:SetSize(cfg.width*scale,cfg.height*scale)
        sampleArrow:SetVertexColor(cfg.red,cfg.green,cfg.blue,cfg.alpha)
        sampleArrow:ClearAllPoints(); sampleArrow:SetPoint("BOTTOM",barBackground,"TOP",0,cfg.offset*scale)
        for _,s in ipairs(swatches) do
            local selected=math.abs(s.r-cfg.red)<.001 and math.abs(s.g-cfg.green)<.001 and math.abs(s.b-cfg.blue)<.001
            if selected then s.border:SetColorTexture(1,.82,.25,1) else s.border:SetColorTexture(.32,.32,.32,1) end
        end
        currentColour:SetColorTexture(cfg.red,cfg.green,cfg.blue,1)
        previewButton:SetText(mode=="preview" and "Stop target test" or "Test on target")
        demoButton:SetText(mode=="demo" and "Stop demo" or "Demo cycle")
        modeText:SetText(not cfg.enabled and "Disabled" or mode=="preview" and "Target test — not actual threat" or mode=="demo" and "Demo — not actual threat" or "Live threat mode")
        updating=false
    end
    panel.sync()
    panel:Show()
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1]="ThreatArrowForeverOptions" end
end

SLASH_THREATARROWFOREVER1="/taf"
SlashCmdList.THREATARROWFOREVER=function(text)
    local cmd,arg=string.match(text or "","^%s*(%S*)%s*(.-)%s*$")
    cmd=string.lower(cmd or "")
    if cmd=="" or cmd=="config" or cmd=="options" then openConfig()
    elseif cmd=="preview" or cmd=="test" then setMode("preview")
    elseif cmd=="demo" then setMode("demo")
    elseif cmd=="live" then if mode~="normal" then setMode("normal") else refresh(); msg("Live threat mode.") end
    elseif cmd=="status" or cmd=="debug" then report()
    elseif cmd=="show" or cmd=="on" then setEnabled(true); msg("Enabled (tank and raid restrictions still apply).")
    elseif cmd=="hide" or cmd=="off" then setEnabled(false); msg("Disabled.")
    elseif cmd=="raid" then
        local value=string.lower(arg or "")
        if value=="on" or value=="off" then cfg.showInRaid=value=="on"; refresh(); syncPanel() end
        msg("Show in raid: "..(cfg.showInRaid and "on" or "off"))
    elseif cmd=="reset" then for k,v in pairs(defaults) do cfg[k]=v end; apply(); msg("Defaults restored.")
    elseif cmd=="color" or cmd=="colour" then
        local r,g,b=string.match(arg,"^(%S+)%s+(%S+)%s+(%S+)$")
        r,g,b=tonumber(r),tonumber(g),tonumber(b)
        if not r or not g or not b then msg("Usage: /taf color 1 0.08 0.08"); return end
        cfg.red,cfg.green,cfg.blue=clamp("red",r),clamp("green",g),clamp("blue",b); apply(); msg("Colour updated.")
    elseif limits[cmd] then
        local v=tonumber(arg)
        if not v then msg("Current "..cmd..": "..cfg[cmd]); return end
        cfg[cmd]=clamp(cmd,v); apply(); msg(cmd.." = "..cfg[cmd])
    else
        msg("/taf preview - test arrow on target; /taf demo - cycle visible enemies; /taf live - real threat mode.")
        msg("/taf width 30 | height 42 | offset 28 | alpha 1 | color 1 0.08 0.08")
        msg("/taf - settings; /taf show | hide | raid on | raid off | status | reset")
    end
end
