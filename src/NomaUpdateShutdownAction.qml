/*
 * Компонент: NomaUpdateShutdownAction.qml (QML-модуль интеграции в меню Kickoff KDE Plasma 5.27)
 * Назначение: Отображает нативную кнопку «Обновить и выключить» в нижней панели питания
 * главного меню приложений (Kickoff) рядом со стандартными кнопками выключения и перезагрузки,
 * а также запускает графический мастер обновления /usr/local/bin/noma-update-shutdown.
 */

import QtQuick 2.15
import QtQuick.Layouts 1.15
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.kirigami 2.20 as Kirigami

PlasmaComponents3.ToolButton {
    id: updateAndShutdownButton

    // Иконка из системной темы Breeze (обновление ПО)
    icon.name: "system-software-update"

    // Текст кнопки и доступное имя для экранных дикторов
    text: i18n("Обновить и выключить")
    Accessible.name: text

    // Выравнивание высоты по стандартным кнопкам нижней панели Kickoff
    Layout.fillHeight: true

    // Всплывающая подсказка при наведении курсора мыши
    PlasmaComponents3.ToolTip.text: i18n("Установить обновления системы и выключить компьютер")
    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
    PlasmaComponents3.ToolTip.visible: hovered

    // Штатный компонент KDE Kicker для запуска внешних графических приложений без терминала
    Kicker.ProcessRunner {
        id: processRunner
    }

    // Обработчик нажатия: сворачиваем меню «Пуск» и запускаем PyQt6-утилиту обновления
    onClicked: {
        if (typeof root !== "undefined") {
            root.expanded = false
        }
        processRunner.runCommand("/usr/local/bin/noma-update-shutdown")
    }
}
