local Rep=game:GetService('ReplicatedStorage')
local Players=game:GetService('Players')
local RunService=game:GetService('RunService')
local Profiles=require(Rep.GameModules:WaitForChild('CombatProfiles'))
local Tracers=require(Rep.GameModules:WaitForChild('BulletTracers'))
local pool=Tracers.new(workspace)
local player=Players.LocalPlayer
local info=workspace:WaitForChild('Info')
local towers=workspace:WaitForChild('Towers')
local cache=setmetatable({}, {__mode='k'})
local connections={}
local handleNames={'Handle1','Handle2','Handle3','Handle4'}
local function running()
 return info.GameRunning.Value and info.Message.Value~='VICTORY' and info.Message.Value~='GAME OVER'
end
local function muzzles(tower)
 local weapon=tower:FindFirstChild('Weapon') or tower:FindFirstChild('weapon')
 if not weapon then cache[tower]=nil;return end
 local entry=cache[tower]
 if not entry then entry={Handles={},Origins={}};cache[tower]=entry end
 -- Fixed direct-child lookups also catch handles added/replaced inside the same
 -- weapon during upgrades/streaming, without per-tower listeners or shot allocations.
 local first=weapon:FindFirstChild(handleNames[1])
 if not first or not first:IsA('BasePart') then first=weapon:FindFirstChild('Handle') end
 entry.Handles[1]=if first and first:IsA('BasePart') then first else nil
 for index=2,4 do
  local handle=weapon:FindFirstChild(handleNames[index])
  entry.Handles[index]=if handle and handle:IsA('BasePart') then handle else nil
 end
 return entry
end
connections[#connections+1]=Rep.Events:WaitForChild('AnimateTower').OnClientEvent:Connect(function(tower,animation,target)
 if animation~='Attack' or not running() or info.GameSpeed.Value<=0 or pool.Tokens<1 then return end
 if typeof(tower)~='Instance' or tower.Parent~=towers or tower:GetAttribute('Dead')==true then return end
 if typeof(target)~='Instance' or not target.Parent then return end
 local config=tower:FindFirstChild('Config')
 local damageType=config and config:FindFirstChild('DamageType')
 if Profiles.Resolve(tower:GetAttribute('TowerName') or tower.Name,damageType and damageType.Value)~='Bullet' then return end
 local aim=target:FindFirstChild('HumanoidRootPart') or target.PrimaryPart or target:FindFirstChild('Hitbox')
 local camera=workspace.CurrentCamera
 if not aim or not aim:IsA('BasePart') or not camera then return end
 local entry=muzzles(tower);if not entry then return end
 local origins=entry.Origins;table.clear(origins)
 for index=1,4 do
  local handle=entry.Handles[index]
  if handle then
   local attachment=handle:FindFirstChild('Barrel')
   local from=if attachment and attachment:IsA('Attachment') then attachment.WorldPosition else handle.Position
   local offset=from-camera.CFrame.Position
   if offset:Dot(offset)<=Tracers.Settings.MaxDistance^2 then origins[#origins+1]=from end
  end
 end
 -- Reserve room for the complete visible volley so a tight budget does not
 -- systematically draw only the first barrel of a dual/multi-handle weapon.
 if pool.Tokens<#origins or #pool.Active+#origins>Tracers.Settings.MaxActive then return end
 for _,from in origins do pool:Emit(from,aim.Position) end
end)
connections[#connections+1]=RunService.RenderStepped:Connect(function(dt)
 if not running() then
  if #pool.Active>0 then pool:Clear() end
  return
 end
 local vfx=player:FindFirstChild('VFX')
 pool:Step(dt,info.GameSpeed.Value,vfx and vfx.Value=='Low')
end)
connections[#connections+1]=towers.ChildRemoved:Connect(function(tower) cache[tower]=nil end)
local function clear()
 if not running() then pool:Clear(); table.clear(cache) end
end
connections[#connections+1]=info.GameRunning.Changed:Connect(clear)
connections[#connections+1]=info.Message.Changed:Connect(clear)
script.Destroying:Connect(function()
 for _,connection in connections do connection:Disconnect() end
 pool:Destroy(); table.clear(cache)
end)
