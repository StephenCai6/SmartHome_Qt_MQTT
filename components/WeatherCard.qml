import QtQuick
import Qt5Compat.GraphicalEffects

Rectangle {
    id: root
    width: parent.width; height: 80

    readonly property string cityName: myMqtt.getHomeCity()
    readonly property int temperature: myMqtt.weatherTemp
    readonly property string weatherStatus: myMqtt.weatherStatus
    readonly property string weatherIcon: myMqtt.weatherIcon
    readonly property string district: myMqtt.weatherDistrict

    property string dateStr: {
        var now = new Date()
        var month = now.getMonth() + 1
        var day = now.getDate()
        return month + " 月 " + day + " 日"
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
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            var now = new Date()
            timeStr = (now.getHours() < 10 ? "0" + now.getHours() : now.getHours()) + ":" + (now.getMinutes() < 10 ? "0" + now.getMinutes() : now.getMinutes())
            dateStr = (now.getMonth() + 1) + " 月 " + now.getDate() + " 日"
            weekDay = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][now.getDay()]
        }
    }

    color: "white"
    radius: 16
    layer.enabled: true
    layer.effect: DropShadow {
        radius: 10
        samples: 16
        color: "#08000000"
        verticalOffset: 4
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16

        Item {
            width: parent.width / 3
            height: parent.height

            Image {
                id: weatherIconImg
                width: 44
                height: 44
                anchors.centerIn: parent
                fillMode: Image.PreserveAspectFit
                source: {
                    if (root.weatherIcon === "sunny") return "../icons/weather_sunny.svg"
                    if (root.weatherIcon === "cloudy") return "../icons/weather_cloudy.svg"
                    if (root.weatherIcon === "rainy") return "../icons/weather_rainy.svg"
                    return "../icons/weather_cloudy.svg"
                }

                ColorOverlay {
                    anchors.fill: parent
                    source: weatherIconImg
                    color: root.weatherIcon === "sunny" ? "#F6AD55" : "#A0AEC0"
                    antialiasing: true
                }
            }
        }

        Column {
            width: parent.width * 2 / 3
            height: parent.height
            spacing: 4

            anchors.verticalCenter: parent.verticalCenter

            Text {
                text: weatherStatus + " " + temperature + "℃"
                font.pixelSize: 18
                font.bold: true
                color: "#1A202C"
            }

            Text {
                text: cityName
                font.pixelSize: 13
                color: "#718096"
            }

            Text {
                text: dateStr + "，" + weekDay + " " + timeStr
                font.pixelSize: 12
                color: "#A0AEC0"
            }
        }
    }

    Connections {
        target: myMqtt
        function onWeatherDataChanged() {
            // 触发重新渲染
        }
    }
}