#!/bin/bash
# ==============================================================================
# Скрипт автоматизированной сборки пользовательского дистрибутива NomaOS 1.0
# Базовая система: Debian GNU/Linux 12 (Bookworm) | Архитектура: amd64 (x86_64)
# Автор: Шипагин Владимир Дмитриевич, 10 «А» класс, МБОУ Школа № 50 г.о. Самара
# ==============================================================================

set -e

if [ "$EUID" -ne 0 ]; then
  echo "Ошибка: запустите скрипт от имени root: sudo bash build_nomaos.sh"
  exit 1
fi

echo "=== [0/5] Установка системных пакетов для сборки ISO-образа ==="
apt-get update
apt-get install -y live-build debootstrap squashfs-tools xorriso

PROJECT_DIR="NomaOS-build"
rm -rf "$PROJECT_DIR"
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"

echo "=== [1/5] Создание структуры конфигурационных директорий live-build ==="
mkdir -p config/{package-lists,hooks/normal,includes.chroot/{etc/skel/.config/autostart,etc/calamares/modules,etc/sddm.conf.d,usr/local/bin,usr/share/applications,usr/local/share/nomaos}}

echo "=== [2/5] Формирование базового списка пакетов ==="
cat << 'EOF' > config/package-lists/nomaos-base.list.chroot
kde-plasma-desktop
plasma-desktop-data
plasma-workspace-wayland
xwayland
sddm
sddm-theme-breeze
dolphin
konsole
kate
ark
kde-spectacle
gwenview
plasma-systemmonitor
haruna
ffmpeg
gstreamer1.0-libav
gstreamer1.0-plugins-good
gstreamer1.0-plugins-bad
gstreamer1.0-plugins-ugly
va-driver-all
plasma-discover
plasma-discover-backend-flatpak
flatpak
python3
python3-pyqt6
qt6-wayland
ufw
openvpn
wireguard-tools
network-manager
plasma-nm
pipewire-audio
wireplumber
bluetooth
bluedevil
nvidia-detect
firmware-linux
firmware-linux-nonfree
firmware-iwlwifi
firmware-realtek
locales
fonts-noto-core
fonts-dejavu
firefox-esr
sudo
grub-pc
grub-efi-amd64-bin
os-prober
calamares
calamares-settings-debian
qml-module-qtquick-controls
qml-module-qtquick-window2
EOF

echo "=== [3/5] Установка пользовательских графических утилит NomaOS (PyQt6 + QML) ==="

# ------------------------------------------------------------------------------
# 3.1. Графический мастер запуска Windows-приложений (.exe / .msi) (noma-win-runner)
# ------------------------------------------------------------------------------
cat << 'EOF' > config/includes.chroot/usr/local/bin/noma-win-runner
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Утилита: noma-win-runner (Графический мастер запуска Windows-приложений NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-win-runner
Назначение: Перехватывает двойной клик по файлам .exe и .msi в файловом менеджере
Dolphin и открывает нативное окно PyQt6 для выбора среды запуска (Bottles или PortProton)
без открытия терминала.
"""

import os
import sys
import getpass
import subprocess
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout,
    QLabel, QPushButton, QRadioButton, QButtonGroup
)
from PyQt6.QtGui import QFont


class NomaWinRunner(QWidget):
    """Окно выбора изолированной среды запуска для исполняемого файла Windows."""

    def __init__(self, target_file: str):
        super().__init__()
        self.target_file = target_file
        self.file_name = os.path.basename(target_file)
        self.setWindowTitle("NomaOS — Запуск Windows-приложения")
        self.setFixedSize(480, 290)
        self.init_ui()

    def init_ui(self):
        """Создание элементов нативного графического окна PyQt6."""
        layout = QVBoxLayout()
        layout.setSpacing(12)
        layout.setContentsMargins(22, 22, 22, 22)

        title = QLabel(f"Запуск файла: {self.file_name}")
        title.setFont(QFont("Noto Sans", 12, QFont.Weight.Bold))
        title.setWordWrap(True)
        layout.addWidget(title)

        desc = QLabel("Выберите подходящую среду совместимости для запуска приложения:")
        layout.addWidget(desc)

        self.btn_group = QButtonGroup(self)

        self.rb_bottles = QRadioButton("Bottles — Офисные программы и утилиты (рекомендуется)")
        self.rb_bottles.setChecked(True)
        self.btn_group.addButton(self.rb_bottles)
        layout.addWidget(self.rb_bottles)

        self.rb_portproton = QRadioButton("PortProton — Игры и 3D-графика (DXVK / Vulkan)")
        self.btn_group.addButton(self.rb_portproton)
        layout.addWidget(self.rb_portproton)

        self.status_label = QLabel("")
        self.status_label.setStyleSheet("color: #2980b9; font-weight: bold;")
        layout.addWidget(self.status_label)

        layout.addStretch()

        btn_layout = QHBoxLayout()
        btn_cancel = QPushButton("Отмена")
        btn_cancel.setMinimumSize(100, 34)
        btn_cancel.clicked.connect(self.close)

        self.btn_run = QPushButton("Запустить")
        self.btn_run.setMinimumSize(130, 34)
        self.btn_run.clicked.connect(self.launch_app)

        btn_layout.addStretch()
        btn_layout.addWidget(btn_cancel)
        btn_layout.addWidget(self.btn_run)
        layout.addLayout(btn_layout)

        self.setLayout(layout)

    def launch_app(self):
        """Запускает выбранный файл в изолированном контейнере Flatpak без терминала."""
        self.btn_run.setEnabled(False)
        if self.rb_bottles.isChecked():
            self.status_label.setText("Подготовка контейнера Bottles и запуск...")
            QApplication.processEvents()
            check = subprocess.run(
                ["flatpak", "run", "--command=bottles-cli", "com.usebottles.bottles", "list", "bottles"],
                capture_output=True, text=True
            )
            if "NomaDefault" not in check.stdout:
                subprocess.run([
                    "flatpak", "run", "--command=bottles-cli", "com.usebottles.bottles",
                    "new", "--bottle-name", "NomaDefault", "--environment", "application"
                ])
            subprocess.Popen([
                "flatpak", "run", "--command=bottles-cli", "com.usebottles.bottles",
                "run", "-b", "NomaDefault", "-e", self.target_file
            ])
        else:
            self.status_label.setText("Запуск через PortProton...")
            QApplication.processEvents()
            subprocess.Popen(["flatpak", "run", "ru.linux_gaming.PortProton", self.target_file])

        self.close()


if __name__ == "__main__":
    if len(sys.argv) < 2 or not os.path.exists(sys.argv[1]):
        sys.exit(1)
    app = QApplication(sys.argv)
    window = NomaWinRunner(sys.argv[1])
    window.show()
    sys.exit(app.exec())
EOF
chmod +x config/includes.chroot/usr/local/bin/noma-win-runner

cat << 'EOF' > config/includes.chroot/usr/share/applications/noma-win-runner.desktop
[Desktop Entry]
Name=Запустить в NomaOS (Bottles / PortProton)
Comment=Запуск Windows-программ и игр без терминала
Exec=/usr/local/bin/noma-win-runner %f
Icon=wine
Terminal=false
Type=Application
MimeType=application/x-ms-dos-executable;application/x-msi;application/x-msdownload;
Categories=System;Utility;
EOF

# ------------------------------------------------------------------------------
# 3.2. Графическое обновление и выключение ПК (noma-update-shutdown + QML-виджет)
# ------------------------------------------------------------------------------
cat << 'EOF' > config/includes.chroot/usr/local/bin/noma-update-shutdown
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Утилита: noma-update-shutdown (Графическое обновление перед выключением NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-update-shutdown
Назначение: Нативное окно PyQt6 с индикатором прогресса (QProgressBar).
Выполняет обновление пакетов APT и Flatpak в фоновом потоке, после чего
автоматически завершает работу компьютера.
"""

import sys
import subprocess
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout,
    QLabel, QPushButton, QProgressBar
)
from PyQt6.QtCore import QThread, pyqtSignal
from PyQt6.QtGui import QFont


