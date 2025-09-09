-- ==========================================
-- LUNAR JOB CREATOR - ACTIONS PARTE 1
-- Variables iniciales y funciones básicas
-- ==========================================

-- Variables principales
local playerActionsList = {}  -- L0_1
local vehicleActionsList = {} -- L1_1
Actions = playerActionsList

-- Reinicializar las listas
playerActionsList = {}        -- L0_1 reasignado
vehicleActionsList = {}       -- L1_1

-- Función para verificar si se puede interactuar
local function canInteract()  -- L2_1
    local isDead = Editable.isDead(cache.ped)
    local inVehicle = IsPedInAnyVehicle(cache.ped)
    return not isDead and not inVehicle
end

-- Función para obtener categoría de acción
local function getActionCategory(actionName)  -- L3_1
    if actionName == "handcuff" or actionName == "ziptie" or actionName == "steal" or 
       actionName == "drag" or actionName == "carry" or actionName == "bill" or 
       actionName == "revive" or actionName == "tackle" or actionName == "heal" then
        return "playerActions"
    else
        return "vehicleActions"
    end
end

-- Función para verificar acceso (primera versión)
local function hasAccessToAction(actionName)  -- L4_1 (primera implementación)
    local currentJob = GetCurrentJob()
    
    if actionName == "handcuffs" or actionName == "zipties" then
        local jobActions = currentJob and currentJob.playerActions
        if jobActions then
            local handcuffSetting = jobActions.handcuff
            if handcuffSetting then
                return handcuffSetting == "both"
            end
        else
            return Settings.playerActions.handcuff == "both"
        end
    else
        local jobActions = currentJob and currentJob[getActionCategory(actionName)]
        local actionConfig = jobActions and jobActions[actionName]
        local hasJobAccess = actionConfig ~= false
        
        local settingsCategory = Settings[getActionCategory(actionName)]
        local settingsConfig = settingsCategory and settingsCategory[actionName]
        local hasSettingsAccess = settingsConfig ~= false
        
        return hasJobAccess or hasSettingsAccess
    end
end

-- Asignar función global
HasAccess = hasAccessToAction

-- Función para verificar requerimientos de items (segunda versión de L4_1)
local function checkActionRequirements(actionName)
    local currentJob = GetCurrentJob()
    local jobActions = currentJob and currentJob[getActionCategory(actionName)]
    local actionConfig = jobActions and jobActions[actionName]
    
    if actionConfig == nil then
        local settingsCategory = Settings[getActionCategory(actionName)]
        actionConfig = settingsCategory and settingsCategory[actionName]
    end
    
    if type(actionConfig) == "table" then
        -- Verificar si requiere item
        if actionConfig.item then
            if not Framework.hasItem(actionConfig.item) then
                local itemLabel = Utils.getItemLabel(actionConfig.item)
                LR.notify(locale("missing_item", itemLabel), "error")
                return false
            end
        end
        
        -- Remover item después de usar si está configurado
        if actionConfig.removeAfterUse then
            TriggerServerEvent("lunar_unijob:removeItem", actionConfig.item)
        end
    end
    
    return true
end

-- ==========================================
-- LUNAR JOB CREATOR - ACTIONS PARTE 2
-- Funciones Actions.createPlayer y Actions.createVehicle
-- ==========================================

-- Asignar Actions a la variable L5_1
local ActionsRef = Actions  -- L5_1 = Actions

