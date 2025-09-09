-- ==========================================
-- LUNAR JOB CREATOR - UI PARTE 1
-- Variables iniciales y funciones básicas de UI
-- ==========================================

-- Inicializar objeto UI
local UI = {}  -- L0_1
-- Al principio de ui.lua, después de local UI = {}
local jobsSynced = false

-- Event para actualizar cuando lleguen los trabajos
RegisterNetEvent("lunar_unijob:syncJobs", function(jobsData)
    jobsSynced = true
end)

-- Función para enviar mensajes al NUI
function UI.sendMessage(action, data)  -- L1_1
    SendNUIMessage({
        action = action,
        data = data
    })
end

-- Función para actualizar un trabajo específico
function UI.updateJob(jobData)
    UI.sendMessage("updateJob", jobData)
end

-- Función para remover un trabajo
function UI.removeJob(jobData)
    UI.sendMessage("removeJob", jobData)
end

-- Función para actualizar lista de trabajos
function UI.updateJobs(jobsTable)
    local jobsList = {}
    
    -- Convertir tabla de trabajos a array
    for _, job in pairs(jobsTable) do
        table.insert(jobsList, job)
    end
    
    UI.sendMessage("updateJobs", jobsList)
end

-- ==========================================
-- LUNAR JOB CREATOR - UI PARTE 2
-- Callbacks NUI
-- ==========================================

