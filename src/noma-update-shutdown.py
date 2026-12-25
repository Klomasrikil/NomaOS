#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Утилита: noma-update-shutdown (Графическое обновление перед выключением NomaOS 1.0)
Расположение исполняемого файла в системе: /usr/local/bin/noma-update-shutdown
Назначение: Заменяет консольное обновление системы на нативное окно PyQt6 с индикатором
прогресса (QProgressBar). Выполняет обновление пакетов APT и Flatpak, после чего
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
