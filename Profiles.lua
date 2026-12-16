local addon, ns = ...
local defaults={enabled=true,display="both",armor=true,firestone=true,healthstone=true,
    soulstone=true,soulTarget="self",muteResting=false,scale=1,pet=true}
ns.RegisterProfiles({
    title="Stone Reminders", note="Reminder choices, targeting and scale transfer. Daylight keeps its own frame positions.",
    defaults=defaults, rules={display={"both","reminders","table"},soulTarget={"self","target"},scale={.75,1.5}},
    ready=function() return DaylightUI and DaylightUI.Get and DaylightUI:Get(addon,"display")~=nil end,
    read=function()
        local v={}
        for key in pairs(defaults) do v[key]=DaylightUI:Get(addon,key) end
        return v
    end,
    write=function(v,old)
        for key,value in pairs(v) do
            if value~=old[key] then DaylightUI:Set(addon,key,value) end
        end
        if DaylightUI.API.RefreshOptions then DaylightUI.API.RefreshOptions() end
    end,
})
