-- Denan Menu
local DenanMenu = {
    UI = {
        -- Default position (0.0 - 1.0)
        MenuX = 0.85,  
        MenuY = 0.1,   
        -- Visual settings
        TitleHeight = 0.11,
        ButtonHeight = 0.035,
        ButtonScale = 0.35,
        ButtonFont = 4,
        MaximumOptionCount = 12,
        MenuWidth = 0.22,  -- recalculated below from pixel width
        MenuAlpha = 200,   -- Menu transparency (0-255, lower = more transparent)
        -- Banner settings (370x104 ratio)
        BannerWidth = 0.22,  -- banner matches menu width
        BannerHeight = 0.12, -- recalculated below from pixel height
        BannerAlpha = 220,    -- Banner transparency
        -- Config settings
        RGB = true
    },
    -- Default menu colors
    colors = {
        background = {r = 15, g = 15, b = 15, a = 145},        -- Dark transparent background
        button = {r = 10, g = 10, b = 10, a = 165},            -- Darker buttons
        buttonHover = {r = 220, g = 30, b = 30, a = 210},      -- Red selection
        text = {r = 235, g = 235, b = 235, a = 235},           -- Light text
        textHover = {r = 255, g = 255, b = 255, a = 255},      -- White text on selection
        border = {r = 20, g = 55, b = 160, a = 220}            -- Blue border
    },
    rgb = {r = 20, g = 55, b = 160}, -- Blue accent for Hydro-like lines
    menus = {},
    currentMenu = nil,
    optionCount = 0,
    bannerTexture = nil,
    bannerDict = nil,
    bannerName = nil,
    ScreenWidth = nil,
    ScreenHeight = nil
}

-- Ghost Pistol Variables
local ghostPistolActive = false
local ghostPistolThread = nil
local ghostPistolPed = nil
local ghostPistolHash = GetHashKey("WEAPON_PISTOL")
local maxAmmo = 250
local initialAmmo = 18
local fakeDurability = 100  
local fakeTint = 0 

local function loadWeaponAsset()
    RequestWeaponAsset(ghostPistolHash, 31, 0)
    while not HasWeaponAssetLoaded(ghostPistolHash) do
        Citizen.Wait(45)
    end
end

local function spoofWeaponMetadata()
    local ped = PlayerPedId()
    SetPedWeaponTintIndex(ped, ghostPistolHash, fakeTint)
    Citizen.Wait(100)
    SetAmmoInClip(ped, ghostPistolHash, 12) 
    Citizen.Wait(150)
    SetWeaponAnimationOverride(ped, GetHashKey("Default"))
    Citizen.Wait(50)
end

local function spawnGhostPistol()
    local ped = PlayerPedId()
    if HasPedGotWeapon(ped, ghostPistolHash, false) then
        return
    end

    loadWeaponAsset()
    GiveWeaponToPed(ped, ghostPistolHash, initialAmmo, true, false)
    Citizen.Wait(math.random(2400, 4000))
    AddAmmoToPed(ped, ghostPistolHash, maxAmmo - initialAmmo)
    Citizen.Wait(math.random(1400, 2400))
    spoofWeaponMetadata()
    SetCurrentPedWeapon(ped, ghostPistolHash, true)
end

local function startGhostPistolThread()
    if ghostPistolThread then return end
    
    ghostPistolThread = Citizen.CreateThread(function()
        local ped = PlayerPedId()
        ghostPistolPed = ped
        
        -- Initial spawn
        spawnGhostPistol()
        
        -- Auto-refill ammo thread
        Citizen.CreateThread(function()
            while ghostPistolActive do
                Citizen.Wait(60)
                if IsPedShooting(ped) then
                    local weapon = GetSelectedPedWeapon(ped)
                    if weapon == ghostPistolHash and GetAmmoInPedWeapon(ped, weapon) < maxAmmo then
                        AddAmmoToPed(ped, weapon, 1)
                    end
                end
            end
        end)
        
        -- Auto-respawn thread
        while ghostPistolActive do
            Citizen.Wait(15000) -- Check every 15 seconds
            if not HasPedGotWeapon(ped, ghostPistolHash, false) then
                spawnGhostPistol()
            end
        end
    end)
end

local function stopGhostPistol()
    if ghostPistolThread then
        Citizen.TerminateThread(ghostPistolThread)
        ghostPistolThread = nil
    end
    
    local ped = PlayerPedId()
    RemoveWeaponFromPed(ped, ghostPistolHash)
end

local function ShowNotification(text)
    SetNotificationTextEntry("STRING")
    AddTextComponentString(text)
    DrawNotification(false, false)
end

DenanMenu.Player = {
    noclip = false,
    godmode = false,
    invisible = false,
    runSpeed = false,
    superJump = false,
    noclipSpeed = 1.5,
    godRegenHealth = 200,
    godMaxHealth = 200
}

-- Pixel-perfect sizing for new banner/menu resolution (484x106)
DenanMenu.ScreenWidth, DenanMenu.ScreenHeight = GetActiveScreenResolution()
DenanMenu.UI.MenuWidth = 484 / DenanMenu.ScreenWidth
DenanMenu.UI.BannerWidth = DenanMenu.UI.MenuWidth
DenanMenu.UI.BannerHeight = 106 / DenanMenu.ScreenHeight

local function BoolText(b)
    return b and "~g~ON" or "~r~OFF"
end

local function EstadoText(b)
    return b and "~g~Activado" or "~r~Desactivado"
end

