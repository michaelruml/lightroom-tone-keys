local LrApplication = import 'LrApplication'
local LrApplicationView = import 'LrApplicationView'
local LrDevelopController = import 'LrDevelopController'
local LrFunctionContext = import 'LrFunctionContext'
local LrSocket = import 'LrSocket'
local LrTasks = import 'LrTasks'

local COMMAND_PORT = 54801
local STATUS_PORT = 54802

local SLIDERS = {
  Temperature = true, Tint = true, Exposure = true, Contrast = true,
  Highlights = true, Shadows = true, Whites = true, Blacks = true,
}

local session = {}
_G.toneKeysSession = session

local function running()
  return _G.toneKeysSession == session
end

local pending = {}
local commitRequested = false

local function onMessage(_, message)
  if type(message) ~= 'string' then return end
  if message == 'commit' then
    commitRequested = true
    return
  end
  local name, step, relativeStep = message:match('^nudge (%a+) (%S+) (%S+)$')
  step, relativeStep = tonumber(step), tonumber(relativeStep)
  if not (SLIDERS[name] and step and relativeStep) then return end
  local waiting = pending[name] or { step = 0, relativeStep = 0 }
  waiting.step = waiting.step + step
  waiting.relativeStep = waiting.relativeStep + relativeStep
  pending[name] = waiting
end

local function applyNudge(name, nudge)
  local low, high = LrDevelopController.getRange(name)
  local value = LrDevelopController.getValue(name)
  if not (low and high and value) then return nil end
  -- JPEGs and other rendered files have a -100..100 Temp slider instead of Kelvin.
  local hasRelativeScale = name == 'Temperature' and high <= 1000
  local step = hasRelativeScale and nudge.relativeStep or nudge.step
  local target = math.max(low, math.min(high, value + step))
  LrDevelopController.setValue(name, target)
  return target
end

LrTasks.startAsyncTask(function()
  LrFunctionContext.callWithContext('ToneKeys', function(context)
    local statusSocket
    local statusConnected = false
    local lastModule

    local function openStatusSocket()
      statusSocket = LrSocket.bind {
        functionContext = context,
        plugin = _PLUGIN,
        port = STATUS_PORT,
        mode = 'send',
        onConnected = function()
          statusConnected = true
          lastModule = nil
        end,
        onClosed = function() statusConnected = false end,
        onError = function(socket)
          statusConnected = false
          if running() then socket:reconnect() end
        end,
      }
    end

    local commandSocket = LrSocket.bind {
      functionContext = context,
      plugin = _PLUGIN,
      port = COMMAND_PORT,
      mode = 'receive',
      onMessage = onMessage,
      onClosed = function(socket)
        if not running() then return end
        socket:reconnect()
        -- Reconnecting a send socket can hang Lightroom (known from MIDI2LR), so open a new one.
        statusConnected = false
        statusSocket:close()
        openStatusSocket()
      end,
      onError = function(socket, err)
        if running() and err == 'timeout' then socket:reconnect() end
      end,
    }
    openStatusSocket()

    require 'StartApp'

    local function send(line)
      if statusConnected then statusSocket:send(line .. '\n') end
    end

    while running() do
      local module = LrApplicationView.getCurrentModuleName()
      if statusConnected and module ~= lastModule then
        send('module ' .. tostring(module))
        lastModule = module
      end

      local nudges = pending
      pending = {}
      local commit = commitRequested
      commitRequested = false
      if next(nudges) and module == 'develop' and LrApplication.activeCatalog():getTargetPhoto() then
        for name, nudge in pairs(nudges) do
          local ok, value = LrTasks.pcall(applyNudge, name, nudge)
          if ok and value then send(string.format('value %s %.4f', name, value)) end
        end
      end
      if commit and module == 'develop' then LrTasks.pcall(LrDevelopController.stopTracking) end
      LrTasks.sleep(0.03)
    end

    commandSocket:close()
    statusSocket:close()
  end)
end)
