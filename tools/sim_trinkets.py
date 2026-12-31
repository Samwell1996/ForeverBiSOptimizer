"""Measures what trinket effects bring with the wowsims/forever simulator (MIT) and writes tools/trinket_dps.json.

  git clone https://github.com/wowsims/forever ws            # and generate sim/core/proto, see its makefile
  cp tools/trinket_command.go.txt ws/cmd/wowsimcli/cmd/fbp.go
  (cd ws && go build --tags=with_db -o wowsimcli ./cmd/wowsimcli)
  python3 tools/sim_trinkets.py ws/ [iterations]

Each trinket is worn alone, without the stats it has by itself, so only its effect remains. The characters, their
gear, rotations and buffs are the ones the simulator starts with, against one level 63 boss for three minutes.
Healers and tanks have no such simulation.
"""
import json,re,subprocess,sys,tempfile
from pathlib import Path
W=str(Path(sys.argv[1]).resolve())+"/"; N=int(sys.argv[2]) if len(sys.argv)>2 else 5000
T=Path(__file__).parent; TEMP=tempfile.TemporaryDirectory(); O=TEMP.name+"/"
ids=dict(re.findall(r'export const (\w+) = \{ id: (\d+)',open(W+'ui/features/settings/model/consumables_auto_gen.ts').read()))
C=lambda *n:[int(ids[x]) for x in n]
J=lambda p:json.loads(re.sub(r',(\s*[}\]])',r'\1',open(W+'ui/specs/'+p).read()))
def cons(flask,food,elixir,extra,**k):
    d=dict(flaskId=C(flask)[0],foodId=C(food)[0],elixirIds=C(*elixir),extraIds=C(*extra)); d.update({a:C(b)[0] for a,b in k.items()}); return d
def make(name,cls,race,spec,opts,gear,talents,apl,consumes,raid,ind,deb,party={},dist=5,prof=("Engineering","Enchanting"),**more):
    g=J(gear) if isinstance(gear,str) else gear
    s=dict(apiVersion=2,raidBuffs=raid,partyBuffs=party,debuffs=deb,player={"apiVersion":2,"name":"P","race":race,"class":cls,
      "equipment":{"items":g["items"]},"consumables":consumes,"buffs":ind,spec:{"options":opts},"talentsString":talents,"rotation":apl,
      "profession1":prof[0],"profession2":prof[1],"reactionTimeMs":150,"reactionTimeMaxMs":350,"distanceFromTarget":dist,**more})
    json.dump(s,open(O+name+'.json','w'))
kings={"greaterBlessingOfKings":True}
might={**kings,"greaterBlessingOfMight":1}
rb=dict(markOfTheWild=True,strengthOfEarthTotem=1,windfuryTotem=True,battleShout=1,leaderOfThePack=True,graceOfAirTotem=1,powerWordFortitude=True)
rd=dict(curseOfRecklessness=True,giftOfArthas=True,sunderArmor=True,curseOfElements=True)
def rogue(mh,oh): return cons("FlaskOfNaturalPrecision","SwiftstrikeSteak",["ElixirOfTheMongoose","ElixirOfGreaterFortitude","ElixirOfMinorForce"],["JujuMight","JujuPower","GroundScorpokAssay","DragonbreathChili"],offensivePotId="MajorFrenzyPotion",conjuredId="ThistleTea",mhImbueId="ElementalSharpeningStone",ohImbueId="ElementalSharpeningStone",mhWeaponImbueId=mh,ohWeaponImbueId=oh)
R="rogue/dps/"
for n,g,t,p in (("ROGUE1","muti/muti",'00530311231251031-32030302020103-001',("InstantPoisonVI","DeadlyPoisonIV")),("ROGUE2","sinister/sinister_ar",'00530320201-3200132202012321551',("DeadlyPoisonIV","InstantPoisonVI")),("ROGUE3","hemo/hemo",'005320012-320002-025210231321101151',("DeadlyPoisonIV","InstantPoisonVI"))):
    rotation=J(R+"apls/default.apl.json")
    for v in rotation["valueVariables"]:
        if v["name"]=="Use Slice and Dice" and n!="ROGUE3": v["value"]["const"]["val"]="true"  # as the site sets it with the talent
    make(n,"ClassRogue","RaceOrc","rogue",{"classOptions":{}},R+"gear_sets/"+g+".gear.json",t,rotation,rogue(*p),rb,might,rd)
