import websockets
import asyncio
import time
import hashlib
import hmac
import base64
from urllib.parse import quote
import json

appid = "17550210"
apiKey = "949e5fe64de6263da19692912357635c"

async def test_rtasr():
    ts = str(int(time.time()))
    baseString = appid + ts
    md5_str = hashlib.md5(baseString.encode()).hexdigest()
    hmac_sha1 = hmac.new(apiKey.encode(), md5_str.encode(), hashlib.sha1).digest()
    signa_raw = base64.b64encode(hmac_sha1).decode()
    signa_url = quote(signa_raw)

    url = f"wss://rtasr.xfyun.cn/v1/ws?appid={appid}&ts={ts}&signa={signa_url}"
    print("测试URL:", url)

    async with websockets.connect(url) as websocket:
        business_params = {
            "common": {"app_id": appid},
            "business": {
                "language": "zh_cn",
                "domain": "iat",
                "accent": "mandarin",
                "vad_eos": 3000
            },
            "data": {
                "status": 0,
                "format": "audio/L16;rate=16000",
                "encoding": "raw",
                "audio": ""
            }
        }
        await websocket.send(json.dumps(business_params))
        print("已发送业务参数...")

        try:
            response = await asyncio.wait_for(websocket.recv(), timeout=5)
            print("收到响应:", response)
        except asyncio.TimeoutError:
            print("超时，等待更多数据...")

asyncio.get_event_loop().run_until_complete(test_rtasr())