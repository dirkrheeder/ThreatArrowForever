-- Offline WoW API mocks. Run: texlua tests/smoke.lua from the repository root.
local objects={} local methods={}
local function make(kind,parent)
    local x=setmetatable({kind=kind,parent=parent,children={},regions={},shown=true,scale=1},{__index=methods})
    if parent then local list=(kind=="Texture" or kind=="FontString") and parent.regions or parent.children; list[#list+1]=x end
    objects[#objects+1]=x; return x
end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:GetAlpha() return 1 end
function methods:GetScale() return self.scale end
function methods:SetScale(s) self.scale=s end
function methods:IsObjectType(k) return self.kind==k end
function methods:GetChildren() return table.unpack(self.children) end
function methods:GetRegions() return table.unpack(self.regions) end
function methods:CreateTexture() return make("Texture",self) end
function methods:CreateFontString() return make("FontString",self) end
function methods:SetText(text) self.text=text end
function methods:SetColorTexture(...) self.color={...} end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:SetWidth(v) self.w=v end
function methods:GetName() return self.name end
function methods:SetValue(v) self.value=v; if self.OnValueChanged then self:OnValueChanged(v) end end
function methods:SetMinMaxValues(lo,hi) self.lo,self.hi=lo,hi end
function methods:SetBackdropColor(...) end
function methods:SetBackdropBorderColor(...) end
function methods:Hide() self.shown=false end
function methods:Show() self.shown=true end
function methods:SetParent(p)
    if self.parent then for i,c in ipairs(self.parent.children) do if c==self then table.remove(self.parent.children,i);break end end end
    self.parent=p;p.children[#p.children+1]=self
end
function methods:ClearAllPoints() self.point=nil;self.anchor=nil end
function methods:SetAllPoints(anchor) self.anchor=anchor end
function methods:SetPoint(...) self.point={...} end
function methods:SetScript(e,f) self[e]=f end
function methods:SetSize(w,h) self.w,self.h=w,h end
function methods:SetVertexColor(...) self.color={...} end
for _,n in ipairs({"SetFrameStrata","EnableMouse","RegisterEvent","UnregisterEvent","SetTexture","SetClampedToScreen","SetMovable","RegisterForDrag","StartMoving","StopMovingOrSizing","SetBackdrop","SetValueStep","SetObeyStepOnDrag"}) do methods[n]=function() end end
for _,n in ipairs({"GetLeft","GetRight","GetTop","GetBottom","GetCenter","GetWidth","GetHeight"}) do methods[n]=function() error("Forbidden measurement") end end
local secret=setmetatable({},{__tostring=function() error("secret tostring") end,__lt=function() error("secret comparison") end})
issecretvalue=function(v) return rawequal(v,secret) end
UIParent=make("Frame")
CreateFrame=function(kind,name,parent,template)
    local f=make(kind,parent);f.name=name
    if name then
        _G[name]=f
        if kind=="Slider" then for _,suffix in ipairs({"Low","High","Text"}) do _G[name..suffix]=make("FontString",f) end end
    end
    return f
end
SlashCmdList={}
UISpecialFrames={}
ThreatArrowForeverDB={offset=10} -- simulate upgrade from 0.1.x
local plates,states={},{}
local selected="nameplate1" local combat=false local role="NONE"
UnitGroupRolesAssigned=function() return role end
local raid=false local inInstance=false local instanceKind="none"
IsInRaid=function() return raid end
IsInInstance=function() return inInstance,instanceKind end
local function token(u) return u=="target" and selected or u end
local function state(u) return states[token(u)] end
C_NamePlate={GetNamePlateForUnit=function(u) return plates[token(u)] end}
C_AddOns={IsAddOnLoaded=function() return ForeverNameplates~=nil end}
InCombatLockdown=function() return combat end
UnitCanAttack=function(_,u) return state(u) and state(u).hostile end
UnitIsDeadOrGhost=function(u) return state(u) and state(u).dead end
UnitAffectingCombat=function(u) return state(u) and state(u).combat end
UnitThreatLeadSituation=function(_,u) return state(u) and state(u).lead end
UnitThreatSituation=function(_,u) return state(u) and state(u).status end
local function add(i,lead,status)
    local u="nameplate"..i;local p=make("Frame",UIParent);local uf=make("Frame",p);local bar=make("StatusBar",uf)
    uf.healthBar=bar;p.UnitFrame=uf;plates[u]=p;states[u]={hostile=true,dead=false,combat=true,lead=lead,status=status};return p,bar
end
local p1,b1=add(1,0,3);local p2,b2=add(2,0,3);local p3,b3=add(3,0,3)
local p4=add(4,3,0);states.nameplate4.hostile=false
local p5=add(5,3,0);states.nameplate5.dead=true
local p6=add(6,3,0);states.nameplate6.combat=false
local p7=add(7,secret,secret)
local output={} local originalPrint=print
print=function(s) output[#output+1]=s end
local count=#objects
dofile("ThreatArrowForever.lua")
local driver,overlay,arrow=objects[count+1],objects[count+2],objects[count+3]
local function check(desc,p,bar)
    assert(overlay.shown==(p~=nil),desc..": wrong visibility")
    if p then assert(overlay.parent==p,desc..": wrong plate");assert(overlay.anchor==bar,desc..": wrong anchor") end
    originalPrint("PASS "..desc)
end
local function tick() driver.OnUpdate(driver,.21) end
local function cmd(s) SlashCmdList.THREATARROWFOREVER(s) end
driver.OnEvent(driver,"ADDON_LOADED","ThreatArrowForever")
check("idle",nil)
assert(ThreatArrowForeverDB.showInRaid==false and ThreatArrowForeverDB.offset==10,"upgrade must default raid off and retain old settings")
cmd("");assert(ThreatArrowForeverOptions:IsShown());assert(TAFEnabledCheck:GetChecked()==true and TAFRaidCheck:GetChecked()==false)
assert(TAFOptionsSlider3.value==10)
cmd("");assert(not ThreatArrowForeverOptions:IsShown());cmd("");assert(ThreatArrowForeverOptions:IsShown())
originalPrint("PASS settings opens, toggles, migrates saved settings")
TAFOptionsSlider1:SetValue(36);assert(ThreatArrowForeverDB.width==36 and arrow.w==36)
TAFOptionsSlider2:SetValue(54);assert(ThreatArrowForeverDB.height==54 and arrow.h==54)
TAFOptionsSlider3:SetValue(10);assert(ThreatArrowForeverDB.offset==10)
TAFOptionsSlider4:SetValue(62);assert(ThreatArrowForeverDB.alpha==.62)
originalPrint("PASS settings slider callbacks and live appearance")
cmd("color 0.5 0.2 1");assert(arrow.color[1]==.5 and arrow.color[2]==.2)
cmd("hide");assert(TAFEnabledCheck:GetChecked()==false and ThreatArrowForeverDB.enabled==false)
cmd("show");assert(TAFEnabledCheck:GetChecked()==true and ThreatArrowForeverDB.enabled==true)
TAFEnabledCheck:SetChecked(false);TAFEnabledCheck:OnClick();assert(ThreatArrowForeverDB.enabled==false)
TAFEnabledCheck:SetChecked(true);TAFEnabledCheck:OnClick();assert(ThreatArrowForeverDB.enabled==true)
originalPrint("PASS enable checkbox and manual command aliases stay in sync")
cmd("");assert(not ThreatArrowForeverOptions:IsShown())
cmd("preview");check("solo preview",p1,b1)
selected="nameplate2";driver.OnEvent(driver,"PLAYER_TARGET_CHANGED");check("preview follows target",p2,b2)
cmd("offset 45");assert(arrow.point[5]==45)
cmd("width 42");assert(arrow.w==42)
cmd("live");check("exit preview",nil)
cmd("demo");check("solo demo first",p1,b1)
driver.OnUpdate(driver,2.1);check("solo demo switches",p2,b2)
cmd("live");check("exit demo",nil)
combat=true;states.nameplate1.lead=3;states.nameplate1.status=0;driver.OnEvent(driver,"PLAYER_REGEN_DISABLED");check("unassigned role suppresses live arrow",nil)
role="DAMAGER";tick();check("DPS role suppresses live arrow",nil)
role="HEALER";tick();check("healer role suppresses live arrow",nil)
role=secret;tick();check("secret role suppresses live arrow",nil)
role=nil;tick();check("unavailable role suppresses live arrow",nil)
role="TANK";tick();check("assigned tank activates live arrow",p1,b1)
raid=true;driver.OnEvent(driver,"GROUP_ROSTER_UPDATE");check("raid group off by default",nil)
cmd("show");check("show respects raid restriction",nil)
TAFRaidCheck:SetChecked(true);TAFRaidCheck:OnClick();check("raid checkbox enables live arrow",p1,b1)
TAFRaidCheck:SetChecked(false);TAFRaidCheck:OnClick();check("raid checkbox hides live arrow",nil)
cmd("raid on");assert(TAFRaidCheck:GetChecked()==true);check("raid slash enables",p1,b1)
cmd("hide");check("manual hide suppresses raid even if opted in",nil)
cmd("show");check("manual show resumes raid if opted in",p1,b1)
cmd("raid off");assert(TAFRaidCheck:GetChecked()==false);check("raid slash disables",nil)
raid=false;driver.OnEvent(driver,"GROUP_ROSTER_UPDATE");check("leaving raid resumes party warnings",p1,b1)
inInstance=true;instanceKind="raid";tick();check("raid instance suppressed even without raid group",nil)
cmd("raid on");check("raid instance opt in",p1,b1)
cmd("raid off");inInstance=false;instanceKind="none";tick();check("outside raid resumed",p1,b1)
cmd("hide");check("manual hide suppresses party",nil)
cmd("show");check("show resumes tank party",p1,b1)
role="DAMAGER";tick();check("changing role hides live arrow",nil)
role="TANK";states.nameplate1.lead=0;states.nameplate1.status=3;tick();check("safe enemies only; skip dead, idle, friendly and secret",nil)
states.nameplate1.lead=1;tick();check("lead warning 1",p1,b1)
states.nameplate2.lead=2;tick();check("lead warning 2 wins",p2,b2)
states.nameplate1.lead=2;tick();check("equal urgency stable",p2,b2)
states.nameplate3.lead=3;states.nameplate3.status=0;tick();check("lost aggro wins",p3,b3)
states.nameplate3.lead=0;states.nameplate3.status=3;tick();check("recovered threat",p1,b1)
states.nameplate1.lead=0;states.nameplate2.lead=0;tick();check("all safe hides",nil)
states.nameplate2.lead=secret;states.nameplate2.status=1;tick();check("standard fallback when lead secret",p2,b2)
states.nameplate2.lead=3;states.nameplate2.status=secret;tick();check("lead fallback when standard secret",p2,b2)
states.nameplate2.lead=secret;tick();check("both secret ignored",nil)
states.nameplate2.lead=nil;states.nameplate2.status=nil;tick();check("both absent ignored",nil)
states.nameplate1.lead=1;states.nameplate1.status=2;tick();check("insecure standard",p1,b1)
-- BTP 2.x layout, parked stock and an independent known custom bar.
ForeverNameplates={};p1.UnitFrame:Hide();local root=make("Frame",p1);root.scale=.8;local custom=make("StatusBar",root);make("FontString",custom);make("FontString",custom)
local cast=make("StatusBar",root);cast.spell=true;make("FontString",cast);make("FontString",cast)
tick();check("Coherent health bar",p1,custom);assert(overlay.scale==.8)
cmd("status");assert(#output>0)
plates.nameplate1=nil;driver.OnEvent(driver,"NAME_PLATE_UNIT_REMOVED","nameplate1");check("removed plate hides",nil)
plates.nameplate1=p1;tick();check("reappears",p1,custom)
combat=false;driver.OnEvent(driver,"PLAYER_REGEN_ENABLED");check("combat ended",nil)
cmd("off");cmd("preview");check("disabled preview",nil)
cmd("on");check("enabled exits preview",nil)
cmd("raid on");cmd("reset");assert(arrow.w==30);assert(ThreatArrowForeverDB.offset==28);assert(ThreatArrowForeverDB.showInRaid==false and TAFRaidCheck:GetChecked()==false)
originalPrint("All smoke tests passed.")
