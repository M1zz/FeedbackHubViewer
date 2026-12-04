def L(h):
    h=h.lstrip('#');c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    c=[x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
    return 0.2126*c[0]+0.7152*c[1]+0.0722*c[2]
def cr(a,b):
    a,b=L(a),L(b);return round((max(a,b)+0.05)/(min(a,b)+0.05),2)
P={'Ink':['#34347A','#232360','#A3A3F5','#C4C4FA'],
   'Pencil':['#AE540C','#813E09','#F28A2E','#F7A55C'],
   'Save':['#267F36','#1C5D28','#4CC764','#7ADB8C']}
On=['#FFFFFF','#FFFFFF','#14142B','#0A0A18']
bgs=[['#FFFFFF','#F2F2F7'],['#FFFFFF','#F2F2F7'],['#000000','#1C1C1E','#2C2C2E'],['#000000','#1C1C1E','#2C2C2E']]
for k,v in P.items():
    for i,m in enumerate(['light','lightHC','dark','darkHC']):
        print(k,m,v[i],'bg',[cr(v[i],b) for b in bgs[i]],'onFill',cr(v[i],On[i]))
