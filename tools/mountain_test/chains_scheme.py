from PIL import Image, ImageDraw, ImageFont, ImageEnhance
S=1400; P=40  # px per map, margin
src=Image.open('/tmp/claude-0/s/878708323845/scratchpad/s10/base_clean.png').convert('RGB')
# ortho covers grid -1.5625..101.5625 over 1800 px
k=1400/100; o=0
bg=src.crop((int(o),int(o),int(o+100*k),int(o+100*k))).resize((S,S))
pass
im=Image.new('RGB',(S+2*P,S+2*P+170),'white'); im.paste(bg,(P,P))
d=ImageDraw.Draw(im,'RGBA')
try:
    F=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',22); f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',19)
except: F=f=None
g=lambda x,y:(P+x/100*S,P+y/100*S)
SNOW=(245,250,255); ROCK=(120,110,105); GREEN=(70,150,60)
W={'s':34,'r':26,'g':20}
C={'s':SNOW,'r':ROCK,'g':GREEN}
chains=[
 # south, from the river out: green foothills, rocky, snow, the back snow
 ('g',[(37,68),(42,62),(48,64)]),('g',[(64,67),(69,63)]),('g',[(74,67),(80,64),(85,63)]),('g',[(90,80),(95,77),(99,79)]),
 ('r',[(39,77),(46,77),(53,78)]),('r',[(65,78),(72,79),(79,81)]),
 ('s',[(31,88),(38,88),(45,89)]),('s',[(50,90),(55,90),(59,91)]),('s',[(66,89),(71,89),(76,91)]),('s',[(84,90),(90,88),(96,85)]),
 ('s',[(31,96),(38,95),(45,96)]),('s',[(50,95),(55,96),(59,95)]),('s',[(65,95),(72,96),(78,95)]),('s',[(84,95),(92,96),(99,94)]),
 # north, the same from the river out
 ('g',[(33,41),(39,37),(45,39)]),('g',[(58,42),(63,39),(66,40)]),('g',[(77,41),(80,37)]),
 ('r',[(44,24),(50,22),(57,23)]),('r',[(67,23),(74,22),(82,24)]),
 ('s',[(44,12),(50,11),(57,13)]),('s',[(66,12),(73,11),(80,13),(87,12)]),
 ('s',[(44,4),(51,3),(58,5)]),('s',[(66,5),(74,3),(82,4),(90,3),(99,5)]),
 ('r',[(31,5),(36,4),(41,6)]),('r',[(31,19),(36,18),(41,19)]),
 # east ridge, broken by the river's gorge
 ('s',[(96,27),(97,35),(96,44)]),('s',[(97,58),(96,66),(97,73)]),
 ('r',[(92,34),(91,41)]),('r',[(91,60),(92,68)]),
]
for c,pts in chains:
    pp=[g(*p) for p in pts]
    d.line(pp,fill=C[c]+(235,),width=W[c],joint='curve')
    for p in pp: d.ellipse((p[0]-W[c]/2,p[1]-W[c]/2,p[0]+W[c]/2,p[1]+W[c]/2),fill=C[c]+(235,))
    if c=='s':
        d.line(pp,fill=(90,110,150,200),width=4)
# kept-clear places
keep=[(62,84,5.5,'наш аеродром'),(86,76,4.0,'транспортний'),(55,66,8.0,'столиця'),(34,58,6.0,'Гавань'),(91,29,4.5,'Кам. Зуб'),(40,12,3.5,'Цитадель'),(84,42,4.0,'Вовчий Яр'),(62,29,4.0,'завод'),(52,36,5.0,'Крота'),(72,36,5.0,'Вельс')]
for x,y,r,n in keep:
    a=g(x-r,y-r);b=g(x+r,y+r); d.ellipse(a+b,outline=(200,60,40,255),width=3)
    d.text(g(x,y+r+0.4),n,fill=(150,30,20),font=f,anchor='ma')
for x0,x1,n in [(46,49,'перевал'),(60.5,63.5,'перевал'),(79.5,82.5,'перевал')]:
    d.text(g((x0+x1)/2,99.3),n,fill=(150,30,20),font=f,anchor='mm')
d.text(g(62,8.2),'серпантин',fill=(150,30,20),font=f,anchor='mm')
d.text(g(14,50),'МОРЕ\n(без гір\nі без фону)',fill=(255,255,255),font=F,anchor='mm',align='center')
# legend
y=S+2*P+10
for i,(c,t) in enumerate([('s','високі хребти: сніг ЛИШЕ на верхівках'),('r','середні: скелясті, без снігу'),('g','передгір\'я ближче до ріки: зелені, низькі')]):
    yy=y+i*42; d.line([(P,yy+12),(P+70,yy+12)],fill=C[c],width=W[c]-6)
    if c=='s': d.line([(P,yy+12),(P+70,yy+12)],fill=(90,110,150),width=4)
    d.text((P+90,yy),t,fill=(20,20,20),font=F)
d.ellipse((P+20,y+128,P+50,y+158),outline=(200,60,40),width=3); d.text((P+90,y+128),'місця, які лишаються вільними (сюжет)',fill=(20,20,20),font=F)
d.rectangle((P,P,P+S,P+S),outline=(40,40,40),width=3)
d.text((P+S/2,8),'Карта 64 × 64 км, північ угорі',fill=(20,20,20),font=F,anchor='ma')
im.save('docs/mountains/chains_scheme.jpg',quality=90)