class UpdateWorker(QThread):
    """Фоновый поток выполнения обновлений, чтобы графическое окно не зависало."""
    progress_changed = pyqtSignal(int, str)
    finished_signal = pyqtSignal(bool, str)

    def run(self):
        try:
            self.progress_changed.emit(20, "Шаг 1/3: Обновление системных пакетов и библиотек (APT)...")
            subprocess.run(
                ["pkexec", "bash", "-c", "apt-get update && apt-get upgrade -y"],
                check=True
            )

            self.progress_changed.emit(65, "Шаг 2/3: Обновление пользовательских программ (Flatpak)...")
            subprocess.run(["flatpak", "update", "-y", "--noninteractive"], check=True)

            self.progress_changed.emit(100, "Шаг 3/3: Обновление завершено. Выключение компьютера...")
            self.finished_signal.emit(True, "")
        except subprocess.CalledProcessError as e:
            self.finished_signal.emit(False, f"Ошибка при обновлении (код {e.returncode}).")


class NomaUpdateShutdown(QWidget):
    """Окно подтверждения и индикации процесса обновления перед выключением ПК."""

    def __init__(self):
        super().__init__()
        self.setWindowTitle("NomaOS — Обновить и завершить работу")
        self.setFixedSize(480, 230)
        self.init_ui()

    def init_ui(self):
        """Создание интерфейса подтверждения и прогресс-бара."""
        layout = QVBoxLayout()
        layout.setSpacing(14)
        layout.setContentsMargins(22, 22, 22, 22)

        title = QLabel("Обновление системы перед выключением")
        title.setFont(QFont("Noto Sans", 13, QFont.Weight.Bold))
        layout.addWidget(title)

        self.info_label = QLabel(
            "Система загрузит и установит актуальные обновления безопасности и программ,\n"
            "после чего компьютер выключится автоматически."
        )
        self.info_label.setWordWrap(True)
        layout.addWidget(self.info_label)

        self.progress_bar = QProgressBar()
        self.progress_bar.setRange(0, 100)
        self.progress_bar.setValue(0)
        self.progress_bar.setVisible(False)
        layout.addWidget(self.progress_bar)

        layout.addStretch()

        self.btn_layout = QHBoxLayout()
        self.btn_cancel = QPushButton("Отмена")
        self.btn_cancel.setMinimumSize(100, 34)
        self.btn_cancel.clicked.connect(self.close)

        self.btn_start = QPushButton("Обновить и выключить")
        self.btn_start.setMinimumSize(170, 34)
        self.btn_start.clicked.connect(self.start_update)

        self.btn_layout.addStretch()
        self.btn_layout.addWidget(self.btn_cancel)
        self.btn_layout.addWidget(self.btn_start)
        layout.addLayout(self.btn_layout)

        self.setLayout(layout)

    def start_update(self):
        """Запускает фоновый поток обновления и отображает прогресс-бар."""
        self.btn_start.setEnabled(False)
        self.btn_cancel.setEnabled(False)
        self.progress_bar.setVisible(True)

        self.worker = UpdateWorker()
        self.worker.progress_changed.connect(self.on_progress)
        self.worker.finished_signal.connect(self.on_finished)
        self.worker.start()

    def on_progress(self, value: int, text: str):
        self.progress_bar.setValue(value)
        self.info_label.setText(text)

    def on_finished(self, success: bool, error_msg: str):
        if success:
            subprocess.run(["systemctl", "poweroff"])
        else:
            self.info_label.setStyleSheet("color: #e74c3c; font-weight: bold;")
            self.info_label.setText(error_msg)
            self.btn_cancel.setEnabled(True)


