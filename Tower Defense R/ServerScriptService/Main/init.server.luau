local Players = game:GetService("Players")

local mob = require(script.Mob)
local tower = require(script.TowerServer)
local mines = require(script.Mine)
local round = require(script.Round)

local starting=false
local started=false
local function startWhenPresent()
 if starting or started or #Players:GetPlayers()==0 then return end
 starting=true
 task.spawn(function()
  local ok,err=pcall(round.StartGame)
  starting=false
  if ok then started=true else warn("Game startup failed:",err) end
 end)
end
Players.PlayerAdded:Connect(startWhenPresent)
startWhenPresent() -- Includes players who joined while the modules were loading.