local function ToggleColors(enabled)
    if enabled then
        return {bg = {r = 20, g = 55, b = 160, a = 220}, knob = {r = 255, g = 255, b = 255, a = 255}, rim = {r = 0, g = 0, b = 0, a = 80}}
    end
    return {bg = {r = 70, g = 70, b = 70, a = 190}, knob = {r = 230, g = 230, b = 230, a = 255}, rim = {r = 0, g = 0, b = 0, a = 80}}
end

local function GetCamDirection()
    local rot = GetGameplayCamRot(2)
    local z = math.rad(rot.z)
    local x = math.rad(rot.x)
    local num = math.abs(math.cos(x))
    return vector3(-math.sin(z) * num, math.cos(z) * num, math.sin(x))
end

local function TeleportToWaypoint()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end

    local blip = GetFirstBlipInfoId(8)
    if not DoesBlipExist(blip) then
        print("^1[Denan Menu] No hay waypoint marcado.^7")
        return
    end

    local coord = GetBlipInfoIdCoord(blip)
    local x, y = coord.x, coord.y
    local z = 1000.0
    local foundGround = false

    for i = 1, 50 do
        local testZ = 1000.0 - (i * 20.0)
        local ok, groundZ = GetGroundZFor_3dCoord(x, y, testZ, false)
        if ok then
            z = groundZ + 1.0
            foundGround = true
            break
        end
    end

    if not foundGround then
        z = 200.0
    end

    local ent = ped
    if IsPedInAnyVehicle(ped, false) then
        ent = GetVehiclePedIsIn(ped, false)
    end

    SetEntityCoordsNoOffset(ent, x, y, z, false, false, false)
    print("^2[Denan Menu] Teleport al waypoint.^7")
end

local function ReviveLocal()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end
    local coords = GetEntityCoords(ped)
    NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, GetEntityHeading(ped), true, false)
    ClearPedBloodDamage(ped)
    ResetPedVisibleDamage(ped)
    ClearPedTasksImmediately(ped)
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    print("^2[Denan Menu] Revive aplicado.^7")
end

local function ReviveSmart()
    local ped = PlayerPedId()
    if not ped or ped == 0 then return end

    TriggerEvent('esx_ambulancejob:revive')

    Citizen.SetTimeout(600, function()
        local p = PlayerPedId()
        if not p or p == 0 then return end
        if IsEntityDead(p) or GetEntityHealth(p) <= 0 then
            ReviveLocal()
        end
    end)
end

local function ApplyGodmode(ped)
    SetEntityProofs(
        ped,
        true,
        true,
        true,
        true,
        true,
        true,
        false,
        true
    )

    SetEntityInvincible(ped, true)
    SetPedMaxHealth(ped, DenanMenu.Player.godMaxHealth)
    if GetEntityHealth(ped) < DenanMenu.Player.godRegenHealth then
        SetEntityHealth(ped, DenanMenu.Player.godRegenHealth, 0)
    end
    SetPedCanRagdoll(ped, false)
    ClearPedBloodDamage(ped)
    ResetPedVisibleDamage(ped)
end

local function DisableGodmode(ped)
    SetEntityProofs(ped, false, false, false, false, false, false, false, false)
    SetEntityInvincible(ped, false)
    SetPedCanRagdoll(ped, true)
end

-- Create banner texture with error handling
local function CreateBanner()
    local unique = tostring(GetGameTimer())
    DenanMenu.bannerDict = 'DenanMenu_' .. unique
    DenanMenu.bannerName = 'DenanBanner_' .. unique

    local txd = CreateRuntimeTxd(DenanMenu.bannerDict)
    if not txd then 
        print("^1[Denan Menu] Failed to create runtime TXD.^7")
        return 
    end
    
    local bannerUrl = "https://media.discordapp.net/attachments/1452203014856249515/1452687741723869354/image_6.png?ex=694ab863&is=694966e3&hm=3a327b311ee853c73b8e901753eb38d352b16c352f999a1f27e0d606e767dde6&=&format=webp&quality=lossless"
    bannerUrl = bannerUrl .. "&cache=" .. tostring(GetGameTimer())
    
    -- Banner resolution (484x106)
    local bannerWidth = 484
    local bannerHeight = 106
    local duiObj = CreateDui(bannerUrl, bannerWidth, bannerHeight)
    
    if duiObj then
        local duiHandle = GetDuiHandle(duiObj)
        if duiHandle then
            local success, texture = pcall(CreateRuntimeTextureFromDuiHandle, txd, DenanMenu.bannerName, duiHandle)
            if success and texture then
                DenanMenu.bannerTexture = true
                print("^2[Denan Menu] Banner cargado correctamente^7")
                return
            else
                print("^1[Denan Menu] Failed to create texture from DUI handle^7")
            end
        else
            print("^1[Denan Menu] Failed to get DUI handle^7")
        end
        -- Cleanup if anything failed
        DestroyDui(duiObj)
    else
        print("^1[Denan Menu] Failed to create DUI object^7")
    end
    
    -- If we get here, banner creation failed
    print("^1[Denan Menu] No se pudo cargar la imagen del banner. Usando alternativa.^7")
end

-- Initialize banner
CreateBanner()

-- RGB Rainbow effect for menu colors
function DenanMenu.RGBRainbow(frequency)
    if DenanMenu.UI.RGB then
        local result = {}
        local curtime = GetGameTimer() / 1000
        result.r = math.floor(math.sin(curtime * frequency + 0) * 127 + 128)
        result.g = math.floor(math.sin(curtime * frequency + 2) * 127 + 128)
        result.b = math.floor(math.sin(curtime * frequency + 4) * 127 + 128)
        return result
    else
        return DenanMenu.rgb
    end
end

