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
