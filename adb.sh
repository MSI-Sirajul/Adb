#!/bin/bash

# --- কালার কোড এবং UI ফাংশন ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# স্ক্রিন পরিষ্কার করে এবং ব্যানার দেখায়
function show_banner() {
    clear
    echo -e "${CYAN}###########################################${NC}"
    echo -e "${CYAN}#                                         #${NC}"
    echo -e "${CYAN}#         ${YELLOW}::: Reverse:TOOL v1.0 :::${CYAN}         #${NC}"
    echo -e "${CYAN}#         ${YELLOW}Developer: MSI-Sirajul${CYAN}      #${NC}"
    echo -e "${CYAN}#                                         #${NC}"
    echo -e "${CYAN}###########################################${NC}"
    echo ""
}

# সফল বার্তা দেখায়
function success_message() {
    echo -e "${GREEN}[+] Success: $1${NC}"
}

# ব্যর্থ বার্তা দেখায়
function error_message() {
    echo -e "${RED}[-] Error: $1${NC}"
}

# অপেক্ষা করার জন্য প্রম্পট
function press_enter() {
    echo ""
    read -p "Press Enter to continue..."
}

# --- প্যাকেজ এবং পরিবেশ সেটআপ ---
REQUIRED_PACKAGES=("android-tools" "coreutils" "ncurses-utils")
CONFIG_FILE="$HOME/.adb_tool_config" # IP এবং Port সংরক্ষণের জন্য

# প্রয়োজনীয় প্যাকেজ চেক এবং ইনস্টল ফাংশন
function check_packages() {
    show_banner
    echo -e "${YELLOW}[*] Checking for required packages...${NC}"
    for pkg in "${REQUIRED_PACKAGES[@]}"; do
        if ! dpkg -s "$pkg" &>/dev/null; then
            echo -e "${YELLOW}[*] Installing: $pkg${NC}"
            pkg install -y "$pkg" > /dev/null 2>&1
            if [ $? -eq 0 ]; then
                success_message "$pkg installed."
            else
                error_message "Failed to install $pkg. Please install manually."
                exit 1
            fi
        fi
    done
    success_message "All required packages are installed."
    sleep 1

    # Termux storage সেটআপ চেক
    if [ ! -d "/sdcard" ]; then
        echo -e "${YELLOW}[*] Termux storage not set up. Running termux-setup-storage...${NC}"
        termux-setup-storage
        echo -e "${YELLOW}Please restart Termux and run the script again after granting storage permissions.${NC}"
        exit 0
    fi
}

# --- ডিভাইস সংযোগ ব্যবস্থাপনা ---
CONNECTED_DEVICE="" # বর্তমানে সংযুক্ত ডিভাইসের IP:Port

# সংরক্ষিত কনফিগারেশন লোড করা
function load_config() {
    if [ -f "$CONFIG_FILE" ]; then
        source "$CONFIG_FILE"
        if [ -n "$SAVED_IP" ] && [ -n "$SAVED_PORT" ]; then
            echo -e "${GREEN}[+] Saved device found: $SAVED_IP:$SAVED_PORT${NC}"
            return 0
        fi
    fi
    return 1
}

# কনফিগারেশন সংরক্ষণ করা
function save_config() {
    echo "SAVED_IP=\"$1\"" > "$CONFIG_FILE"
    echo "SAVED_PORT=\"$2\"" >> "$CONFIG_FILE"
    success_message "Device configuration saved."
}