if __name__ == "__main__":
    app = QApplication(sys.argv)
    window = NomaUpdateShutdown()
    window.show()
    sys.exit(app.exec())
EOF
chmod +x config/includes.chroot/usr/local/bin/noma-update-shutdown

cat << 'EOF' > config/includes.chroot/usr/share/applications/noma-update-shutdown.desktop
[Desktop Entry]
Name=Обновить и завершить работу
Comment=Установить обновления системы и выключить компьютер
Exec=/usr/local/bin/noma-update-shutdown
Icon=system-software-update
Terminal=false
Type=Application
Categories=System;
EOF

# QML-компонент кнопки питания для меню «Пуск» (Kickoff KDE Plasma 5.27)
cat << 'EOF' > config/includes.chroot/usr/local/share/nomaos/NomaUpdateShutdownAction.qml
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

    icon.name: "system-software-update"
    text: i18n("Обновить и выключить")
    Accessible.name: text
    Layout.fillHeight: true

    PlasmaComponents3.ToolTip.text: i18n("Установить обновления системы и выключить компьютер")
    PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
    PlasmaComponents3.ToolTip.visible: hovered

    Kicker.ProcessRunner {
        id: processRunner
    }

    onClicked: {
        if (typeof root !== "undefined") {
            root.expanded = false
        }
        processRunner.runCommand("/usr/local/bin/noma-update-shutdown")
    }
}
EOF

# ------------------------------------------------------------------------------
# 3.3. Интерактивный справочник горячих клавиш на Python + PyQt6 (noma-shortcuts-guide)
# ------------------------------------------------------------------------------
cat << 'EOF' > config/includes.chroot/usr/local/bin/noma-shortcuts-guide
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Утилита: noma-shortcuts-guide (Интерактивный справочник горячих клавиш NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-shortcuts-guide
Назначение: Наглядное отображение привычных для пользователей Windows комбинаций
горячих клавиш, настроенных в профиле по умолчанию, с возможностью мгновенного
перехода в системный модуль настройки комбинаций клавиш KDE Plasma.
"""

import sys
import subprocess
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout,
    QLabel, QPushButton, QTableWidget, QTableWidgetItem, QHeaderView
)
from PyQt6.QtCore import Qt
from PyQt6.QtGui import QFont


class NomaShortcutsGuide(QWidget):
    """Класс главного окна интерактивного справочника горячих клавиш NomaOS."""

    def __init__(self):
        super().__init__()
        self.setWindowTitle("NomaOS — Справочник горячих клавиш")
        self.setFixedSize(620, 440)
        self.init_ui()

    def init_ui(self):
        """Создание и размещение таблицы комбинаций клавиш и кнопок управления."""
        layout = QVBoxLayout()
        layout.setSpacing(14)
        layout.setContentsMargins(20, 20, 20, 20)

        title = QLabel("Горячие клавиши NomaOS (как в Windows)")
        title.setFont(QFont("Noto Sans", 15, QFont.Weight.Bold))
        title.setAlignment(Qt.AlignmentFlag.AlignCenter)
        layout.addWidget(title)

        subtitle = QLabel(
            "В NomaOS заранее настроены привычные комбинации клавиш для быстрой работы.\n"
            "При необходимости вы можете изменить любую из них в параметрах системы."
        )
        subtitle.setAlignment(Qt.AlignmentFlag.AlignCenter)
        subtitle.setWordWrap(True)
        layout.addWidget(subtitle)

        shortcuts_data = [
            ("Ctrl + Shift + Esc", "Открыть Системный монитор (Диспетчер задач и вкладка Автозапуск)"),
            ("Win (Meta)", "Открыть главное меню приложений (аналог меню «Пуск»)"),
            ("Win + E", "Открыть файловый менеджер Dolphin"),
            ("Win + D", "Свернуть или развернуть все открытые окна (Показать рабочий стол)"),
            ("Win + L", "Мгновенно заблокировать экран пользователя"),
            ("Alt + Shift", "Переключить раскладку клавиатуры (Русский / Английский)"),
            ("Alt + F4", "Закрыть активное окно приложения"),
            ("PrintScreen", "Открыть утилиту снимков экрана Spectacle")
        ]

        table = QTableWidget(len(shortcuts_data), 2)
        table.setHorizontalHeaderLabels(["Комбинация клавиш", "Действие в системе"])
        table.verticalHeader().setVisible(False)
        table.setEditTriggers(QTableWidget.EditTrigger.NoEditTriggers)
        table.setSelectionBehavior(QTableWidget.SelectionBehavior.SelectRows)

        header = table.horizontalHeader()
        header.setSectionResizeMode(0, QHeaderView.ResizeMode.ResizeToContents)
        header.setSectionResizeMode(1, QHeaderView.ResizeMode.Stretch)

        bold_font = QFont("Noto Sans", 10, QFont.Weight.Bold)
        for row_idx, (combo, desc) in enumerate(shortcuts_data):
            item_combo = QTableWidgetItem(combo)
            item_combo.setFont(bold_font)
            item_combo.setTextAlignment(Qt.AlignmentFlag.AlignCenter)

            item_desc = QTableWidgetItem(desc)
            table.setItem(row_idx, 0, item_combo)
            table.setItem(row_idx, 1, item_desc)

        layout.addWidget(table)

        btn_layout = QHBoxLayout()
        btn_settings = QPushButton("Открыть системные настройки клавиш")
        btn_settings.setMinimumHeight(36)
        btn_settings.clicked.connect(self.open_kde_shortcuts)

        btn_close = QPushButton("Закрыть")
        btn_close.setMinimumSize(120, 36)
        btn_close.clicked.connect(self.close)

        btn_layout.addWidget(btn_settings)
        btn_layout.addStretch()
        btn_layout.addWidget(btn_close)
        layout.addLayout(btn_layout)

        self.setLayout(layout)

    def open_kde_shortcuts(self):
        """Открывает стандартный модуль настройки комбинаций клавиш KDE Plasma."""
        subprocess.Popen(["systemsettings", "kcm_keys"])


if __name__ == "__main__":
    app = QApplication(sys.argv)
    window = NomaShortcutsGuide()
    window.show()
    sys.exit(app.exec())
EOF
chmod +x config/includes.chroot/usr/local/bin/noma-shortcuts-guide

cat << 'EOF' > config/includes.chroot/usr/share/applications/noma-shortcuts-guide.desktop
[Desktop Entry]
Name=Горячие клавиши NomaOS
Comment=Просмотр и настройка комбинаций клавиш
Exec=/usr/local/bin/noma-shortcuts-guide
Icon=preferences-desktop-keyboard
Terminal=false
Type=Application
Categories=Settings;System;
EOF

# ------------------------------------------------------------------------------
# 3.4. Мастер первого запуска на Python + PyQt6 (noma-welcome)
# ------------------------------------------------------------------------------
cat << 'EOF' > config/includes.chroot/usr/local/bin/noma-welcome
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Утилита: noma-welcome (Мастер первого запуска NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-welcome
Назначение: Графическая первичная настройка рабочего стола KDE Plasma
(переключение цветовой схемы, выбор темы курсора и управление автозапуском)
полностью в графическом режиме без использования терминала.
"""

import os
import sys
import getpass
import subprocess
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout,
    QLabel, QPushButton, QComboBox, QCheckBox, QFrame
)
from PyQt6.QtCore import Qt
from PyQt6.QtGui import QFont

