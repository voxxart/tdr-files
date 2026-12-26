-- Presentation only. The server has already saved the reward before Start.
local Rep=game:GetService('ReplicatedStorage')
local TweenService=game:GetService('TweenService')
local RunService=game:GetService('RunService')
local Preview=require(script.Parent.CratePreview)
local CLAIM_ROTATION_SPEED=math.rad(35)
local Opening={}
Opening.__index=Opening

function Opening.new(gui, showClaim, hideClaim, finished)
	return setmetatable({Gui=gui, ShowClaim=showClaim, HideClaim=hideClaim, Finished=finished},Opening)
end

function Opening:Camera(target, fov, duration, style, direction)
	if self.Tween then self.Tween:Cancel() end
	local camera=workspace.CurrentCamera
	self.Tween=TweenService:Create(camera,TweenInfo.new(duration,style or Enum.EasingStyle.Sine,direction or Enum.EasingDirection.InOut),{CFrame=target,FieldOfView=fov})
	self.Tween:Play()
end

function Opening:Finish()
	local session=self.Session
	if not session then return end
	self.Session=nil
	for _, connection in session.Connections do connection:Disconnect() end
	for _, track in session.Tracks do track:Stop(0);track:Destroy() end
	if self.Tween then self.Tween:Cancel();self.Tween=nil end
	self.HideClaim()
	if session.Preview then session.Preview:Destroy() end
	if session.Skin then session.Skin:Destroy() end
	if session.Crate then session.Crate:Destroy() end
	local camera=session.Camera.Object
	if camera and workspace.CurrentCamera==camera then
		camera.CFrame=session.Camera.CFrame;camera.FieldOfView=session.Camera.FOV
		if session.Camera.Subject and session.Camera.Subject.Parent then camera.CameraSubject=session.Camera.Subject end
		camera.CameraType=session.Camera.Type
	end
	if session.Shop and session.Shop.Parent then session.Shop.Visible=session.ShopVisible end
	self.Gui:SetAttribute('CrateOpening',nil)
	if self.Finished then self.Finished() end
end