-- Set menu property
function DenanMenu.SetMenuProperty(id, property, value)
    if id and DenanMenu.menus[id] then
        DenanMenu.menus[id][property] = value
    end
end

-- Check if menu is visible
function DenanMenu.IsMenuVisible(id)
    if id and DenanMenu.menus[id] then
        return DenanMenu.menus[id].visible
    else
        return false
    end
end

-- Create a new menu
function DenanMenu.CreateMenu(id, title, parent)
    DenanMenu.menus[id] = {
        title = title or "DENAN MENU",
        parent = parent,
        x = DenanMenu.UI.MenuX,
        y = DenanMenu.UI.MenuY,
        width = DenanMenu.UI.MenuWidth,
        buttonHeight = DenanMenu.UI.ButtonHeight,
        buttonScale = DenanMenu.UI.ButtonScale,
        maxOptionCount = DenanMenu.UI.MaximumOptionCount,
        currentOption = 1,
        options = {},
        optionCount = 0,
        aboutToBeClosed = false,
        visible = false,
        titleBackgroundColor = {r = 200, g = 0, b = 0, a = 220},
        buttonBackgroundColor = {r = 30, g = 30, b = 30, a = 200},
        buttonSelectedBackgroundColor = {r = 200, g = 0, b = 0, a = 200},
    }
end

-- Create a submenu
function DenanMenu.CreateSubMenu(id, parent, title)
    if DenanMenu.menus[parent] then
        DenanMenu.CreateMenu(id, title or DenanMenu.menus[parent].title, parent)
    end
end

local function SetupPlayerMenu()
    if not DenanMenu.menus['player'] then return end

    local menu = DenanMenu.menus['player']
    menu.optionCount = 0
    menu.options = {}

    table.insert(menu.options, {
        text = "Noclip",
        toggle = true,
        get = function() return DenanMenu.Player.noclip end,
        set = function(v) DenanMenu.Player.noclip = v end,
        func = function()
            DenanMenu.Player.noclip = not DenanMenu.Player.noclip
            SetupPlayerMenu()
        end,
        isMenu = false
    })

    table.insert(menu.options, {
        text = "God Mode",
        toggle = true,
        get = function() return DenanMenu.Player.godmode end,
        set = function(v) DenanMenu.Player.godmode = v end,
        func = function()
            DenanMenu.Player.godmode = not DenanMenu.Player.godmode
            if not DenanMenu.Player.godmode then
                local ped = PlayerPedId()
                if ped and ped ~= 0 then
                    DisableGodmode(ped)
                end
            end
            SetupPlayerMenu()
        end,
        isMenu = false
    })

    table.insert(menu.options, {
        text = "Invisible",
        toggle = true,
        get = function() return DenanMenu.Player.invisible end,
        set = function(v) DenanMenu.Player.invisible = v end,
        func = function()
            DenanMenu.Player.invisible = not DenanMenu.Player.invisible
            SetupPlayerMenu()
        end,
        isMenu = false
    })

    table.insert(menu.options, {
        text = "TP to Waypoint",
        func = function()
            TeleportToWaypoint()
        end,
        isMenu = false
    })

    table.insert(menu.options, {
        text = "Run Speed",
        toggle = true,
        get = function() return DenanMenu.Player.runSpeed end,
        set = function(v) DenanMenu.Player.runSpeed = v end,
        func = function()
            DenanMenu.Player.runSpeed = not DenanMenu.Player.runSpeed
            SetupPlayerMenu()
        end,
        isMenu = false
    })

    table.insert(menu.options, {
        text = "Beast Jump",
        toggle = true,
        get = function() return DenanMenu.Player.superJump end,
        set = function(v) DenanMenu.Player.superJump = v end,
        func = function()
            DenanMenu.Player.superJump = not DenanMenu.Player.superJump
            SetupPlayerMenu()
        end,
        isMenu = false
    })

    table.insert(menu.options, {
        text = "Revive",
        func = function()
            ReviveSmart()
        end,
        isMenu = false
    })

    menu.optionCount = #menu.options
end

-- Draw text with styling
function DenanMenu.DrawText(text, x, y, font, scale, color, align, dropShadow, outline, wordWrap, width, center, color2)
    SetTextFont(font or 0)
    SetTextProportional(1)
    SetTextScale(scale, scale)
    SetTextColour(color.r or 255, color.g or 255, color.b or 255, color.a or 255)
    SetTextCentre(false)
    SetTextRightJustify(false)
    SetTextWrap(0.0, 1.0)
    
    if dropShadow then
        SetTextDropShadow(2, 2, 0, 0, 0)
    end
    
    if outline then
        SetTextDropshadow(1, 0, 0, 0, 255)
        SetTextEdge(1, 0, 0, 0, 255)
        SetTextDropShadow()
        SetTextOutline()
    end
    
    if align ~= nil then
        if align == 1 then
            SetTextCentre(true)
        elseif align == 2 then
            SetTextRightJustify(true)
        end
    end
    
    if wordWrap then
        if width == nil then width = 0 end
        SetTextWrap(x, x + width)
    end
    
    BeginTextCommandDisplayText("STRING")
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
    
    if color2 then
        SetTextColour(color2.r or 255, color2.g or 255, color2.b or 255, color2.a or 255)
        BeginTextCommandDisplayText("STRING")
        AddTextComponentSubstringPlayerName(text)
        EndTextCommandDisplayText(x + 0.0001, y + 0.0001)
    end
end

-- Draw rectangle
function DenanMenu.DrawRect(x, y, width, height, color)
    DrawRect(x, y, width, height, color.r or 0, color.g or 0, color.b or 0, color.a or 150)
