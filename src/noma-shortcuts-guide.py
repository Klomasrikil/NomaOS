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
