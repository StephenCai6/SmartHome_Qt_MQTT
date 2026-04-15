# 智能家居模拟器 (SmartHome Simulator)

用于模拟智能家居设备数据，发送到MQTT服务器，测试你的SmartHome Qt应用。

## 快速开始

### 1. 安装依赖

```bash
cd simulator
pip install -r requirements.txt
```

### 2. 配置说明 (config.json)

```json
{
    "mqtt": {
        "broker": "127.0.0.1",   // MQTT服务器地址
        "port": 1883,             // 端口
        "username": "Stephen",    // 用户名
        "password": "123456"      // 密码
    },
    "user": {
        "userId": "1001",         // 用户ID，必须与主项目一致
        "scenes": [
            {"sceneId": "living", "sceneName": "我的家"},
            {"sceneId": "bedroom", "sceneName": "卧室"}
        ]
    },
    "simulation": {
        "interval": 3,            // 数据更新间隔(秒)
        "enable_random": true,   // 启用随机变化
        "properties": {
            "AC": {
                "temp": {"min": 16, "max": 30, "change_probability": 0.3},
                "fan": {"values": ["low", "mid", "high", "auto"], "change_probability": 0.2}
            },
            "Light": {
                "brightness": {"min": 0, "max": 100, "change_probability": 0.25}
            },
            "Curtain": {
                "position": {"min": 0, "max": 100, "change_probability": 0.2}
            },
            "Plug": {
                "currentPower": {"min": 0, "max": 2000, "change_probability": 0.4}
            }
        }
    }
}
```

### 3. 运行模拟器

```bash
python main.py
```

### 4. 启动主程序

先启动MQTT服务器（如mosquitto），然后运行你的Qt主程序。

## 工作原理

1. 模拟器连接到MQTT服务器（用户名/密码与主项目一致）
2. 从数据库加载设备列表，或使用默认设备
3. 按设定间隔生成随机数据，发布到Topic：
   ```
   {userId}/{sceneId}/{deviceId}/status
   ```
   例如：`1001/living/living_ac01/status`

4. 主程序订阅 `{userId}/{sceneId}/#` 接收数据更新UI

## 模拟的设备属性

| 设备类型 | 属性 | 说明 |
|---------|------|------|
| AC (空调) | temp | 温度 16-30°C |
| AC | fan | 风速 low/mid/high/auto |
| Light (灯) | brightness | 亮度 0-100% |
| Curtain (窗帘) | position | 位置 0-100% |
| Plug (插座) | currentPower | 实时功率 0-2000W |
| Plug | todayEnergy | 累计电量 (kWh) |

## 注意事项

- 确保MQTT服务器已启动
- 确保主程序已订阅对应Topic
- 模拟器的userId必须与主项目登录用户一致