AUTOSTART_FILE = os.path.expanduser("~/.config/autostart/noma-welcome.desktop")


class NomaWelcomeApp(QWidget):
    """Класс главного окна мастера первичной настройки операционной системы NomaOS."""

    def __init__(self):
        super().__init__()
        self.setWindowTitle("Добро пожаловать в NomaOS 1.0")
        self.setFixedSize(540, 420)
        self.init_ui()

    def init_ui(self):
        """Создание и размещение всех элементов графического интерфейса."""
        layout = QVBoxLayout()
        layout.setSpacing(14)
        layout.setContentsMargins(24, 24, 24, 24)

        title = QLabel("Добро пожаловать в NomaOS 1.0!")
        title.setFont(QFont("Noto Sans", 16, QFont.Weight.Bold))
        title.setAlignment(Qt.AlignmentFlag.AlignCenter)
        layout.addWidget(title)

        subtitle = QLabel(
            "Настройте внешний вид системы под себя в пару кликов.\n"
            "Все изменения применяются мгновенно без использования командной строки."
        )
        subtitle.setAlignment(Qt.AlignmentFlag.AlignCenter)
        subtitle.setWordWrap(True)
        layout.addWidget(subtitle)

        line = QFrame()
        line.setFrameShape(QFrame.Shape.HLine)
        layout.addWidget(line)

        theme_label = QLabel("1. Выберите тему оформления интерфейса:")
        theme_label.setFont(QFont("Noto Sans", 10, QFont.Weight.Bold))
        layout.addWidget(theme_label)

        theme_layout = QHBoxLayout()
        btn_light = QPushButton("Светлая тема (Breeze Light)")
        btn_light.setMinimumHeight(38)
        btn_light.clicked.connect(lambda: self.apply_theme("BreezeLight"))

        btn_dark = QPushButton("Тёмная тема (Breeze Dark)")
        btn_dark.setMinimumHeight(38)
        btn_dark.clicked.connect(lambda: self.apply_theme("BreezeDark"))

        theme_layout.addWidget(btn_light)
        theme_layout.addWidget(btn_dark)
        layout.addLayout(theme_layout)

        cursor_label = QLabel("2. Выберите стиль курсора:")
        cursor_label.setFont(QFont("Noto Sans", 10, QFont.Weight.Bold))
        layout.addWidget(cursor_label)

        cursor_layout = QHBoxLayout()
        self.cursor_combo = QComboBox()
        self.cursor_combo.addItem("Классический тёмный (Breeze)", "breeze_cursors")
        self.cursor_combo.addItem("Светлый контрастный (Breeze Snow)", "Breeze_Snow")
        self.cursor_combo.setMinimumHeight(34)

        btn_apply_cursor = QPushButton("Применить курсор")
        btn_apply_cursor.setMinimumHeight(34)
        btn_apply_cursor.clicked.connect(self.apply_cursor)

        cursor_layout.addWidget(self.cursor_combo, 2)
        cursor_layout.addWidget(btn_apply_cursor, 1)
        layout.addLayout(cursor_layout)

        self.status_label = QLabel("Система готова к работе.")
        self.status_label.setStyleSheet("color: #2ecc71; font-weight: bold;")
        self.status_label.setAlignment(Qt.AlignmentFlag.AlignCenter)
        layout.addWidget(self.status_label)

        layout.addStretch()

        bottom_layout = QHBoxLayout()
        self.sudo_cb = QCheckBox("Права администратора (sudo)")
        is_sudo = "sudo" in subprocess.run(["groups"], capture_output=True, text=True).stdout.split()
        self.sudo_cb.setChecked(is_sudo)
        self.sudo_cb.stateChanged.connect(self.toggle_sudo)
        layout.addWidget(self.sudo_cb)

        self.autostart_cb = QCheckBox("Запускать при следующем входе")
        self.autostart_cb.setChecked(os.path.exists(AUTOSTART_FILE))
        self.autostart_cb.stateChanged.connect(self.toggle_autostart)

        btn_close = QPushButton("Начать работу")
        btn_close.setMinimumSize(130, 36)
        btn_close.clicked.connect(self.close)

        bottom_layout.addWidget(self.autostart_cb)
        bottom_layout.addStretch()
        bottom_layout.addWidget(btn_close)
        layout.addLayout(bottom_layout)

        self.setLayout(layout)

    def apply_theme(self, scheme_name: str):
        """Применяет цветовую схему через штатную утилиту KDE Plasma."""
        try:
            subprocess.run(["plasma-apply-colorscheme", scheme_name], check=True)
            self.status_label.setStyleSheet("color: #2ecc71; font-weight: bold;")
            self.status_label.setText(f"Применена тема оформления: {scheme_name}")
        except Exception as e:
            self.status_label.setStyleSheet("color: #e74c3c; font-weight: bold;")
            self.status_label.setText(f"Ошибка смены темы: {e}")

    def apply_cursor(self):
        """Применяет выбранную тему курсора через штатную утилиту KDE Plasma."""
        cursor_theme = self.cursor_combo.currentData()
        try:
            subprocess.run(["plasma-apply-cursortheme", cursor_theme], check=True)
            self.status_label.setStyleSheet("color: #2ecc71; font-weight: bold;")
            self.status_label.setText(f"Применён курсор: {self.cursor_combo.currentText()}")
        except Exception as e:
            self.status_label.setStyleSheet("color: #e74c3c; font-weight: bold;")
            self.status_label.setText(f"Ошибка смены курсора: {e}")

    def toggle_sudo(self, state: int):
        user = getpass.getuser()
        cmd = ["pkexec", "usermod", "-aG", "sudo", user] if state == Qt.CheckState.Checked.value else ["pkexec", "gpasswd", "-d", user, "sudo"]
        try:
            subprocess.run(cmd, check=True)
            self.status_label.setStyleSheet("color: #2ecc71; font-weight: bold;")
            self.status_label.setText("Права администратора (sudo) обновлены (перезайдите в сеанс).")
        except Exception:
            self.sudo_cb.blockSignals(True)
            self.sudo_cb.setChecked(not (state == Qt.CheckState.Checked.value))
            self.sudo_cb.blockSignals(False)
            self.status_label.setStyleSheet("color: #e74c3c; font-weight: bold;")
            self.status_label.setText("Отмена: неверный пароль root.")

    def toggle_autostart(self, state: int):
        """Создаёт или удаляет ярлык автозапуска в ~/.config/autostart/."""
        if state == Qt.CheckState.Checked.value:
            os.makedirs(os.path.dirname(AUTOSTART_FILE), exist_ok=True)
            with open(AUTOSTART_FILE, "w", encoding="utf-8") as f:
                f.write(
                    "[Desktop Entry]\n"
                    "Name=Мастер настройки NomaOS\n"
                    "Exec=/usr/local/bin/noma-welcome\n"
                    "Icon=preferences-desktop-theme\n"
                    "Type=Application\n"
                )
        else:
            if os.path.exists(AUTOSTART_FILE):
                os.remove(AUTOSTART_FILE)