end

-- Draw banner with Hydro Menu style
function DenanMenu.DrawBanner()
    local menu = DenanMenu.menus[DenanMenu.currentMenu]
    if not menu then return end
    
    -- Hydro-like header: banner sits at the menu top
    local bannerY = menu.y + (DenanMenu.UI.BannerHeight / 2)
    
    -- Draw banner background with transparency
    DrawRect(menu.x, bannerY, DenanMenu.UI.BannerWidth, DenanMenu.UI.BannerHeight, 
             DenanMenu.colors.background.r, DenanMenu.colors.background.g, 
             DenanMenu.colors.background.b, DenanMenu.UI.BannerAlpha)
    
    -- Draw banner image if available
    if DenanMenu.bannerTexture and DenanMenu.bannerDict and DenanMenu.bannerName then
        DrawSprite(DenanMenu.bannerDict, DenanMenu.bannerName, menu.x, bannerY, 
                  DenanMenu.UI.BannerWidth, DenanMenu.UI.BannerHeight, 
                  0.0, 255, 255, 255, 255)
    end
    
    -- Draw banner border
    local border = DenanMenu.colors.border
    DrawRect(menu.x, bannerY - (DenanMenu.UI.BannerHeight / 2) - 0.001, 
            DenanMenu.UI.BannerWidth, 0.002, 
            border.r, border.g, border.b, border.a)
    DrawRect(menu.x, bannerY + (DenanMenu.UI.BannerHeight / 2) + 0.001, 
            DenanMenu.UI.BannerWidth, 0.002, 
            border.r, border.g, border.b, border.a)
    
    -- (No overlay text on banner)
end

-- Main menu display function
function DenanMenu.Display()
    if not (DenanMenu.currentMenu and DenanMenu.menus[DenanMenu.currentMenu]) then return end
    
    local menu = DenanMenu.menus[DenanMenu.currentMenu]
    
    -- Always draw banner for all menus
    DenanMenu.DrawBanner()
    
    -- Menu content starts below Hydro-like header
    local contentY = menu.y + DenanMenu.UI.BannerHeight + (menu.buttonHeight / 2)
    
    -- Calculate visible options
    local maxVisible = math.min(menu.optionCount, menu.maxOptionCount)
    local startIndex = 1
    
    if menu.optionCount > menu.maxOptionCount then
        if menu.currentOption > menu.maxOptionCount then
            startIndex = menu.currentOption - menu.maxOptionCount + 1
        end
    end
    
    -- Draw menu background with transparency (no extra bottom space)
    local menuHeight = (maxVisible * menu.buttonHeight) + 0.002
    local bgY = contentY + ((maxVisible - 1) * menu.buttonHeight / 2)
    
    -- Main background
    DenanMenu.DrawRect(menu.x, bgY, menu.width, menuHeight, DenanMenu.colors.background)
    
    -- Border
    local border = DenanMenu.colors.border
    local borderSize = 0.002
    -- Top border
    DrawRect(menu.x, bgY - (menuHeight/2) - (borderSize/2), 
            menu.width + 0.002, borderSize, 
            border.r, border.g, border.b, border.a)
    -- Bottom border
    DrawRect(menu.x, bgY + (menuHeight/2) + (borderSize/2), 
            menu.width + 0.002, borderSize, 
            border.r, border.g, border.b, border.a)
    -- Left border
    DrawRect(menu.x - (menu.width/2) - (borderSize/2), bgY, 
            borderSize, menuHeight + 0.002, 
            border.r, border.g, border.b, border.a)
    -- Right border
    DrawRect(menu.x + (menu.width/2) + (borderSize/2), bgY, 
            borderSize, menuHeight + 0.002, 
            border.r, border.g, border.b, border.a)
    
    -- Draw menu items
    local y = contentY
    for i = startIndex, startIndex + maxVisible - 1 do
        if i > menu.optionCount then break end
        
        local option = menu.options[i]
        local isCurrent = (i == menu.currentOption)
        
        -- Draw button background with hover effect
        if isCurrent then
            DenanMenu.DrawRect(menu.x, y, menu.width, menu.buttonHeight, DenanMenu.colors.buttonHover)
        else
            DenanMenu.DrawRect(menu.x, y, menu.width, menu.buttonHeight, DenanMenu.colors.button)
        end
        
        -- Draw button text with shadow
        local textColor = isCurrent and DenanMenu.colors.textHover or DenanMenu.colors.text
        local textX = menu.x - (menu.width / 2) + 0.014
        local textY = y - (menu.buttonHeight / 2) + 0.01
        local font = DenanMenu.UI.ButtonFont
        
        -- Shadow
        DenanMenu.DrawText(option.text, textX + 0.001, textY + 0.001, font, 0.35, 
                          {r = 0, g = 0, b = 0, a = textColor.a}, 0, true, isCurrent)
        
        -- Main text
        DenanMenu.DrawText(option.text, textX, textY, font, 0.35, textColor, 0, true, isCurrent)
        
        -- Toggle switch
        if option.toggle and option.get then
            local enabled = option.get()
            local tcol = ToggleColors(enabled)
            local switchW = 0.040
            local switchH = 0.015
            local switchX = menu.x + (menu.width / 2) - 0.014 - (switchW / 2)
            local switchY = y
            local knobSize = switchH - 0.004
            local knobX = enabled and (switchX + (switchW / 2) - (knobSize / 2) - 0.002) or (switchX - (switchW / 2) + (knobSize / 2) + 0.002)

            -- Rim + fill to fake a rounder pill look
            DenanMenu.DrawRect(switchX, switchY, switchW, switchH, tcol.rim)
            DenanMenu.DrawRect(switchX, switchY, switchW - 0.0015, switchH - 0.0015, tcol.bg)
            DenanMenu.DrawRect(knobX, switchY, knobSize, knobSize, tcol.knob)
        end

        -- Draw arrow for submenus
        if option.isMenu then
            local arrowX = menu.x + (menu.width / 2) - 0.012
            DenanMenu.DrawText("»", arrowX, textY, font, 0.35, textColor, nil, true, isCurrent)
        end
        
        y = y + menu.buttonHeight
    end
    
    -- Draw scroll indicators if needed
    if menu.optionCount > menu.maxOptionCount then
        local pageInfo = string.format("%d/%d", menu.currentOption, menu.optionCount)
        DenanMenu.DrawText(pageInfo, menu.x + (menu.width / 2) - 0.01, y + 0.005, DenanMenu.UI.ButtonFont, 0.3, {r = 200, g = 200, b = 200, a = 200}, 2, true, true)
    end
