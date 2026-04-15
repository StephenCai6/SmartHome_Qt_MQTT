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
        self.devices = {}
        self.energy_accumulator = {}
        
        self.load_devices_from_db()
        
    def load_devices_from_db(self):
        try:
            import sqlite3
            db_path = "../database.db"
            conn = sqlite3.connect(db_path)
            cursor = conn.cursor()
            
            cursor.execute("SELECT deviceId, alias, type, setting, sceneId FROM devices")
            rows = cursor.fetchall()
            
            for row in rows:
                device_id, alias, dev_type, setting, scene_id = row
                try:
                    if isinstance(setting, str):
                        setting = json.loads(setting.replace("b'", "").replace("'", ""))
                    elif isinstance(setting, bytes):
                        setting = json.loads(setting.decode('utf-8'))
                except:
                    setting = {}
                
                device_key = f"{scene_id}/{device_id}"
                self.devices[device_key] = {
                    "device_id": device_id,
                    "alias": alias,
                    "type": dev_type,
                    "scene_id": scene_id,
                    "state": setting
                }
                
                if dev_type == "Plug" and setting.get("power") == 1:
                    self.energy_accumulator[device_key] = setting.get("todayEnergy", 0.0)
            
            conn.close()
            print(f"已加载 {len(self.devices)} 个设备")
        except Exception as e:
            print(f"加载设备失败: {e}")
            self.load_default_devices()
    
    def load_default_devices(self):
        default_devices = [
            {"device_id": "living_ac01", "type": "AC", "scene_id": "living", "state": {"power": 1, "temp": 26, "mode": 0, "fan": 0}},
            {"device_id": "living_light01", "type": "Light", "scene_id": "living", "state": {"power": 1, "brightness": 80, "mode": 0}},
            {"device_id": "living_curtain01", "type": "Curtain", "scene_id": "living", "state": {"power": 1, "position": 50}},
            {"device_id": "bedroom_ac01", "type": "AC", "scene_id": "bedroom", "state": {"power": 1, "temp": 25, "mode": 1, "fan": 1}},
            {"device_id": "bedroom_light01", "type": "Light", "scene_id": "bedroom", "state": {"power": 1, "brightness": 60, "mode": 2}},
            {"device_id": "bedroom_curtain01", "type": "Curtain", "scene_id": "bedroom", "state": {"power": 1, "position": 80}},
            {"device_id": "bedroom_socket01", "type": "Plug", "scene_id": "bedroom", "state": {"power": 1, "currentPower": 150, "todayEnergy": 0.0}},
        ]
        for dev in default_devices:
            key = f"{dev['scene_id']}/{dev['device_id']}"
            self.devices[key] = dev
            if dev["type"] == "Plug" and dev["state"].get("power") == 1:
                self.energy_accumulator[key] = dev["state"].get("todayEnergy", 0.0)
    
    def connect(self):
        self.client = mqtt.Client()
        self.client.username_pw_set(self.mqtt_config["username"], self.mqtt_config["password"])
        
        self.client.on_connect = self.on_connect
        self.client.on_disconnect = self.on_disconnect
        
        try:
            self.client.connect(self.mqtt_config["broker"], self.mqtt_config["port"], 60)
            self.client.loop_start()
        except Exception as e:
            print(f"MQTT连接失败: {e}")
    
    def on_connect(self, client, userdata, flags, rc):
        if rc == 0:
            print(f"✓ MQTT连接成功 - Broker: {self.mqtt_config['broker']}:{self.mqtt_config['port']}")
        else:
            print(f"✗ MQTT连接失败 - 错误码: {rc}")
    
    def on_disconnect(self, client, userdata, rc):
        print(f"⚠ MQTT断开连接 - 错误码: {rc}, 正在重连...")
        time.sleep(5)
        self.connect()
    
    def publish(self, topic, payload):
        if self.client and self.client.is_connected():
            result = self.client.publish(topic, json.dumps(payload))
            if result.rc == mqtt.MQTT_ERR_SUCCESS:
                return True
        return False
    
    def generate_random_change(self, device_key, device):
        if not self.simulation_config.get("enable_random", True):
            return None
        
        dev_type = device["type"]
        state = device["state"]
        props_config = self.simulation_config["properties"].get(dev_type, {})
        
        changes = {}
        
        for prop, config in props_config.items():
            if prop not in state:
                continue
            
            prob = config.get("change_probability", 0.2)
            if random.random() > prob:
                continue
            
            if prop == "temp":
                current = state.get("temp", 26)
                new_temp = current + random.choice([-1, 0, 1])
                new_temp = max(config["min"], min(config["max"], new_temp))
                if new_temp != current:
                    changes["temp"] = new_temp
            
            elif prop == "fan":
                fan_values = config.get("values", ["low", "mid", "high", "auto"])
                changes["fan"] = random.choice(fan_values)
            
            elif prop == "brightness":
                current = state.get("brightness", 50)
                delta = random.choice([-20, -10, 10, 20, 0])
                new_brightness = max(0, min(100, current + delta))
                if new_brightness != current:
                    changes["brightness"] = new_brightness
            
            elif prop == "position":
                current = state.get("position", 50)
                delta = random.choice([-15, -10, 10, 15, 0])
                new_pos = max(0, min(100, current + delta))
                if new_pos != current:
                    changes["position"] = new_pos
            
            elif prop == "currentPower":
                power_min = config.get("min", 0)
                power_max = config.get("max", 2000)
                if state.get("power") == 1:
                    new_power = random.randint(power_min, power_max)
                    changes["currentPower"] = new_power
        
        return changes if changes else None
    
    def update_energy(self, device_key, device):
        if device["type"] != "Plug" or device["state"].get("power") != 1:
            return None
        
        current_power = device["state"].get("currentPower", 0)
        if current_power > 0:
            if device_key not in self.energy_accumulator:
                self.energy_accumulator[device_key] = device["state"].get("todayEnergy", 0.0)
            
            addition = current_power / 3600000.0 * self.simulation_config.get("interval", 3)
            self.energy_accumulator[device_key] += addition
            new_energy = round(self.energy_accumulator[device_key], 6)
            device["state"]["todayEnergy"] = new_energy
            return {"todayEnergy": new_energy}
        return None
    
    def simulate(self):
        user_id = self.user_config["userId"]
        
        for scene in self.user_config["scenes"]:
            scene_id = scene["sceneId"]
            
            prefix = f"{user_id}/{scene_id}"
            
            for device_key, device in self.devices.items():
                if not device_key.startswith(scene_id):
                    continue
                
                device_id = device["device_id"]
                
                changes = self.generate_random_change(device_key, device)
                
                energy_change = None
                if device["type"] == "Plug":
                    energy_change = self.update_energy(device_key, device)
                
                all_changes = {}
                if changes:
                    all_changes.update(changes)
                    for k, v in changes.items():
                        device["state"][k] = v
                
                if energy_change:
                    all_changes.update(energy_change)
                
                if all_changes:
                    topic = f"{prefix}/{device_id}/status"
                    if self.publish(topic, all_changes):
                        print(f"[{datetime.now().strftime('%H:%M:%S')}] {device['alias']}: {all_changes}")
    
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