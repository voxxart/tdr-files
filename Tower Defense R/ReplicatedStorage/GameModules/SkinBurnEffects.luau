-- Client-only burn presentation: one emitter per enemy/skin, one cleanup loop.
local RunService = game:GetService('RunService')
local Effects = {}
local active = {}
local elapsed = 0

function Effects.Apply(particles, source, target, duration)
 if not target or not target.Parent or type(duration)~='number' or duration~=duration
  or duration<=0 or duration==math.huge then return end
 local hitbox = target:FindFirstChild('Hitbox')
 if not hitbox then return end
 local skin = source and source:GetAttribute('AppearanceName')
 if type(skin)~='string' or skin=='' then skin='Default' end
 local towerVFX = particles:FindFirstChild('TowerVFX')
 local flames = towerVFX and towerVFX:FindFirstChild('Flamethrower')
 local template = flames and flames:FindFirstChild(skin)
 if not template or not template:IsA('ParticleEmitter') then
  skin='Default'
  template=flames and flames:FindFirstChild(skin)
 end
 if not template or not template:IsA('ParticleEmitter') then template=particles:FindFirstChild('Burn') end
 if not template or not template:IsA('ParticleEmitter') then return end
 local skins = active[target]
 if not skins then skins={};active[target]=skins end
 local record = skins[skin]
 local deadline = os.clock()+duration
 if record and record.Emitter.Parent==hitbox then
  record.Deadline=math.max(record.Deadline,deadline)
  return
 end
 if record then record.Emitter:Destroy() end
 local emitter=template:Clone()
 emitter.Enabled=true
 emitter.Parent=hitbox
 skins[skin]={Emitter=emitter,Deadline=deadline}
end

RunService.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<0.1 then return end
 elapsed=0
 local now=os.clock()
 for target,skins in active do
  for skin,record in skins do
   if not target.Parent or not record.Emitter.Parent or now>=record.Deadline then
    record.Emitter:Destroy()
    skins[skin]=nil
   end
  end
  if next(skins)==nil then active[target]=nil end
 end
end)
return Effects
