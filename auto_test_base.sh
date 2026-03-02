#!/bin/bash

DEVICE_NAME=$(dmidecode -s system-product-name | tr -d '[:space:]' | tr '/' '_')
RUN_MARKER="/tmp/.script_run"
PACKAGES="dialog ssh lshw dmidecode v4l-utils fio bolt edid-decode upower iperf3 iw cheese \
vainfo alsa-utils blueman bluez bluetooth"
SOURCES_LIST_ASTRA="/etc/apt/sources.list"


check_previous_run() {
    if [ -f "$RUN_MARKER" ]; then
        main_menu
        return 0
    else
        touch "$RUN_MARKER"
        create_dir
        wifi_connect
        what_system
        main_menu
        return 0
    fi
}


what_system() {
    if [ -f /etc/astra_version ] || grep -qi "Astra" /etc/os-release; then
        prepare_system_astra
    elif [ -f /etc/altlinux-release ] || grep -qi "Workstation" /etc/os-release; then
        prepare_system_alt
    elif [ -f /etc/redos-release ] || grep -qi "RED OS" /etc/os-release; then
        prepare_system_redos
    elif [ -f /etc/alteros-release ] || grep -qi "AlterOS" /etc/os-release; then
        prepare_system_alteros
    elif [ -f /etc/rosa-release ] || grep -qi "ROSA" /etc/os-release; then
        prepare_system_rosa
    else
        echo "Ошибка: Не удалось определить операционную систему (поддерживаются только \
        Astra Linux, ALT Workstation, RedOS, AlterOS, ROSA)"
        exit 1
    fi
}


show_logo() {
    cat << "EOF"
    
     █████╗  ██████╗         ████████╗███████╗███████╗████████╗
    ██╔══██╗██╔═══██╗        ╚══██╔══╝██╔════╝██╔════╝╚══██╔══╝
    ███████║██║   ██║           ██║   █████╗  ███████╗   ██║   
    ██╔══██║██║▄▄ ██║           ██║   ██╔══╝  ╚════██║   ██║   
    ██║  ██║╚██████╔╝███████╗   ██║   ███████╗███████║   ██║   
    ╚═╝  ╚═╝ ╚══▀▀═╝ ╚══════╝   ╚═╝   ╚══════╝╚══════╝   ╚═╝   
                                                           
                            v1.0.3
EOF
}


create_dir() {
    if [ -z "$DEVICE_NAME" ]; then
        DEVICE_NAME="UnknownDevice"
        mkdir -p "./$DEVICE_NAME"
        chmod -R 777 $DEVICE_NAME
    else
        mkdir -p "./$DEVICE_NAME"
        chmod -R 777 $DEVICE_NAME
    fi
}


wifi_connect() {
    if ! command -v nmcli >/dev/null 2>&1; then
        echo "Ошибка: nmcli не найден. Убедитесь, что NetworkManager установлен."
        return 0
    fi

    if nmcli -t -f TYPE,STATE device | grep -q '^ethernet:connected'; then
        echo "Устройство уже подключено к сети через кабель. Пропускаю настройку и подключение к WiFi."
        return 0
    fi

    if nmcli -t -f GENERAL.CONNECTION dev show | grep -q "^${SSID}$"; then
        echo "Устройство уже подключено к $SSID"
        return 0
    fi

    if nmcli connection show | grep -q "$SSID"; then
        return 0
    else
        nmcli connection add type wifi con-name "$SSID" ssid "$SSID" wifi-sec.key-mgmt wpa-psk wifi-sec.psk \
        "$PASSWORD" >/dev/null 2>&1
        nmcli connection up "$SSID" >/dev/null 2>&1
    fi

    if nmcli -t -f GENERAL.STATE dev show | grep -q "connected"; then
        return 0
    else
        echo "Не удалось подключиться к $SSID. Продолжаю выполнение скрипта..."
        return 0
    fi
}