# ডিভাইসের সাথে সংযোগ স্থাপন
function connect_device() {
    show_banner
    echo -e "${YELLOW}[*] Checking for connected devices...${NC}"

    local existing_devices=$(adb devices | grep -E '\<device\>' | awk '{print $1}')
    if [ -n "$existing_devices" ]; then
        if [[ $(echo "$existing_devices" | wc -l) -eq 1 ]]; then
            CONNECTED_DEVICE="$existing_devices"
            success_message "Device $CONNECTED_DEVICE already connected!"
            sleep 1
            return 0
        else
            error_message "Multiple devices/emulators found. Please disconnect others or specify."
            echo -e "${YELLOW}Detected devices:${NC}"
            echo "$existing_devices" | while read -r line; do echo -e "${CYAN}- $line${NC}"; done
            error_message "Exiting to prevent ambiguity. Please manage connections manually."
            exit 1
        fi
    fi

    # সংরক্ষিত ডিভাইস আছে কিনা চেক করা
    load_config
    if [ $? -eq 0 ]; then # যদি সংরক্ষিত ডিভাইস থাকে
        echo -e "${YELLOW}Saved device found: $SAVED_IP:$SAVED_PORT${NC}"
        read -p "Connect to saved device? (y/n): " CONNECT_SAVED_CHOICE
        if [[ "$CONNECT_SAVED_CHOICE" == "y" || "$CONNECT_SAVED_CHOICE" == "Y" ]]; then
            echo -e "${YELLOW}[*] Attempting to connect to $SAVED_IP:$SAVED_PORT...${NC}"
            adb connect "$SAVED_IP:$SAVED_PORT" &>/dev/null
            if [ $? -eq 0 ]; then
                CONNECTED_DEVICE="$SAVED_IP:$SAVED_PORT"
                success_message "Connected to $CONNECTED_DEVICE!"
                sleep 1
                return 0
            else
                error_message "Failed to connect to saved device. It might be offline or port changed."
                read -p "Do you want to clear saved config? (y/n): " CLEAR_CONFIG_CHOICE
                if [[ "$CLEAR_CONFIG_CHOICE" == "y" || "$CLEAR_CONFIG_CHOICE" == "Y" ]]; then
                    rm -f "$CONFIG_FILE"
                    success_message "Saved config cleared."
                fi
            fi
        fi
    fi

    # নতুন সংযোগের জন্য IP/Port ইনপুট
    echo -e "${YELLOW}[*] No active connection found. Let's set up a new one.${NC}"
    read -p "${YELLOW}Enter target device IP address: ${NC}" IP_ADDR
    read -p "${YELLOW}Enter target device Port (e.g., 5555): ${NC}" PORT

    if [[ -z "$IP_ADDR" || -z "$PORT" ]]; then
        error_message "IP address or Port cannot be empty. Returning to main menu."
        sleep 2
        return 1
    fi

    echo -e "${YELLOW}Do you need to pair the device (for new wireless connection)? (y/n):${NC}"
    read -p "Pair? (y/n): " PAIR_CHOICE
    if [[ "$PAIR_CHOICE" == "y" || "$PAIR_CHOICE" == "Y" ]]; then
        read -p "${YELLOW}Enter pairing code: ${NC}" PAIR_CODE
        echo -e "${YELLOW}[*] Attempting to pair $IP_ADDR:$PORT with code $PAIR_CODE...${NC}"
        adb pair "$IP_ADDR:$PORT" "$PAIR_CODE"
        if [ $? -eq 0 ]; then
            success_message "Device paired successfully!"
        else
            error_message "Failed to pair device. Please check pairing code and try again."
            press_enter
            return 1
        fi
    fi

    echo -e "${YELLOW}[*] Attempting to connect to $IP_ADDR:$PORT...${NC}"
    adb connect "$IP_ADDR:$PORT" &>/dev/null
    if [ $? -eq 0 ]; then
        CONNECTED_DEVICE="$IP_ADDR:$PORT"
        success_message "Connected to $CONNECTED_DEVICE!"
        save_config "$IP_ADDR" "$PORT"
        sleep 1
        return 0
    else
        error_message "Failed to connect to $IP_ADDR:$PORT. Please check IP, Port, and ensure wireless debugging is on."
        CONNECTED_DEVICE=""
        press_enter
        return 1
    fi
}

