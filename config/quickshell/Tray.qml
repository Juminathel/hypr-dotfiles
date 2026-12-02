import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

// Трей: ЛКМ — открыть программу, ПКМ — её меню, СКМ — второе действие, колесо — прокрутка.
// Значки приглушены (полупрозрачные), под курсором — в полную силу.
Row {
    id: root
    required property var bar   // окно панели — от него открываются меню
    spacing: 8
    leftPadding: visible ? 9 : 0
    rightPadding: leftPadding
    // Дубли: Steam регистрирует значок сам (id "steam") и ещё через старый X11-трей —
    // его xembedsniproxy переводит в обычный (id "Steam", меню хуже). Второй прячем.
    readonly property var hidden: ["Steam"]
    readonly property var items: SystemTray.items.values.filter(i => !hidden.includes(i.id))
    visible: items.length > 0

    Repeater {
        model: root.items

        delegate: MouseArea {
            id: item
            required property SystemTrayItem modelData
            implicitWidth: 16
            implicitHeight: Theme.barHeight
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

            function showMenu() {
                const p = item.mapToItem(root.bar.contentItem, 0, item.height)
                modelData.display(root.bar, p.x, p.y + 4)
            }

            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton) modelData.secondaryActivate()
                else if (mouse.button === Qt.RightButton || modelData.onlyMenu) {
                    if (modelData.hasMenu) showMenu()
                } else modelData.activate()
            }
            onWheel: wheel => modelData.scroll(wheel.angleDelta.y / 120, false)

            readonly property real dim: containsMouse ? 1 : 0.6

            // у blueman старые цветные PNG — вместо них плоский значок из Nerd Font, как у остальных модулей
            readonly property string glyph: {
                const icon = modelData.icon
                if (!icon.includes("blueman")) return ""
                return icon.includes("disabled") ? "󰂲" : icon.includes("active") ? "󰂱" : "󰂯"
            }
            Text {
                anchors.centerIn: parent
                visible: item.glyph !== ""
                text: item.glyph
                color: item.modelData.icon.includes("disabled") ? Theme.overlay : Theme.text
                opacity: item.dim
                font.family: Theme.iconFont
                font.pixelSize: 17
            }

            IconImage {
                anchors.centerIn: parent
                visible: item.glyph === ""
                opacity: item.dim
                implicitSize: 16
                // у части программ значок приходит как «имя?path=папка»
                source: {
                    let icon = item.modelData.icon
                    if (icon.includes("?path=")) {
                        const [name, path] = icon.split("?path=")
                        icon = `file://${path}/${name.slice(name.lastIndexOf("/") + 1)}`
                    }
                    // flatpak-программы шлют путь внутри своей песочницы (/app/share/icons/…),
                    // снаружи его нет — берём значок по имени: flatpak выкладывает их в систему
                    if (icon.startsWith("file:///app/") || icon.startsWith("/app/"))
                        icon = Quickshell.iconPath(icon.slice(icon.lastIndexOf("/") + 1), "application-x-executable")
                    return icon
                }
            }

            Tip {
                target: item
                hovered: item.containsMouse
                text: item.modelData.tooltipTitle || item.modelData.title || item.modelData.id
            }
        }
    }
}