-- Función para crear acciones de jugador
local function createPlayerAction(actionName, iconName, actionFunction, canInteractFilter)  -- L6_1
    
    -- Función interna para ejecutar la acción
    local function executeAction(targetPed)  -- L4_2
        -- Verificar si se puede interactuar
        if not canInteract() then
            LR.notify(locale("in_car"), "error")
            return
        end
        
        -- Obtener índice del jugador desde el ped
        local playerIndex = NetworkGetPlayerIndexFromPed(targetPed)
        if playerIndex == 0 then
            return
        end
        
        -- Verificar requerimientos de la acción
        if not checkActionRequirements(actionName) then
            return
        end
        
        -- Obtener ID del servidor del jugador
        local targetServerId = GetPlayerServerId(playerIndex)
        
        -- Verificar si hay override personalizado
        local override = PlayerActionOverrides[actionName]
        if override then
            override(targetServerId, targetPed)
            return
        end
        
        -- Ejecutar función de acción normal
        actionFunction(targetServerId, targetPed)
    end
    
    -- Configurar target si no está deshabilitado
    if not Config.disableTargetInteractions then
        local targetOptions = {
            options = {
                {
                    label = locale(actionName),
                    icon = "fa-solid fa-" .. iconName,
                    canInteract = function(targetPed)
                        -- Verificar si se puede interactuar básicamente
                        if not canInteract() then
                            return false
                        end
                        
                        -- Verificar filtro personalizado si existe
                        if canInteractFilter then
                            if not canInteractFilter(targetPed) then
                                return false
                            end
                        end
                        
                        -- Verificar filtro editable si existe
                        local editableFilter = Editable.canInteractFilter[actionName]
                        if editableFilter then
                            if not editableFilter(targetPed) then
                                return false
                            end
                        end
                        
                        -- Verificar acceso final
                        return HasAccess(actionName)
                    end,
                    action = executeAction
                }
            },
            distance = Settings.interactDistance or 3.0
        }
        
        -- Registrar con qtarget
        exports.qtarget:Player(targetOptions)
    end
    
    -- Agregar a lista de acciones de jugador
    local actionData = {
        name = actionName,
        icon = iconName,
        onSelect = executeAction
    }
    table.insert(playerActionsList, actionData)
    
    -- Crear export para la acción
    exports(actionName, executeAction)
end

-- Asignar función a Actions
Actions.createPlayer = createPlayerAction

-- Reasignar ActionsRef
ActionsRef = Actions  -- L5_1 = Actions (segunda vez)

-- Función para crear acciones de vehículo
local function createVehicleAction(actionName, iconName, actionFunction, canInteractFilter)  -- L6_1 (segunda implementación)
    
    -- Función interna para ejecutar la acción
    local function executeAction(vehicle)  -- L4_2
        -- Verificar si se puede interactuar
        if not canInteract() then
            LR.notify(locale("in_car"), "error")
            return
        end
        
        -- Verificar requerimientos de la acción
        if not checkActionRequirements(actionName) then
            return
        end
        
        -- Verificar si hay override personalizado
        local override = VehicleActionOverrides[actionName]
        if override then
            override(vehicle)
            return
        end
        
        -- Ejecutar función de acción normal
        actionFunction(vehicle)
    end
    
    -- Configurar target si no está deshabilitado
    if not Config.disableTargetInteractions then
        local targetOptions = {
            options = {
                {
                    label = locale(actionName),
                    icon = "fa-solid fa-" .. iconName,
                    canInteract = function(vehicle)
                        -- Verificar si se puede interactuar básicamente
                        if not canInteract() then
                            return false
                        end
                        
                        -- Obtener trabajo actual
                        local currentJob = GetCurrentJob()
                        
                        -- Si el trabajo tiene vehicleActions, usar esa lógica
                        if currentJob and currentJob.vehicleActions then
                            -- Continuar con la lógica del trabajo (goto lbl_20)
                        else
                            -- Usar configuración por defecto de Settings
                            local defaultAccess = Settings.vehicleActions[actionName]
                            return defaultAccess ~= false
                        end
                        
                        -- Verificar filtro personalizado si existe (después de lbl_20)
                        if canInteractFilter then
                            if not canInteractFilter(vehicle) then
                                return false
                            end
                        end
                        
                        -- Verificar filtro editable si existe
                        local editableFilter = Editable.canInteractFilter[actionName]
                        if editableFilter then
                            if not editableFilter(vehicle) then
                                return false
                            end
                        end
                        
                        -- Verificar configuración del trabajo
                        local jobVehicleAction = currentJob.vehicleActions[actionName]
                        if jobVehicleAction ~= nil then
                            return jobVehicleAction ~= false
                        end
                        
                        -- Fallback a configuración por defecto
                        local defaultAccess = Settings.vehicleActions[actionName]
                        return defaultAccess ~= false
                    end,
                    action = executeAction
                }
            },
            distance = Settings.interactDistance or 3.0
        }
        
        -- Registrar con qtarget
        exports.qtarget:Vehicle(targetOptions)
    end
    
    -- Agregar a lista de acciones de vehículo
    local actionData = {
        name = actionName,
        icon = iconName,
        onSelect = executeAction
    }
    table.insert(vehicleActionsList, actionData)
    
    -- Crear export para la acción
    exports(actionName, executeAction)
