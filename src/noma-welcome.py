#!/usr/bin/env python3

-- coding: utf-8 --

"""
Утилита: noma-welcome (Мастер первого запуска NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-welcome
Назначение: Графическая первичная настройка рабочего стола KDE Plasma
(переключение цветовой схемы, выбор темы курсора, управление правами sudo
и автозапуском) полностью в графическом режиме без использования терминала.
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

Путь к ярлыку автозапуска в профиле текущего пользователя

AUTOSTART_FILE = os.path.expanduser("~/.config/autostart/noma-welcome.desktop")
class NomaWelcomeApp(QWidget):
"""Класс главного окна мастера первичной настройки операционной системы NomaOS."""
def init(self):
super().init()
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

Секция 1: Выбор цветовой схемы рабочего стола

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

Секция 2: Выбор темы курсора мыши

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

Управление правами администратора (sudo) без использования терминала

self.sudo_cb = QCheckBox("Права администратора (sudo)")
is_sudo = "sudo" in subprocess.run(["groups"], capture_output=True, text=True).stdout.split()
self.sudo_cb.setChecked(is_sudo)
self.sudo_cb.stateChanged.connect(self.toggle_sudo)
layout.addWidget(self.sudo_cb)
# Нижняя панель: управление автозапуском и выход
bottom_layout = QHBoxLayout()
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
"""Добавляет или удаляет текущего пользователя из группы sudo через PolicyKit (pkexec)."""
user = getpass.getuser()
cmd = (
["pkexec", "usermod", "-aG", "sudo", user]
if state == Qt.CheckState.Checked.value
else ["pkexec", "gpasswd", "-d", user, "sudo"]
)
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
if name == "main":
app = QApplication(sys.argv)
window = NomaWelcomeApp()
window.show()
sys.exit(app.exec())