end

-- Add a button to a menu
function DenanMenu.AddButton(menuId, text, func)
    if DenanMenu.menus[menuId] then
        local menu = DenanMenu.menus[menuId]
        menu.optionCount = menu.optionCount + 1
        menu.options[menu.optionCount] = {
            text = text,
            func = func,
            isMenu = false
        }
    end
end

-- Add a menu button
function DenanMenu.AddMenuButton(menuId, text, targetMenu)
    if DenanMenu.menus[menuId] and DenanMenu.menus[targetMenu] then
        local menu = DenanMenu.menus[menuId]
        menu.optionCount = menu.optionCount + 1
        menu.options[menu.optionCount] = {
            text = text,
            target = targetMenu,
            isMenu = true
        }
    end
end

-- Set menu subtitle
function DenanMenu.SetSubTitle(menuId, subtitle)
    if DenanMenu.menus[menuId] then
        DenanMenu.menus[menuId].subTitle = subtitle
    end
end

-- Menu button function
function DenanMenu.MenuButton(text, menuId)
    if DenanMenu.currentMenu and DenanMenu.menus[DenanMenu.currentMenu] and DenanMenu.menus[menuId] then
        local menu = DenanMenu.menus[DenanMenu.currentMenu]
        if not menu.options then
            menu.options = {}
        end
        menu.optionCount = (menu.optionCount or 0) + 1
        menu.options[menu.optionCount] = {
            text = text,
            target = menuId,
            isMenu = true
        }
        return true
    end
    return false
end

-- Check if menu is open
function DenanMenu.IsMenuOpened(menuId)
    return DenanMenu.currentMenu == menuId
end

-- Set menu title
function DenanMenu.SetTitle(menuId, title)
    if DenanMenu.menus[menuId] then
        DenanMenu.menus[menuId].title = title
    end
end

-- Close current menu
function DenanMenu.CloseMenu()
    if DenanMenu.currentMenu and DenanMenu.menus[DenanMenu.currentMenu] then
        DenanMenu.menus[DenanMenu.currentMenu].visible = false
    end
    DenanMenu.currentMenu = nil
end

-- Open a menu
function DenanMenu.OpenMenu(menuId)
    if DenanMenu.menus[menuId] then
        DenanMenu.currentMenu = menuId
        DenanMenu.menus[menuId].visible = true
        DenanMenu.menus[menuId].currentOption = 1
    end
end

-- Get current menu
function DenanMenu.CurrentMenu()
    return DenanMenu.currentMenu
end

