"""Execute the actual audio routing: spatial audibility, sliders, crowd mix and restore."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = root / 'Tower Defense R/ReplicatedStorage/GameModules'
code = 'local sources={}\n'
for key, path in {'audio': base / 'SettingsAudio.luau', 'mixer': base / 'BossMusicMixer.luau',
                  'engine': root / 'tests/fixtures/settings-engine.luau'}.items():
    code += f'sources.{key}=[====[{path.read_text()}]====]\n'
code += r'''
local engine=assert(loadstring(sources.engine))();local node=engine.Node
local world=node('Workspace');local soundService=node('SoundService')
local towers=node('Folder','Towers',world);local units=node('Folder','Units',world)
local visual=node('Folder','Visual',world);local mobs=node('Folder','Mobs',world)
local music=node('Folder','Music',world);local ambient=node('Folder','Ambience',world)
local root=node('BasePart','HumanoidRootPart',node('Model','Tower',towers))
local attack=node('Sound','0',root);attack.Volume=.15
attack.RollOffMode='Inverse';attack.RollOffMinDistance=10;attack.RollOffMaxDistance=10000
local authored=node('SoundGroup','Authored',soundService);authored.Volume=.8;attack.SoundGroup=authored
local mapMusic=node('Sound','Theme',music);mapMusic.Volume=.7
local rain=node('Sound','Rain',ambient);rain.Volume=.3
local enemyRoot=node('BasePart','Hitbox',node('Model','Enemy',mobs))
local enemySound=node('Sound','Attack',enemyRoot);enemySound.RollOffMode='Inverse';enemySound.RollOffMinDistance=10;enemySound.RollOffMaxDistance=60
local groupModule={};local deferred={}
local env=setmetatable({Instance={new=node},script={Parent={BossMusicMixer=groupModule}},Enum={RollOffMode={Linear='Linear'}},
 task={defer=function(fn) table.insert(deferred,fn) end},
 game={GetService=function(_,name) assert(name=='SoundService');return soundService end}},{__index=getfenv()})
env.require=function(module) assert(module==groupModule);return {} end
local fn=assert(loadstring(sources.audio));setfenv(fn,env);local Audio=fn()
local audio=Audio.new(world)
local function flush() local items=deferred;deferred={};for _,f in items do f() end end
local function gain(sound)
 local g=sound.Volume;local current=sound.SoundGroup
 while current and current:IsA('SoundGroup') do g*=current.Volume;current=current.Parent end
 return g
end
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a)..' ~= '..tostring(b)) end
assert(attack.Volume==.15 and attack.RollOffMode=='Linear' and attack.RollOffMinDistance==50 and attack.RollOffMaxDistance==350)
near(gain(attack),.15*.8)
local prior=.15*(10/120);local current=.15*(1-(120-50)/(350-50))
assert(current>prior*8,'single tower is substantially more audible at overhead camera distance')
local compressor=audio.SceneGroups.Towers:FindFirstChild('TowerCrowdControl')
assert(compressor and compressor.Ratio==4 and compressor.Threshold==-12 and compressor.GainMakeup==0)
assert(not audio.SceneGroups.Music:FindFirstChild('TowerCrowdControl'))
assert(enemySound.RollOffMode=='Inverse' and enemySound.RollOffMaxDistance==60,'enemy-specific spatial ranges remain authored')
audio:Set('Towers',25);near(gain(attack),.15*.8*.25)
near(gain(mapMusic),.7);near(gain(rain),.3)
audio:Set('Towers',0);near(gain(attack),0)
audio:Set('Towers',100);near(gain(attack),.15*.8)
for _=1,5 do audio:Attach(attack) end
near(gain(attack),.15*.8)
local second=node('Sound','1');second.RollOffMode='Inverse';second.RollOffMinDistance=10;second.RollOffMaxDistance=10000;second.Volume=.2;second.Parent=root
assert(second.RollOffMode=='Linear' and second.RollOffMinDistance==50)
local clone=attack:Clone();clone.Parent=root
near(gain(clone),.15*.8);assert(clone.RollOffMinDistance==50)
for _,folder in {units,visual} do
 local part=node('BasePart','Weapon',node('Model','Unit',folder));local s=node('Sound','Attack')
 s.RollOffMode='Inverse';s.RollOffMinDistance=10;s.RollOffMaxDistance=200;s.Parent=part
 assert(s.RollOffMode=='Linear' and s.RollOffMaxDistance==350)
end
attack.Parent=music;flush()
assert(attack.RollOffMode=='Inverse' and attack.RollOffMinDistance==10 and attack.RollOffMaxDistance==10000)
attack.Parent=root;flush();assert(attack.RollOffMode=='Linear')
audio:Destroy()
assert(attack.SoundGroup==authored and attack.RollOffMode=='Inverse' and attack.RollOffMinDistance==10 and attack.RollOffMaxDistance==10000)
assert(mapMusic.Volume==.7 and rain.Volume==.3)
print('Tower audio passed: overhead spatial audibility, authored volume/group preservation, independent 0/25/100% sliders, one crowd compressor, late/cloned sounds, units/visuals, unchanged enemy ranges and reroute/destruction restoration')
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau') as f:
    f.write(code)
    f.flush()
    subprocess.run(['/workspace/tools/luau-0.745/luau', f.name], check=True)