# --- প্রধান মেনু ফাংশন ---
function main_menu() {
    while true; do
        show_banner
        if [ -n "$CONNECTED_DEVICE" ]; then
            echo -e "${BLUE}Connected Device: ${GREEN}$CONNECTED_DEVICE${NC}"
        else
            echo -e "${RED}No Device Connected.${NC}"
            # যদি ডিসকানেক্টেড থাকে, তবে সংযোগ মেনুতে ফেরত পাঠানো
            if ! connect_device; then
                # সংযোগ ব্যর্থ হলে, আবার চেষ্টা করার জন্য লুপ চালিয়ে যাওয়া
                continue
            fi
        fi
        echo ""
        echo -e "${YELLOW}Please select an option:${NC}"
        echo -e "${GREEN}1: System Info (Device Information)${NC}"
        echo -e "${GREEN}2: App List (Installed Applications)${NC}"
        echo -e "${GREEN}3: Open App (Launch an Application)${NC}"
        echo -e "${GREEN}4: Install App (Install an APK file)${NC}"
        echo -e "${GREEN}5: Uninstall App (Remove an Application)${NC}"
        echo -e "${GREEN}6: Cam Pic (Take a Photo via Screencap)${NC}"
        echo -e "${GREEN}7: Open File Manager & Download File${NC}"
        echo -e "${GREEN}8: Send File (Upload File to Device)${NC}"
        echo -e "${GREEN}9: Disconnect Device${NC}" # নতুন অপশন
        echo -e "${GREEN}0: Exit ADB:TOOL${NC}" # 9 থেকে 0 তে পরিবর্তন করা হলো
        echo ""
        read -p "Your Choice: " CHOICE

        case $CHOICE in
            1) system_info ;;
            2) app_list ;;
            3) open_app ;;
            4) install_app ;;
            5) uninstall_app ;;
            6) cam_pic ;;
            7) open_file_manager ;;
            8) send_file ;;
            9) disconnect_device ;; # নতুন অপশন
            0) echo -e "${BLUE}Exiting ADB:TOOL. Goodbye!${NC}"; exit 0 ;;
            *) error_message "Invalid option, please try again."; sleep 1 ;;
        esac
    done
}

# --- অপশন 1: সিস্টেম তথ্য ---
function system_info() {
    show_banner
    echo -e "${YELLOW}[*] Fetching system information for $CONNECTED_DEVICE...${NC}"
    echo -e "${BLUE}-----------------------------------${NC}"
    if adb -s "$CONNECTED_DEVICE" shell getprop | more; then
        success_message "System info fetched successfully."
    else
        error_message "Failed to fetch system info."
    fi
    echo -e "${BLUE}-----------------------------------${NC}"
    press_enter
}

# --- অপশন 2: অ্যাপ তালিকা ---
function app_list() {
    show_banner
    echo -e "${YELLOW}[*] Fetching app list from $CONNECTED_DEVICE...${NC}"
    echo -e "${BLUE}-----------------------------------${NC}"
    if adb -s "$CONNECTED_DEVICE" shell pm list packages | sed 's/package://g' | sort | nl; then
        success_message "App list fetched successfully."
    else
        error_message "Failed to fetch app list."
    fi
    echo -e "${BLUE}-----------------------------------${NC}"
    press_enter
}

# --- অপশন 3: অ্যাপ চালু করা ---
function open_app() {
    show_banner
    echo -e "${YELLOW}[*] Fetching installed app list from $CONNECTED_DEVICE...${NC}"
    local PACKAGE_LIST=$(adb -s "$CONNECTED_DEVICE" shell pm list packages -3 | sed 's/package://g' | sort)

    if [ -z "$PACKAGE_LIST" ]; then
        error_message "No third-party apps found or failed to retrieve app list."
        press_enter
        return
    fi

    echo "$PACKAGE_LIST" | nl | more # nl দিয়ে নম্বরযুক্ত তালিকা, more দিয়ে পেজ করে দেখাবে
    echo ""
    read -p "${YELLOW}Enter the number of the app to open: ${NC}" APP_NUM

    local SELECTED_PACKAGE=$(echo "$PACKAGE_LIST" | sed -n "${APP_NUM}p")
    if [ -z "$SELECTED_PACKAGE" ]; then
        error_message "Invalid app number or no app selected."
        sleep 1
        return
    fi

    echo -e "${YELLOW}[*] Attempting to open ${SELECTED_PACKAGE} on $CONNECTED_DEVICE...${NC}"
    if adb -s "$CONNECTED_DEVICE" shell monkey -p "$SELECTED_PACKAGE" -c android.intent.category.LAUNCHER 1; then
        success_message "${SELECTED_PACKAGE} opened successfully."
    else
        error_message "Failed to open ${SELECTED_PACKAGE}. Ensure it's a launchable app."
    fi
    press_enter
}