def warr(arms):
    c=cons("FlaskOfNaturalAggression","SmokedDesertDumplings",["ElixirOfTheMongoose"],["GoblinSapperCharge","JujuPower","JujuMight","BoglingRoot","ROIDS","DragonbreathChili"],explosiveId="SAFTCleverDynamite",mhImbueId="ElementalSharpeningStone",ohImbueId="ElementalSharpeningStone",resourcePotId="MightyRagePotion")
    if arms: c.pop("ohImbueId")
    return c
for n,g,t,a in (("WARRIOR1","bis_arms",'30303213132215201-05050005012-1',"arms"),("WARRIOR2","bis_fury",'30303213102-050530035122100231',"fury")):
    make(n,"ClassWarrior","RaceOrc","dpsWarrior",{"classOptions":dict(queueDelay=250,startingRage=50,useBattleShout=True,defaultStance="WarriorStanceBerserker",stanceSnapshot=True)},"warrior/dps/gear_sets/"+g+".gear.json",t,J("warrior/dps/apls/"+a+".apl.json"),warr(a=="arms"),rb,might,rd,dist=25,prof=("Engineering","Blacksmithing"))
mr=dict(prayerOfSpirit=True,arcaneIntellect=True,markOfTheWild=True,powerWordFortitude=True,moonkinAura=True)
for n,g,t,a,im in (("MAGE1","raidArcane",'050205223101311531-5500003-003',"arcane","ScrollOfImbuePrecision"),("MAGE2","raidFire",'0502052001001-55500001230133031-003',"deepFire","ScrollOfImbueGreaterFlame"),("MAGE3","raidFrost",'203205-3-053500031121331251',"frost","ScrollOfImbueGreaterFrost")):
    make(n,"ClassMage","RaceTroll","mage",{"classOptions":{"defaultMageArmor":"MageArmorMageArmor"}},"mage/dps/gear_sets/"+g+".gear.json",t,J("mage/dps/apls/"+a+".apl.json"),
     cons("FlaskOfSupremePower","LobsterStew",["GreaterArcaneElixir","ElixirOfTheWhale","GreaterMagebloodElixir","ElixirOfThePhalanx"],["ScrollOfCatFamiliar"],mhImbueId="WizardOil",explosiveId="ScrollOfGreaterCryoblast",mhWeaponImbueId=im,resourcePotId="MajorManaPotion"),
     mr,{**kings,"greaterBlessingOfWisdom":1},dict(curseOfElements=True,judgementOfWisdom=True),dict(manaSpringTotem=2,manaTideTotems=1,darkInspiration=5),dist=20,prof=("Engineering","Tailoring"),channelClipDelayMs=100,channelClipDelayMaxMs=250)
U=W+"ui/specs/"
paths={n:O+n+".json" for n in "ROGUE1 ROGUE2 ROGUE3 WARRIOR1 WARRIOR2 MAGE1 MAGE2 MAGE3".split()}
paths.update(HUNTER1=U+"hunter/dps/builds/bm.siml",HUNTER2=U+"hunter/dps/builds/mm.siml",HUNTER3=U+"hunter/dps/builds/sv.siml",
 PALADIN3=U+"paladin/retribution/builds/fbp.siml",DRUID2=U+"druid/feralcat/fbp.siml",PRIEST3=U+"priest/dps/defaults.siml",SHAMAN1=U+"shaman/elemental/defaults.siml",SHAMAN2=U+"shaman/enhancement/defaults.siml",
 WARLOCK1=U+"warlock/dps/builds/aff_wrack.build.json",WARLOCK2=U+"warlock/dps/builds/demo_shadow_brand.build.json",WARLOCK3=U+"warlock/dps/builds/destro.build.json",DRUID1=U+"druid/balance/defaults.siml")
