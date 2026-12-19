from pathlib import Path
import csv,json
folder=Path('FilmShelf')
def opts(values,default):return dict(type='string',enum=values,default=default)
def num(a,b,step=1):return dict(type='integer' if step==1 else 'number',minimum=a,maximum=b,multipleOf=step,default=0)
def string(n):return dict(type='string',maxLength=n)
sims=['Provia','Velvia','Astia','Classic Chrome','Reala Ace','PRO Neg. Hi','PRO Neg. Std','Classic Negative','Nostalgic Neg.','Eterna','Eterna Bleach Bypass','Acros','Acros+Y','Acros+R','Acros+G','Monochrome','Monochrome+Y','Monochrome+R','Monochrome+G','Sepia']
white=['Auto','Auto White Priority','Auto Ambience Priority','Daylight','Shade','Fluorescent 1','Fluorescent 2','Fluorescent 3','Incandescent','Underwater']
props=dict(name=dict(type='string',minLength=1,maxLength=80,pattern=r'\S'),filmSimulation=opts(sims,'Provia'),dynamicRange=opts(['Auto','DR100','DR200','DR400'],'DR100'),whiteBalance=dict(anyOf=[opts(white,'Auto'),dict(type='string',pattern='^([2][5-9][0-9]{2}|[3-9][0-9]{3}|10000)K$')],default='Auto'),wbRed=num(-9,9),wbBlue=num(-9,9),grainEffect=opts(['Off','Weak, Small','Weak, Large','Strong, Small','Strong, Large'],'Off'),colorChromeEffect=opts(['Off','Weak','Strong'],'Off'),colorChromeFXBlue=opts(['Off','Weak','Strong'],'Off'),highlight=num(-2,4,.5),shadow=num(-2,4,.5),color=num(-4,4),sharpness=num(-4,4),noiseReduction=num(-4,4),clarity=num(-5,5),iso=string(120),exposureCompensation=string(120),notes=string(2000),source=dict(type='string',maxLength=2048,pattern=r'^https://[^\s]+$'))
schema={'$schema':'https://json-schema.org/draft/2020-12/schema','title':'FilmShelf recipe v1','oneOf':[{'$ref':'#/$defs/recipe'},{'type':'array','items':{'$ref':'#/$defs/recipe'},'minItems':1,'maxItems':100}],'$defs':{'recipe':{'type':'object','additionalProperties':False,'required':['name'],'properties':props}}}
example=dict(name='Late Afternoon',filmSimulation='Classic Chrome',dynamicRange='DR200',whiteBalance='Daylight',wbRed=2,wbBlue=-4,grainEffect='Weak, Small',colorChromeEffect='Weak',colorChromeFXBlue='Off',highlight=-1,shadow=0.5,color=2,sharpness=-1,noiseReduction=-4,clarity=0,iso='Auto, minimum ISO 250',exposureCompensation='+1/3',notes='Try in warm afternoon light.')
for name,data in [('Recipe.schema',schema),('Example',example)]:
    (folder/(name+'.json')).write_text(json.dumps(data,indent=2,ensure_ascii=False)+'\n')
with (folder/'Example.csv').open('w',newline='') as out:
    w=csv.DictWriter(out,fieldnames=props)
    w.writeheader()
    w.writerow(example)
    w.writerow(dict(name='Quiet Streets',filmSimulation='Acros+R',shadow=1,noiseReduction=-3))
prompt="""Create an original Fujifilm X100VI still-photo recipe for the look I describe below. If I provide a recipe, transcribe its settings instead. Return only valid JSON, one flat object per recipe, or an array of up to 100 objects. No Markdown or explanation. Never invent a source. Use exact field names, spelling and capitalization. Put caveats or settings that cannot be represented in notes. Do not add keys.

name is required, 1–80 characters. Omitted fields use Provia, DR100, Auto white balance, zero shifts and tonal adjustments, and effects Off. D Range Priority is Off. Use numbers without a leading plus, never quoted numbers. Omit unknown optional text fields.
filmSimulation: """+' | '.join(sims)+"""
dynamicRange: Auto | DR100 | DR200 | DR400
whiteBalance: """+' | '.join(white)+""" | a temperature such as 5200K (2500K–10000K)
wbRed and wbBlue: integers from -9 to 9
grainEffect: Off | Weak, Small | Weak, Large | Strong, Small | Strong, Large
colorChromeEffect and colorChromeFXBlue: Off | Weak | Strong
highlight and shadow: -2 to 4, in steps of 0.5
color, sharpness and noiseReduction: integers from -4 to 4
clarity: integer from -5 to 5
iso and exposureCompensation: optional text, 120 characters each. These are manual shooting notes. DR200 needs ISO 250 or higher, DR400 needs ISO 500 or higher.
notes: optional text up to 2000 characters
source: optional public HTTPS URL up to 2048 characters

Example format
"""+json.dumps(example,indent=2)+"""

My desired look or source recipe
"""
(folder/'AI-Prompt.txt').write_text(prompt)