function Opening:Reveal(session)
	if self.Session~=session or session.Revealed then return end
	session.Revealed=true;session.RevealedAt=os.clock()
	self:Camera(session.CameraPos.CFrame*CFrame.new(0,0,-.9),53,.45,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
	local source=Preview.SkinSource(Rep,session.Reward)
	local main=session.Crate:FindFirstChild('SkinSpawn',true)
	local display=main and main.Parent:FindFirstChild('SkinDisplay')
	if source and source:IsA('Model') and main and main:IsA('Attachment') and display and display:IsA('Attachment') then
		session.Skin=source:Clone();Preview.Safe(session.Skin);session.Skin.Parent=session.Area
		session.Skin:PivotTo(main.WorldCFrame)
		local track=Preview.Idle(session.Skin);if track then table.insert(session.Tracks,track) end
		session.SkinStart=main.WorldCFrame;session.SkinEnd=display.WorldCFrame
	end
	-- Claim appears after the rising reveal, even if an optional skin asset is missing.
end

function Opening:Start(id, definition, reward)
	if self.Session then return false end
	local area=workspace:FindFirstChild('CrateOpeningArea')
	local position=area and area:FindFirstChild('CratePos')
	local cameraPos=area and area:FindFirstChild('CameraPos')
	local crates=Rep:FindFirstChild('Crates')
	local source=crates and crates:FindFirstChild(definition.ModelName or id)
	if not area or not position or not cameraPos or not source or not source:IsA('Model') then return false end
	local camera=workspace.CurrentCamera
	if not camera then return false end
	local session={Area=area,Crate=source:Clone(),Reward=reward,Tracks={},Connections={},StartedAt=os.clock(),CameraPos=cameraPos,
		Camera={Object=camera,CFrame=camera.CFrame,FOV=camera.FieldOfView,Type=camera.CameraType,Subject=camera.CameraSubject},
		Shop=self.Gui:FindFirstChild('Shop')}
	session.ShopVisible=session.Shop and session.Shop.Visible
	self.Session=session
	Preview.Safe(session.Crate);session.Crate:PivotTo(position.CFrame);session.Crate.Parent=area
	self.Gui:SetAttribute('CrateOpening',true)
	if session.Shop then session.Shop.Visible=false end
	camera.CameraType=Enum.CameraType.Scriptable
	camera.CFrame=cameraPos.CFrame*CFrame.new(.8,.4,2)*CFrame.Angles(0,math.rad(2),math.rad(-1));camera.FieldOfView=68
	self:Camera(cameraPos.CFrame,60,1.25,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
	local animations=session.Crate:FindFirstChild('Animations')
	local animator=session.Crate:FindFirstChildWhichIsA('Animator',true)
	local function load(name)
		local animation=animations and animations:FindFirstChild(name)
		if not animator or not animation or not animation:IsA('Animation') then return nil end
		local ok, track=pcall(animator.LoadAnimation,animator,animation)
		if not ok then return nil end
		track.Looped=false;table.insert(session.Tracks,track)
		local sounds=session.Crate:FindFirstChild('Sounds')
		for _, sound in sounds and sounds:GetChildren() or {} do
			if sound:IsA('Sound') then
				table.insert(session.Connections,track:GetMarkerReachedSignal(sound.Name):Connect(function()
					if self.Session==session then sound.TimePosition=0;sound:Play() end
				end))
			end
		end
		return track
	end
	local intro, open=load('Intro'),load('Open')
	local function beginOpen()
		if self.Session~=session or session.OpenAt then return end
		session.OpenAt=os.clock()
		if intro then intro:Stop(0) end
		self:Camera(cameraPos.CFrame*CFrame.new(0,0,-.65),56,.55)
		if open then open:Play(0) else self:Reveal(session) end
	end
	if intro then
		table.insert(session.Connections,intro.Stopped:Connect(beginOpen));intro:Play(0)
	else beginOpen() end
	if open then
		table.insert(session.Connections,open.Stopped:Connect(function()
			if self.Session==session and session.OpenAt then session.Frozen=true;self:Reveal(session) end
		end))
	end
	table.insert(session.Connections,RunService.RenderStepped:Connect(function()
		if self.Session~=session then return end
		if not area.Parent or not session.Crate.Parent or workspace.CurrentCamera~=session.Camera.Object then self:Finish();return end
		local now=os.clock()
		if not session.OpenAt and now-session.StartedAt>math.max(8,intro and intro.Length+1 or 0) then beginOpen() end
		if session.OpenAt and not session.Frozen then
			local time=if open then open.TimePosition else math.huge
			if time>=.55 or now-session.OpenAt>4 then self:Reveal(session) end
			if time>=.64 or now-session.OpenAt>4 then
				session.Frozen=true
				if open then open:AdjustSpeed(0);open.TimePosition=.64 end
			end
		end
		if session.Revealed then
			local elapsed=now-session.RevealedAt
			local progress=math.clamp(elapsed/1.5,0,1)
			if session.Skin and not session.SkinSettled then
				local eased=progress*progress*(3-2*progress)
				local position=session.SkinStart.Position+(session.SkinEnd.Position-session.SkinStart.Position)*eased
				session.Skin:PivotTo(CFrame.new(position)*session.SkinStart.Rotation)
				if progress==1 then session.SkinSettled=true end
			end
			if progress==1 and not session.ClaimShown then
				session.ClaimShown=true
				local viewport=self.ShowClaim(reward)
				local skin=Preview.SkinSource(Rep,reward)
				if viewport and skin then session.Preview=Preview.new(viewport,skin,true) end
				-- Missing claim UI must not trap the camera; the grant is already saved.
				if not viewport then session.AutoFinish=now+3 end
			end
			if session.Preview then session.Preview:Step(CLAIM_ROTATION_SPEED*math.max(0,elapsed-1.5)) end
			if session.AutoFinish and now>=session.AutoFinish then self:Finish() end
		end
	end))
	return true
end

return Opening