end

-- Asignar función a Actions
Actions.createVehicle = createVehicleAction

-- ==========================================
-- LUNAR JOB CREATOR - ACTIONS PARTE 3
-- Funciones de utilidad y menús
-- ==========================================

-- Función para ejecutar acción en jugador cercano
local function executePlayerAction(actionFunction)  -- L5_1
    local playerCoords = GetEntityCoords(cache.ped)
    local maxDistance = Settings.interactDistance
    local closestPlayer, distance = lib.getClosestPlayer(playerCoords, maxDistance, false)
    
    if not closestPlayer or not distance then
        LR.notify(locale("no_player_near"), "error")
        return
    end
    
    actionFunction(distance)
end

-- Función para ejecutar acción en vehículo cercano
local function executeVehicleAction(actionFunction)  -- L6_1 (versión local)
    local playerCoords = GetEntityCoords(cache.ped)
    local maxDistance = Settings.interactDistance
    local closestVehicle = lib.getClosestVehicle(playerCoords, maxDistance, false)
    
    if not closestVehicle then
        LR.notify(locale("no_vehicle_near"), "error")
        return
    end
    
    actionFunction(closestVehicle)
end

-- Función para mostrar menú de acciones de jugador
local function showPlayerActionsMenu()  -- L7_1
    local options = {}
    
    -- Iterar sobre las acciones de jugador disponibles
    for _, action in ipairs(playerActionsList) do
        if HasAccess(action.name) then
            table.insert(options, {
                label = locale(action.name),
                icon = action.icon,
                onSelect = action.onSelect
            })
        end
    end
    
    -- Registrar y mostrar el menú
    lib.registerMenu({
        id = "player_actions",
        title = locale("player_actions"),
        position = Config.actionsMenuPosition or "top-right",
        options = options
    }, function(selected)
        executePlayerAction(options[selected].onSelect)
    end)
    
    lib.showMenu("player_actions")
end

-- Función para mostrar menú de acciones de vehículo
local function showVehicleActionsMenu()  -- L8_1
    local options = {}
    
    -- Iterar sobre las acciones de vehículo disponibles
    for _, action in ipairs(vehicleActionsList) do
        if HasAccess(action.name) then
            table.insert(options, {
                label = locale(action.name),
                icon = action.icon,
                onSelect = action.onSelect
            })
        end
    end
    
    -- Registrar y mostrar el menú
    lib.registerMenu({
        id = "vehicle_actions",
        title = locale("vehicle_actions"),
        position = Config.actionsMenuPosition or "top-right",
        options = options
    }, function(selected)
        executeVehicleAction(options[selected].onSelect)
    end)
    
    lib.showMenu("vehicle_actions")
end

-- Configuración de categorías del menú principal
local actionsMenuCategories = {}  -- L9_1

-- Categoría de acciones de jugador
local playerActionsCategory = {  -- L10_1
    name = "player_actions",
    label = locale("player_actions"),
    icon = "user",
    onSelect = showPlayerActionsMenu
}

-- Función para verificar si hay acciones de jugador disponibles
local function canInteractWithPlayers()  -- L11_1
    for _, action in ipairs(playerActionsList) do
        if HasAccess(action.name) then
            return true
        end
    end
    return false
end

playerActionsCategory.canInteract = canInteractWithPlayers

-- Categoría de acciones de vehículo
local vehicleActionsCategory = {  -- L11_1 (segunda variable)
    name = "vehicle_actions",
    label = locale("vehicle_actions"),
    icon = "car",
    onSelect = showVehicleActionsMenu
}

