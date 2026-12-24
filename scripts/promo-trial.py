# 홍보 주간: 구독 상품에 "새 구독자 첫 달 무료" 를 끝 날까지 건다 (모든 나라).
# 먼저: . ~/Documents/workspace/fastlane-shared/asc.env; export ASC_KEY_ID ASC_ISSUER_ID
# 쓰는 법: python3 scripts/promo-trial.py <구독 id> <끝 날 YYYY-MM-DD> [--from 시작 날] [--apply]
import os, json, time, base64, subprocess, urllib.request, urllib.error, sys
sub, end = sys.argv[1], sys.argv[2]; apply = "--apply" in sys.argv
begin = sys.argv[sys.argv.index("--from")+1] if "--from" in sys.argv else None  # 없으면 지금부터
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
T = token(); B = "https://api.appstoreconnect.apple.com"
def call(method, u, body=None):
    for _ in range(4):
        try:
            req = urllib.request.Request(B+u, data=json.dumps(body).encode() if body else None, method=method,
                                         headers={"Authorization":"Bearer "+T,"Content-Type":"application/json"})
            return json.load(urllib.request.urlopen(req, timeout=60))
        except urllib.error.HTTPError as e: raise SystemExit(f"{method} {u} {e.code} {e.read().decode()[:600]}")
        except Exception: time.sleep(3)
    raise SystemExit("네트워크 실패")
def offers():
    out=[]; u=f"/v1/subscriptions/{sub}/introductoryOffers?limit=200"
    while u:
        d=call("GET",u); out+=d["data"]; n=d.get("links",{}).get("next"); u=n.replace(B,"") if n else None
    return out
s = call("GET", f"/v1/subscriptions/{sub}?fields[subscriptions]=productId,subscriptionPeriod,state")["data"]["attributes"]
have = offers()
print(s["productId"], s["subscriptionPeriod"], s["state"], "| 지금 걸린 첫 구독 혜택", len(have))
if have and "--force" not in sys.argv: raise SystemExit("이미 첫 구독 혜택이 있어 멈춤 (이어서 걸려면 --force)")
if not apply: raise SystemExit(0)
terr=[]; u="/v1/territories?limit=200"
while u:
    d=call("GET",u); terr+=[t["id"] for t in d["data"]]; n=d.get("links",{}).get("next"); u=n.replace(B,"") if n else None
ok=0; bad=[]
for t in terr:
    body={"data":{"type":"subscriptionIntroductoryOffers","attributes":{"offerMode":"FREE_TRIAL","duration":"ONE_MONTH","numberOfPeriods":1,"startDate":begin,"endDate":end},
          "relationships":{"subscription":{"data":{"type":"subscriptions","id":sub}},"territory":{"data":{"type":"territories","id":t}}}}}
    try: call("POST","/v1/subscriptionIntroductoryOffers",body); ok+=1
    except SystemExit as e: bad.append((t,str(e)[-200:]))
print("건 나라", ok, "/", len(terr), "| 실패", bad[:3])
kinds={}
for x in offers():
    a=x["attributes"]; k=(a["offerMode"],a["duration"],a["startDate"],a["endDate"]); kinds[k]=kinds.get(k,0)+1
print("확인:", kinds)