prepare_system_astra() {
    local deb_line="deb [trusted=yes] http://deb.debian.org/debian/ bullseye main contrib non-free"
    local deb_src_line="deb-src [trusted=yes] http://deb.debian.org/debian/ bullseye main contrib non-free"

    if ! grep -qF "$deb_line" "$SOURCES_LIST_ASTRA"; then
        echo "$deb_line" >> "$SOURCES_LIST_ASTRA"
    fi

    if ! grep -qF "$deb_src_line" "$SOURCES_LIST_ASTRA"; then
        echo "$deb_src_line" >> "$SOURCES_LIST_ASTRA"
    fi

    FAILED_PACKAGES=()

    apt update > /dev/null 2>&1

    for package in $PACKAGES; do
        apt-get install -y --no-install-recommends "$package" > /dev/null 2>&1
        if [ $? -ne 0 ]; then
            FAILED_PACKAGES+=("$package")
        fi
    done

    if [ ${#FAILED_PACKAGES[@]} -ne 0 ]; then
        echo "Установка завершена с ошибками. Не удалось установить следующие пакеты:"
        for pkg in "${FAILED_PACKAGES[@]}"; do
            echo "- $pkg"
        done
        sleep 3
    fi
}


prepare_system_alt() {
    FAILED_PACKAGES=()

    echo "Обновление списка пакетов..." && sleep 2
    apt-get update > /dev/null 2>&1 || {
        echo "Ошибка: Не удалось обновить список пакетов"
        exit 1
    }

    if grep -qi 'VERSION="10.0' /etc/os-release; then
        sed -i '120s/^#//' /etc/sudoers
        sed -i '123s/^#//' /etc/sudoers
        sed -i '126s/^#//' /etc/sudoers
    elif grep -qi 'VERSION="11.0' /etc/os-release; then
        sed -i '137s/^#//' /etc/sudoers
        sed -i '143s/^#//' /etc/sudoers
    fi

    for package in $PACKAGES; do
        apt-get install -y "$package" > /dev/null 2>&1
        if [ $? -ne 0 ]; then
            FAILED_PACKAGES+=("$package")
        fi
    done

    if [ ${#FAILED_PACKAGES[@]} -ne 0 ]; then
        echo "Установка завершена с ошибками. Не удалось установить следующие пакеты:"
        for pkg in "${FAILED_PACKAGES[@]}"; do
            echo "- $pkg"
        done
    fi
}


prepare_system_redos() {
    FAILED_PACKAGES=()

    for package in $PACKAGES; do
        dnf install -y "$package" > /dev/null 2>&1
        if [ $? -ne 0 ]; then
            FAILED_PACKAGES+=("$package")
        fi
    done

    if [ ${#FAILED_PACKAGES[@]} -ne 0 ]; then
        echo "Установка завершена с ошибками. Не удалось установить следующие пакеты:"
        for pkg in "${FAILED_PACKAGES[@]}"; do
            echo "- $pkg"
        done
    fi
}


prepare_system_alteros() {
    FAILED_PACKAGES=()
    for package in $PACKAGES; do
        dnf install -y "$package" > /dev/null 2>&1
        if [ $? -ne 0 ]; then
            FAILED_PACKAGES+=("$package")
        fi
    done

    if [ ${#FAILED_PACKAGES[@]} -eq 0 ]; then
        echo "Все пакеты успешно установлены"
    else
        echo "Установка завершена с ошибками. Не удалось установить следующие пакеты:"
        for pkg in "${FAILED_PACKAGES[@]}"; do
            echo "- $pkg"
        done
    fi
}


prepare_system_rosa() {
    FAILED_PACKAGES=()
    for package in $PACKAGES; do
        dnf install -y "$package" > /dev/null 2>&1
        if [ $? -ne 0 ]; then
            FAILED_PACKAGES+=("$package")
        fi
    done

    if [ ${#FAILED_PACKAGES[@]} -ne 0 ]; then
        echo "Установка завершена с ошибками. Не удалось установить следующие пакеты:"
        for pkg in "${FAILED_PACKAGES[@]}"; do
            echo "- $pkg"
        done
    fi
}


device_test_menu() {
    while true; do
        choice=$(dialog --menu "Выберите тип тестирования" 12 50 2 \
            "1" "Тестирование USB устройств" \
            "2" "Тестирование PCI устройств" 2>&1 >/dev/tty)
        
        if [ $? -ne 0 ]; then
            dialog --msgbox "Возврат в предыдущее меню." 10 40
            return
        fi

        case $choice in
            1)
                test_usb_devices
                ;;
            2)
                test_pci_devices
                ;;
        esac
    done
}


test_usb_devices() {
    usb_items=$(dialog --inputbox "Введите количество USB устройств \
    (включая кардридер):\n(Нажмите Cancel для выхода)" 10 50 2>&1 >/dev/tty)
    if [ $? -ne 0 ] || [ -z "$usb_items" ]; then
        dialog --msgbox "Тестирование USB устройств отменено." 10 40
        return
    fi
    touch "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
    lsusb >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
    echo "-------------------------------------" >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
    echo " " >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"

    for i in $(seq 1 "$usb_items"); do
        name=$(dialog --inputbox "Введите название USB устройства $i:\n(Нажмите Cancel для выхода)" \
        10 50 2>&1 >/dev/tty)
        if [ $? -ne 0 ] || [ -z "$name" ]; then
            dialog --msgbox "Тестирование USB устройств прервано." 10 40
            return
        fi
        echo "$name" >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
        lsusb -t >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
        echo "-------------------------------------" >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
        echo " " >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"

        usb_device=""
        if [ -b "/dev/sda" ]; then
            if udevadm info -q property -n /dev/sda | grep -q "ID_BUS=ata"; then
                if [ -b "/dev/sdb" ] && udevadm info -q property -n /dev/sdb | grep -q "ID_BUS=usb"; then
                    usb_device="/dev/sdb"
                fi
            else
                if udevadm info -q property -n /dev/sda | grep -q "ID_BUS=usb"; then
                    usb_device="/dev/sda"
                fi
            fi
        fi

        if [ -z "$usb_device" ]; then
            usb_device=$(dialog --inputbox "Не удалось определить USB устройство автоматически.\nВведите \
            путь к устройству (например, /dev/sdb):\n(Нажмите Cancel для выхода)" 10 50 2>&1 >/dev/tty)
            if [ $? -ne 0 ] || [ -z "$usb_device" ]; then
                dialog --msgbox "Тестирование USB устройств прервано." 10 40
                return
            fi
        fi

        if [ ! -b "$usb_device" ] || ! udevadm info -q property -n "$usb_device" | grep -q "ID_BUS=usb"; then
            dialog --msgbox "Устройство $usb_device не существует или не является USB устройством!" 10 50
            continue
        fi

        dialog --infobox "Запуск теста чтения для $name ($usb_device)..." 10 50
        fio --filename=$usb_device --direct=1 --buffered=0 --rw=read --bs=1M --ioengine=libaio --iodepth=256 \
            --runtime=10s --numjobs=4 --time_based=1 --group_reporting --name=read --eta-newline=1 | grep "READ" \
            >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
        
        dialog --infobox "Запуск теста записи для $name ($usb_device)..." 10 50
        fio --filename=$usb_device --direct=1 --buffered=0 --rw=write --bs=1M --ioengine=libaio --iodepth=256 \
            --runtime=10s --numjobs=4 --time_based=1 --group_reporting --name=write --eta-newline=1 | grep "WRITE" \
            >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"

        echo "-------------------------------------" >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
        echo " " >> "./$DEVICE_NAME/${usb_items}_usb_on_platform.txt"
        dialog --extra-button --extra-label "Прервать" --ok-label "Продолжить" --msgbox "Вытащите USB \
        устройство и подключите к следующему порту, затем нажмите Продолжить.\nИли \
        нажмите Прервать для выхода." 10 50
        if [ $? -eq 3 ]; then
            dialog --msgbox "Тестирование USB устройств прервано." 10 40
            return
        fi
    done
    dialog --msgbox "Тест USB устройств завершен!" 10 40
}


test_pci_devices() {
    touch "./$DEVICE_NAME/pci_devices_on_platform.txt"
    lspci >> "./$DEVICE_NAME/pci_devices_on_platform.txt"
    echo "-------------------------------------" >> "./$DEVICE_NAME/pci_devices_on_platform.txt"
    echo " " >> "./$DEVICE_NAME/pci_devices_on_platform.txt"
    
    dialog --msgbox "Информация о PCI устройствах записана в файл.\nТестирование PCI устройств завершено!" 10 50
    return
}


ethtool_logs() {
    local output_file="./$DEVICE_NAME/eth_log.txt"
    local eth_device=""

    eth_device=$(ip link show | grep -E "^[0-9]+: (eth|en|ens|enp|eno)[^:]*:" | awk -F: '{print $2}' | tr -d ' ' | while read dev; do
        if ip link show "$dev" | grep -q "state UP" && [ "$dev" != "lo" ]; then
            echo "$dev"
            break
        fi
    done)
    
    if [ -z "$eth_device" ] && command -v nmcli >/dev/null 2>&1; then
        eth_device=$(nmcli -t -f DEVICE,TYPE,STATE dev | grep 'ethernet:connected' | cut -d: -f1 | head -n1)
    fi
    
    if [ -z "$eth_device" ]; then
        echo "$(date): Ethernet устройство не найдено" >> "$output_file"
        return 1
    fi
    
    echo "=== Информация ethtool для $eth_device ($(date)) ===" >> "$output_file"
    
    if command -v ethtool >/dev/null 2>&1; then
        ethtool "$eth_device" >> "$output_file" 2>/dev/null
        echo "" >> "$output_file"
        echo "=== Статистика ===" >> "$output_file"
        ethtool -S "$eth_device" >> "$output_file" 2>/dev/null
        echo "" >> "$output_file"
        echo "=== Настройки ===" >> "$output_file"
        ethtool -k "$eth_device" >> "$output_file" 2>/dev/null
        echo "" >> "$output_file"
    else
        echo "ethtool не установлен" >> "$output_file"
        return 1
    fi
}


base_logs() {
    clear
    edid_check
    sleep 1
    ethtool_logs
    sleep 1
    upower -d > "./$DEVICE_NAME/smart_battery_log.txt" >/dev/null 2>&1
    sleep 1
    lshw > "./$DEVICE_NAME/lshw_log.txt" >/dev/null 2>&1
    sleep 1
    dmidecode > "./$DEVICE_NAME/dmidecode_log.txt" >/dev/null 2>&1
    sleep 1
    update-pciids >/dev/null 2>&1
    sleep 1
    lspci -knn > "./$DEVICE_NAME/pci_log.txt" >/dev/null 2>&1
    echo "-------------------------------------" >> "./$DEVICE_NAME/pci_log.txt"
    sleep 1
    lspci -tvv >> "./$DEVICE_NAME/pci_log.txt" >/dev/null 2>&1
    echo "-------------------------------------" >> "./$DEVICE_NAME/pci_log.txt"
    sleep 1
    sudo lspci -vv -s $(lspci | grep -i network | cut -d' ' -f1) >> "./$DEVICE_NAME/pci_log.txt" >/dev/null 2>&1
    echo "-------------------------------------" >> "./$DEVICE_NAME/pci_log.txt"
    sleep 1
    iw list > "./$DEVICE_NAME/wifi_log.txt" >/dev/null 2>&1
    sleep 1
    camera_logs
    sleep 1
    os_info
}


edid_check() {
    ACTIVE_MONITOR=$(ls /sys/class/drm/ | grep -E 'card[0-9]+-[a-zA-Z0-9-]+' | while read -r card; do
        if [ -f "/sys/class/drm/$card/status" ] && [ "$(cat /sys/class/drm/$card/status)" = "connected" ]; then
            echo "$card"
            break
        fi
    done)

    if [ -z "$ACTIVE_MONITOR" ]; then
        echo "No active monitor found."
        return 1
    fi

    edid-decode -L -c -X -n "/sys/class/drm/$ACTIVE_MONITOR/edid" > "./$DEVICE_NAME/edid.txt"
}


test_monitors() {
    local monitor_count=0
    local prev_monitors="/tmp/xrandr_prev_monitors.txt"
    local curr_monitors="/tmp/xrandr_curr_monitors.txt"
    local curr_output="/tmp/xrandr_curr_output.txt"
    local log_dir="./$DEVICE_NAME"
    local log_file="$log_dir/xrandr_log.txt"

    mkdir -p "$log_dir" || {
        dialog --msgbox "Ошибка создания директории $log_dir!" 10 40
        return 1
    }

    : > "$prev_monitors"
    : > "$curr_monitors"
    : > "$curr_output"

    local first_run=1

    while true; do
        dialog --extra-button --extra-label "Отмена" --ok-label "Продолжить" \
            --msgbox "Подключите внешний монитор №$((monitor_count + 1)), затем нажмите Продолжить.\nИли \
            нажмите Отмена для завершения тестирования." 10 50
        local dialog_result=$?

        if [ $dialog_result -eq 3 ]; then
            if [ $monitor_count -eq 0 ]; then
                dialog --msgbox "Тестирование мониторов отменено. Данные не собраны." 10 40
            else
                dialog --msgbox "Тестирование мониторов завершено. Данные для $monitor_count монитора(ов) \
                сохранены." 10 40
            fi
            rm -f "$prev_monitors" "$curr_monitors" "$curr_output"
            return
        fi

        dialog --infobox "Сбор информации о мониторе №$((monitor_count + 1))..." 10 40

        DISPLAY=:0 xrandr > "$curr_output" 2>/dev/null
        if [ $? -eq 0 ]; then
            grep " connected" "$curr_output" > "$curr_monitors"

            if [ ! -s "$curr_monitors" ]; then
                dialog --msgbox "Монитор №$((monitor_count + 1)): не обнаружено подключённых мониторов!" 10 40
                continue
            fi

            if [ $first_run -eq 1 ]; then
                ((monitor_count++))
                local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
                {
                    echo "----- Monitor $monitor_count ($timestamp) -----"
                    echo "Connected monitors (all):"
                    cat "$curr_monitors"
                    echo -e "\nDetailed output (all):"
                    cat "$curr_output"
                    echo "-------------------------------------"
                    echo
                } >> "$log_file"
                cp "$curr_monitors" "$prev_monitors"
                first_run=0
                dialog --infobox "Монитор №$monitor_count успешно добавлен!" 10 40
                sleep 2
            else
                local new_monitors="/tmp/xrandr_new_monitors.txt"
                grep -Fvxf "$prev_monitors" "$curr_monitors" > "$new_monitors"
                if [ -s "$new_monitors" ]; then
                    while IFS= read -r monitor_line; do
                        local monitor_name=$(echo "$monitor_line" | awk '{print $1}')
                        if [ "$monitor_name" = "eDP-1" ]; then
                            continue
                        fi
                        ((monitor_count++))
                        local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
                        {
                            echo "----- Monitor $monitor_count ($timestamp) -----"
                            echo "Connected monitors:"
                            echo "$monitor_line"
                            echo -e "\nDetailed output:"
                            awk -v mon="$monitor_name" '
                                $1 == mon && $2 == "connected" {p=1}
                                $1 != mon && $2 == "connected" {p=0}
                                p {print}' "$curr_output"
                            echo "-------------------------------------"
                            echo
                        } >> "$log_file"
                        echo "$monitor_line" >> "$prev_monitors"
                    done < "$new_monitors"
                    dialog --infobox "Монитор(ы) успешно добавлен(ы)!" 10 40
                    sleep 2
                else
                    dialog --infobox "Монитор №$((monitor_count + 1)): новых мониторов не обнаружено." 10 40
                    sleep 2
                fi
                rm -f "$new_monitors"
            fi
        else
            dialog --msgbox "Ошибка при сборе данных для монитора №$((monitor_count + 1))!" 10 40
            local timestamp=$(date '+%Y-%m-d %H:%M:%S')
            {
                echo "----- Monitor $((monitor_count + 1)) ($timestamp) -----"
                echo "Error collecting data for monitor $((monitor_count + 1))"
                echo "-------------------------------------"
                echo
            } >> "$log_file"
        fi
    done

    rm -f "$prev_monitors" "$curr_monitors" "$curr_output"
}


test_network() {
    local server_ip_wifi server_ip_ethernet wifi_dev ethernet_dev wifi_port ethernet_port
    server_ip_wifi=$(dialog --inputbox "Введите адрес iperf3 сервера для Wi-Fi:" 10 50 2>&1 >/dev/tty)
    [ -z "$server_ip_wifi" ] && { dialog --msgbox "Адрес Wi-Fi сервера не введён. Тестирование Wi-Fi \
    пропущено." 10 50; server_ip_wifi=""; }
    if [ -n "$server_ip_wifi" ]; then
        wifi_port=$(dialog --inputbox "Введите порт для Wi-Fi теста (по умолчанию 5202):" 10 50 5202 \
        2>&1 >/dev/tty)
        [ -z "$wifi_port" ] && wifi_port=5202
    fi

    server_ip_ethernet=$(dialog --inputbox "Введите адрес iperf3 сервера для Ethernet:" 10 50 2>&1 >/dev/tty)
    [ -z "$server_ip_ethernet" ] && { dialog --msgbox "Адрес Ethernet сервера не введён. Тестирование \
    Ethernet пропущено." 10 50; server_ip_ethernet=""; }
    if [ -n "$server_ip_ethernet" ]; then
        ethernet_port=$(dialog --inputbox "Введите порт для Ethernet теста (по умолчанию 5203):" \
        10 50 5203 2>&1 >/dev/tty)
        [ -z "$ethernet_port" ] && ethernet_port=5203
    fi

    if [ -z "$server_ip_wifi" ] && [ -z "$server_ip_ethernet" ]; then
        dialog --msgbox "Не введён ни один адрес сервера. Тестирование не выполнено." 10 50
        return 1
    fi

    dialog --msgbox "Подключение всех устройств. SSH сессии могут завершиться.\n" 10 50
    sleep 2

    if [ -n "$server_ip_wifi" ]; then
        wifi_dev=$(nmcli -t -f DEVICE,TYPE dev | grep wifi | cut -d: -f1 | head -n 1)
        if [ -n "$wifi_dev" ]; then
            dialog --infobox "Тестирование Wi-Fi ($wifi_dev)..." 10 40
            iperf3 -c "$server_ip_wifi" -p "$wifi_port" > "./$DEVICE_NAME/iperf_result_wifi_$wifi_dev.txt" \
            2>/dev/null
            if [ $? -eq 0 ]; then
                dialog --infobox "Тестирование Wi-Fi завершено." 10 40
            else
                dialog --infobox "Ошибка при тестировании Wi-Fi." 10 40
            fi
        else
            dialog --msgbox "Wi-Fi устройство не найдено." 10 40
        fi
    fi

    if [ -n "$server_ip_ethernet" ]; then
        ethernet_dev=$(nmcli -t -f DEVICE,TYPE dev | grep ethernet | cut -d: -f1)
        if [ -n "$ethernet_dev" ]; then
            dialog --infobox "Тестирование Ethernet ($ethernet_dev)..." 10 40
            iperf3 -c "$server_ip_ethernet" -p "$ethernet_port" > \
            "./$DEVICE_NAME/iperf_result_ethernet_$ethernet_dev.txt" 2>/dev/null
            if [ $? -eq 0 ]; then
                dialog --infobox "Тестирование Ethernet завершено." 10 40
            else
                dialog --infobox "Ошибка при тестировании Ethernet." 10 40
            fi
        else
            dialog --msgbox "Ethernet устройство не найдено." 10 40
        fi
    fi

    dialog --msgbox "Тест сети завершён!" 10 40
}


dmesg_log() {
    dmesg --follow >> "./$DEVICE_NAME/dmesg_log.txt"
    dialog --sleep 1 --title "Готово" --infobox "\n\n         Логи dmesg собраны!" 7 40
}


os_info() {
    local de_name="$1"
    case "${de_name,,}" in
        kde)
            plasmashell --version 2>/dev/null | awk '/plasmashell/ {print $2}' || echo "Unknown"
            ;;
        gnome)
            gnome-shell --version 2>/dev/null | awk '{print $3}' || echo "Unknown"
            ;;
        xfce)
            xfce4-panel --version 2>/dev/null | awk '/xfce4-panel/ {print $2}' || echo "Unknown"
            ;;
        lxde)
            lxpanel --version 2>/dev/null | awk '{print $2}' || echo "Unknown"
            ;;
        mate)
            mate-panel --version 2>/dev/null | awk '{print $2}' || echo "Unknown"
            ;;
        cinnamon)
            cinnamon --version 2>/dev/null | awk '{print $2}' || echo "Unknown"
            ;;
        openbox)
            openbox --version 2>/dev/null | awk '{print $2}' || echo "Unknown"
            ;;
        icewm)
            icewm --version 2>/dev/null | awk '{print $2}' || echo "Unknown"
            ;;
        *)
            echo "Unknown"
            ;;
    esac
}


