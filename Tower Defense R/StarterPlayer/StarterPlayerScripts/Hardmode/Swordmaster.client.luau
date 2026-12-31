-- Cosmetics only. One temporary Heartbeat serves every live cast/projectile.
local Rep = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local Settings = require(Rep.GameModules:WaitForChild('SwordmasterSettings'))
local ExplosionVisuals = require(Rep.GameModules:WaitForChild('DoombringerMissileVisuals'))
local Remote = Rep:WaitForChild('Events'):WaitForChild('SwordMaster'):WaitForChild('Ability')
local Info = workspace:WaitForChild('Info')
local Visual = workspace:WaitForChild('Visual')
local Explosions = ExplosionVisuals.new(workspace,Visual,Rep)
local Active, Flights, Cash = {}, {}, {}
local LastIds = setmetatable({}, {__mode='k'})
local heartbeat

local function objects(root)
	if not root then return {} end
	local list=root:GetDescendants();table.insert(list,root)
	return list
end
local function set(group,object,property,value)
	local saved=group[object]
	if not saved then saved={};group[object]=saved end
	if saved[property]==nil then saved[property]={object[property]} end
	object[property]=value
end
local function restore(group)
	for object,properties in group do
		for property,saved in properties do pcall(function() object[property]=saved[1] end) end
	end
	table.clear(group)
end
local function visibility(root,alpha,group)
	for _, object in objects(root) do
		if object:IsA('BasePart') or object:IsA('Decal') or object:IsA('Texture') then set(group,object,'Transparency',alpha)
		elseif alpha==1 and (object:IsA('ParticleEmitter') or object:IsA('Trail') or object:IsA('Beam')) then set(group,object,'Enabled',false) end
	end
end
local function effects(root,value,group)
	for _, object in objects(root) do
		if object:IsA('ParticleEmitter') or object:IsA('Beam') or object:IsA('Trail') then set(group,object,'Enabled',value) end
	end
end
local function emit(root,amount)
	for _, object in objects(root) do if object:IsA('ParticleEmitter') then object:Emit(amount) end end
end
local function backHidden(boss)
	local model=boss:FindFirstChild('BackSword')
	for _, object in objects(model) do
		if object:IsA('BasePart') or object:IsA('Decal') or object:IsA('Texture') then object.Transparency=1 end
	end
end
local function stopLoop(state)
	for effect,entry in state.Sounds do
		pcall(function() effect:Stop();effect.Looped=entry.Looped;effect.PlaybackSpeed=entry.Speed end)
	end
	table.clear(state.Sounds)
end
local function playLoop(state,name)
	local root=state.Boss:FindFirstChild('HumanoidRootPart')
	local effect=root and (root:FindFirstChild(name) or (name=='Fire' and root:FindFirstChild('FireBreathe')))
	if not effect or not effect:IsA('Sound') or state.Sounds[effect] then return end
	state.Sounds[effect]={Looped=effect.Looped,Speed=effect.PlaybackSpeed}
	effect.Looped=true;effect.PlaybackSpeed=math.max(Info.GameSpeed.Value,0.01);effect:Play()
end
local function clearCash(boss)
	local state=Cash[boss]
	if not state then return end
	restore(state.Changed);Cash[boss]=nil
