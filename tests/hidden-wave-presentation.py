"""Execute actual secret counter, Death Wish lighting ownership, and endscreen reward math."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R'
controller = (base / 'StarterGui/GameGui/GameController.client.luau').read_text()
a = controller.index('local Multiplier = 1', controller.index('local function DisplayEndScreen('))
b = controller.index('\n\t-- Update UI with calculated rewards', a)
handler = (base / 'ServerScriptService/Modifiers/Handler.server.luau').read_text()
lighting = handler[handler.index('local lightingProperties ='):handler.index('-- ECONOMY MODIFIERS')]
sources = {
    'rules': (base / 'ReplicatedStorage/GameModules/HiddenWaveRules.luau').read_text(),
    'policy': (base / 'ReplicatedStorage/GameModules/ModifierRewardPolicy.luau').read_text(),
    'client': (base / 'StarterGui/GameGui/HiddenWave.client.luau').read_text(),
    'engine': (root / 'tests/fixtures/settings-engine.luau').read_text(),
    'rewards': controller[a:b], 'lighting': lighting,
}
code = 'local sources={}\n' + ''.join(f'sources.{key}=[====[{value}]====]\n' for key, value in sources.items())
code += r'''
local engine=assert(loadstring(sources.engine))();local node,signal,dim=engine.Node,engine.Signal,engine.Dim
local Rules=assert(loadstring(sources.rules))();local Policy=assert(loadstring(sources.policy))()
local world=node('Workspace');local info=node('Folder','Info',world)
for name,value in {Wave=32,GameRunning=true,Message=''} do local v=node('Value',name,info);v.Value=value end
local render=signal();local gui=node('ScreenGui');local guiInfo=node('Frame','Info',gui)
local wave=node('Frame','Wave',guiInfo);local label=node('TextLabel','Count',wave);label.Text='Wave 32'
local originalColor={};label.TextColor3=originalColor;local originalPosition=label.Position
local area=node('Frame','Errors',guiInfo);local template=node('Frame','Error',area);template.Visible=false
node('TextLabel','Message',template)
local sounds=node('Folder','Sounds',gui);local errorSound=node('Sound','Error',sounds)
local rep=node('ReplicatedStorage');local modules=node('Folder','GameModules',rep)
node('ModuleScript','HiddenWaveRules',modules).Export=Rules
local events=node('Folder','Events',rep);local remote=node('RemoteEvent','HiddenWave',events);remote.OnClientEvent=signal()
local destroyed=signal();local debris={}
local UDim2={fromOffset=function(x,y)
 return setmetatable(dim(0,x,0,y),{__add=function(a,b) return dim(a.X.Scale,a.X.Offset+b.X.Offset,a.Y.Scale,a.Y.Offset+b.Y.Offset) end})
end}
local Color3={fromRGB=function(r,g,b) return {R=r,G=g,B=b} end}
local env=setmetatable({workspace=world,script={Parent=gui,Destroying=destroyed},UDim2=UDim2,Color3=Color3,
 require=function(m) return m.Export end,game={GetService=function(_,name)
  if name=='ReplicatedStorage' then return rep elseif name=='RunService' then return {RenderStepped=render}
  elseif name=='Debris' then return {AddItem=function(_,item,seconds) assert(seconds==3);table.insert(debris,item) end} end
  error(name)
 end}},{__index=getfenv()})
local loadClient=assert(loadstring(sources.client));setfenv(loadClient,env);loadClient()
local function workers() local n=0;for _,c in render.Entries do if c.Connected then n+=1 end end;return n end
info:SetAttribute('HiddenWaveStarted',true);assert(workers()==0)
info.Wave.Value=33;assert(workers()==1)
for _=1,4 do remote.OnClientEvent:Fire(true) end
assert(workers()==1,'duplicate activation cannot create extra workers')
render:Fire(.05);assert(label.Text=='Wave 32','text work is throttled')
render:Fire(.05);assert(label.Text~='Wave 32' and label.TextColor3~=originalColor)
local purple=false
for _=1,20 do
 render:Fire(.1)
 local color=label.TextColor3
 if color.R==170 and color.G==0 and color.B==255 then purple=true end
 assert(not (color.R==0 and color.G==255 and color.B==255),'glitch must not flash cyan')
end
assert(purple,'alternate glitch color should be purple')
remote.OnClientEvent:Fire('Error','Not enough cash')
assert(#debris==1 and debris[1].Message.Text=='Not enough cash' and debris[1].Visible and errorSound.IsPlaying)
info.Message.Value='GAME OVER'
assert(workers()==0 and label.Position==originalPosition and label.TextColor3==originalColor and label.Text=='Wave 33')
info.Message.Value='';remote.OnClientEvent:Fire(true);assert(workers()==1)
destroyed:Fire();assert(workers()==0 and label.Position==originalPosition)
for _,c in remote.OnClientEvent.Entries do assert(not c.Connected) end

-- The actual lighting fragment owns its clones and keeps Death Wish mechanics separate.
local Lighting=node('Lighting');local ambience=node('Folder');local DeathAmbience=node('Sound','DeathWish',ambience)
local rain=node('Sound','Rain',ambience);rain.Playing=true
local DeathWishLighting=node('Folder');node('Atmosphere','Fog',DeathWishLighting);node('ColorCorrectionEffect','Red',DeathWishLighting)
local originalEffect=node('Sky','MapSky',Lighting)
local originalValues={TimeOfDay='12:00:00',Ambient={},Brightness=3,ColorShift_Top={},ColorShift_Bottom={},EnvironmentDiffuseScale=.5,EnvironmentSpecularScale=.5,OutdoorAmbient={}}
for key,value in originalValues do Lighting[key]=value end
local DeathWishModifier={Value=false}
info:SetAttribute('HiddenWaveStarted',false)
local lightEnv=setmetatable({Info=info,DeathWishModifier=DeathWishModifier,DeathWishLighting=DeathWishLighting,
 Ambience=ambience,DeathAmbience=DeathAmbience,game={Lighting=Lighting},Color3=Color3},{__index=getfenv()})
local light=assert(loadstring('local ActiveDeathLighting,OriginalLighting\n'..sources.lighting..'\nreturn DisableDeathWishEffects'))
setfenv(light,lightEnv);local disable=light()
info:SetAttribute('HiddenWaveStarted',true)
assert(#Lighting:GetChildren()==3 and Lighting.TimeOfDay=='00:00:00' and Lighting.Brightness==1)
assert(not DeathWishModifier.Value and rain.Playing and not DeathAmbience.Playing,'secret lighting does not enable Death Wish ambience or modifier')
info:SetAttribute('HiddenWaveStarted',true);assert(#Lighting:GetChildren()==3,'repeated signals do not duplicate lighting')
info:SetAttribute('HiddenWaveStarted',false)
assert(#Lighting:GetChildren()==1 and originalEffect.Parent==Lighting)
for key,value in originalValues do assert(Lighting[key]==value,'restore '..key) end
DeathWishModifier.Value=true;info:SetAttribute('HiddenWaveStarted',true)
info:SetAttribute('HiddenWaveStarted',false)
assert(#Lighting:GetChildren()==3 and DeathAmbience.Playing,'active Death Wish keeps its visuals')
DeathWishModifier.Value=false;disable();assert(#Lighting:GetChildren()==1)

-- Execute the actual endscreen math, including the late secret reward override.
local function payout(victory,first,reducing,queued,ownsXP)
 local flags={['Last Life']=true};if reducing then flags['More Starting Cash']=true end
 local folder={GetChildren=function()
  local out={};for name in flags do table.insert(out,{Name=name,Value=true,IsA=function(_,kind) return kind=='BoolValue' end}) end;return out
 end,FindFirstChild=function(_,name) return flags[name] and {Value=true} end}
 local player={UserId=1};local modeBonus={Value=if queued then 1 else 1.1}
 local data={Wave={Value=33},GetAttribute=function(_,key)
  if key=='HiddenWaveStarted' then return true elseif key=='HiddenWaveWon' then return victory elseif key=='EXPWeekendActive' then return false end
 end}
 local mods={WaitForChild=function(_,key) return ({HiddenWaveRules={Export=Rules},ModifierRewardPolicy={Export=Policy}})[key] end,
  EXPWeekend={Export={ApplyXP=function(value) return value end}}}
 local scope=setmetatable({difficulty='Hard',status=if victory then 'VICTORY' else 'GAME OVER',queuedMultiplier=queued,info=data,
  modeBonus=modeBonus,isFirstTimeMedal=first,firstTimeCompletion={},workspace={Info={WaitForChild=function() return folder end}},
  ReplicatedStorage={GameModules=mods},plr=player,require=function(m) return m.Export end,
  game={GetService=function() return {UserOwnsGamePassAsync=function() return ownsXP end} end}},{__index=getfenv()})
 local calculate=assert(loadstring(sources.rewards..'\nreturn Coins,exp,gems,BP,Multiplier'))
 setfenv(calculate,scope);return calculate()
end
local c,x,g,b,m=payout(false,false,false,nil,false)
assert(c==666 and x==133 and g==0 and b==177 and m==1.04,'secret loss matches server wave-32 payout')
c,x,g,b,m=payout(true,false,false,nil,false)
assert(c==1601 and x==338 and g==292 and b==208,'map and modifier affect base rewards; secret bonus remains flat')
c,x,g,b,m=payout(true,true,false,nil,false)
assert(c==2081 and x==473 and g==329 and b==208,'first medal bonus applies before secret bonus')
c,x,g,b,m=payout(true,true,true,nil,false)
assert(c==1151 and x==241 and g==213 and b==148,'reductions remove medal eligibility and reduce secret bonus')
c,x,g,b,m=payout(false,false,false,.79,true)
assert(c==506 and x==126 and g==0 and b==134 and m==.79,'queued loss + XP pass matches server ordering')
print('Hidden presentation passed: throttled/one-worker glitch, duplicate/late state, error feedback, terminal/destruction restore, owned lighting clones/reset, unchanged Death Wish flag, server-aligned secret endscreen losses/bonuses/reductions/medals/XP')
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau') as f:
    f.write(code)
    f.flush()
    subprocess.run(['/workspace/tools/luau-0.745/luau', f.name], check=True)
