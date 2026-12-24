# 홍보 주간 할인: Plus 평생 이용권을 지금부터 끝 날까지 내리고, 끝 날 다음 날 원래 가격으로 돌린다.
# 먼저: . ~/Documents/workspace/fastlane-shared/asc.env; export ASC_KEY_ID ASC_ISSUER_ID
# 쓰는 법: python3 scripts/promo-price.py <iapId> <끝난 뒤 원래 가격으로 돌아오는 날 YYYY-MM-DD> <할인율 0.8> [--from 시작 날 YYYY-MM-DD] [--apply]
import os, json, time, base64, subprocess, urllib.request, urllib.error, sys
iap,back,rate=sys.argv[1],sys.argv[2],float(sys.argv[3]); apply="--apply" in sys.argv
begin=sys.argv[sys.argv.index("--from")+1] if "--from" in sys.argv else None  # 없으면 지금부터
sys.argv=[sys.argv[0],"/dev/null"]
kid, iss = os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"]
key = os.path.expanduser(f"~/.appstoreconnect/private_keys/AuthKey_{kid}.p8")
b64 = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=")
def token():
    h = b64(json.dumps({"alg":"ES256","kid":kid,"typ":"JWT"}).encode())
    p = b64(json.dumps({"iss":iss,"exp":int(time.time())+1000,"aud":"appstoreconnect-v1"}).encode())
    der = subprocess.run(["openssl","dgst","-sha256","-sign",key], input=h+b"."+p, capture_output=True).stdout
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7f)
    rl = der[i+1]; r = der[i+2:i+2+rl]; j = i+2+rl; sl = der[j+1]; s = der[j+2:j+2+sl]
    fix = lambda x: x.lstrip(b"\0").rjust(32, b"\0")
    return (h+b"."+p+b"."+b64(fix(r)+fix(s))).decode()
T = token()
def get(url):
    req = urllib.request.Request(url, headers={"Authorization":"Bearer "+T})
    return json.load(urllib.request.urlopen(req, timeout=60))
B="https://api.appstoreconnect.apple.com"
def g(u):
    for i in range(4):
        try: return get(u)
        except urllib.error.HTTPError as e: raise SystemExit(f"{e.code} {e.read().decode()[:500]}")
        except Exception: time.sleep(3)
    raise SystemExit("네트워크 실패")
sch=g(B+f"/v1/inAppPurchasePriceSchedules/{iap}?include=baseTerritory")
base=sch["data"]["relationships"]["baseTerritory"]["data"]["id"]
m=g(B+f"/v1/inAppPurchasePriceSchedules/{iap}/manualPrices?include=inAppPurchasePricePoint,territory&limit=50")
pts={x["id"]:x["attributes"] for x in m.get("included",[]) if x["type"]=="inAppPurchasePricePoints"}
cur={}
for x in m["data"]:
    a=x["attributes"]
    if a["startDate"] or a["endDate"]: raise SystemExit(f"이미 예약된 가격 변경이 있어 멈춤: {a}")
    pid=x["relationships"]["inAppPurchasePricePoint"]["data"]["id"]
    cur[x["relationships"]["territory"]["data"]["id"]]=(pid,float(pts[pid]["customerPrice"]))
inc=[];rel=[];n=0;plan={}
for terr,(pid,price) in cur.items():
    allp=[];u=B+f"/v2/inAppPurchases/{iap}/pricePoints?filter[territory]={terr}&limit=200&fields[inAppPurchasePricePoints]=customerPrice"
    while u:
        d=g(u);allp+=[(float(x["attributes"]["customerPrice"]),x["id"]) for x in d["data"]];u=d.get("links",{}).get("next")
    target=price*(1-rate)
    low=max([p for p in allp if 0<p[0]<=target*1.0001],key=lambda p:p[0])
    plan[terr]=(price,low[0])
    for point,start,end in ([(pid,None,begin)] if begin else [])+[(low[1],begin,back),(pid,back,None)]:
        n+=1;k=f"${{p{n}}}"
        inc.append({"type":"inAppPurchasePrices","id":k,"attributes":{"startDate":start,"endDate":end},"relationships":{"inAppPurchaseV2":{"data":{"type":"inAppPurchases","id":iap}},"inAppPurchasePricePoint":{"data":{"type":"inAppPurchasePricePoints","id":point}}}})
        rel.append({"type":"inAppPurchasePrices","id":k})
print("기준 지역",base,"|",{t:f"{a:g} → {b:g} ({(1-b/a)*100:.0f}% 할인) {begin or "지금"} 부터, {back} 에 {a:g} 로 복귀" for t,(a,b) in plan.items()})
if not apply: raise SystemExit(0)
body={"data":{"type":"inAppPurchasePriceSchedules","relationships":{"inAppPurchase":{"data":{"type":"inAppPurchases","id":iap}},"baseTerritory":{"data":{"type":"territories","id":base}},"manualPrices":{"data":rel}}},"included":inc}
req=urllib.request.Request(B+"/v1/inAppPurchasePriceSchedules",data=json.dumps(body).encode(),method="POST",headers={"Authorization":"Bearer "+T,"Content-Type":"application/json"})
try: urllib.request.urlopen(req,timeout=60); print("적용됨")
except urllib.error.HTTPError as e: raise SystemExit(f"실패 {e.code} {e.read().decode()[:800]}")
m=g(B+f"/v1/inAppPurchasePriceSchedules/{iap}/manualPrices?include=inAppPurchasePricePoint,territory&limit=50")
pts={x["id"]:x["attributes"] for x in m.get("included",[]) if x["type"]=="inAppPurchasePricePoints"}
for x in m["data"]: print("  확인:",x["relationships"]["territory"]["data"]["id"],x["attributes"]["startDate"],"~",x["attributes"]["endDate"],pts[x["relationships"]["inAppPurchasePricePoint"]["data"]["id"]]["customerPrice"])
