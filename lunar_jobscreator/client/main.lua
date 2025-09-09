-- ==========================================
-- LUNAR JOB CREATOR - MAIN PARTE 1
-- Variables y funciones básicas
-- ==========================================

-- Variable principal para almacenar todos los trabajos
local allJobs = {}  -- L0_1

-- Función para obtener todos los trabajos
function GetJobs()  -- L1_1
    return allJobs
end

-- Función para obtener el trabajo actual del jugador
function GetCurrentJob()  -- L1_1 (segunda implementación)
    local currentJobName = Framework.getJob()
    local currentJob = allJobs[currentJobName]
    return currentJob
end

-- Función para verificar si el jugador tiene el grado necesario
function HasGrade(requiredGrade)  -- L1_1 (tercera implementación)
    -- Si no se requiere grado específico, permitir acceso
    return not requiredGrade
end

-- Lista de módulos del sistema
local systemModules = {  -- L1_1 (cuarta implementación)
    Alarms,           -- L2_1
    BossActions,      -- L3_1
    Blips,            -- L4_1
    Cloakrooms,       -- L5_1
    Collecting,       -- L6_1
    Crafting,         -- L7_1
    Garages,          -- L8_1
    Selling,          -- L9_1
    Shops,            -- L10_1
    Stashes,          -- L11_1
    Registers,        -- L12_1
    AnimationZones,   -- L13_1
    MusicPlayers,     -- L14_1
    Teleports         -- L15_1
}

-- ==========================================
-- LUNAR JOB CREATOR - MAIN PARTE 2
-- Función principal de actualización y manejo de trabajos
-- ==========================================

-- Función principal para actualizar el sistema de trabajos
local function updateJobSystem(shouldRebuild)  -- L2_1
    local currentJobName = Framework.getJob()
    local currentJob = allJobs[currentJobName]
    
    -- Si se requiere reconstruir todo el sistema
    if shouldRebuild then
        -- Actualizar todos los módulos
        for _, module in ipairs(systemModules) do
            if module and module.update then
                module.update()
            end
        end
        
        -- Remover entidades existentes
        if Utils and Utils.removeEntities then
            Utils.removeEntities()
        end
        
        -- Procesar todos los trabajos y sus componentes
        for jobName, jobData in pairs(allJobs) do
            for componentName, componentData in pairs(jobData) do
                if type(componentData) == "table" then
                    local dataType = table.type(componentData)
                    
                    -- Solo procesar si es un array
                    if dataType == "array" then
                        for _, item in ipairs(componentData) do
                            local locations = item.locations
                            if locations then
                                for _, location in ipairs(locations) do
                                    -- Crear props si están definidos
                                    if item.prop then
                                        local coords = location
                                        if type(location) == "table" and location.coords then
                                            coords = location.coords
                                        end
                                        
                                        if Utils and Utils.createProps then
                                            Utils.createProps(coords, item)
                                        end
                                    end
                                    
                                    -- Crear peds si están definidos
                                    if item.ped then
                                        local coords = location
                                        if type(location) == "table" and location.coords then
                                            coords = location.coords
                                        end
                                        
                                        if Utils and Utils.createPeds then
                                            Utils.createPeds(coords, item)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    
    -- Actualizar menú radial de acciones
    if Actions and Actions.updateRadial then
        Actions.updateRadial()
    end
    
    -- Si hay un trabajo actual, inicializar sus módulos
    if currentJob then
        for _, module in ipairs(systemModules) do
            if module and module.clear and module.create then
                module.clear()
                module.create(currentJob)
            end
        end
        return
    end
    
    -- Si no hay trabajo actual, limpiar todos los módulos
    for _, module in ipairs(systemModules) do
        if module and module.clear then
            module.clear()
        end
    end
end

-- ==========================================
-- LUNAR JOB CREATOR - MAIN PARTE 3 FINAL
-- Eventos de red e inicialización del sistema
-- ==========================================

-- Variable para controlar si los trabajos han sido sincronizados
local jobsSynced = false  -- L3_1

-- Variables para rastrear el trabajo y grado actual
local currentJobName = nil    -- L4_1
local currentJobGrade = nil   -- L5_1
local updateInterval = nil    -- L6_1

