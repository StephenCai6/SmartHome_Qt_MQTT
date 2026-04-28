import json
import random
import time
from datetime import datetime
import paho.mqtt.client as mqtt


class MqttSimulator:
    def __init__(self, config_path="config.json"):
        with open(config_path, "r", encoding="utf-8") as f:
            self.config = json.load(f)
        
        self.mqtt_config = self.config["mqtt"]
        self.user_config = self.config["user"]
        self.simulation_config = self.config["simulation"]
        
        self.client = None
        self.connected = False
        self.devices = {}
        
        self.load_devices_from_db()
        
    def load_devices_from_db(self):
        try:
            import sqlite3
            db_path = "../database.db"
            conn = sqlite3.connect(db_path)
            cursor = conn.cursor()
            
            cursor.execute("SELECT deviceId, alias, type, setting, sceneId, userId FROM devices")
            rows = cursor.fetchall()
            
            for row in rows:
                device_id, alias, dev_type, setting, scene_id, user_id = row
                if user_id != self.user_config.get("userId"):
                    continue
                try:
                    if isinstance(setting, str):
                        setting = json.loads(setting.replace("b'", "").replace("'", ""))
                    elif isinstance(setting, bytes):
                        setting = json.loads(setting.decode('utf-8'))
                except:
                    setting = {}
                
                # 转换数值类型
                if "temp" in setting and isinstance(setting["temp"], str):
                    setting["temp"] = int(setting["temp"])
                if "brightness" in setting:
                    setting["brightness"] = int(setting["brightness"])
                    # 灯开着时亮度不能为0
                    if setting["brightness"] == 0 and setting.get("power") == 1:
                        setting["brightness"] = 25
                if "position" in setting:
                    setting["position"] = int(setting["position"])
                if "power" in setting:
                    setting["power"] = int(setting["power"])
                if "fan" in setting and isinstance(setting["fan"], str):
                    fan_map = {"low": 0, "mid": 1, "high": 2, "auto": 3}
                    setting["fan"] = fan_map.get(setting["fan"], 0)
                if "mode" in setting:
                    setting["mode"] = int(setting["mode"])
                if "currentPower" in setting:
                    setting["currentPower"] = int(setting["currentPower"])
                
                scene_parts = scene_id.split("_")
                scene_alias = scene_parts[-1]  # 从 sceneId 提取 alias，如 bedroom
                home_alias = scene_parts[1] if len(scene_parts) >= 2 else None
                device_key = f"{scene_alias}/{device_id}"
                self.devices[device_key] = {
                    "user_id": user_id,
                    "home_alias": home_alias,
                    "scene_alias": scene_alias,
                    "device_id": device_id,
                    "alias": alias,
                    "type": dev_type,
                    "scene_id": scene_id,
                    "state": setting
                }
                
                print(f"加载设备: {alias} (ID: {device_id}, 类型: {dev_type}, 场景: {scene_id})")
            
            conn.close()
            print(f"已加载 {len(self.devices)} 个设备")
        except Exception as e:
            print(f"加载设备失败: {e}")
            self.load_default_devices()
    
    def load_default_devices(self):
        default_devices = [
            {"device_id": "1001_home_living_ac01", "type": "AC", "scene_alias": "living", "state": {"power": 1, "temp": 26, "mode": 0, "fan": 0}, "alias": "客厅空调"},
            {"device_id": "1001_home_living_light01", "type": "Light", "scene_alias": "living", "state": {"power": 1, "brightness": 80, "mode": 0}, "alias": "客厅主灯"},
            {"device_id": "1001_home_living_curtain01", "type": "Curtain", "scene_alias": "living", "state": {"power": 1, "position": 50}, "alias": "客厅窗帘"},
            {"device_id": "1001_home_bedroom_ac01", "type": "AC", "scene_alias": "bedroom", "state": {"power": 1, "temp": 25, "mode": 1, "fan": 1}, "alias": "卧室空调"},
            {"device_id": "1001_home_bedroom_light01", "type": "Light", "scene_alias": "bedroom", "state": {"power": 1, "brightness": 60, "mode": 2}, "alias": "卧室灯"},
            {"device_id": "1001_home_bedroom_curtain01", "type": "Curtain", "scene_alias": "bedroom", "state": {"power": 1, "position": 80}, "alias": "卧室窗帘"},
            {"device_id": "1001_home_bedroom_plug01", "type": "Plug", "scene_alias": "bedroom", "state": {"power": 1, "currentPower": 150}, "alias": "卧室插座"},
            {"device_id": "1001_home_living_plug01", "type": "Plug", "scene_alias": "living", "state": {"power": 0, "currentPower": 0}, "alias": "客厅插座"},
        ]
        for dev in default_devices:
            device_id = dev["device_id"]
            scene_alias = dev["scene_alias"]
            key = f"{scene_alias}/{device_id}"
            self.devices[key] = dev
    
    def connect(self):
        try:
            self.client = mqtt.Client(callback_api_version=mqtt.CallbackAPIVersion.VERSION2)
        except Exception:
            self.client = mqtt.Client()
        self.client.username_pw_set(self.mqtt_config["username"], self.mqtt_config["password"])
        
        self.client.on_connect = self.on_connect
        self.client.on_disconnect = self.on_disconnect
        self.client.on_message = self.on_message
        self.client.on_log = self.on_log
        
        try:
            self.client.connect(self.mqtt_config["broker"], self.mqtt_config["port"], 60)
            self.client.loop_start()
        except Exception as e:
            print(f"MQTT连接失败: {e}")
    
    def on_connect(self, client, userdata, flags, rc, properties=None):
        try:
            rc_int = int(rc)
        except Exception:
            rc_int = int(getattr(rc, "value", 1))

        if rc_int == 0:
            self.connected = True
            print(f"✓ MQTT连接成功 - Broker: {self.mqtt_config['broker']}:{self.mqtt_config['port']}")
            # EMQX 当前 ACL 不允许订阅 +/#，因此只订阅配置中的用户 Topic
            user_ids = self.user_config.get("subscribeUserIds") or [self.user_config["userId"]]
            for user_id in user_ids:
                topic = f"{user_id}/#"
                client.subscribe(topic, qos=1)
                print(f"  订阅: {topic}")
        else:
            self.connected = False
            print(f"✗ MQTT连接失败 - 错误码: {rc_int}")

    def on_log(self, client, userdata, level, buf):
        if level in (mqtt.MQTT_LOG_ERR, mqtt.MQTT_LOG_WARNING):
            print(f"[MQTT] {buf}")
    
    def on_message(self, client, userdata, msg):
        try:
            topic = msg.topic
            payload = msg.payload.decode('utf-8')
            
            # 解析topic: userId/homeAlias/sceneAlias/deviceId/property
            parts = topic.split("/")
            if len(parts) >= 5:
                user_id = parts[0]
                home_alias = parts[1]
                scene_alias = parts[2]
                device_id = parts[3]
                property_name = parts[4]
            else:
                return

            if property_name in ("status", "ack"):
                return

            print(f"收到 <- Topic: {topic}, Payload: {payload}")

            def parse_value(raw: str):
                raw = raw.strip()
                if not raw:
                    return raw
                if raw.startswith("{") and raw.endswith("}"):
                    try:
                        return json.loads(raw)
                    except Exception:
                        return raw
                try:
                    return int(raw)
                except ValueError:
                    try:
                        return float(raw)
                    except ValueError:
                        return raw

            device_key = f"{scene_alias}/{device_id}"
            if device_key not in self.devices:
                self.devices[device_key] = {
                    "user_id": user_id,
                    "home_alias": home_alias,
                    "scene_alias": scene_alias,
                    "device_id": device_id,
                    "alias": device_id,
                    "type": "Unknown",
                    "scene_id": scene_alias,
                    "state": {}
                }

            device = self.devices[device_key]
            device["user_id"] = user_id
            device["home_alias"] = home_alias
            device["scene_alias"] = scene_alias
            value = parse_value(payload)

            if property_name == "meta":
                if isinstance(value, dict):
                    if "alias" in value:
                        device["alias"] = str(value["alias"])
                    if "type" in value:
                        device["type"] = str(value["type"])
                    if "location" in value:
                        device["location"] = str(value["location"])
                    if "setting" in value and isinstance(value["setting"], dict):
                        device["state"].update(value["setting"])
                print(f"  更新设备信息: {device.get('alias', device_id)} ({device.get('type')})")
                ack_topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/ack"
                self.publish(ack_topic, {"ok": True, "type": "ack", "op": "meta", "ts": int(time.time())}, note="meta-ack")
                presence_topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/presence"
                self.publish(presence_topic, {"status": "online", "ts": int(time.time())}, note="meta-presence")
                if device.get("state"):
                    status_topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/status"
                    self.publish(status_topic, dict(device["state"]), note="meta-status")
                return

            if property_name == "presence":
                status = None
                if isinstance(value, dict):
                    status = value.get("status")
                if status is None:
                    status = str(value)
                device["state"]["presence"] = status
                print(f"  设备在线状态: {device.get('alias', device_id)} -> {status}")
                ack_topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/ack"
                self.publish(ack_topic, {"ok": True, "type": "ack", "op": "presence", "status": status, "ts": int(time.time())}, note="presence-ack")
                return

            if isinstance(value, dict) and value.get("type") == "cmd":
                cmd_prop = value.get("property", property_name)
                cmd_val = value.get("value")
                property_name = str(cmd_prop)
                value = cmd_val

            if property_name == "status" and isinstance(value, dict):
                device["state"].update(value)
                ack_value = dict(value)
                status_payload = dict(value)
            else:
                device["state"][property_name] = value
                ack_value = value
                status_payload = {property_name: value}

            print(f"  更新设备状态: {device.get('alias', device_id)} -> {property_name}={value}")

            ack_topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/ack"
            self.publish(ack_topic, {
                "ok": True,
                "type": "ack",
                "property": property_name,
                "value": ack_value,
                "ts": int(time.time())
            }, note=f"{property_name}-ack")

            status_topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/status"
            self.publish(status_topic, status_payload, note=f"{property_name}-status")
        except Exception as e:
            print(f"解析消息失败: {e}")
    
    def on_disconnect(self, client, userdata, rc, *args):
        reason = rc
        if args:
            reason = args[0]
        try:
            rc_int = int(reason)
        except Exception:
            rc_int = int(getattr(reason, "value", 0))

        print(f"⚠ MQTT断开连接 - 错误码: {rc_int}, 正在重连...")
        self.connected = False
        time.sleep(5)
        self.connect()
    
    def publish(self, topic, payload, note=""):
        if self.client and self.client.is_connected():
            result = self.client.publish(topic, json.dumps(payload, ensure_ascii=False), qos=1, retain=False)
            if result.rc == mqtt.MQTT_ERR_SUCCESS:
                suffix = f" [{note}]" if note else ""
                print(f"发布 -> Topic: {topic}, Payload: {payload}{suffix}")
                return True
            suffix = f" [{note}]" if note else ""
            print(f"发布失败 -> Topic: {topic}, rc={result.rc}{suffix}")
            return False
        suffix = f" [{note}]" if note else ""
        print(f"发布失败 -> Topic: {topic}, 客户端未连接{suffix}")
        return False
    
    def generate_random_change(self, device_key, device):
        if not self.simulation_config.get("enable_random", True):
            return None
        
        dev_type = device["type"]
        state = device["state"]
        props_config = self.simulation_config["properties"].get(dev_type, {})
        
        # 约束：离线/未开机的设备不模拟
        if state.get("presence") == "offline":
            return None
        if state.get("power", 0) == 0:
            return None
        
        changes = {}
        
        for prop, config in props_config.items():
            # 该属性不存在于当前设备状态中，跳过
            if prop not in state:
                continue
            
            prob = config.get("change_probability", 0.2)
            if random.random() > prob:
                continue
            
            # 约束：灯亮度只有五档，开机时不能为0
            if dev_type == "Light" and prop == "brightness":
                current = state.get("brightness", 100)
                # 初始值检查：如果亮度为0，设为60
                if current == 0:
                    current = 60
                levels = config.get("levels", [20, 40, 60, 80, 100])
                # 确保当前值在levels中
                if current not in levels:
                    current = levels[2]  # 默认60
                idx = levels.index(current)
                delta = random.choice([-1, -1, 0, 0, 1, 1])
                new_idx = max(0, min(len(levels)-1, idx + delta))
                new_brightness = levels[new_idx]
                if new_brightness != current:
                    changes["brightness"] = new_brightness
                continue
            
            # 约束：空调mode=auto(3)不能调温度和风速，mode=dry(2)不能调温度
            if dev_type == "AC":
                current_mode = state.get("mode", 0)
                if current_mode == 3 and (prop == "temp" or prop == "fan"):
                    continue
                if current_mode == 2 and prop == "temp":
                    continue
            
            if prop == "temp":
                current = state.get("temp", 26)
                # 约束：温度只能在16-30之间
                new_temp = current + random.choice([-1, 0, 1])
                new_temp = max(config["min"], min(config["max"], new_temp))
                if new_temp != current:
                    changes["temp"] = new_temp
            
            elif prop == "fan":
                fan_values = config.get("values", [0, 1, 2, 3])
                changes["fan"] = random.choice(fan_values)
            
            elif prop == "mode":
                current_mode_val = state.get("mode", 0)
                mode_values = config.get("values", [0, 1, 2, 3])
                # 避免切换到相同模式
                available_modes = [m for m in mode_values if m != current_mode_val]
                if available_modes:
                    changes["mode"] = random.choice(available_modes)
            
            elif prop == "position":
                current = state.get("position", 50)
                delta = random.choice([-15, -10, 10, 15, 0])
                new_pos = max(0, min(100, current + delta))
                if new_pos != current:
                    changes["position"] = new_pos
            
            elif prop == "currentPower":
                power_min = config.get("min", 0)
                power_max = config.get("max", 2000)
                new_power = random.randint(power_min, power_max)
                changes["currentPower"] = new_power
        
        return changes if changes else None
    
    def simulate(self):
        if not self.connected or not self.client or not self.client.is_connected():
            return

        fallback_user_id = self.user_config.get("userId")
        fallback_home_alias = None
        homes = self.user_config.get("homes", [])
        if homes:
            fallback_home_alias = homes[0].get("homeAlias", homes[0].get("homeId"))

        for device_key, device in self.devices.items():
            device_id = device.get("device_id")
            user_id = device.get("user_id") or fallback_user_id
            home_alias = device.get("home_alias") or fallback_home_alias
            scene_alias = device.get("scene_alias") or device_key.split("/")[0]
            if not user_id or not home_alias or not scene_alias or not device_id:
                continue

            changes = self.generate_random_change(device_key, device)
            if not changes:
                continue

            for k, v in changes.items():
                device["state"][k] = v

            topic = f"{user_id}/{home_alias}/{scene_alias}/{device_id}/status"
            device_name = device.get("alias") or device.get("device_id", "未知设备")
            print(f"发布 -> Topic: {topic}, Payload: {changes}")
            if self.publish(topic, changes):
                print(f"  ✓ 发送成功: {device_name}")
    
    def run(self):
        self.connect()
        
        print("\n" + "="*50)
        print("  智能家居模拟器已启动")
        print(f"  模拟间隔: {self.simulation_config.get('interval', 3)}秒")
        print(f"  设备数量: {len(self.devices)}")
        print("  按 Ctrl+C 停止")
        print("="*50 + "\n")
        
        try:
            while True:
                self.simulate()
                time.sleep(self.simulation_config.get("interval", 3))
        except KeyboardInterrupt:
            print("\n模拟器已停止")
            if self.client:
                self.client.loop_stop()
                self.client.disconnect()


if __name__ == "__main__":
    simulator = MqttSimulator()
    simulator.run()