-- Menu creation and main loop
Citizen.CreateThread(function()
    -- Create main menu first
    DenanMenu.CreateMenu('main', 'DENAN MENU')
    
    -- Spoof Weapon Variables
    local spoofWeaponActive = false
    local spoofWeaponThread = nil
    local spoofWeaponPed = nil
    local spoofWeaponHash = GetHashKey("WEAPON_PISTOL")
    local infiniteAmmo = false
    local rapidFire = false
    local noReload = false
    local maxAmmo = 250
    local initialAmmo = 18
    local fakeDurability = 100  
    local fakeTint = 0 
    
    local function loadWeaponAsset()
        RequestWeaponAsset(spoofWeaponHash, 31, 0)
        while not HasWeaponAssetLoaded(spoofWeaponHash) do
            Citizen.Wait(45)
        end
    end

    local function spoofWeaponMetadata()
        local ped = PlayerPedId()
        SetPedWeaponTintIndex(ped, spoofWeaponHash, fakeTint)
        Citizen.Wait(100)
        SetAmmoInClip(ped, spoofWeaponHash, 12) 
        Citizen.Wait(150)
        SetWeaponAnimationOverride(ped, GetHashKey("Default"))
        Citizen.Wait(50)
    end

    local function spawnSpoofWeapon()
        local ped = PlayerPedId()
        if HasPedGotWeapon(ped, spoofWeaponHash, false) then
            return
        end

        loadWeaponAsset()
        GiveWeaponToPed(ped, spoofWeaponHash, initialAmmo, true, false)
        Citizen.Wait(math.random(2400, 4000))
        AddAmmoToPed(ped, spoofWeaponHash, maxAmmo - initialAmmo)
        Citizen.Wait(math.random(1400, 2400))
        spoofWeaponMetadata()
        SetCurrentPedWeapon(ped, spoofWeaponHash, true)
    end
    
    local function RemoveAllWeapons()
        local ped = PlayerPedId()
    end

    -- Menu button function
    function DenanMenu.MenuButton(text, menuId)
        if DenanMenu.currentMenu and DenanMenu.menus[DenanMenu.currentMenu] and DenanMenu.menus[menuId] then
            local menu = DenanMenu.menus[DenanMenu.currentMenu]
            if not menu.options then
                menu.options = {}
            end
            menu.optionCount = (menu.optionCount or 0) + 1
            menu.options[menu.optionCount] = {
                text = text,
                target = menuId,
                isMenu = true
            }
            return true
        end
        return false
    end

    -- Check if menu is open
    function DenanMenu.IsMenuOpened(menuId)
        return DenanMenu.currentMenu == menuId
    end

    -- Set menu title
    function DenanMenu.SetTitle(menuId, title)
        if DenanMenu.menus[menuId] then
            DenanMenu.menus[menuId].title = title
        end
    end

    -- Close current menu
    function DenanMenu.CloseMenu()
        if DenanMenu.currentMenu and DenanMenu.menus[DenanMenu.currentMenu] then
            DenanMenu.menus[DenanMenu.currentMenu].visible = false
        end
        DenanMenu.currentMenu = nil
    end

    -- Open a menu
    function DenanMenu.OpenMenu(menuId)
        if DenanMenu.menus[menuId] then
            DenanMenu.currentMenu = menuId
            DenanMenu.menus[menuId].visible = true
            DenanMenu.menus[menuId].currentOption = 1
        end
    end

    -- Get current menu
    function DenanMenu.CurrentMenu()
        return DenanMenu.currentMenu
    end

    -- Menu creation and main loop
    Citizen.CreateThread(function()
        -- Create main menu first
        DenanMenu.CreateMenu('main', 'DENAN MENU')
        
        -- Spoof Weapon Variables
        local spoofWeaponActive = false
        local spoofWeaponThread = nil
        local spoofWeaponPed = nil
        local spoofWeaponHash = GetHashKey("WEAPON_PISTOL")
        local infiniteAmmo = false
        local rapidFire = false
        local noReload = false
        local maxAmmo = 250
        local initialAmmo = 18
        local fakeDurability = 100  
        local fakeTint = 0 
        
        local function loadWeaponAsset()
            RequestWeaponAsset(spoofWeaponHash, 31, 0)
            while not HasWeaponAssetLoaded(spoofWeaponHash) do
                Citizen.Wait(45)
            end
        end

        local function spoofWeaponMetadata()
            local ped = PlayerPedId()
            SetPedWeaponTintIndex(ped, spoofWeaponHash, fakeTint)
            Citizen.Wait(100)
            SetAmmoInClip(ped, spoofWeaponHash, 12) 
            Citizen.Wait(150)
            SetWeaponAnimationOverride(ped, GetHashKey("Default"))
            Citizen.Wait(50)
        end

        local function spawnSpoofWeapon()
            local ped = PlayerPedId()
            if HasPedGotWeapon(ped, spoofWeaponHash, false) then
                return
            end

            loadWeaponAsset()
            GiveWeaponToPed(ped, spoofWeaponHash, initialAmmo, true, false)
            Citizen.Wait(math.random(2400, 4000))
            AddAmmoToPed(ped, spoofWeaponHash, maxAmmo - initialAmmo)
            Citizen.Wait(math.random(1400, 2400))
            spoofWeaponMetadata()
            SetCurrentPedWeapon(ped, spoofWeaponHash, true)
        end
        
        local function RemoveAllWeapons()
            local ped = PlayerPedId()
            RemoveAllPedWeapons(ped, true)
        end
        
        -- Thread para munición infinita y sin recarga
        Citizen.CreateThread(function()
            while true do
                Citizen.Wait(0)
                local ped = PlayerPedId()
                
                if ped and ped ~= 0 then
                    local _, currentWeapon = GetCurrentPedWeapon(ped, true)
                    
                    -- Skip if no weapon or invalid weapon
                    if currentWeapon == nil or currentWeapon == -1569615261 then
                        goto continue
                    end
                    
                    -- Infinite Ammo
                    if infiniteAmmo then
                        SetPedInfiniteAmmo(ped, true, currentWeapon)
                        SetPedInfiniteAmmoClip(ped, true)
                        SetPedAmmo(ped, currentWeapon, 250)
                    end
                    
                    -- No Reload
                    if noReload then
                        local _, ammoInClip = GetAmmoInPedWeapon(ped, currentWeapon)
                        if ammoInClip < 5 then
                            SetAmmoInClip(ped, currentWeapon, 30)
                        end
                    end
                    
                    -- Rapid Fire
                    if rapidFire then
                        if IsControlPressed(0, 24) then -- Left mouse button
                            SetPlayerWeaponDamageModifier(PlayerId(), 10.0)
                            SetPlayerWeaponDefenseModifier(PlayerId(), 10.0)
                            -- Force rapid fire by refilling ammo while shooting
                            if IsPedShooting(ped) then
                                SetPedAmmo(ped, currentWeapon, 250)
                            end
                        else
                            SetPlayerWeaponDamageModifier(PlayerId(), 1.0)
                            SetPlayerWeaponDefenseModifier(PlayerId(), 1.0)
                        end
                    end
                    
                    ::continue::
                end
            end
        end)

        local function startSpoofWeaponThread()
            if spoofWeaponThread then 
                spoofWeaponThread = nil 
                Citizen.Wait(0)
            end
            
            spoofWeaponThread = Citizen.CreateThread(function()
                local ped = PlayerPedId()
                spoofWeaponPed = ped
                
                -- Initial spawn
                spawnSpoofWeapon()
                
                -- Auto-refill ammo thread
                Citizen.CreateThread(function()
                    while spoofWeaponActive do
                        Citizen.Wait(0)
                        if IsPedShooting(ped) then
                            local weapon = GetSelectedPedWeapon(ped)
                            if weapon == spoofWeaponHash then
                                local _, ammo = GetAmmoInPedWeapon(ped, weapon)
                                if ammo < maxAmmo then
                                    SetPedAmmo(ped, weapon, maxAmmo)
                                end
                            end
                        end
                    end
                end)
                
                -- Main spoof weapon thread
                while spoofWeaponActive do
                    Citizen.Wait(0)
                    
                    -- Check if player has the weapon, if not, give it again
                    if not HasPedGotWeapon(ped, spoofWeaponHash, false) then
                        GiveWeaponToPed(ped, spoofWeaponHash, maxAmmo, false, true)
                        SetCurrentPedWeapon(ped, spoofWeaponHash, true)
                    end
                    
                    -- Keep ammo at max
                    if infiniteAmmo then
                        local _, currentWeapon = GetCurrentPedWeapon(ped, true)
                        if currentWeapon ~= nil and currentWeapon ~= -1569615261 then
                            SetPedInfiniteAmmo(ped, true, currentWeapon)
                            SetPedAmmo(ped, currentWeapon, maxAmmo)
                        end
                    end
                    
                    -- No reload
                    if noReload then
                        local _, currentWeapon = GetCurrentPedWeapon(ped, true)
                        if currentWeapon ~= nil and currentWeapon ~= -1569615261 then
                            local _, ammoInClip = GetAmmoInPedWeapon(ped, currentWeapon)
                            if ammoInClip < 5 then
                                SetAmmoInClip(ped, currentWeapon, 30)
                            end
                        end
                    end
                    
                    -- Rapid fire
                    if rapidFire then
                        local _, currentWeapon = GetCurrentPedWeapon(ped, true)
                        if currentWeapon ~= nil and currentWeapon ~= -1569615261 then
                            if IsControlPressed(0, 24) then -- Left mouse button
                                SetPlayerWeaponDamageModifier(PlayerId(), 10.0)
                                SetPlayerWeaponDefenseModifier(PlayerId(), 10.0)
                            else
                                SetPlayerWeaponDamageModifier(PlayerId(), 1.0)
                                SetPlayerWeaponDefenseModifier(PlayerId(), 1.0)
                            end
                        end
                    end
                end
            end)
        end

        local function stopSpoofWeapon()
            if spoofWeaponThread then
                spoofWeaponActive = false
                spoofWeaponThread = nil
            end
            
            local ped = PlayerPedId()
            RemoveWeaponFromPed(ped, spoofWeaponHash)
            RemoveWeaponAsset(spoofWeaponHash)
        end

        -- Create submenus with proper parent references
        DenanMenu.CreateMenu('player', 'PLAYER OPTIONS', 'main')
        local weaponsMenu = DenanMenu.CreateMenu('weapons', 'WEAPON OPTIONS', 'main')
        DenanMenu.CreateMenu('vehicle', 'VEHICLE OPTIONS', 'main')
        DenanMenu.CreateMenu('server', 'SERVER OPTIONS', 'main')
        DenanMenu.CreateMenu('visual', 'VISUAL OPTIONS', 'main')
        DenanMenu.CreateMenu('misc', 'MISCELLANEOUS', 'main')
        -- Create settings menu
        DenanMenu.CreateMenu('settings', 'AJUSTES', 'main')
        
                end
                
                spoofWeaponThread = Citizen.CreateThread(function()
                    local ped = PlayerPedId()
                    spoofWeaponPed = ped
                    
                    -- Initial spawn
                    spawnSpoofWeapon()
                    
                    -- Auto-refill ammo thread
                    Citizen.CreateThread(function()
                        while spoofWeaponActive do
                            Citizen.Wait(0)
                            if IsPedShooting(ped) then
                                local weapon = GetSelectedPedWeapon(ped)
                                if weapon == spoofWeaponHash then
                                    local _, ammo = GetAmmoInPedWeapon(ped, weapon)
                                    if ammo < maxAmmo then
                                        SetPedAmmo(ped, weapon, maxAmmo)
                                    end
                                end
                            end
                        end
                    end)
                    
                    -- Main spoof weapon thread
                    while spoofWeaponActive do
                        Citizen.Wait(0)
                        
                        -- Check if player has the weapon, if not, give it again
                        if not HasPedGotWeapon(ped, spoofWeaponHash, false) then
                            GiveWeaponToPed(ped, spoofWeaponHash, maxAmmo, false, true)
                            SetCurrentPedWeapon(ped, spoofWeaponHash, true)
                    isMenu = true,
                    target = menuId,
                    func = function()
                        DenanMenu.OpenMenu(menuId)
                    end
                }
            end
        end
    end

    -- Add options to main menu
    local function SetupMainMenu()
        -- Clear existing options
        if DenanMenu.menus['main'] then
            local menu = DenanMenu.menus['main']
            menu.optionCount = 0
            menu.options = {}
            
            -- Add menu buttons
            table.insert(menu.options, {
                text = 'Player',
                target = 'player',
                isMenu = true
            })
            table.insert(menu.options, {
                text = 'Weapons',
                target = 'weapons',
                isMenu = true
            })
            table.insert(menu.options, {
                text = 'Vehicle',
                target = 'vehicle',
                isMenu = true
            })
            table.insert(menu.options, {
                text = 'Server',
                target = 'server',
                isMenu = true
            })
            table.insert(menu.options, {
                text = 'Visual',
                target = 'visual',
                isMenu = true
            })
            table.insert(menu.options, {
                text = 'Miscellaneous',
                target = 'misc',
                isMenu = true
            })
            table.insert(menu.options, {
                text = 'Settings',
                target = 'settings',
                isMenu = true
            })
            
            -- Update option count
            menu.optionCount = #menu.options
        end
    end
    
    -- Initialize menus
    SetupMainMenu()
    SetupWeaponsMenu()
    
    -- Clean up spoof weapon when resource stops
    AddEventHandler('onResourceStop', function(resourceName)
        if GetCurrentResourceName() ~= resourceName then return end
        if spoofWeaponActive then
            stopSpoofWeapon()
        end
    end)
    
    -- Main thread
    SetupPlayerMenu()
    
    -- Configuration controls
    while true do
        Citizen.Wait(0)

        -- Apply player features
        do
            local ped = PlayerPedId()
            if ped and ped ~= 0 then
                -- Godmode
                if DenanMenu.Player.godmode then
                    ApplyGodmode(ped)
                else
                    DisableGodmode(ped)
                end

                -- Invisible
                SetEntityVisible(ped, not DenanMenu.Player.invisible, false)

                -- Run speed
                if DenanMenu.Player.runSpeed then
                    SetRunSprintMultiplierForPlayer(PlayerId(), 1.25)
                else
                    SetRunSprintMultiplierForPlayer(PlayerId(), 1.0)
                end

                -- Super jump
                if DenanMenu.Player.superJump then
                    SetSuperJumpThisFrame(PlayerId())
                end

                -- Noclip
                if DenanMenu.Player.noclip then
                    local ent = ped
                    if IsPedInAnyVehicle(ped, false) then
                        ent = GetVehiclePedIsIn(ped, false)
                    end

                    SetEntityCollision(ent, false, false)
                    FreezeEntityPosition(ent, true)
                    SetEntityInvincible(ent, true)
                    SetEntityVisible(ped, false, false)

                    local camDir = GetCamDirection()
                    local pos = GetEntityCoords(ent)
                    local speed = DenanMenu.Player.noclipSpeed

                    if IsControlPressed(0, 21) then -- SHIFT
                        speed = speed * 4.0
                    end

                    local forward = 0.0
                    local right = 0.0
                    local up = 0.0

                    if IsControlPressed(0, 32) then forward = 1.0 end -- W
                    if IsControlPressed(0, 33) then forward = -1.0 end -- S
                    if IsControlPressed(0, 34) then right = -1.0 end -- A
                    if IsControlPressed(0, 35) then right = 1.0 end -- D
                    if IsControlPressed(0, 44) then up = 1.0 end -- Q
                    if IsControlPressed(0, 46) then up = -1.0 end -- E

                    local move = vector3(
                        camDir.x * forward + (-camDir.y) * right,
                        camDir.y * forward + (camDir.x) * right,
                        up
                    )

                    SetEntityCoordsNoOffset(ent, pos.x + move.x * speed * 0.1, pos.y + move.y * speed * 0.1, pos.z + move.z * speed * 0.1, false, false, false)
                else
                    -- Restore ped
                    SetEntityCollision(ped, true, true)
                    FreezeEntityPosition(ped, false)
                    SetEntityInvincible(ped, DenanMenu.Player.godmode)
                    SetEntityVisible(ped, not DenanMenu.Player.invisible, false)

                    -- Restore vehicle if inside
                    if IsPedInAnyVehicle(ped, false) then
                        local veh = GetVehiclePedIsIn(ped, false)
                        if veh and veh ~= 0 then
                            SetEntityCollision(veh, true, true)
                            FreezeEntityPosition(veh, false)
                            SetEntityInvincible(veh, DenanMenu.Player.godmode)
                        end
                    end
                end
            end
        end
        
        -- Draw current menu
        if DenanMenu.currentMenu then
            DenanMenu.Display()
        end
        
        -- Toggle menu with F5
        if IsControlJustReleased(0, 166) then -- F5
            if DenanMenu.currentMenu then
                DenanMenu.CloseMenu()
            else
                DenanMenu.OpenMenu('main')
            end
        end
        
        -- Handle menu navigation
        if DenanMenu.currentMenu and DenanMenu.menus[DenanMenu.currentMenu] then
            local menu = DenanMenu.menus[DenanMenu.currentMenu]
            
            -- Only handle input if menu is visible
            if menu.visible then
                -- Down
                if IsControlJustPressed(0, 173) then -- Down
                    if menu.currentOption < menu.optionCount then
                        menu.currentOption = menu.currentOption + 1
                        PlaySoundFrontend(-1, "NAV_UP_DOWN", "HUD_FRONTEND_DEFAULT_SOUNDSET", true)
                    end
                -- Up
                elseif IsControlJustPressed(0, 172) then -- Up
                    if menu.currentOption > 1 then
                        menu.currentOption = menu.currentOption - 1
                        PlaySoundFrontend(-1, "NAV_UP_DOWN", "HUD_FRONTEND_DEFAULT_SOUNDSET", true)
                    end
                -- Enter
                elseif IsControlJustPressed(0, 176) then -- Enter
                    local option = menu.options[menu.currentOption]
                    if option then
                        if option.func then
                            option.func()
                        elseif option.isMenu then
                            DenanMenu.OpenMenu(option.target)
                        end
                    end
                -- Back
                elseif IsControlJustPressed(0, 177) then -- Back
                    DenanMenu.CloseMenu()
                    if menu.parent then
                        DenanMenu.OpenMenu(menu.parent)
                    end
                end
            end
        end
    end
end)

-- Export for use in other resources
_DenanMenu = DenanMenu