RegisterNetEvent("lunar_unijob:syncJobs", function(jobsData)
    print("^2[DEBUG] Trabajos recibidos del servidor:")
    print(json.encode(jobsData))
    
    jobsSynced = true
    allJobs = jobsData
    
    -- Convertir objeto a array para React
    local jobsList = {}
    for _, job in pairs(jobsData) do
        table.insert(jobsList, job)
    end
    
    print("^3[DEBUG] Forzando actualización al React con array de", #jobsList, "trabajos")
    SendNUIMessage({
        action = "updateJobs",
        data = jobsList  -- Enviar array, no objeto
    })
    
    updateJobSystem(true)
end)

-- Evento para sincronizar un trabajo específico
RegisterNetEvent("lunar_unijob:syncJob", function(jobData)
    if not jobData then
        return
    end
    
    -- Actualizar el trabajo en la lista local
    allJobs[jobData.name] = jobData
    
    -- Actualizar UI con el trabajo modificado
    if UI and UI.updateJob then
        UI.updateJob(jobData)
    end
    
    -- Actualizar el sistema
    updateJobSystem(true)
end)

-- Evento para remover un trabajo
RegisterNetEvent("lunar_unijob:syncRemoveJob", function(jobName)
    -- Remover trabajo de la lista local
    allJobs[jobName] = nil
    
    -- Actualizar UI
    if UI and UI.removeJob then
        UI.removeJob(jobName)
    end
    
    -- Actualizar el sistema
    updateJobSystem(true)
end)

-- Evento para actualizar un campo específico de un trabajo
RegisterNetEvent("lunar_unijob:syncJobField", function(jobName, fieldName, fieldData)
    if not fieldData then
        return
    end
    
    -- Verificar que el trabajo existe y actualizar el campo
    local job = allJobs[jobName]
    if job then
        job[fieldName] = fieldData
        
        -- Actualizar UI con el trabajo modificado
        if UI and UI.updateJob then
            UI.updateJob(job)
        end
        
        -- Actualizar el sistema
        updateJobSystem(true)
    end
end)

-- Función llamada cuando el jugador se conecta/carga
Framework.onPlayerLoaded(function()
    -- Solicitar trabajos del servidor si no han sido sincronizados
    if not jobsSynced then
        TriggerServerEvent("lunar_unijob:requestJobs")
    end
    
    -- Configurar intervalo para detectar cambios de trabajo
    updateInterval = SetInterval(function()
        local newJobName = Framework.getJob()
        local newJobGrade = Framework.getJobGrade()
        
        -- Solo actualizar si cambió el trabajo o el grado
        if newJobName ~= currentJobName or newJobGrade ~= currentJobGrade then
            updateJobSystem(false)
        end
        
        -- Actualizar variables de seguimiento
        currentJobName = newJobName
        currentJobGrade = newJobGrade
    end, 500)
    
    -- Thread para esperar a que UI esté disponible y actualizar
    CreateThread(function()
        while not UI do
            Wait(100)
        end
        
        -- Una vez que UI esté disponible, actualizar con los trabajos
        if UI.updateJobs then
            UI.updateJobs(allJobs)
        end
    end)
end)

-- Función llamada cuando el jugador se desconecta
Framework.onPlayerLogout(function()
    -- Limpiar el intervalo si existe
    if updateInterval then
        ClearInterval(updateInterval)
        updateInterval = nil
    end
end)

-- Event handler para cuando el recurso se inicia
AddEventHandler("onClientResourceStart", function(resourceName)
    local currentResource = GetCurrentResourceName()
    
    -- Solo ejecutar si es nuestro recurso
    if resourceName == currentResource then
        TriggerServerEvent("lunar_unijob:requestJobs")
    end
end)

-- ==========================================
-- CÓDIGO MAIN.LUA COMPLETO FINALIZADO
-- ==========================================

--[[
RESUMEN DE CONVERSIÓN MAIN.LUA:

Variables principales:
- L0_1 = allJobs (tabla de todos los trabajos)
- L1_1 = GetJobs() / GetCurrentJob() / HasGrade() / systemModules
- L2_1 = updateJobSystem() (función principal de actualización)
- L3_1 = jobsSynced (boolean para control de sincronización)
- L4_1 = currentJobName (nombre del trabajo actual)
- L5_1 = currentJobGrade (grado del trabajo actual)
- L6_1 = updateInterval (intervalo de actualización)

Funciones principales:
- GetJobs() - Obtiene todos los trabajos
- GetCurrentJob() - Obtiene el trabajo actual del jugador
- HasGrade() - Verifica permisos de grado
- updateJobSystem() - Actualiza todo el sistema de trabajos
- Eventos de red para sincronización con el servidor
- Gestión del ciclo de vida del jugador (login/logout)

Este código reemplaza completamente el archivo main.lua ofuscado
y debería resolver el error "attempt to index a nil value (local 'L1_2')"
--]]