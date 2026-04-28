import QtQuick
import Qt5Compat.GraphicalEffects

Rectangle {
    id: root
    width: parent.width
    height: 145 // 继续增加卡片高度，扩大上下留白
    readonly property bool wideMode: width >= 760
    
    // --- 数据属性 ---
    readonly property string rawCityName: {
        let _homeIndex = myMqtt.currentHomeIndex
        return myMqtt.getHomeCity()
    }
    readonly property int temperature: myMqtt.weatherTemp
    readonly property string weatherStatus: myMqtt.weatherStatus
    readonly property string weatherIcon: myMqtt.weatherIcon
    readonly property string rawDistrict: myMqtt.weatherDistrict
    readonly property string weatherKind: {
        let s = String(weatherStatus || "")
        if (s.indexOf("雨夹雪") !== -1) return "sleet"
        if (s.indexOf("晴间多云") !== -1 || s.indexOf("少云") !== -1) return "partly_cloudy"
        if (s.indexOf("暴雨") !== -1 || s.indexOf("大雨") !== -1 || s.indexOf("中雨") !== -1) return "heavy_rain"
        if (s.indexOf("雾") !== -1) return "fog"
        if (s.indexOf("霾") !== -1) return "haze"
        if (s.indexOf("扬沙") !== -1 || s.indexOf("浮尘") !== -1 || s.indexOf("沙尘") !== -1 || s.indexOf("尘") !== -1) return "sand"
        if (s.indexOf("风") !== -1) return "wind"
        if (s.indexOf("雪") !== -1) return "snow"
        if (s.indexOf("雷") !== -1) return "storm"
        if (s.indexOf("雨") !== -1) return "rainy"
        if (s.indexOf("阴") !== -1) return "overcast"
        if (s.indexOf("云") !== -1) return "cloudy"
        if (s.indexOf("晴") !== -1) return "sunny"
        return weatherIcon || "cloudy"
    }
    readonly property url weatherIconSource: Qt.resolvedUrl("../icons/weather_" + weatherKind + ".svg")
    
    property string displayLocation: {
        let city = rawCityName.trim()
        let dist = rawDistrict ? rawDistrict.trim() : ""
        if (dist === "" || city.indexOf(dist) !== -1 || dist.indexOf(city) !== -1) {
            return city
        }
        return city + " " + dist
    }

    readonly property bool isLoading: weatherStatus === "加载中..." || weatherStatus === ""

    function weatherFeeling(temp) {
        if (temp <= 5) return "天气偏冷，注意保暖"
        if (temp <= 15) return "气温微凉，适合轻便外套"
        if (temp <= 24) return "体感舒适，适合日常活动"
        if (temp <= 30) return "气温温和，注意保持通风"
        return "天气偏热，注意补水降温"
    }

    function weatherAction(status, temp) {
        let s = String(status || "")
        if (s.indexOf("雨") !== -1) return "外出建议备伞，回家后注意保持室内干爽。"
        if (s.indexOf("雪") !== -1) return "外出注意路面湿滑，室内可适当提升取暖设备。"
        if (s.indexOf("晴") !== -1) return temp >= 30 ? "阳光较强，适合拉上窗帘并适度开启降温设备。" : "光线较好，适合通风与日常出行。"
        if (s.indexOf("阴") !== -1 || s.indexOf("云") !== -1) return "光照较柔和，可按体感调节灯光与窗帘。"
        return "可根据室内体感灵活调整空调、灯光和窗帘。"
    }

    property string weatherSummary: {
        if (isLoading) return "正在同步天气信息，请稍候。"
        return "当前" + weatherStatus + "，室外温度约 " + temperature + "℃。"
               + weatherFeeling(temperature) + "，" + weatherAction(weatherStatus, temperature)
    }

    property string dateStr: {
        var now = new Date()
        return (now.getMonth() + 1) + "月" + now.getDate() + "日"
    }
    property string weekDay: {
        var days = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        return days[new Date().getDay()]
    }
    property string timeStr: {
        var now = new Date()
        var hour = now.getHours()
        var min = now.getMinutes()
        return (hour < 10 ? "0" + hour : hour) + ":" + (min < 10 ? "0" + min : min)
    }

    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            var now = new Date()
            timeStr = (now.getHours() < 10 ? "0" + now.getHours() : now.getHours()) + ":" + (now.getMinutes() < 10 ? "0" + now.getMinutes() : now.getMinutes())
            dateStr = (now.getMonth() + 1) + "月" + now.getDate() + "日"
            weekDay = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][now.getDay()]
        }
    }

    // --- 背景：浅色渐变 ---
    radius: 20
    gradient: Gradient {
        GradientStop { position: 0.0; color: "#FFFFFF" }
        GradientStop { position: 1.0; color: "#F7F9FC" }
    }
    
    layer.enabled: true
    layer.effect: DropShadow {
        radius: 15
        samples: 20
        color: "#08000000"
        verticalOffset: 5
    }

    readonly property color decorSunColor: weatherKind === "sunny" ? "#FFD54F"
                                           : weatherKind === "cloudy" || weatherKind === "partly_cloudy" ? "#FFE08A"
                                           : "#E9EEF5"
    readonly property color decorCloudColor: weatherKind === "rainy" ? "#7EA7D8"
                                             : weatherKind === "heavy_rain" ? "#628FC7"
                                             : weatherKind === "storm" ? "#6F7D96"
                                             : weatherKind === "snow" ? "#CFE1FF"
                                             : weatherKind === "sleet" ? "#B7CBE6"
                                             : weatherKind === "overcast" ? "#B9C2CF"
                                             : weatherKind === "fog" ? "#D5DCE5"
                                             : weatherKind === "haze" ? "#C8B8A8"
                                             : weatherKind === "sand" ? "#D9C29C"
                                             : weatherKind === "wind" ? "#B7D4E8"
                                             : "#A0AEC0"
    readonly property color decorAccentColor: weatherKind === "rainy" ? "#8FD3FF"
                                              : weatherKind === "heavy_rain" ? "#69B5FF"
                                              : weatherKind === "storm" ? "#F7C948"
                                              : weatherKind === "snow" ? "#EAF4FF"
                                              : weatherKind === "sleet" ? "#D7E6F7"
                                              : weatherKind === "sunny" ? "#FFE8A3"
                                              : weatherKind === "fog" ? "#EEF2F6"
                                              : weatherKind === "haze" ? "#E6D8C9"
                                              : weatherKind === "sand" ? "#EAD9B7"
                                              : weatherKind === "wind" ? "#D7EEF9"
                                              : "#D9E2EC"

    // --- 右侧装饰性背景元素 ---
    Item {
        anchors.right: parent.right
        anchors.top: parent.top
        width: 120; height: 120
        clip: true
        opacity: weatherKind === "storm" ? 0.18 : 0.15

        Rectangle {
            width: 80; height: 80; radius: 40
            x: 50; y: -20
            color: decorSunColor
            visible: weatherKind === "sunny" || weatherKind === "cloudy" || weatherKind === "partly_cloudy" || weatherKind === "snow"
        }
        Rectangle {
            width: 60; height: 60; radius: 30
            x: 20; y: 40
            color: decorCloudColor
        }
        Rectangle {
            width: 80; height: 80; radius: 40
            x: 70; y: 30
            color: decorCloudColor
        }
        Rectangle {
            visible: weatherKind === "rainy" || weatherKind === "heavy_rain" || weatherKind === "storm" || weatherKind === "snow" || weatherKind === "sleet" || weatherKind === "fog" || weatherKind === "haze" || weatherKind === "sand" || weatherKind === "wind"
            width: 44; height: 44; radius: 22
            x: 76; y: 66
            color: decorAccentColor
        }
        Rectangle {
            visible: weatherKind === "storm"
            width: 28; height: 28; radius: 14
            x: 88; y: 6
            color: "#FFD54F"
        }
    }

    // 主内容容器，占满整个卡片
    Item {
        anchors.fill: parent
        anchors.margins: 20 // 增加整体四周的边距
        
        // --- 左侧：SVG 天气图标 ---
        Item {
            id: iconItem
            width: 80
            height: 70
            anchors.left: parent.left
            anchors.leftMargin: 15
            anchors.verticalCenter: parent.verticalCenter 
            anchors.verticalCenterOffset: 6

            Image {
                id: weatherIconImage
                anchors.centerIn: parent
                width: 64
                height: 64
                fillMode: Image.PreserveAspectFit
                source: weatherIconSource
                smooth: true
                mipmap: true

                layer.enabled: true
                layer.effect: DropShadow {
                    radius: 10
                    samples: 16
                    color: "#12000000"
                    verticalOffset: 3
                }
            }
        }

        // --- 中部/右侧：文本信息 ---
        Column {
            id: weatherInfoColumn
            anchors.left: iconItem.right
            anchors.leftMargin: 28
            anchors.right: weatherSummaryPanel.visible ? weatherSummaryPanel.left : undefined
            anchors.rightMargin: weatherSummaryPanel.visible ? 28 : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // 第一行：天气状态 + 温度
            Row {
                spacing: 16 
                
                Text {
                    text: isLoading ? "加载中..." : weatherStatus
                    font.pixelSize: 22
                    font.bold: true
                    color: "#0E2438" // 更深的藏青色
                    anchors.baseline: tempText.baseline 
                }

                Text {
                    id: tempText
                    text: (isLoading ? "--" : temperature) + "℃" 
                    font.pixelSize: 24
                    font.bold: true
                    color: "#0E2438"
                    anchors.bottom: parent.bottom
                }
            }

            // 第二行：位置
            Text {
                text: displayLocation
                font.pixelSize: 14
                color: "#4E6A85" // 偏蓝的灰色
            }

            // 第三行：时间日期
            Text {
                text: dateStr + "，" + weekDay + " " + timeStr
                font.pixelSize: 12
                color: "#8DA0B2" // 浅蓝灰
            }
        }

        Item {
            id: weatherSummaryPanel
            visible: root.wideMode
            width: 380
            height: 54
            anchors.right: parent.right
            anchors.rightMargin: 48
            anchors.verticalCenter: parent.verticalCenter

            Text {
                id: weatherSummaryText
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                text: weatherSummary
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.pixelSize: 15
                lineHeight: 1.35
                color: "#6C7F92"
                horizontalAlignment: Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Connections {
        target: myMqtt
        function onWeatherDataChanged() {}
    }
}