if __name__ == "__main__":
    app = QApplication(sys.argv)
    window = NomaWelcomeApp()
    window.show()
    sys.exit(app.exec())
EOF
chmod +x config/includes.chroot/usr/local/bin/noma-welcome

cat << 'EOF' > config/includes.chroot/usr/share/applications/noma-welcome.desktop
[Desktop Entry]
Name=Мастер настройки NomaOS
Comment=Выбор светлой или тёмной темы оформления и стиля курсора
Exec=/usr/local/bin/noma-welcome
Icon=preferences-desktop-theme
Terminal=false
Type=Application
Categories=Settings;System;
EOF
cp config/includes.chroot/usr/share/applications/noma-welcome.desktop config/includes.chroot/etc/skel/.config/autostart/noma-welcome.desktop

# ------------------------------------------------------------------------------
# 3.5. Менеджер сетевой безопасности и диагностики на Python + PyQt6 (noma-net-manager)
# ------------------------------------------------------------------------------
cat << 'EOF' > config/includes.chroot/usr/local/bin/noma-net-manager
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Утилита: noma-net-manager (Менеджер сетевой безопасности и диагностики NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-net-manager
Назначение: Графическое управление межсетевым экраном (UFW), импорт и контроль
защищённых корпоративных/учебных туннелей (WireGuard / OpenVPN) через NetworkManager,
а также быстрая диагностика сетевого подключения и DNS без использования терминала.
"""

import sys
import subprocess
from PyQt6.QtWidgets import (
    QApplication, QWidget, QVBoxLayout, QHBoxLayout,
    QLabel, QPushButton, QFileDialog, QGroupBox, QMessageBox
)
from PyQt6.QtCore import Qt
from PyQt6.QtGui import QFont


class NomaNetManager(QWidget):
    """Класс главного окна управления сетевой безопасностью и диагностикой NomaOS."""

    def __init__(self):
        super().__init__()
        self.setWindowTitle("NomaOS — Защищённые сети и диагностика")
        self.setFixedSize(520, 410)
        self.init_ui()
        self.refresh_status()

    def init_ui(self):
        """Создание и размещение элементов графического интерфейса."""
        layout = QVBoxLayout()
        layout.setSpacing(14)
        layout.setContentsMargins(20, 20, 20, 20)

        title = QLabel("Сетевая безопасность и диагностика NomaOS")
        title.setFont(QFont("Noto Sans", 14, QFont.Weight.Bold))
        title.setAlignment(Qt.AlignmentFlag.AlignCenter)
        layout.addWidget(title)

        fw_group = QGroupBox("Межсетевой экран (Брандмауэр UFW)")
        fw_layout = QVBoxLayout()

        self.fw_status = QLabel("Состояние защиты: проверка...")
        self.fw_status.setFont(QFont("Noto Sans", 10, QFont.Weight.Bold))
        fw_layout.addWidget(self.fw_status)

        fw_btns = QHBoxLayout()
        btn_fw_on = QPushButton("Включить защиту (рекомендуется)")
        btn_fw_on.setMinimumHeight(36)
        btn_fw_on.clicked.connect(lambda: self.toggle_firewall("enable"))

        btn_fw_off = QPushButton("Отключить брандмауэр")
        btn_fw_off.setMinimumHeight(36)
        btn_fw_off.clicked.connect(lambda: self.toggle_firewall("disable"))

        fw_btns.addWidget(btn_fw_on)
        fw_btns.addWidget(btn_fw_off)
        fw_layout.addLayout(fw_btns)
        fw_group.setLayout(fw_layout)
        layout.addWidget(fw_group)

        vpn_group = QGroupBox("Защищённые корпоративные и учебные туннели")
        v_layout = QVBoxLayout()

        self.vpn_status = QLabel("Активный туннель: не подключён")
        v_layout.addWidget(self.vpn_status)

        v_btns = QHBoxLayout()
        btn_import_vpn = QPushButton("Импортировать профиль (.conf / .ovpn)")
        btn_import_vpn.setMinimumHeight(36)
        btn_import_vpn.clicked.connect(self.import_vpn)

        btn_disconnect_vpn = QPushButton("Отключить туннель")
        btn_disconnect_vpn.setMinimumHeight(36)
        btn_disconnect_vpn.clicked.connect(self.disconnect_all_vpn)

        v_btns.addWidget(btn_import_vpn)
        v_btns.addWidget(btn_disconnect_vpn)
        v_layout.addLayout(v_btns)
        vpn_group.setLayout(v_layout)
        layout.addWidget(vpn_group)

        diag_layout = QHBoxLayout()
        btn_ping = QPushButton("Проверить доступность сети и DNS")
        btn_ping.setMinimumHeight(34)
        btn_ping.clicked.connect(self.check_connectivity)

        btn_refresh = QPushButton("Обновить статусы")
        btn_refresh.setMinimumHeight(34)
        btn_refresh.clicked.connect(self.refresh_status)

        diag_layout.addWidget(btn_ping)
        diag_layout.addWidget(btn_refresh)
        layout.addLayout(diag_layout)

        self.setLayout(layout)

    def refresh_status(self):
        """Обновляет индикаторы состояния службы UFW и активных туннелей NetworkManager."""
        res = subprocess.run(
            ["systemctl", "is-active", "ufw"],
            capture_output=True, text=True
        )
        if res.stdout.strip() == "active":
            self.fw_status.setText("Состояние защиты: АКТИВНА (входящие порты закрыты)")
            self.fw_status.setStyleSheet("color: #2ecc71; font-weight: bold;")
        else:
            self.fw_status.setText("Состояние защиты: ОТКЛЮЧЕНА")
            self.fw_status.setStyleSheet("color: #e67e22; font-weight: bold;")

        vpn_res = subprocess.run(
            ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active"],
            capture_output=True, text=True
        )
        active_vpns = [
            line.split(":")[0] for line in vpn_res.stdout.splitlines()
            if ":vpn" in line or ":wireguard" in line
        ]
        if active_vpns:
            self.vpn_status.setText(f"Активный туннель: {', '.join(active_vpns)}")
            self.vpn_status.setStyleSheet("color: #2ecc71; font-weight: bold;")
        else:
            self.vpn_status.setText("Активный туннель: не подключён")
            self.vpn_status.setStyleSheet("color: gray;")

    def toggle_firewall(self, action: str):
        """Включает или выключает брандмауэр UFW через PolicyKit (pkexec)."""
        try:
            subprocess.run(["pkexec", "ufw", action], check=True)
            self.refresh_status()
        except subprocess.CalledProcessError:
            QMessageBox.warning(
                self, "Ошибка доступа",
                "Не удалось изменить состояние межсетевого экрана.\n"
                "Проверьте правильность ввода пароля администратора."
            )

    def import_vpn(self):
        """Импортирует профиль WireGuard (.conf) или OpenVPN (.ovpn) в NetworkManager."""
        file_path, _ = QFileDialog.getOpenFileName(
            self, "Выберите файл конфигурации защищённого туннеля", "",
            "Конфигурации туннелей (*.conf *.ovpn);;Все файлы (*)"
        )
        if not file_path:
            return

        vpn_type = "wireguard" if file_path.endswith(".conf") else "openvpn"
        try:
            subprocess.run(
                ["nmcli", "connection", "import", "type", vpn_type, "file", file_path],
                check=True
            )
            QMessageBox.information(
                self, "Профиль добавлен",
                "Конфигурация успешно импортирована в сетевой менеджер KDE.\n"
                "Подключиться к сети можно через значок сети в системном трее."
            )
            self.refresh_status()
        except subprocess.CalledProcessError as e:
            QMessageBox.critical(
                self, "Ошибка импорта",
                f"Не удалось импортировать файл конфигурации:\n{e}"
            )

    def disconnect_all_vpn(self):
        """Завершает все активные соединения типов vpn и wireguard."""
        vpn_res = subprocess.run(
            ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show", "--active"],
            capture_output=True, text=True
        )
        for line in vpn_res.stdout.splitlines():
            if ":vpn" in line or ":wireguard" in line:
                conn_name = line.split(":")[0]
                subprocess.run(["nmcli", "connection", "down", conn_name])
        self.refresh_status()

    def check_connectivity(self):
        """Проверяет сетевую доступность и DNS через ping."""
        res = subprocess.run(
            ["ping", "-c", "2", "-W", "2", "77.88.8.8"],
            capture_output=True
        )
        if res.returncode == 0:
            QMessageBox.information(
                self, "Диагностика сети",
                "Соединение с сетью Интернет и DNS-серверами работает стабильно."
            )
        else:
            QMessageBox.warning(
                self, "Диагностика сети",
                "Нет ответа от внешнего узла. Проверьте сетевой кабель или подключение Wi-Fi."
            )


if __name__ == "__main__":
    app = QApplication(sys.argv)
    window = NomaNetManager()
    window.show()
    sys.exit(app.exec())
EOF
chmod +x config/includes.chroot/usr/local/bin/noma-net-manager

cat << 'EOF' > config/includes.chroot/usr/share/applications/noma-net-manager.desktop
[Desktop Entry]
Name=Сетевая безопасность и диагностика NomaOS
Comment=Управление межсетевым экраном UFW и защищёнными подключениями
Exec=/usr/local/bin/noma-net-manager
Icon=preferences-system-network
Terminal=false
Type=Application
Categories=Settings;System;Network;
EOF

# ------------------------------------------------------------------------------
# 3.6. Настройки профиля пользователя по умолчанию (/etc/skel)
# ------------------------------------------------------------------------------
cat << 'EOF' > config/includes.chroot/etc/skel/.config/mimeapps.list
[Default Applications]
application/x-ms-dos-executable=noma-win-runner.desktop
application/x-msi=noma-win-runner.desktop
application/x-msdownload=noma-win-runner.desktop
video/mp4=org.kde.haruna.desktop
video/x-matroska=org.kde.haruna.desktop
video/webm=org.kde.haruna.desktop
video/avi=org.kde.haruna.desktop
EOF

cat << 'EOF' > config/includes.chroot/etc/skel/.config/kglobalshortcutsrc
[services][org.kde.plasma-systemmonitor.desktop]
_launch=Ctrl+Shift+Esc

[services][org.kde.dolphin.desktop]
_launch=Meta+E

[kwin]
Show Desktop=Meta+D
Window Close=Alt+F4

[ksmserver]
Lock Session=Meta+L
EOF

echo "=== [4/5]"
mkdir -p config/includes.chroot/etc/calamares/branding/nomaos
cat << 'EOF' > config/includes.chroot/etc/calamares/branding/nomaos/branding.desc
---
componentName: nomaos
welcomeStyleCalamares: true
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 800px,540px
windowPlacement: center
slideshow: "show.qml"
strings:
    productName: "NomaOS"
    shortProductName: "NomaOS"
    version: "1.0"
    shortVersion: "1.0"
    versionedName: "NomaOS 1.0"
    shortVersionedName: "NomaOS 1.0"
    bootloaderEntryName: "NomaOS"
    productUrl: "https://github.com"
    supportUrl: "https://github.com"
images:
    productLogo: "/etc/calamares/branding/debian/debian-logo.png"
    productIcon: "/etc/calamares/branding/debian/debian-logo.png"
    productWelcome: "/etc/calamares/branding/debian/debian-logo.png"
style:
    sidebarBackground: "#232629"
    sidebarText: "#eff0f1"
    sidebarTextSelect: "#3daee9"
    sidebarTextHighlight: "#eff0f1"
EOF
# Настройка графического установщика Calamares

cat << 'EOF' > config/includes.chroot/etc/calamares/settings.conf
modules-search: [ local ]
sequence:
- show:
  - welcome
  - locale
  - keyboard
  - partition
  - users
  - summary
- exec:
  - partition
  - mount
  - unpackfs
  - machineid
  - fstab
  - locale
  - keyboard
  - localecfg
  - users
  - displaymanager
  - networkcfg
  - hwclock
  - packages
  - grubcfg
  - bootloader
  - umount
- show:
  - finished
branding: nomaos
prompt-install: true
dont-chroot: false
oem-setup: false
disable-cancel: false
disable-cancel-during-exec: false
EOF

cat << 'EOF' > config/includes.chroot/etc/calamares/modules/users.conf
defaultGroups:
    - users
    - lp
    - video
    - network
    - storage
    - wheel
    - audio
autologinGroup:  autologin
doAutologin:     false
sudoersGroup:    sudo
setRootPassword: true
doReusePassword: false
passwordRequirements:
    minLength: 4
    maxLength: -1
userShell: /bin/bash
hostname:
    location: EtcFile
    writeHostsFile: true
    template: "nomaos-${cpu}"
EOF

echo "=== [5/5] Хуки предустановки Flatpak, интеграции QML-виджета Kickoff и Wayland ==="

cat << 'EOF' > config/hooks/normal/050-install-flatpaks.hook.chroot
#!/bin/bash
set -e
flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true
update-desktop-database /usr/share/applications
EOF
chmod +x config/hooks/normal/050-install-flatpaks.hook.chroot

cat << 'EOF' > config/hooks/normal/060-system-tweaks.hook.chroot
#!/bin/bash
set -e

# 1. Активация графического сервера Wayland в дисплейном менеджере SDDM
mkdir -p /etc/sddm.conf.d
cat << 'SDDM' > /etc/sddm.conf.d/wayland.conf
[General]
DisplayServer=wayland
SDDM

# 2. Интеграция нативной QML-кнопки «Обновить и выключить» в нижнюю панель меню Kickoff
KICKOFF_SRC="/usr/share/plasma/plasmoids/org.kde.plasma.kickoff"
KICKOFF_DST="/usr/local/share/plasma/plasmoids/org.kde.plasma.kickoff"
if [ -d "$KICKOFF_SRC" ]; then
    mkdir -p /usr/local/share/plasma/plasmoids
    cp -r "$KICKOFF_SRC" "$KICKOFF_DST"
    cp /usr/local/share/nomaos/NomaUpdateShutdownAction.qml "$KICKOFF_DST/contents/ui/"
    if [ -f "$KICKOFF_DST/contents/ui/Footer.qml" ]; then
        python3 - << 'PYEOF'
p = "/usr/local/share/plasma/plasmoids/org.kde.plasma.kickoff/contents/ui/Footer.qml"
txt = open(p, encoding="utf-8").read()
if "NomaUpdateShutdownAction" not in txt and "id: leaveButtons" in txt:
    txt = txt.replace("id: leaveButtons", "id: leaveButtons\n        NomaUpdateShutdownAction {}")
    open(p, "w", encoding="utf-8").write(txt)
PYEOF
    fi
fi

# 3. Включение службы межсетевого экрана UFW по умолчанию при загрузке системы
systemctl enable ufw
ufw default deny incoming
ufw default allow outgoing
echo "KWIN_FORCE_SW_CURSOR=1" >> /etc/environment
cp -f /etc/calamares/branding/debian/show.qml /etc/calamares/branding/nomaos/ 2>/dev/null || true
sed -i 's/^# *ru_RU.UTF-8/ru_RU.UTF-8/' /etc/locale.gen
sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
mkdir -p /etc/polkit-1/rules.d
cat << 'PK' > /etc/polkit-1/rules.d/49-calamares-live.rules
polkit.addRule(function(action, subject) { if (action.id == "com.github.calamares.calamares.pkexec.run" && subject.user == "user") { return polkit.Result.YES; } });
PK
rm -f /etc/skel/Desktop/install-debian.desktop /usr/share/applications/install-debian.desktop
mkdir -p /etc/skel/Desktop
cat << 'INST' > /etc/skel/Desktop/install-nomaos.desktop
[Desktop Entry]
Name=Установить NomaOS 1.0
Comment=Установка NomaOS 1.0 на диск
Exec=pkexec calamares
Icon=calamares
Terminal=false
Type=Application
Categories=System;
INST
chmod +x /etc/skel/Desktop/install-nomaos.desktop
EOF
chmod +x config/hooks/normal/060-system-tweaks.hook.chroot

echo "=== Генерация загрузочного ISO-образа NomaOS 1.0 ==="
lb config \
  --distribution bookworm --mirror-bootstrap "http://mirror.yandex.ru/debian/" --mirror-chroot "http://mirror.yandex.ru/debian/" --mirror-binary "http://mirror.yandex.ru/debian/" \
  --architecture amd64 \
  --archive-areas "main contrib non-free non-free-firmware" \
  --debian-installer live \
  --debian-installer-gui true \
  --iso-application "NomaOS" \
  --iso-volume "NomaOS_1.0_amd64" \
  --memtest none \
  --win32-loader false

lb build

mv live-image-amd64.hybrid.iso ../NomaOS_1.0_amd64.iso
cd ..

echo "ГОТОВО! Образ сохранён как: $(pwd)/NomaOS_1.0_amd64.iso"