-- Función para verificar si hay acciones de vehículo disponibles
local function canInteractWithVehicles()  -- L12_1
    for _, action in ipairs(vehicleActionsList) do
        if HasAccess(action.name) then
            return true
        end
    end
    return false
end

vehicleActionsCategory.canInteract = canInteractWithVehicles

-- Agregar categorías al array principal
actionsMenuCategories[1] = playerActionsCategory
actionsMenuCategories[2] = vehicleActionsCategory

-- ==========================================
-- LUNAR JOB CREATOR - ACTIONS PARTE 4 FINAL
-- Exports y sistema de menú radial
-- ==========================================

-- Exports para agregar y remover categorías de acciones
exports("addActionsCategory", function(category)
    table.insert(actionsMenuCategories, category)
end)

exports("removeActionsCategory", function(categoryName)
    for i, category in ipairs(actionsMenuCategories) do
        if category.name == categoryName then
            table.remove(actionsMenuCategories, i)
            break
        end
    end
end)

-- Listener para el keybind del menú de acciones
if Binds and Binds.actionsMenu and Binds.actionsMenu.addListener then
    Binds.actionsMenu:addListener("main", function()
        local currentJob = GetCurrentJob()
        local availableCategories = {}
        
        -- Filtrar categorías disponibles
        for _, category in ipairs(actionsMenuCategories) do
            local canUseCategory = true
            
            if category.canInteract then
                canUseCategory = category.canInteract()
            end
            
            if canUseCategory then
                table.insert(availableCategories, category)
            end
        end
        
        -- Verificar si se debe mostrar el menú
        local shouldShowMenu = Config.actionsMenu and canInteract() and #availableCategories > 0
        if not shouldShowMenu then
            return
        end
        
        -- Configurar título del menú
        local menuTitle = locale("actions")
        if currentJob and currentJob.label then
            menuTitle = currentJob.label
        end
        
        -- Registrar y mostrar menú principal de acciones
        lib.registerMenu({
            id = "actions_menu",
            position = Config.actionsMenuPosition or "top-right",
            title = menuTitle,
            options = availableCategories
        }, function(selected)
            availableCategories[selected].onSelect()
        end)
        
        lib.showMenu("actions_menu")
    end)
end

-- Función para actualizar el menú radial
local function updateRadialMenu()
    -- Remover items radiales existentes
    lib.removeRadialItem("player_actions")
    lib.removeRadialItem("vehicle_actions")
    
    -- Verificar si el menú radial está habilitado
    if not Config.radialMenu then
        return
    end
    
    -- Crear items radiales para acciones de jugador
    local playerRadialItems = {}
    for _, action in ipairs(playerActionsList) do
        if HasAccess(action.name) then
            table.insert(playerRadialItems, {
                id = action.name,
                label = locale(action.name .. "_radial"),
                icon = action.icon,
                onSelect = function()
                    executePlayerAction(action.onSelect)
                end
            })
        end
    end
    
    -- Crear items radiales para acciones de vehículo
    local vehicleRadialItems = {}
    for _, action in ipairs(vehicleActionsList) do
        if HasAccess(action.name) then
            table.insert(vehicleRadialItems, {
                id = action.name,
                label = locale(action.name .. "_radial"),
                icon = action.icon,
                onSelect = function()
                    executeVehicleAction(action.onSelect)
                end
            })
        end
    end
    
    -- Registrar menú radial de acciones de jugador si hay items
    if #playerRadialItems > 0 then
        lib.addRadialItem({
            id = "player_actions",
            label = locale("player_actions_radial"),
            icon = "user",
            menu = "player_actions"
        })
        
        lib.registerRadial({
            id = "player_actions",
            items = playerRadialItems
        })
    end
    
    -- Registrar menú radial de acciones de vehículo si hay items
    if #vehicleRadialItems > 0 then
        lib.addRadialItem({
            id = "vehicle_actions",
            label = locale("vehicle_actions_radial"),
            icon = "car",
            menu = "vehicle_actions"
        })
        
        lib.registerRadial({
            id = "vehicle_actions",
            items = vehicleRadialItems
        })
    end
end


Actions.updateRadial = updateRadialMenu