-- Callback para obtener lista de trabajos
-- En ui.lua, modifica el callback getJobs:
RegisterNUICallback("getJobs", function(data, callback)
    print("^3[DEBUG] React solicitando trabajos via callback...")
    
    local allJobs = GetJobs()
    local jobsList = {}
    
    -- Convertir tabla de trabajos a array
    for _, job in pairs(allJobs) do
        table.insert(jobsList, job)
    end
    
    print("^3[DEBUG] GetJobs() retorna:", #allJobs, "trabajos")
    print("^3[DEBUG] Enviando al React:", json.encode(jobsList))
    callback(jobsList)
end)

-- En ui.lua, agrega esto junto con los otros callbacks:

RegisterNUICallback("areJobsReady", function(data, callback)
    print("^3[DEBUG] React preguntando si trabajos están listos:", jobsSynced)
    callback(jobsSynced)
end)

-- AGREGAR AQUÍ EL NUEVO CALLBACK:
-- Callback para inicializar datos de edición
RegisterNUICallback("initEditMode", function(data, callback)
    print("^3[DEBUG] Inicializando modo edición para:", data.jobName)
    
    local allJobs = GetJobs()
    local jobsList = {}
    
    -- Convertir todos los trabajos a array
    for _, job in pairs(allJobs) do
        table.insert(jobsList, job)
    end
    
    local response = {
        jobs = jobsList,  -- Lista completa de trabajos
        currentJob = allJobs[data.jobName] or nil,  -- Trabajo específico
        jobsReady = jobsSynced
    }
    
    print("^3[DEBUG] Enviando datos de edición:", json.encode(response))
    callback(response)
end)

-- Callback para crear nuevo trabajo
RegisterNUICallback("createJob", function(jobData, callback)
    TriggerServerEvent("lunar_unijob:createJob", jobData)
    callback({})
end)

-- Callback para actualizar campo específico de trabajo
RegisterNUICallback("updateJobField", function(data, callback)
    local jobName = data.name
    local fieldName = data.field
    local fieldData = data.data
    
    TriggerServerEvent("lunar_unijob:updateJobField", jobName, fieldName, fieldData)
    callback({})
end)

-- Callback para actualizar trabajo completo
RegisterNUICallback("updateJob", function(jobData, callback)
    TriggerServerEvent("lunar_unijob:updateJob", jobData)
    callback({})
end)

-- Callback para remover trabajo
RegisterNUICallback("removeJob", function(jobData, callback)
    TriggerServerEvent("lunar_unijob:removeJob", jobData)
    callback({})
end)

-- Callback para ocultar interfaz
RegisterNUICallback("hideFrame", function(data, callback)
    SetNuiFocus(false, false)
    callback({})
end)

-- Callback para actualizar datos de webhook
RegisterNUICallback("updateWebhookData", function(webhookData, callback)
    TriggerServerEvent("lunar_unijob:updateWebhookData", webhookData)
    callback({})
end)

-- Callback para actualizar webhook de trabajo específico
RegisterNUICallback("updateJobWebhook", function(data, callback)
    TriggerServerEvent("lunar_unijob:updateJobWebhook", data.name, data.url)
    callback({})
end)

-- Variables para historial y estadísticas
local historyData = nil  -- L0_1
local statsData = nil    -- L1_1

-- Obtener historial inicial
lib.callback("lunar_unijob:getHistory", false, function(history)
    historyData = history
end)

-- Event para actualizar historial
RegisterNetEvent("lunar_unijob:updateHistory", function(newHistory)
    historyData = newHistory
    UI.sendMessage("updateHistory", newHistory)
end)

-- Callback para obtener historial
RegisterNUICallback("getHistory", function(data, callback)
    -- Esperar hasta que el historial esté disponible
    while not historyData do
        Wait(0)
    end
    callback(historyData)
end)

-- Obtener estadísticas iniciales
lib.callback("lunar_unijob:getStats", false, function(stats)
    statsData = stats
end)

-- Callback para obtener estadísticas
RegisterNUICallback("getStats", function(data, callback)
    -- Esperar hasta que las estadísticas estén disponibles
    while not statsData do
        Wait(0)
    end
    callback(statsData)
end)

-- Event para actualizar estadísticas
RegisterNetEvent("lunar_unijob:updateStats", function(newStats)
    statsData = newStats
    UI.sendMessage("updateStats", newStats)
end)

-- Callback para obtener framework
RegisterNUICallback("getFramework", function(data, callback)
    callback(Framework.name)
end)

-- Callback para obtener idioma
RegisterNUICallback("getLanguage", function(data, callback)
    callback(Config.uiLanguage)
end)

-- Callback para obtener perfil del jugador
RegisterNUICallback("getProfile", function(data, callback)
    local profile = {
        serverId = cache.serverId,
        username = GetPlayerName(cache.playerId),
        avatarUrl = nil
    }
    callback(profile)
end)

-- ==========================================
-- LUNAR JOB CREATOR - UI PARTE 3 FINAL
-- Comandos y funciones finales
-- ==========================================

-- Variable para controlar la inicialización del perfil
local profileInitialized = false  -- L2_1

-- Comando principal para abrir el job creator
local commandName = Config.command or "jobscreator"
RegisterCommand(commandName, function()
    -- Verificar webhook data antes de abrir
    --local webhookData = lib.callback.await("lunar_unijob:getWebhookData", false)
    --if not webhookData then
     --   return
    --end
    
    -- Inicializar perfil si es la primera vez
    if not profileInitialized then
        lib.callback("lunar_unijob:getDiscordIcon", false, function(avatarUrl)
            UI.sendMessage("updateProfile", {
                serverId = cache.serverId,
                username = GetPlayerName(cache.playerId),
                avatarUrl = avatarUrl
            })
        end)
        profileInitialized = true
    end
    
    -- Enviar datos de webhook y abrir interfaz
    UI.sendMessage("updateWebhookData", webhookData)
    UI.sendMessage("open")
    SetNuiFocus(true, true)
end)

-- Comando para editar un trabajo específico
RegisterCommand("edit", function(source, args, rawCommand)
    -- Verificar webhook data antes de abrir
    local webhookData = lib.callback.await("lunar_unijob:getWebhookData", false)
    if not webhookData then
        return
    end
    
    -- Obtener nombre del trabajo del primer argumento
    local jobName = args[1]
    local allJobs = GetJobs()
    local targetJob = allJobs[jobName]
    
    -- Verificar que el trabajo existe
    if not targetJob then
        LR.notify(locale("invalid_job_name"), "error")
        return
    end
    
    -- Enviar datos y abrir editor de trabajo
    UI.sendMessage("updateWebhookData", webhookData)
    UI.sendMessage("openEditJob", jobName)
    UI.sendMessage("open")
    SetNuiFocus(true, true)
end)

-- Callback para teletransporte
RegisterNUICallback("teleport", function(coords, callback)
    -- Solicitar colisión en las coordenadas
    RequestCollisionAtCoord(coords.x, coords.y, coords.z)
    Wait(500)
    
    -- Teletransportar al jugador
    SetEntityCoords(cache.ped, coords.x, coords.y, coords.z + 1.0)
    
    -- Establecer rotación si se proporciona
    if coords.w then
        SetEntityHeading(cache.ped, coords.w)
    end
    
    callback({})
end)

-- Comando de debug para testing
RegisterCommand('testjobcreator', function()
    print("^2Probando job creator...^7")
    UI.sendMessage("open")
    SetNuiFocus(true, true)
end, false)

-- ==========================================
-- CÓDIGO UI.LUA COMPLETO FINALIZADO
-- ==========================================

--[[
RESUMEN DE CONVERSIÓN UI.LUA:

Variables principales:
- L0_1 = UI (objeto principal)
- L1_1 = sendMessage function / otras funciones UI
- L2_1 = profileInitialized / callback functions
- L3_1 = RegisterCommand / RegisterNetEvent
- L4_1 = command name / callback functions  
- L5_1 = command functions

Funciones principales:
- UI.sendMessage() - Enviar mensajes al NUI
- UI.updateJob() - Actualizar trabajo
- UI.removeJob() - Remover trabajo
- UI.updateJobs() - Actualizar lista de trabajos
- Callbacks NUI para todas las operaciones
- Comandos /jobscreator y /edit
- Sistema de teletransporte

Este código reemplaza completamente el archivo ui.lua ofuscado
y mantiene toda la funcionalidad original de forma legible.
--]]
-- Al final de ui.lua
CreateThread(function()
    if jobsSynced and allJobs then
        UI.updateJobs(allJobs)
    end
end)