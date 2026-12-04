def L(h):
    h=h.lstrip('#'); r,g,b=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    f=lambda c: c/12.92 if c<=0.03928 else ((c+0.055)/1.055)**2.4
    return 0.2126*f(r)+0.7152*f(g)+0.0722*f(b)
def cr(a,b):
    x,y=sorted([L(a),L(b)],reverse=True); return round((x+0.05)/(y+0.05),2)
W='#FFFFFF'; G='#F2F2F7'; D='#1C1C1E'; K='#000000'; DI='#14110D'
pal={
 # role: (light, lightHC, dark, darkHC)
 'Brand':('#2563EB','#1A4BB8','#6E9BF5','#9DBDF8'),
 'Good':('#267F36','#1C5D28','#5BD171','#8FE3A0'),
 'Warn':('#B84A0E','#8C3607','#FF9F50','#FFC08A'),
 'Kid귤':('#C2410C','#9A330A','#FFA15C','#FFC596'),
 'Kid바다':('#0F7670','#0A5A55','#4FD1C5','#8BE3DA'),
 'Kid포도':('#7C3AED','#5B21B6','#BFA2FA','#D8C8FC'),
 'Kid딸기':('#C0266D','#961C54','#F78BB8','#FAB6D3'),
 'Kid풀잎':('#3F7A1A','#2F5C13','#9BD66B','#BFE6A0'),
 'Kid해바라기':('#8A6100','#6B4B00','#F2C14E','#F7D88A'),
}
for k,(l,lh,d,dh) in pal.items():
    on_l='#FFFFFF'; on_d='#14110D'
    print(f"{k:8} L:white {cr(l,W)} grp {cr(l,G)} | LHC {cr(lh,W)} | D:onDark {cr(d,on_d)} bgD {cr(d,D)} blk {cr(d,K)} | DHC on {cr(dh,on_d)} bg {cr(dh,D)}")
