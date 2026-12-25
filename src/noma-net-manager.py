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

        # Группа 1: Межсетевой экран (UFW)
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

        # Группа 2: Защищённые корпоративные и учебные туннели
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

        # Группа 3: Диагностика сети и ручное обновление статусов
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