test_bat() {
    OUTPUT_FILE="./$DEVICE_NAME/bat_stats_$(date +%d.%m.%Y_%H:%M:%S).txt"
    UPDATE_INTERVAL=600
    VIDEO_PID=""

    USER_INTERVAL=$(dialog --inputbox "Введите период опроса (секунд, по умолчанию 420):" \
    10 50 2>&1 >/dev/tty)
    if [[ "$USER_INTERVAL" =~ ^[0-9]+$ ]] && [ "$USER_INTERVAL" -gt 0 ]; then
        UPDATE_INTERVAL=$USER_INTERVAL
    fi

    dialog --title "Выбор режима теста" \
           --menu "Выберите режим тестирования:" 10 40 2 \
           1 "Режим рабочего стола" \
           2 "Режим видео" \
           2>/tmp/mode_choice
    [ $? -ne 0 ] && clear && echo "Выбор режима отменен" && return 1
    TEST_MODE=$(cat /tmp/mode_choice)
    rm -f /tmp/mode_choice

    case $TEST_MODE in
        1)
            MODE_TITLE="Режим рабочего стола"
            ;;
        2)
            MODE_TITLE="Режим видео"
            set_volume
            if command -v wget >/dev/null 2>&1; then
                if [ $? -eq 0 ]; then
                    if command -v vlc >/dev/null 2>&1; then
                        # Код для воспроизведения видео
                        echo "Воспроизведение видео..." >> "$OUTPUT_FILE"
                    else
                        echo "vlc не установлен, невозможно воспроизвести видео" >> "$OUTPUT_FILE"
                    fi
                else
                    echo "Не удалось загрузить видео" >> "$OUTPUT_FILE"
                fi
            else
                echo "wget не установлен, невозможно загрузить видео" >> "$OUTPUT_FILE"
            fi
            ;;
        *)
            MODE_TITLE="Неизвестный режим"
            ;;
    esac

    START_TIME=$(date +%s)
    last_update=$START_TIME

    get_battery_percentage() {
        if [ -d /sys/class/power_supply/BAT0 ]; then
            local capacity=$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null)
            [ -n "$capacity" ] && echo "$capacity" || echo "N/A"
        else
            echo "N/A"
        fi
    }

    get_power_consumption() {
        if upower -e | grep -q battery; then
            voltage=$(upower -i $(upower -e | grep battery) | grep voltage | awk '{print $2}' 2>/dev/null)
            if [ -n "$voltage" ]; then
                echo "$voltage"
            else
                echo "N/A"
            fi
        else
            echo "N/A (No battery)"
        fi
    }

    get_remaining_time() {
        upower -i $(upower -e | grep battery) | grep -E "time to empty" | awk '{print $4" "$5}'
    }

    format_time() {
        local elapsed=$1
        local hours=$((elapsed / 3600))
        local minutes=$(( (elapsed % 3600) / 60 ))
        local seconds=$((elapsed % 60))
        printf "%02d:%02d:%02d" $hours $minutes $seconds
    }

    log_stats() {
        local battery=$1
        local power=$2
        local elapsed=$3
        local remaining=$4
        local formatted_time=$(format_time $elapsed)
        echo "$(date '+%Y-%m-%d %H:%M:%S')" >> "$OUTPUT_FILE"
        echo "Режим теста: $MODE_TITLE" >> "$OUTPUT_FILE"
        echo "Прошедшее время: ${formatted_time}" >> "$OUTPUT_FILE"
        echo "Уровень заряда батареи: ${battery}%" >> "$OUTPUT_FILE"
        echo "Потребляемая мощность: ${power}" >> "$OUTPUT_FILE"
        echo "Расчетное время работы батареи: ${remaining}" >> "$OUTPUT_FILE"
        echo "----------------------------------------" >> "$OUTPUT_FILE"
    }

    echo "Журнал системных статистик" > "$OUTPUT_FILE"
    echo "Режим теста: $MODE_TITLE" >> "$OUTPUT_FILE"
    echo "Начало: $(date)" >> "$OUTPUT_FILE"
    echo "Интервал автообновления: ${UPDATE_INTERVAL} секунд" >> "$OUTPUT_FILE"
    echo "----------------------------------------" >> "$OUTPUT_FILE"

    while true; do
        CURRENT_TIME=$(date +%s)
        ELAPSED_TIME=$((CURRENT_TIME - START_TIME))
        BATTERY=$(get_battery_percentage)
        POWER=$(get_power_consumption)
        REMAINING_TIME=$(get_remaining_time)
        FORMATTED_TIME=$(format_time $ELAPSED_TIME)
        if [ $((CURRENT_TIME - last_update)) -ge $UPDATE_INTERVAL ]; then
            log_stats "$BATTERY" "$POWER" "$ELAPSED_TIME" "$REMAINING_TIME"
            last_update=$CURRENT_TIME
        fi
        MESSAGE="Системная статистика:\n"
        MESSAGE+="Режим теста: $MODE_TITLE\n"
        MESSAGE+="Прошедшее время: ${FORMATTED_TIME}\n"
        MESSAGE+="Уровень заряда батареи: ${BATTERY}%\n"
        MESSAGE+="Потребляемая мощность: ${POWER}\n"
        MESSAGE+="Расчетное время работы батареи: ${REMAINING_TIME}\n"
        MESSAGE+="Следующее автообновление через $((UPDATE_INTERVAL - (CURRENT_TIME - last_update))) секунд\n"
        dialog --title "Монитор системы - $MODE_TITLE" \
               --timeout $UPDATE_INTERVAL \
               --ok-label "Стоп" \
               --msgbox "$MESSAGE" 15 50
        EXIT_CODE=$?
        case $EXIT_CODE in
            0)
                echo "Скрипт остановлен пользователем: $(date)" >> "$OUTPUT_FILE"
                [ -n "$VIDEO_PID" ] && kill $VIDEO_PID 2>/dev/null
                break
                ;;
            1|255)
                if [ $EXIT_CODE -eq 1 ]; then
                    echo "Скрипт завершен (Отмена): $(date)" >> "$OUTPUT_FILE"
                    [ -n "$VIDEO_PID" ] && kill $VIDEO_PID 2>/dev/null
                    break
                fi
                ;;
        esac
    done
    clear
    return
}