# --- অপশন 4: অ্যাপ ইন্সটল করা ---
function install_app() {
    show_banner
    echo -e "${YELLOW}Enter the full path of the APK file to install (e.g., /sdcard/Download/my_app.apk):${NC}"
    read -p "APK File Path: " APK_PATH

    if [ ! -f "$APK_PATH" ]; then
        error_message "APK file not found at $APK_PATH. Please check the path."
        press_enter
        return
    fi

    echo -e "${YELLOW}[*] Installing ${APK_PATH} on $CONNECTED_DEVICE...${NC}"
    if adb -s "$CONNECTED_DEVICE" install "$APK_PATH"; then
        success_message "App installed successfully."
    else
        error_message "Failed to install app. Check if the app is already installed, for compatibility, or other errors."
    fi
    press_enter
}

# --- অপশন 5: অ্যাপ আনইনস্টল করা ---
function uninstall_app() {
    show_banner
    echo -e "${YELLOW}[*] Fetching third-party app list from $CONNECTED_DEVICE to uninstall...${NC}"
    local PACKAGE_LIST=$(adb -s "$CONNECTED_DEVICE" shell pm list packages -3 | sed 's/package://g' | sort)

    if [ -z "$PACKAGE_LIST" ]; then
        error_message "No third-party apps found or failed to retrieve app list."
        press_enter
        return
    fi

    echo "$PACKAGE_LIST" | nl | more
    echo ""
    read -p "${YELLOW}Enter the number of the app to uninstall: ${NC}" APP_NUM

    local SELECTED_PACKAGE=$(echo "$PACKAGE_LIST" | sed -n "${APP_NUM}p")
    if [ -z "$SELECTED_PACKAGE" ]; then
        error_message "Invalid app number or no app selected."
        sleep 1
        return
    fi

    echo -e "${YELLOW}[*] Uninstalling ${SELECTED_PACKAGE} from $CONNECTED_DEVICE...${NC}"
    if adb -s "$CONNECTED_DEVICE" uninstall "$SELECTED_PACKAGE"; then
        success_message "${SELECTED_PACKAGE} uninstalled successfully."
    else
        error_message "Failed to uninstall ${SELECTED_PACKAGE}. Check if it's a system app or for other errors."
    fi
    press_enter
}

# --- অপশন 6: ক্যামেরা থেকে ছবি তোলা (স্ক্রিনশট) ---
function cam_pic() {
    show_banner
    echo -e "${YELLOW}Select Camera (Note: This function takes a screenshot of the active camera app):${NC}"
    echo -e "${GREEN}1: Back Camera (Will try to open default camera app and take screenshot)${NC}"
    echo -e "${GREEN}2: Front Camera (Will try to open default camera app and take screenshot)${NC}"
    read -p "Choice: " CAM_CHOICE

    local PHOTO_NAME="adb_tool_pic_$(date +%Y%m%d_%H%M%S).png"
    local DEVICE_PATH="/sdcard/DCIM/Camera/$PHOTO_NAME"
    local LOCAL_PATH="$HOME/$PHOTO_NAME" # Termux এর হোম ডিরেক্টরি

    case $CAM_CHOICE in
        1|2)
            echo -e "${YELLOW}[*] Attempting to open camera app on device...${NC}"
            # ক্যামেরা অ্যাপ খোলার চেষ্টা
            adb -s "$CONNECTED_DEVICE" shell am start -a android.media.action.STILL_IMAGE_CAMERA &>/dev/null
            sleep 2 # ক্যামেরা অ্যাপ খুলতে সময় দিন

            echo -e "${YELLOW}[*] Taking screenshot (simulating photo capture)...${NC}"
            if adb -s "$CONNECTED_DEVICE" shell screencap -p "$DEVICE_PATH"; then
                success_message "Screenshot taken on device. Downloading..."
                if adb -s "$CONNECTED_DEVICE" pull "$DEVICE_PATH" "$LOCAL_PATH"; then
                    success_message "Photo downloaded to $LOCAL_PATH successfully."
                    # ডিভাইসের ছবি মুছে ফেলা
                    adb -s "$CONNECTED_DEVICE" shell rm "$DEVICE_PATH" &>/dev/null
                    success_message "Temporary photo removed from device."
                else
                    error_message "Failed to download photo. Check device path and permissions."
                fi
            else
                error_message "Failed to take screenshot. Ensure camera app is open and device screen is on."
            fi
            ;;
        *)
            error_message "Invalid camera choice. Please select 1 or 2."
            ;;
    esac
    press_enter
}