end
local function stop(boss)
	local state=Active[boss]
	if state then
		stopLoop(state)
		for _, group in state.Groups do restore(group) end
		if state.Endpoint then state.Endpoint:Destroy() end
		if state.Name=='Rage' then backHidden(boss) end
		Active[boss]=nil
	end
	for index=#Flights,1,-1 do
		if Flights[index].Boss==boss then
			Flights[index].Object:Destroy();Flights[index]=Flights[#Flights];Flights[#Flights]=nil
		end
	end
end
local function channel(state,value)
	local boss=state.Boss
	if state.Name=='FireBreathe' then
		local dominus=boss:FindFirstChild('Dominus',true)
		local root=dominus and (dominus:FindFirstChild('Fire',true) or dominus)
		if value then effects(root,true,state.Groups.Fire);playLoop(state,'Fire')
		else restore(state.Groups.Fire);stopLoop(state) end
	elseif state.Name=='EMP' then
		local torso=boss:FindFirstChild('Torso')
		local attachment=torso and torso:FindFirstChild('EMPATTACH')
		for _, name in {'EMP1','EMP2'} do
			local root=attachment and attachment:FindFirstChild(name,true)
			if value then effects(root,true,state.Groups.EMP) end
		end
		if not value then restore(state.Groups.EMP) end
	elseif state.Name=='Rage' then
		if not value then
			restore(state.Groups.Laser)
			if state.Endpoint then state.Endpoint:Destroy();state.Endpoint=nil end
			return
		end
		if state.Endpoint then return end
		local weapon=boss:FindFirstChild('Weapon')
		local handle=weapon and weapon:FindFirstChild('Handle')
		local start=handle and handle:FindFirstChild('Start')
		local laser=handle and handle:FindFirstChild('Laser')
		if laser and not laser:IsA('Beam') then laser=laser:FindFirstChildWhichIsA('Beam',true) end
		if not start or not start:IsA('Attachment') or not laser then return end
		local endpoint=Instance.new('Part')
		endpoint.Name='SwordmasterLaserEnd';endpoint.Size=Vector3.new(.1,.1,.1);endpoint.Transparency=1
		endpoint.Anchored=true;endpoint.CanCollide=false;endpoint.CanTouch=false;endpoint.CanQuery=false
		endpoint.Position=start.WorldPosition+start.WorldCFrame.LookVector*Settings.Abilities.Rage.LaserRange
		local attachment=Instance.new('Attachment');attachment.Parent=endpoint;endpoint.Parent=Visual
		state.Endpoint=endpoint;state.Muzzle=start
		set(state.Groups.Laser,laser,'Attachment0',start);set(state.Groups.Laser,laser,'Attachment1',attachment)
		set(state.Groups.Laser,laser,'Enabled',true)
	end
end
local function swordPosition(boss)
	local sword=boss:FindFirstChild('Sword')
	if sword and (sword:IsA('Model') or sword:IsA('BasePart')) then return sword:GetPivot().Position end
	local root=boss.PrimaryPart or boss:FindFirstChild('Hitbox')
	return root and root.Position
end
local function facing(position,direction,offset)
	local up=math.abs(direction.Unit.Y)>.98 and Vector3.zAxis or Vector3.yAxis
	return CFrame.lookAt(position,position+direction,up)*offset
end
local function launch(state,data)
	if #Flights>=64 then return end
	local folder=Rep:FindFirstChild('Particles')
	local template=folder and folder:FindFirstChild('SwordMasterSword')
	if not template or not (template:IsA('Model') or template:IsA('BasePart')) then return end
	local from=data.From or swordPosition(state.Boss)
	if not from then return end
	local object=template:Clone()
	for _, child in objects(object) do
		if child:IsA('Script') or child:IsA('LocalScript') then child:Destroy()
		elseif child:IsA('BasePart') then
			child.Anchored=true;child.CanCollide=false;child.CanTouch=false;child.CanQuery=false
		elseif child:IsA('ParticleEmitter') then child.Enabled=false end
	end
	local primary=object:IsA('BasePart') and object or (object.PrimaryPart or object:FindFirstChildWhichIsA('BasePart',true))
	if not primary then object:Destroy();return end
	-- The blade points down local Y. Align -PrimaryPart.UpVector to velocity,
	-- compensating for the model pivot/PrimaryPart offset rather than assuming they match.
	local pivotToPrimary=object:GetPivot():ToObjectSpace(primary.CFrame)
	local offset=CFrame.Angles(math.rad(90),0,0)*pivotToPrimary:Inverse()
	local direction=data.To-from
	local frame=direction.Magnitude>1e-5 and facing(from,direction,offset) or CFrame.new(from)*offset
	object:PivotTo(frame);object.Parent=Visual
	table.insert(Flights,{Boss=state.Boss,CastId=state.Id,Id=data.Id,Object=object,From=from,To=data.To,
		Duration=math.max(.01,data.Duration),ReturnAt=data.ReturnAt,Time=0,Offset=offset,Frame=frame,Position=from})
end
local function swordImpact(state,data)
	for _, flight in Flights do
		if flight.Boss==state.Boss and flight.CastId==state.Id and flight.Id==data.Id then
			flight.Impacted=true;emit(flight.Object,15)
			break
		end
	end
	if state.Name=='SwordRain' then Explosions:Impact(state.Boss,data.Id,data.Position,data.Radius) end
end
local function cash(boss,amount)
	clearCash(boss)
	local head=boss:FindFirstChild('Head')
	local attachment=head and head:FindFirstChild('AwardMoneyAttachment')
	local billboard=attachment and attachment:FindFirstChild('CashCounter')
	local label=billboard and billboard:FindFirstChild('Cash')
	if not label then return end
	local changed={}
	set(changed,billboard,'Enabled',true);set(changed,label,'Text','+$'..tostring(amount))
	set(changed,label,'TextTransparency',0)
	Cash[boss]={Changed=changed,Time=0,Label=label,Position=label.Position}
	set(changed,label,'Position',label.Position)
end
local function step(dt)
	local gameSpeed=math.max(0,Info.GameSpeed.Value)
	local elapsed=dt*gameSpeed
	local running=Info.GameRunning.Value
	if not running then Explosions:Clear() end
	Explosions:Step(elapsed)
	for boss,state in Active do
		local stats=boss:FindFirstChild('EnemyStats')
		local health=stats and stats:FindFirstChild('Health')
		if not boss.Parent or not running or (health and health.Value<=0) then
			stop(boss);Explosions:Clear(boss);clearCash(boss)
		else
			state.Time+=if boss:GetAttribute("Frozen") then 0 else elapsed
			local cfg=Settings.Abilities[state.Name]
			if state.Time>cfg.Duration+.5 then stop(boss)
			else
				if state.Name=='SwordThrow' then
					if state.Time>=cfg.ImpactAt and state.Time<cfg.ReturnAt and not state.SwordHidden then
						visibility(boss:FindFirstChild('Sword'),1,state.Groups.Sword);state.SwordHidden=true
					elseif state.Time>=cfg.ReturnAt and state.SwordHidden then restore(state.Groups.Sword);state.SwordHidden=nil end
				elseif state.Name=='Rage' then
					if state.Time>=cfg.ImpactAt and state.Time<cfg.RestoreAt and not state.SwordHidden then
						visibility(boss:FindFirstChild('Sword'),1,state.Groups.Sword)
						visibility(boss:FindFirstChild('BackSword'),0,state.Groups.BackSword);state.SwordHidden=true
					elseif state.Time>=cfg.RestoreAt and state.SwordHidden then
						restore(state.Groups.Sword);restore(state.Groups.BackSword);backHidden(boss);state.SwordHidden=nil
					end
				end
				-- Hard cutoffs also cover delayed/lost ChannelEnd packets.
				local cutoff=cfg.ChannelEnd or cfg.EffectsEnd or cfg.BeamEnd
				if cutoff and state.Time>=cutoff then channel(state,false) end
				if state.Endpoint and state.Muzzle and state.Muzzle.Parent then
					state.Endpoint.Position=state.Muzzle.WorldPosition+state.Muzzle.WorldCFrame.LookVector*cfg.LaserRange
				end
				for effect,entry in state.Sounds do
					if effect.Parent then
						if (gameSpeed==0 or boss:GetAttribute("Frozen")) and effect.IsPlaying then effect:Pause();entry.Paused=true
						elseif gameSpeed>0 and not boss:GetAttribute("Frozen") then
							effect.PlaybackSpeed=gameSpeed
							if entry.Paused then effect:Resume();entry.Paused=nil end
						end
					end
				end
			end
		end
	end
	for index=#Flights,1,-1 do
		local flight=Flights[index];flight.Time+=if flight.Boss:GetAttribute("Frozen") then 0 else elapsed
		local remove=not flight.Boss.Parent or not running or not flight.Object.Parent
		local time=flight.Time
		local position=flight.From:Lerp(flight.To,math.clamp(time/flight.Duration,0,1))
		local direction=flight.To-flight.From
		if flight.ReturnAt and time>flight.Duration then
			local destination=swordPosition(flight.Boss) or flight.From
			local progress=math.clamp((time-flight.Duration)/math.max(.01,flight.ReturnAt-flight.Duration),0,1)
			position=flight.To:Lerp(destination,progress)
			direction=destination-flight.To
			if progress>=1 then remove=true end
		elseif not flight.ReturnAt and time>flight.Duration+.25 then remove=true end
		if remove then flight.Object:Destroy();Flights[index]=Flights[#Flights];Flights[#Flights]=nil
		else
			local frame=direction.Magnitude>1e-5 and facing(position,direction,flight.Offset) or (flight.Frame+(position-flight.Position))
			flight.Object:PivotTo(frame);flight.Frame=frame;flight.Position=position
		end
	end
	for boss,state in Cash do
		state.Time+=elapsed
		if not running or not boss.Parent or not state.Label.Parent or state.Time>=2 then clearCash(boss)
		else
			local progress=math.clamp(state.Time/.45,0,1)
			state.Label.Position=state.Position+UDim2.fromOffset(0,-18*progress)
			state.Label.TextTransparency=math.clamp((state.Time-1.4)/.6,0,1)
		end
	end
	if next(Active)==nil and #Flights==0 and next(Cash)==nil and not Explosions:HasWork() and heartbeat then
		heartbeat:Disconnect();heartbeat=nil
	end
end
local function wake()
	if not heartbeat then heartbeat=RunService.Heartbeat:Connect(step) end
end
local connection=Remote.OnClientEvent:Connect(function(action,boss,name,data,id)
	if not boss then return end
	if action=='End' then
		local state=Active[boss]
		if state and state.Id==id then stop(boss) end
		return
	end
	if not boss.Parent or not Info.GameRunning.Value then return end
	if action=='Cash' then cash(boss,data);wake();return end
	if not Settings.Abilities[name] then return end
	if action=='Start' then
		if id<=(LastIds[boss] or 0) then return end
		LastIds[boss]=id;stop(boss)
		Active[boss]={Boss=boss,Name=name,Id=id,Time=0,Sounds={},Groups={Sword={},BackSword={},Fire={},EMP={},Laser={}}}
		wake();return
	end
	local state=Active[boss]
	if not state or state.Id~=id or state.Name~=name then return end
	if action=='SwordLaunch' and type(data)=='table' then launch(state,data)
	elseif action=='SwordImpact' and type(data)=='table' then swordImpact(state,data)
	elseif action=='ChannelStart' then channel(state,true)
	elseif action=='ChannelEnd' then channel(state,false)
	elseif action=='Impact' then
		local torso=boss:FindFirstChild('Torso')
		if name=='EMP' then channel(state,true)
		elseif name=='ShieldRegen' then emit(torso and torso:FindFirstChild('Regeneration',true),Settings.Abilities.ShieldRegen.EmitCount)
		elseif name=='Scream' or name=='Rage' then
			emit(torso and torso:FindFirstChild('SPECKS'),30);emit(torso and torso:FindFirstChild('SPIKES'),30)
		end
	end
end)
script.Destroying:Connect(function()
	connection:Disconnect()
	for boss in Active do stop(boss) end
	for boss in Cash do clearCash(boss) end
	Explosions:Clear()
	if heartbeat then heartbeat:Disconnect();heartbeat=nil end
end)