test_camera() {
    if [ -e /dev/video0 ]; then
        cheese --device=/dev/video0 >/dev/null 2>&1 &
        CHEESE_PID=$!
        sleep 10
        kill $CHEESE_PID
    else
        echo "Камера не обнаружена. Проверьте подключение устройства."
        exit 1
    fi
}


camera_logs() {
    {
        v4l2-compliance
        echo "====================================="
        v4l2-ctl --list-formats-ext
    } > "./$DEVICE_NAME/camera-test.txt"
    for i in $(ip a | awk '{print $2}' | grep '[^a-z]:$' | sed 's/://g'); do
        ethtool "$i" >> "./$DEVICE_NAME/eth_log.txt" >/dev/null 2>&1
    done
}


transfer_logs() {
    dialog --msgbox "Функция передачи логов (scp) еще не реализована." 10 40
}


all_tests() {
    dialog --infobox "Запуск всех тестов..." 10 40
    test_usb_devices
    test_monitors
    test_network
    test_camera
    base_logs
    dmesg_log
    dialog --msgbox "Все тесты выполнены!" 10 40
}


main_menu() {
    while true; do
        choice=$(dialog --title "Main Menu" --menu "Выберите действие:" 20 60 12 \
            1 "USB/SSD test" \
            2 "Monitor test" \
            3 "Network test" \
            4 "Camera test" \
            5 "Base logs" \
            6 "Dmesg logs" \
            7 "Battery test" \
            8 "Transfer logs (scp)" \
            9 "Run all tests" 2>&1 >/dev/tty)
        
        [ -z "$choice" ] && clear && exit 0
        
        case "$choice" in
            1) device_test_menu ;;
            2) test_monitors ;;
            3) test_network ;;
            4) test_camera ;;
            5) base_logs ;;
            6) dmesg_log ;;
            7) test_bat ;;
            8) transfer_logs ;;
            9) all_tests ;;
        esac
    done
    return 0
}

show_logo
check_previous_run