# --- অপশন 7: ফাইল ম্যানেজার খোলা এবং ফাইল ডাউনলোড ---
function open_file_manager() {
    show_banner
    echo -e "${YELLOW}[*] Opening file manager on $CONNECTED_DEVICE...${NC}"
    # এটি ফাইল ম্যানেজার অ্যাপ খোলার চেষ্টা করবে
    adb -s "$CONNECTED_DEVICE" shell am start -a android.intent.action.VIEW -d content://com.android.externalstorage.documents/root/primary &>/dev/null
    success_message "File manager should be open on the device now."
    echo -e "${YELLOW}Please navigate to the file you want to download on your device.${NC}"
    echo -e "${YELLOW}Once you've found the file, enter its full path on the device (e.g., /sdcard/Download/my_document.pdf):${NC}"
    read -p "Device File Path: " DEVICE_FILE_PATH

    if [ -z "$DEVICE_FILE_PATH" ]; then
        error_message "No file path provided. Aborting download."
        press_enter
        return
    fi

    # ফাইলের নাম বের করে Termux এর হোম ডিরেক্টরিতে সংরক্ষণ
    local FILENAME=$(basename "$DEVICE_FILE_PATH")
    local LOCAL_DOWNLOAD_PATH="$HOME/$FILENAME"

    echo -e "${YELLOW}[*] Downloading ${DEVICE_FILE_PATH} from $CONNECTED_DEVICE to ${LOCAL_DOWNLOAD_PATH} (Termux Home)...${NC}"
    if adb -s "$CONNECTED_DEVICE" pull "$DEVICE_FILE_PATH" "$LOCAL_DOWNLOAD_PATH"; then
        success_message "File downloaded successfully to ${LOCAL_DOWNLOAD_PATH}."
    else
        error_message "Failed to download file. Check the device file path, permissions, or if the file exists."
    fi
    press_enter
}

# --- অপশন 8: ফাইল পাঠানো ---
function send_file() {
    show_banner
    echo -e "${YELLOW}Enter the full path of the file you want to send from Termux (e.g., $HOME/my_file.txt):${NC}"
    read -p "Local File Path: " LOCAL_FILE_TO_SEND

    if [ ! -f "$LOCAL_FILE_TO_SEND" ]; then
        error_message "Local file not found at $LOCAL_FILE_TO_SEND. Please check the path."
        press_enter
        return
    fi

    echo -e "${YELLOW}Enter the destination path on the connected device (e.g., /sdcard/Download/):${NC}"
    read -p "Device Destination Path: " DEVICE_DEST_PATH

    if [ -z "$DEVICE_DEST_PATH" ]; then
        error_message "Destination path on device cannot be empty. Aborting file transfer."
        press_enter
        return
    fi

    echo -e "${YELLOW}[*] Sending ${LOCAL_FILE_TO_SEND} to ${DEVICE_DEST_PATH} on $CONNECTED_DEVICE...${NC}"
    if adb -s "$CONNECTED_DEVICE" push "$LOCAL_FILE_TO_SEND" "$DEVICE_DEST_PATH"; then
        success_message "File sent successfully."
    else
        error_message "Failed to send file. Check destination path and device permissions."
    fi
    press_enter
}

# --- অপশন 9: ডিভাইস ডিসকানেক্ট করা ---
function disconnect_device() {
    show_banner
    if [ -n "$CONNECTED_DEVICE" ]; then
        echo -e "${YELLOW}[*] Disconnecting from $CONNECTED_DEVICE...${NC}"
        adb disconnect "$CONNECTED_DEVICE" &>/dev/null
        if [ $? -eq 0 ]; then
            success_message "Disconnected from $CONNECTED_DEVICE."
            CONNECTED_DEVICE=""
            # CONFIG_FILE থেকে IP, PORT মুছে ফেলতে পারেন, অথবা তা লোড/সেভ করার যুক্তি পরিবর্তন করতে পারেন
            # rm -f "$CONFIG_FILE" # যদি চান যে ডিসকানেক্ট করলে সেভড কনফিগারেশনও মুছে যাবে
        else
            error_message "Failed to disconnect from $CONNECTED_DEVICE."
        fi
    else
        error_message "No device is currently connected."
    fi
    press_enter
}


# --- স্ক্রিপ্ট শুরু ---
check_packages
connect_device # স্ক্রিপ্ট শুরুর সময়ই সংযোগের চেষ্টা করবে
main_menu