# The simulator's page builds these two in the browser.
ret=U+"paladin/retribution/builds/"
Path(paths["PALADIN3"]).write_text(open(ret+"unsealed_wrath.siml").read().replace('use "../buffs.siml"','use "../buffs.siml"\nuse "../apls/default.apl.siml"'))
Path(paths["DRUID2"]).write_text('''siml 1
spec feral_cat_druid
talents "050021-53200032123012125001-055"
use "gear_sets/phase_1.gear.siml"
use "apls/adaptive.apl.siml"

settings:
  name "Player"
  race night_elf
  profession1 engineering
  profession2 enchanting
  reaction_time 150ms 350ms
  distance_from_target 25
  assume_bleed_active

consumables:
  flask flask_of_natural_aggression
  food swiftstrike_steak
  conjured demonic_rune
  mh_imbue dense_weightstone
  extra juju_might, ground_scorpok_assay, juju_power, dragonbreath_chili
  elixir elixir_of_the_mongoose, greater_mageblood_elixir, elixir_of_minor_force
  resource_pot major_mana_potion
  offensive_pot mighty_rage_potion

buffs:
  greater_blessing_of_kings
  greater_blessing_of_might 1

raid_buffs:
  strength_of_earth_totem 1
  grace_of_air_totem 1
  battle_shout 1
  arcane_intellect
  prayer_of_spirit
  mark_of_the_wild
  power_word_fortitude
  windfury_totem

debuffs: judgement_of_wisdom, sunder_armor, gift_of_arthas, vindication
''')

NUMBER=dict(WARRIOR=1,PALADIN=2,HUNTER=3,ROGUE=4,PRIEST=5,SHAMAN=7,MAGE=8,WARLOCK=9,DRUID=11)
LONG=1800000  # a cooldown of half an hour is not there for every boss
effects=json.load(open(W+"assets/database/tooltips.json"))["items"]
trinkets=[]
for line in (T.parent/"ForeverBiSPlanner"/"ItemData.lua").read_text().split("\n"):
    f=line.split("\t")
    if len(f)>12 and f[3]=="Trinket" and f[12] and (e:=effects.get(f[0],{}).get("e")) and not any(len(x)>2 and x[2]>=LONG for x in e): trinkets.append((int(f[0]),f[7]))
def run(jobs):
    file=Path(O+"jobs.json"); file.write_text(json.dumps(jobs)); base,out={},{}
    for line in subprocess.run([W+"wowsimcli","fbp",str(file)],capture_output=True,text=True,check=True).stdout.split("\n"):
        f=line.split("\t")
        if f[0]=="DPS": out[f[1],int(f[2])]=float(f[4])
    return {k:n-out[k[0],0] for k,n in out.items() if k[1]}
def able(classes,spec): return not classes or str(NUMBER[spec[:-1]]) in re.findall(r"\d+",classes)
def jobs(n,wanted): return [dict(Spec=s,Path=p,Iterations=n,Items=[0]+[i for i,c in trinkets if able(c,s) and wanted(s,i)]) for s,p in paths.items()]
rough=run(jobs(300,lambda s,i:True))
exact=run(jobs(N,lambda s,i:abs(rough.get((s,i),0))>0.4))
out={}
for (s,i),n in sorted(exact.items(),key=lambda x:(x[0][1],x[0][0])):
    if n>=0.5: out.setdefault(str(i),{})[s]=round(n,1)
(T/"trinket_dps.json").write_text("{\n"+",\n".join(f'"{i}": {json.dumps(d)}' for i,d in out.items())+"\n}\n")
print(len(out),"trinkets with an effect worth something")
