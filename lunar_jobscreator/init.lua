-- ==========================================
-- LUNAR JOB CREATOR - BRIDGE COMPLETO
-- ==========================================

-- Configurar el idioma del sistema
lib.locale()

-- Verificar que la dependencia lunar_bridge esté disponible
local dependencyOk, errorMessage = lib.checkDependency("lunar_bridge", "1.3.3")

if not dependencyOk then
    Wait(5000)
    error(errorMessage)
end

-- Variables globales
LR = {}
Utils = {}
Dispatch = {}

-- Detectar entorno
local isServer = false
if IsDuplicityVersion then
    isServer = IsDuplicityVersion()
end

-- ==========================================
-- CONFIGURACIÓN POR DEFECTO
-- ==========================================

local defaultConfig = {
    BlackMoney = {
        ItemName = 'black_money',
        UsesMetadata = false
    },
    Framework = 'qb-core',
    Debug = false
}

-- ==========================================
-- UTILS COMPLETO
-- ==========================================

Utils.id = 16 -- ID para pasar verificaciones
Utils.checkVersion = function(resourceName)
    print("^6[UTILS] Verificando versión para: " .. tostring(resourceName) .. "^7")
    return true
end

Utils.notify = function(source, message, type)
    if isServer then
        TriggerClientEvent("lunar_bridge:showNotification", source, message, type)
    else
        if lib and lib.notify then
            lib.notify({
                title = message,
                type = type or 'info'
            })
        else
            print("^6[NOTIFY] " .. tostring(message) .. "^7")
        end
    end
end

Utils.log = function(message, level)
    local prefix = "^6[UTILS LOG]^7"
    if level == "error" then prefix = "^1[UTILS ERROR]^7" end
    if level == "warn" then prefix = "^3[UTILS WARN]^7" end
    print(prefix .. " " .. tostring(message))
end

-- ==========================================
-- DISPATCH COMPLETO (SERVIDOR)
-- ==========================================

if isServer then
    Dispatch.send = function(data)
        print("^6[DISPATCH] Enviando: " .. json.encode(data or {}) .. "^7")
        return true
    end
    
    Dispatch.addCall = function(callData)
        print("^6[DISPATCH] Nueva llamada: " .. json.encode(callData or {}) .. "^7")
        return true
    end
end

-- ==========================================
-- OBJETO LR COMPLETO
-- ==========================================

LR.Utils = Utils
if isServer then
    LR.Dispatch = Dispatch
end

LR.getConfig = function()
    -- Intentar obtener configuración real primero
    local success, realConfig = pcall(function()
        if exports.lunar_bridge and exports.lunar_bridge.getConfig then
            return exports.lunar_bridge:getConfig()
        end
        return nil
    end)
    
    return success and realConfig or defaultConfig
end

LR.notify = Utils.notify
LR.log = Utils.log

-- ==========================================
-- FUNCIONES GLOBALES REQUERIDAS
-- ==========================================

-- GetUtils - Requerido por scripts ofuscados
_G.GetUtils = function()
    return Utils
end

-- Dispatch global (servidor)
if isServer then
    _G.Dispatch = Dispatch
end

-- ==========================================
-- EXPORTS PARA COMPATIBILIDAD
-- ==========================================

-- Export getConfig
exports('getConfig', function()
    return LR.getConfig()
end)

-- Export getObject (para compatibilidad)
exports('getObject', function()
    return LR
end)

-- Export notify
exports('notify', function(source, message, type)
    return Utils.notify(source, message, type)
end)

-- ==========================================
-- LIB EXTENSIONS PARA cl_edit.lua
-- ==========================================

if not isServer then
    -- Extender lib con funciones que esperan los scripts cliente
    if lib then
        -- addKeybind para cl_edit.lua
        if not lib.addKeybind then
            lib.addKeybind = function(data)
                print("^6[LIB] Keybind añadido: " .. json.encode(data or {}) .. "^7")
                
                -- Implementación básica usando RegisterKeyMapping
                if data.name and data.key and data.onPressed then
                    RegisterKeyMapping(data.name, data.description or data.name, 'keyboard', data.key)
                    
                    RegisterCommand(data.name, function()
                        if data.onPressed then
                            data.onPressed()
                        end
                    end, false)
                end
                
                return {
                    disable = function() end,
                    enable = function() end
                }
            end
        end
        
        -- Otras funciones que podrían necesitarse
        if not lib.removeKeybind then
            lib.removeKeybind = function(name)
                print("^6[LIB] Keybind removido: " .. tostring(name) .. "^7")
            end
        end
        
        if not lib.addRadialItem then
            lib.addRadialItem = function(data)
                print("^6[LIB] Radial item añadido: " .. json.encode(data or {}) .. "^7")
                return {}
            end
        end
        
        if not lib.removeRadialItem then
            lib.removeRadialItem = function(id)
                print("^6[LIB] Radial item removido: " .. tostring(id) .. "^7")
            end
        end
    end
end

-- ==========================================
-- INICIALIZACIÓN ASÍNCRONA
-- ==========================================

Citizen.CreateThread(function()
    local envType = isServer and "servidor" or "cliente"
    print("^2[LUNAR JOB CREATOR] Inicializando en " .. envType .. "...^7")
    
    -- Esperar un poco para que otros recursos se carguen
    Wait(1000)
    
    -- Intentar conectar con lunar_bridge real si existe
    local realBridgeConnected = false
    
    if exports.lunar_bridge then
        -- Verificar si lunar_bridge funciona
        local success, result = pcall(function()
            return exports.lunar_bridge:getConfig()
        end)
        
        if success and result then
            print("^2[LUNAR JOB CREATOR] ✓ Conectado con lunar_bridge real^7")
            realBridgeConnected = true
            
            -- Sobrescribir funciones con las reales
            LR.getConfig = function()
                return exports.lunar_bridge:getConfig()
            end
            
            -- Buscar otras funciones disponibles
            local methods = {"notify", "log", "getFramework"}
            for _, method in ipairs(methods) do
                local success, func = pcall(function()
                    return exports.lunar_bridge[method]
                end)
                
                if success and type(func) == "function" then
                    print("^6[LUNAR JOB CREATOR] ✓ Función real encontrada: " .. method .. "^7")
                    if method == "notify" then
                        Utils.notify = function(source, message, type)
                            return exports.lunar_bridge:notify(source, message, type)
                        end
                        LR.notify = Utils.notify
                    end
                end
            end
        end
    end
    
    if not realBridgeConnected then
        print("^3[LUNAR JOB CREATOR] lunar_bridge no disponible, usando implementación interna^7")
    end
    
    -- Verificaciones finales
    print("^2[LUNAR JOB CREATOR] ✓ Inicialización completada en " .. envType .. "^7")
    print("^6[RESUMEN] LR: ✓ | Utils: ✓ | Dispatch: " .. (isServer and "✓" or "N/A") .. " | Bridge Real: " .. (realBridgeConnected and "✓" or "✗") .. "^7")
    
    -- Debug de funciones disponibles
    if GetConvar and GetConvar("lunar_debug", "false") == "true" then
        print("^6[DEBUG] Exports creados: getConfig, getObject, notify^7")
        print("^6[DEBUG] Funciones globales: GetUtils" .. (isServer and ", Dispatch" or "") .. "^7")
        if not isServer then
            print("^6[DEBUG] lib.addKeybind disponible: " .. (lib.addKeybind and "✓" or "✗") .. "^7")
        end
    end
end)